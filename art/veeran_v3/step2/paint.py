import numpy as np,sys
HEAD=sys.argv[1]=='head'
from PIL import Image,ImageFilter
b=np.load('body.npz'); P,N,F,UV,A1,A2=[b[k] for k in('P','N','F','UV','A1','A2')]; ez=float(b['eyez']);R=float(b['R']);eyes=b['eyes']; T=2048
rng=np.random.default_rng(3)
# curvature at two scales
E=np.concatenate([F[:,[i,(i+1)%4]] for i in range(4)]); E=E[(E>=0).all(1)]; deg=np.bincount(E.ravel(),minlength=len(P))
def sm(v,n):
    for _ in range(n):
        a=np.zeros_like(v); np.add.at(a,E[:,0],v[E[:,1]]); np.add.at(a,E[:,1],v[E[:,0]]); v=.4*v+.6*a/deg.reshape((-1,)+(1,)*(v.ndim-1))
    return v
def curv(n,k): 
    c=((P-sm(P,n))*N).sum(1); return np.tanh(c/k)
C1=sm(curv(5,.0016),1);C2=sm(curv(22,.007),2)
U0,U1,V0,V1=.628,1.0,.142,.832
cu=np.array([[UV[i][:(4 if f[3]>=0 else 3)][:,0].min(),UV[i][:(4 if f[3]>=0 else 3)][:,1].min()] for i,f in enumerate(F)]); ish=(cu[:,0]>U0)&(cu[:,1]>V0)&(P[F[:,0],2]>1.40)&(np.abs(P[F[:,0],0])<.16)
if HEAD: UV=(UV-[U0,V0])/[U1-U0,V1-V0]
F_=F[ish] if HEAD else F[~ish]; UV_=UV[ish] if HEAD else UV[~ish]
# rasterise attributes into texture space
at=np.concatenate([P,N,A1[:,None],A2[:,None],C1[:,None],C2[:,None]],1); G=np.zeros((T,T,at.shape[1]),np.float32); M=np.zeros((T,T),bool)
for f,u in zip(F_,UV_):
    for t in ((0,1,2),(0,2,3)):
        if f[t[2]]<0: continue
        q=u[list(t)]*T; q[:,1]=T-q[:,1]; x0,y0=np.floor(q.min(0)).astype(int)-1; x1,y1=np.ceil(q.max(0)).astype(int)+1; x0,y0=max(x0,0),max(y0,0);x1,y1=min(x1,T-1),min(y1,T-1)
        X,Y=np.meshgrid(np.arange(x0,x1+1)+.5,np.arange(y0,y1+1)+.5); (ax,ay),(bx,by),(cx,cy)=q; D=(by-cy)*(ax-cx)+(cx-bx)*(ay-cy)
        if abs(D)<1e-9: continue
        l=((by-cy)*(X-cx)+(cx-bx)*(Y-cy))/D; m=((cy-ay)*(X-cx)+(ax-cx)*(Y-cy))/D; k=1-l-m; e=-.02; s=(l>=e)&(m>=e)&(k>=e)
        if s.any(): v=at[f[list(t)]]; G[y0:y1+1,x0:x1+1][s]=l[s][:,None]*v[0]+m[s][:,None]*v[1]+k[s][:,None]*v[2]; M[y0:y1+1,x0:x1+1]|=s
p=G[M];x,y,z=p[:,0],p[:,1],p[:,2]; n=p[:,3:6]; a1,a2,c1,c2=p[:,6],p[:,7],p[:,8],p[:,9]
ss=lambda a,b,v:(lambda t:t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1))
def mix(c,to,w): return c+(np.array(to)-c)*np.clip(w,0,1)[:,None]
g=lambda d2,s:np.exp(-d2/(2*s*s))
# painterly dabs: directional soft noise, a little quantised
def dabs(sz,ar):
    i=Image.fromarray((rng.random((T//sz,T//(sz*ar)))*255).astype('uint8')).resize((T,T),3).filter(ImageFilter.GaussianBlur(sz*.25)); a=np.asarray(i).astype(float); a=(a-a.mean())/a.std(); return np.clip(np.round(a*2.2)/2.2*.5+a*.5,-2,2)
nz=(dabs(24,3)*.5+dabs(11,2)*.35+dabs(70,1)*.6)[M]
mid=np.array([.585,.345,.215])
c=np.repeat(mid[None],len(p),0)
limb=np.clip(ss(.10,.16,np.abs(x))+(1-ss(.58,.86,z)),0,1); soft=ss(1.53,1.56,z)*(y<-.03); c2=c2*(1-.55*soft)
v=.34*(a2-.80)+.075*(n[:,2]-.05)+(.17+.12*limb)*c2+(.12+.12*limb)*c1+.030*nz
v=v*(1-.75*soft*(v<0)); v=np.tanh(v*3.2)/3.2                                    # soft limit: no flat patches
st=np.round(v*22)/22; k_=.45*(1-.7*soft); v=(1-k_)*v+k_*st                    # visible brush steps
c=mix(c,[.80,.535,.345],np.clip(v,0,1)*2.6); c=mix(c,[.27,.118,.070],np.clip(-v,0,1)*2.9)
c=mix(c,[.26,.10,.065],(1-ss(.25,.85,a1))*.60)          # warm creases
face=ss(1.53,1.56,z)*(1-ss(.0,.06,y)); fr=face*ss(.05,.5,-n[:,1]); fs=face*ss(-.35,.15,-n[:,1]); dz=(z-ez)/R; dx=np.abs(x)/R; jz=nz*2.0
def blob(X,Z,sx,sz,rot=0):                              # brushed ellipse with a slightly broken edge
    a=np.radians(rot); u=(dx-X)*np.cos(a)+(dz-Z)*np.sin(a); w=-(dx-X)*np.sin(a)+(dz-Z)*np.cos(a); return 1-ss(.15,1.45,np.sqrt((u/sx)**2+(w/sz)**2)+jz*.035)
def seg(p,q,ra,rb_=None):                               # distance to a 3D segment, mirrored
    p,q=np.array(p),np.array(q); X=np.stack([np.abs(x),y,z],1)-p; t=np.clip(X@(q-p)/((q-p)@(q-p)),0,1); d=np.linalg.norm(X-t[:,None]*(q-p),axis=1); return 1-ss(.35,1.0,d/(ra+((rb_ or ra)-ra)*t)+jz*.03)
W1=[.42,.185,.110]; W2=[.29,.115,.070]; WR=[.60,.235,.150]; LT=[.80,.525,.335]
c=mix(c,W1,blob(46,6,34,22,15)*.50*fr); c=mix(c,W1,blob(98,28,62,15,8)*.42*fr)           # under the brows
c=mix(c,W1,blob(21,2,10,36)*.18*fr)                                                       # nose bridge sides
c=mix(c,W1,blob(33,-72,13,40,-8)*.32*fr); c=mix(c,W2,blob(16,-131,26,8,0)*.65*fr); c=mix(c,W2,blob(0,-140,34,9)*.45*fr)
c=mix(c,W1,blob(152,-118,24,72,-26)*.05*fs); c=mix(c,W1,blob(118,-195,20,60,-32)*.05*fs)   # cheek hollow
c=mix(c,W1,blob(180,-40,18,70,0)*.12*fs)
c=mix(c,WR,blob(112,-84,54,30,14)*.24*fr); c=mix(c,WR,blob(0,-101,24,17)*.30*fr)          # warm cheeks and nose tip
c=mix(c,LT,blob(118,-48,46,13,16)*.55*fr); c=mix(c,LT,blob(0,-42,7,46)*.55*fr); c=mix(c,[.86,.62,.44],blob(0,-94,8,8)*.55*fr); c=mix(c,LT,blob(0,-250,26,13)*.40*fr); c=mix(c,LT,blob(0,66,70,20)*.35*fr); c=mix(c,LT,blob(62,-150,16,9,30)*.25*fr)
c=mix(c,W1,blob(0,-228,30,7)*.65*fr)                                                     # under the lower lip
# jaw shadow and neck
ry=-(y-float(b['sy']))*1000; rz=(z-ez)*1000                # crisp jaw line: light above it, warm shadow below it
jl=np.interp(-ry,[14,24,32,50,60,75,87,95,111,125],[-112,-115.5,-113.5,-106.6,-102,-93,-87,-79,-66,-48]); hz=ss(-150,-122,rz)
bel=(1-ss(-3.5,1.5,rz-jl+nz*.8))*ss(-122,-88,ry)*(ry<-8)*(1-ss(.055,.085,np.abs(x)))*ss(1.44,1.485,z); c=mix(c,W2,bel*(.12+.56*hz)); c=mix(c,LT,np.exp(-((rz-jl-6)/5)**2)*(ry>-112)*(ry<-14)*(z>1.5)*.22)
nk=ss(1.425,1.45,z)*(1-ss(ez-.075,ez-.060,z)*(1-ss(-.05,-.02,y)))*(np.abs(x)<.12); A_=[.074,-.040,ez-.078]; B_=[.013,-.090,1.452]
m1=seg(A_,B_,.0115,.0075); m2=seg([.060,-.052,ez-.092],[.004,-.094,1.450],.017,.010); m3=seg([.083,-.030,ez-.095],[.045,-.060,1.450],.016,.020)
c=mix(c,W2,m2*nk*.50); c=mix(c,W1,m3*nk*.32); c=mix(c,[.75,.475,.30],m1*nk*.70)
c=mix(c,W2,(1-ss(.0,1.2,np.sqrt((x/.016)**2+((z-1.447)/.012)**2+((y+.09)/.04)**2)))*.40)     # notch at the throat
c=mix(c,LT,seg([.016,-.090,1.436],[.135,-.055,1.462],.0075)*.60); c=mix(c,W1,seg([.03,-.088,1.422],[.135,-.056,1.447],.0085)*.55)   # collar bones
ear=ss(.081,.088,np.abs(x))*ss(ez-.06,ez-.045,z)*(1-ss(ez+.045,ez+.055,z)); c=mix(c,[.60,.265,.165],ear*.45); c=mix(c,W2,ear*(1-ss(.45,.85,a1))*.7)
# lips
mz=-180.5; w_=np.clip(dx/62,0,1); sl=mz-3.5*w_**2; up=sl+15*(1-w_**1.6)*(1-.22*np.exp(-(dx/7)**2)); lo=sl-39*(1-w_**2.3)
lip=ss(-1,3.5,up-dz)*ss(-1,5,dz-lo)*(dx<62)*fr; c=mix(c,[.575,.265,.200],lip*.85); c=mix(c,[.44,.175,.135],lip*(dz>sl)*.30); c=mix(c,[.74,.42,.325],blob(0,-203,30,8)*.65*fr*lip)
inm=(np.abs(x)<.034)&(y<-.09)&(np.abs(dz-mz)<26)
c=mix(c,[.42,.170,.125],inm*(1-ss(.45,.80,a1)) if HEAD else ((np.abs(x)<.04)&(y<-.05)&(np.abs(dz-mz)<70))*1.0)
c=mix(c,[.31,.115,.085],np.exp(-((dz-sl)/(1.5-.4*w_))**2)*(dx<63)*fr*.85); c=mix(c,W1,blob(64,-187,6,5)*.35*fr)
# eyelids: dark upper lash line, thin lower line
mg=b['mg']
for k_,(ex,ey,e_z,er) in enumerate(eyes):
    M_=mg[mg[:,0]==k_]; sg=1 if ex>0 else -1; u=(x-ex)*sg; tp=np.interp(u,M_[:,1],np.convolve(np.pad(M_[:,3],2,'edge'),np.ones(5)/5,'valid')); bt=np.interp(u,M_[:,1],np.convolve(np.pad(M_[:,4],2,'edge'),np.ones(5)/5,'valid'))
    q=np.sqrt((x-ex)**2+(y-ey)**2+(z-e_z)**2)-er; near=(q<.010)&(y<ey-.002); in_=ss(-.0168,-.0120,u)*(1-ss(.0205,.0235,u)); T_=np.clip((u+.017)/.036,0,1); md=(tp+bt)/2
    c=mix(c,[.30,.125,.080],near*in_*np.exp(-((z-tp-.0052-.001*T_)/.0011)**2)*.75)               # lid fold
    c=mix(c,[.040,.022,.020],near*in_*(z>md)*(1-ss(.0009+.0010*T_,.0019+.0014*T_,z-tp))*.98)     # upper lash line
    c=mix(c,[.24,.095,.070],near*in_*(z<=md)*(1-ss(.0004,.0014,bt-z))*.85); c=mix(c,W1,near*in_*np.exp(-((bt-z-.0050)/.0016)**2)*.35)
# brows: painted hairs, flat on the skin
lx=[20,58,100,140,180]; bl=np.interp(dx,lx,[24,28,37,46,42]); bt_=np.interp(dx,lx,[48,60,69,69,46]); tt=np.clip((dx-20)/160,0,1)
sl_=dx*np.interp(tt,[0,.35,1],[.35,.9,1.0])-dz*np.interp(tt,[0,.35,1],[1.,.5,-.55]); hr=np.sin(sl_*1.15+nz*1.3)*.5+np.sin(sl_*2.3+dx*.2)*.3; e_=1.7*hr
bw=ss(-1.5,3.5,dz-bl+e_)*ss(-1.5,4.0,bt_-dz+e_)*ss(18,30,dx+e_*1.5+(41-dz)*-.18)*(1-ss(172,184,dx))*fs; c=mix(c,[.42,.20,.125],np.clip(blob(98,50,92,26,14)-bw,0,1)*.22*fr)
c=mix(c,np.array([.060,.036,.027]),bw*(.93+.07*hr)); c=mix(c,[.17,.10,.070],bw*np.clip(hr-.35,0,1)*.9)
# scalp under the hair
az=np.degrees(np.arctan2(np.abs(x),-(y+.058))); line=np.interp(az,[0,50,64,84,100,125,180],[.047,.045,.030,.012,.004,-.040,-.062]); sc=ss(-.004,.005,(z-ez)-line)*(z>1.5)*(1-ear*(1-ss(.0,.01,(z-ez)-.05)))
c=mix(c,[.080,.045,.032],sc)
# knees, elbows, knuckles warmer; soles lighter
c=mix(c,[.80,.56,.43],ss(.55,.9,-n[:,2])*(z<.04)*.6)
nail=0
# neutral trunks: stand-in until the shorts are made
leg=(np.abs(x)<.27)&(z>.75)&(z<.985)&~((np.abs(x)>.235)&(z>.72)); edge=ss(.765,.769,z+.004*np.sin(x*90))*(1-ss(.968,.972,z)); tr=np.array([.20,.205,.23])*(1+1.1*v[:,None]); hand=np.hypot(x,0)>.27
c=np.where((leg&~hand)[:,None],c*(1-edge[:,None])+np.clip(tr,0,1)*edge[:,None],c)
img=np.zeros((T,T,3)); img[M]=np.clip(c,0,1); m=M.copy()
for _ in range(10):
    s=np.zeros_like(img);k=np.zeros((T,T))
    for dy_,dx_ in((0,1),(0,-1),(1,0),(-1,0)): s+=np.roll(img*m[...,None],(dy_,dx_),(0,1)); k+=np.roll(m,(dy_,dx_),(0,1))
    nw=(~m)&(k>0); img[nw]=s[nw]/k[nw][:,None]; m|=nw
img[~m]=mid
Image.fromarray((img*255).astype('uint8')).save('t_head.png' if HEAD else 't_body.png')
np.save('ish.npy',ish)
if HEAD: sys.exit()
# eyes
S=1024; Y,X=np.mgrid[:S,:S]; u=(X+.5)/S-.5; w=.5-(Y+.5)/S; r=np.hypot(u,w); th=np.arctan2(w,u); e=np.ones((S,S,3))*[.90,.855,.81]; mx=lambda e,c,k:e+(np.array(c)-e)*np.clip(k,0,1)[...,None]
ir=.146; e=mx(e,[.70,.55,.50],ss(.17,.32,r)*.6); q=r/ir; fib=.5+.5*np.sin(th*38+3*np.sin(th*9)); ic=mx(np.ones((S,S,3))*[.165,.070,.034],[.315,.145,.062],(1-ss(-.6,.55,w/ir))*.85*ss(.35,.6,q)); ic=mx(ic,[.20,.085,.04],fib*.22); ic=mx(ic,[.09,.04,.025],ss(.80,.98,q)*.95); ic=mx(ic,[.10,.045,.03],ss(.1,.95,w/ir)*.6)
k=1-ss(.97,1.03,q); e=e*(1-k[...,None])+ic*k[...,None]; e=mx(e,[.018,.012,.012],1-ss(.40,.45,q)); e=mx(e,[.35,.24,.21],ss(.03,.10,w)*.75*(1-k*.5))
e=mx(e,[1,.98,.94],1-ss(.024,.030,np.hypot(u+.048,w-.030))); e=mx(e,[.55,.33,.20],(1-ss(.012,.018,np.hypot(u-.058,w+.062)))*.55)
Image.fromarray((np.clip(e,0,1)*255).astype('uint8')).save('t_eye.png')
# hair: four tone columns, painted strands along the lock
H,W=512,1024; Y,X=np.mgrid[:H,:W]; col=(X*4//W); u=(X*4/W)%1; v_=1-Y/H; tone=np.array([.90,1.0,1.14,.96])[col]; br=np.asarray(Image.fromarray((rng.random((6,24))*255).astype('uint8')).resize((W,H),3)).astype(float)/255-.5
h=np.ones((H,W,3))*[.150,.090,.062]; h=mx(h,[.205,.125,.086],ss(.15,.9,v_+br*.15)*.8); h=mx(h,[.330,.208,.143],np.exp(-((u-.60+br*.10)/.21)**2)*np.exp(-((v_-.46-br*.10)/.17)**2)*.95)   # one broad brushed light on each lock
h=mx(h,[.100,.058,.041],np.exp(-((u-.22)/.16)**2)*.60); h=mx(h,[.100,.058,.041],(1-ss(.05,.30,v_))*.7); h=h*tone[...,None]*[.80,.78,.78]; h[v_<.035]=[.035,.022,.018]
Image.fromarray((np.clip(h,0,1)*255).astype('uint8')).save('t_hair.png')
# cloth
H,W=256,1024; Y,X=np.mgrid[:H,:W]; u=X/W*2*np.pi; w=Y/H
f=sum(a*np.sin(k*u+ph+w*sl+1.2*np.sin(u*2+w*5)) for a,k,ph,sl in((.5,1,0,16),(.35,2,2,-24),(.3,3,1,33),(.2,5,4,46))); rn=rng.random((40,10)); r_=np.asarray(Image.fromarray((np.tile(rn,(1,3))*255).astype('uint8')).resize((W*3,H),3)).astype(float)[:,W:2*W]/255-.5
v=np.tanh(f*1.1)+r_*.7; k=np.ones((H,W,3))*[.60,.075,.058]; k=mx(k,[.76,.17,.11],np.clip(v,0,1)*.6); k=mx(k,[.36,.022,.03],np.clip(-v,0,1)*.75); k=mx(k,[.33,.02,.025],np.maximum(1-ss(0,.12,w),ss(.88,1,w))*.6)
Image.fromarray((np.clip(k,0,1)*255).astype('uint8')).save('t_band.png'); print('painted',M.mean().round(3))

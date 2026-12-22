import numpy as np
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
# rasterise attributes into texture space
at=np.concatenate([P,N,A1[:,None],A2[:,None],C1[:,None],C2[:,None]],1); G=np.zeros((T,T,at.shape[1]),np.float32); M=np.zeros((T,T),bool)
for f,u in zip(F,UV):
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
mid=np.array([.590,.350,.220])
c=np.repeat(mid[None],len(p),0)
limb=ss(.10,.16,np.abs(x))+(z<.62); limb=np.clip(limb,0,1); v=.30*(a2-.72)+.085*n[:,2]+(.13+.17*limb)*c2+(.10+.15*limb)*c1+.030*nz       # value: occlusion, soft top light, muscle form, brush
c=mix(c,[.765,.505,.335],np.clip(v,0,1)*2.4); c=mix(c,[.315,.150,.095],np.clip(-v,0,1)*2.5)
c=mix(c,[.30,.13,.09],(1-ss(.25,.85,a1))*.55)          # warm creases
face=ss(1.53,1.56,z)*(1-ss(.0,.06,y))
fr=face*ss(.05,.5,-n[:,1]); dz=(z-ez)/R; dx=np.abs(x)/R
blush=lambda X,Z,s,w: g((dx-X)**2+(dz-Z)**2,s)*w*fr
c=mix(c,[.62,.27,.18],blush(118,-88,42,.34)+blush(0,-108,24,.30)+blush(0,-262,30,.12)); c=mix(c,[.78,.52,.35],blush(0,-60,13,.35)+blush(112,-52,26,.22)+blush(0,60,60,.12))
ear=ss(.083,.090,np.abs(x))*ss(ez-.06,ez-.045,z)*(1-ss(ez+.045,ez+.055,z)); c=mix(c,[.68,.33,.23],ear*.4)
c=mix(c,[.45,.25,.17],blush(95,-34,26,.22))             # under the eyes, soft
# lips
mz=-184; w_=np.clip(dx/70,0,1); up=mz+15*(1-w_**1.7)*(1-.20*np.exp(-(dx/7)**2)); lo=mz-31*(1-w_**2.2)
lip=ss(0,4,up-dz)*ss(0,5,dz-lo)*(dx<70)*fr; c=mix(c,[.50,.225,.185],lip*.85); c=mix(c,[.74,.44,.36],g(((dx)/26)**2+((dz-(mz-15))/7)**2,1)*.45*fr*(dx<60))
c=mix(c,[.22,.085,.07],np.exp(-((dz-mz+1.5*(1-w_))/2.6)**2)*(dx<71)*fr*.85)
c=mix(c,[.36,.17,.12],g((dx/30)**2+((dz-(mz-42))/6)**2,1)*.30*fr)
# eyelids: dark upper lash line, thin lower line
for ex,ey,e_z,er in eyes:
    q=np.sqrt((x-ex)**2+(y-ey)**2+(z-e_z)**2)-er; near=(np.hypot(x-ex,z-e_z)<er*1.15)&(y<ey)
    zz=(z-e_z)/R; c=mix(c,[.055,.03,.028],near*(1-ss(.0022,.0050,q))*ss(-6,3,zz)*.97); c=mix(c,[.30,.14,.105],near*(1-ss(.0012,.0030,q))*(1-ss(-6,3,zz))*.7)
# scalp under the hair
az=np.degrees(np.arctan2(np.abs(x),-(y+.058))); line=np.interp(az,[0,50,64,84,100,125,180],[.047,.045,.030,.012,.004,-.040,-.062]); sc=ss(-.004,.005,(z-ez)-line)*(z>1.5)*(1-ear*(1-ss(.0,.01,(z-ez)-.05)))
c=mix(c,[.075,.05,.045],sc)
# knees, elbows, knuckles warmer; soles lighter
c=mix(c,[.80,.56,.43],ss(.55,.9,-n[:,2])*(z<.04)*.6)
nail=0
# neutral trunks: stand-in until the shorts are made
leg=(np.abs(x)<.27)&(z>.60)&(z<.985)&~((np.abs(x)>.235)&(z>.72)); edge=ss(.615,.619,z+.004*np.sin(x*90))*(1-ss(.968,.972,z)); tr=np.array([.20,.205,.23])*(1+1.1*v[:,None]); hand=np.hypot(x,0)>.27
c=np.where((leg&~hand)[:,None],c*(1-edge[:,None])+np.clip(tr,0,1)*edge[:,None],c)
img=np.zeros((T,T,3)); img[M]=np.clip(c,0,1); m=M.copy()
for _ in range(10):
    s=np.zeros_like(img);k=np.zeros((T,T))
    for dy_,dx_ in((0,1),(0,-1),(1,0),(-1,0)): s+=np.roll(img*m[...,None],(dy_,dx_),(0,1)); k+=np.roll(m,(dy_,dx_),(0,1))
    nw=(~m)&(k>0); img[nw]=s[nw]/k[nw][:,None]; m|=nw
img[~m]=mid
Image.fromarray((img*255).astype('uint8')).save('t_body.png')
# eyes
S=1024; Y,X=np.mgrid[:S,:S]; u=(X+.5)/S-.5; w=.5-(Y+.5)/S; r=np.hypot(u,w); th=np.arctan2(w,u); e=np.ones((S,S,3))*[.90,.855,.81]; mx=lambda e,c,k:e+(np.array(c)-e)*np.clip(k,0,1)[...,None]
ir=.158; e=mx(e,[.70,.55,.50],ss(.17,.32,r)*.6); q=r/ir; fib=.5+.5*np.sin(th*38+3*np.sin(th*9)); ic=mx(np.ones((S,S,3))*[.34,.155,.065],[.66,.35,.14],(1-ss(-.6,.55,w/ir))*.85*ss(.35,.6,q)); ic=mx(ic,[.20,.085,.04],fib*.22); ic=mx(ic,[.09,.04,.025],ss(.80,.98,q)*.95); ic=mx(ic,[.10,.045,.03],ss(.1,.95,w/ir)*.6)
k=1-ss(.97,1.03,q); e=e*(1-k[...,None])+ic*k[...,None]; e=mx(e,[.018,.012,.012],1-ss(.40,.45,q)); e=mx(e,[.35,.24,.21],ss(.07,.15,w)*.6*(1-k*.5))
e=mx(e,[1,.98,.94],1-ss(.024,.030,np.hypot(u+.052,w-.050))); e=mx(e,[.95,.80,.62],(1-ss(.012,.018,np.hypot(u-.058,w+.062)))*.55)
Image.fromarray((np.clip(e,0,1)*255).astype('uint8')).save('t_eye.png')
# hair
H,W=512,256; Y,X=np.mgrid[:H,:W]; u=X/W; v_=1-Y/H; st=np.asarray(Image.fromarray((rng.random((3,72))*255).astype('uint8')).resize((W,H),3)).astype(float)/255; h=np.ones((H,W,3))*[.085,.058,.052]; h=mx(h,[.165,.112,.092],ss(.15,.95,v_)*.75); h=mx(h,[.36,.255,.21],np.exp(-((u-.45)/.20)**2)*np.exp(-((v_-.42)/.20)**2)*(.35+.9*ss(.35,.75,st))); h=mx(h,[.03,.02,.02],ss(.55,.85,1-st)*.55); h=mx(h,[.03,.02,.02],(1-ss(0,.22,v_))*.7)
Image.fromarray((np.clip(h,0,1)*255).astype('uint8')).save('t_hair.png')
# cloth
H,W=256,1024; Y,X=np.mgrid[:H,:W]; u=X/W*2*np.pi; w=Y/H
f=sum(a*np.sin(k*u+ph+w*sl+1.2*np.sin(u*2+w*5)) for a,k,ph,sl in((.5,1,0,16),(.35,2,2,-24),(.3,3,1,33),(.2,5,4,46))); r_=np.asarray(Image.fromarray((rng.random((40,10))*255).astype('uint8')).resize((W,H),3)).astype(float)/255-.5
v=np.tanh(f*1.1)+r_*.7; k=np.ones((H,W,3))*[.70,.085,.062]; k=mx(k,[.88,.20,.12],np.clip(v,0,1)*.6); k=mx(k,[.36,.022,.03],np.clip(-v,0,1)*.75); k=mx(k,[.33,.02,.025],np.maximum(1-ss(0,.12,w),ss(.88,1,w))*.6)
Image.fromarray((np.clip(k,0,1)*255).astype('uint8')).save('t_band.png'); print('painted',M.mean().round(3))

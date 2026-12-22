# Vest and shorts, cut from the body surface. glTF axes. Writes cloth.npz and t_vest.png, t_shorts.png.
import numpy as np
from PIL import Image,ImageFilter
b=np.load('body.npz'); ax=lambda p:np.stack([p[:,0],p[:,2],-p[:,1]],1); P=ax(b['P']); N=ax(b['N']); F=[[int(i) for i in f if i>=0] for f in b['F']]
from bind import weights
W=weights(P); NM=weights.names; ar=[i for i,n in enumerate(NM) if any(n.startswith(t) for t in('upperarm','lowerarm','hand','index','middle','ring','pinky','thumb'))]
ss=lambda a,b,v:(lambda t:t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1)); rng=np.random.default_rng(4)
def fback(p): return ss(.02,-.05,-(-p[:,2]))if False else ss(-.01,-.07,p[:,2]) if False else 1-ss(-.065,.0,p[:,2])
def arm(p):   # distance to the arm-hole edge, metres
    y=p[:,1]; f=np.interp(y,[1.18,1.22,1.25,1.29,1.34,1.40,1.46],[.40,.30,.195,.156,.128,.112,.108]); k=np.interp(y,[1.16,1.20,1.24,1.28,1.34,1.40,1.46],[.40,.30,.180,.130,.088,.076,.084]); t=fback(p); return f*(1-t)+k*t-abs(p[:,0])
def neck(p):
    t=fback(p); d=.112*(1-t)+.045*t; return .06*(np.sqrt((p[:,0]/.066)**2+(np.clip(1.475-p[:,1],0,None)/d)**2)-1)
HV,HS,WS=.955,.700,1.000
E0=np.array([(a,c) for f in F for a,c in zip(f,f[1:]+f[:1])])
def smooth(v,E,n,k=.5,fix=None):
    d=np.bincount(E[:,0],minlength=len(v))+np.bincount(E[:,1],minlength=len(v)); d=np.maximum(d,1).reshape((-1,)+(1,)*(v.ndim-1))
    for _ in range(n):
        s=np.zeros_like(v); np.add.at(s,E[:,0],v[E[:,1]]); np.add.at(s,E[:,1],v[E[:,0]]); q=v+k*(s/d-v); v=q if fix is None else np.where(fix[:,None],v,q)
    return v
def clip(A,F,fv):                      # A: vertex attributes, fv: field per vertex; keep fv>=0
    A=list(A); fv=list(fv); cut={}; out=[]
    def mid(i,j):
        k=(min(i,j),max(i,j))
        if k not in cut: t=fv[i]/(fv[i]-fv[j]); A.append(A[i]*(1-t)+A[j]*t); fv.append(0.); cut[k]=len(A)-1
        return cut[k]
    for f in F:
        s=[fv[i]>=0 for i in f]
        if all(s): out.append(f); continue
        if not any(s): continue
        g=[]
        for i,j in zip(f,f[1:]+f[:1]):
            if fv[i]>=0: g.append(i)
            if (fv[i]>=0)!=(fv[j]>=0): g.append(mid(i,j))
        g=[x for q,x in enumerate(g) if x!=g[q-1]]
        if len(g)>2: out.append(g)
    A=np.array(A); u=np.unique([i for f in out for i in f]); m=-np.ones(len(A),int); m[u]=np.arange(len(u)); return A[u],[[int(m[i]) for i in f] for f in out]
def big(A,F):                          # largest connected part
    p=np.arange(len(A)); E=np.array([(a,c) for f in F for a,c in zip(f,f[1:]+f[:1])])
    for _ in range(400):
        q=p.copy(); np.minimum.at(q,E[:,0],p[E[:,1]]); np.minimum.at(q,E[:,1],p[E[:,0]])
        if (q==p).all(): break
        p=q
    k=np.bincount(p).argmax(); F=[f for f in F if p[f[0]]==k]; u=np.unique([i for f in F for i in f]); m=-np.ones(len(A),int); m[u]=np.arange(len(u)); return A[u],[[int(m[i]) for i in f] for f in F]
def normals(p,F):
    n=np.zeros_like(p)
    for f in F:
        q=p[f]; c=np.cross(q[1]-q[0],q[2]-q[0]) if len(f)==3 else np.cross(q[2]-q[0],q[3]-q[1]) if len(f)==4 else sum(np.cross(q[i]-q[0],q[i+1]-q[0]) for i in range(1,len(f)-1)); n[f]+=c
    return n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-12)
def clear(p,mn,it=3):                  # keep the cloth outside the body
    near=np.where((P[:,1]>.6)&(P[:,1]<1.52)&(W[:,ar].sum(1)<.6))[0]
    for _ in range(it):
        for s in range(0,len(p),800):
            q=p[s:s+800]; k=near[((q[:,None]-P[near][None])**2).sum(2).argsort(1)[:,:4]]; d=((q[:,None]-P[k])*N[k]).sum(2).min(1); n=N[k].mean(1); n/=np.linalg.norm(n,axis=1,keepdims=True); m=mn[s:s+800]; p[s:s+800]=q+n*np.clip(m-d,0,None)[:,None]
    return p
def make(fields,off,sm1,mn,post=None):
    a=np.concatenate([P,N,W],1); A,f=a,F
    for fn in fields: A,f=clip(A,f,fn(A)); 
    A,f=big(A,f); p0=A[:,:3].copy(); w=A[:,6:]; E=np.array([(i,j) for q in f for i,j in zip(q,q[1:]+q[:1])]); e=np.sort(E,1); u,c=np.unique(e,axis=0,return_counts=True); bd=np.zeros(len(A),bool); bd[u[c==1].ravel()]=True; be=E[np.isin(e@[1,10**6],u[c==1]@[1,10**6])]
    u=u.astype(int); p=p0.copy(); p=smooth(p,u,sm1,fix=bd); n=normals(p,f); n=smooth(n,u,6); n/=np.linalg.norm(n,axis=1,keepdims=True); p=p+n*off(p0)[:,None]
    ue=u[c==1]; pb=smooth(p,ue,6,.4); p[bd]=pb[bd]; p=clear(p,mn(p0)); p=smooth(p,u,2,.4,fix=bd); p=post(p,p0,n) if post else p; p=clear(p,mn(p0),1); w=smooth(w,u,8); w/=w.sum(1,keepdims=True); n=normals(p,f)
    return dict(p=p,p0=p0,n=n,w=w,f=f,be=be)
def hem(m,d=.007):                     # turned edge: gives the cloth a thickness
    i=np.unique(m['be']); k={int(a):len(m['p'])+q for q,a in enumerate(i)}; m['p']=np.r_[m['p'],m['p'][i]-m['n'][i]*d]; m['n']=np.r_[m['n'],m['n'][i]]; m['p0']=np.r_[m['p0'],m['p0'][i]]; m['w']=np.r_[m['w'],m['w'][i]]
    m['f']=m['f']+[[int(b_),int(a),k[int(a)],k[int(b_)]] for a,b_ in m['be']]; return m
fr=lambda y:1.2*np.sin(y*150)
def vfold(p,p0,n):
    a=np.arctan2(p0[:,0],p0[:,2]+.02); y=p0[:,1]; k=ss(1.18,.98,-(-y)) if False else 1-ss(1.0,1.16,y); return p+n*(k*(.0032*np.sin(y*120+1.7*np.sin(a*2+.6)+.8*np.sin(a*5))+.0018*np.sin(y*210+2*np.sin(a*3)))*ss(HV,HV+.02,y))[:,None]
vest=make([lambda A:.5-A[:,6:][:,ar].sum(1),lambda A:arm(A),lambda A:neck(A),lambda A:A[:,1]-HV],lambda p:np.interp(p[:,1],[HV,1.05,1.2,1.35,1.5],[.021,.013,.011,.009,.0065]),14,lambda p:np.interp(p[:,1],[HV,1.02,1.1,1.35,1.5],[.017,.012,.0085,.007,.005]),vfold)
def flare(p,p0,n):
    s=np.sign(p[:,0]); q=p.copy(); y=p0[:,1]; t=1-ss(HS,.90,y); c=np.stack([s*np.interp(y,[HS,.92],[.133,.108]),y,np.full(len(y),np.nan)],1)
    c[:,2]=np.interp(y,[HS,.92],[.004,-.004]); d=p-c; d[:,1]=0; r=np.linalg.norm(d,axis=1); out=np.clip(d[:,0]*s/np.maximum(r,1e-6)*.5+.5,0,1); q+=d/np.maximum(r,1e-6)[:,None]*(t*(.007+.015*out)+t*.0035*np.sin(np.arctan2(d[:,2],d[:,0]*s)*5+y*18))[:,None]
    m=(y<.86); q[m,0]=s[m]*np.maximum(abs(q[m,0]),.004); return q
shorts=make([lambda A:.5-A[:,6:][:,ar].sum(1),lambda A:A[:,1]-HS+.012*0,lambda A:WS-A[:,1]],lambda p:np.interp(p[:,1],[HS,.85,WS],[.013,.011,.007]),34,lambda p:np.interp(p[:,1],[HS,.85,.95,WS],[.009,.007,.006,.005]),flare)
hem(vest); hem(shorts,.009)
# UV. Shorts: angle round each leg, seam on the inner side. Vest: angle round the body, seam at the back.
def uvs(m,kind):
    out=[]; p=m['p0']
    for f in m['f']:
        q=p[f]; s=1 if q[:,0].mean()>=0 else -1
        if kind=='shorts': a=np.arctan2(q[:,2]+.002,q[:,0]*s-.110)/np.pi; v=(q[:,1]-HS)/(WS-HS)
        else: a=np.arctan2(q[:,0],q[:,2]+.03)/np.pi; v=(q[:,1]-HV)/(1.50-HV)
        if a.max()-a.min()>1: a=np.where(a<0,a+2,a)
        out.append(np.stack([(a+1)/2*.88+.02,v*.96+.02],1))
    return out
vest['uv']=uvs(vest,'vest'); shorts['uv']=uvs(shorts,'shorts')
def paint(m,name,T=1024):
    at=np.c_[m['p0'],m['n']]; G=np.zeros((T,T,6)); M=np.zeros((T,T),bool)
    for f,u in zip(m['f'],m['uv']):
        for i in range(1,len(f)-1):
            q=u[[0,i,i+1]]*T; q=np.c_[q[:,0],T-q[:,1]]; x0,y0=np.maximum(np.floor(q.min(0)).astype(int)-2,0); x1,y1=np.minimum(np.ceil(q.max(0)).astype(int)+2,T-1); X,Y=np.meshgrid(np.arange(x0,x1+1)+.5,np.arange(y0,y1+1)+.5); (a,b_),(c,d),(e,g)=q; D=(d-g)*(a-e)+(e-c)*(b_-g)
            if abs(D)<1e-7: continue
            l=((d-g)*(X-e)+(e-c)*(Y-g))/D; k=((g-b_)*(X-e)+(a-e)*(Y-g))/D; s=(l>=-.1)&(k>=-.1)&(1-l-k>=-.1); v=at[[f[0],f[i],f[i+1]]]; G[y0:y1+1,x0:x1+1][s]=l[s][:,None]*v[0]+k[s][:,None]*v[1]+(1-l-k)[s][:,None]*v[2]; M[y0:y1+1,x0:x1+1]|=s
    p=G[M]; n=p[:,3:]; x,y,z=p[:,:3].T; mix=lambda c,t,w:c+(np.array(t)-c)*np.clip(w,0,1)[:,None]
    r=lambda a,c:np.asarray(Image.fromarray((rng.random((a,c))*255).astype('uint8')).resize((T,T),3).filter(ImageFilter.GaussianBlur(3))).astype(float)[M]/127.5-1
    nz=r(40,14)*.5+r(90,40)*.4+r(9,9)*.6; q=lambda v:.55*v+.45*np.round(v*5)/5
    if name=='vest':
        a=np.arctan2(x,z+.03); k=1-ss(1.0,1.2,y); fold=k*(.75*np.sin(y*120+1.7*np.sin(a*2+.6)+.8*np.sin(a*5))+.3*np.sin(y*210+2*np.sin(a*3)))+(1-k)*.45*np.sin(a*7*np.sign(x+1e-6)+y*38+nz)
        v=q(np.clip(fold*.55+nz*.35+.35*(n[:,1]),-1,1)); c=np.repeat([[.735,.67,.64]],len(p),0); c=mix(c,[.87,.81,.78],np.clip(v,0,1)*.9); c=mix(c,[.46,.41,.385],np.clip(-v,0,1)*.75); c=mix(c,[.56,.50,.47],(1-ss(.0,.09,1.27-abs(y-1.27)-1.19))*0)
        e=np.minimum(np.minimum(arm(p),neck(p)),1); c=mix(c,[.87,.81,.78],(e<.012)*.8); c=mix(c,[.50,.44,.41],np.exp(-((e-.0135)/.0016)**2)*.75); c=mix(c,[.55,.48,.45],np.exp(-((y-HV-.016)/.0016)**2)*.6)
        c=mix(c,[.60,.53,.50],np.exp(-((np.abs(a)-1.57)/.02)**2)*.35)
    else:
        s=np.sign(x); a=np.arctan2(z+.002,x*s-.110); rr=np.hypot(z+.002,x*s-.110); arc=a*.095
        fold=.6*np.sin(a*5+y*22+nz)+.4*np.sin(y*70+a*3+nz*1.5)*(ss(.82,.95,y)); cr=np.exp(-((y-.86+.35*(abs(x)))/.03)**2)*(z>0)*np.sin((y+abs(x)*.5)*160)*.7
        v=q(np.clip(fold*.6+cr+nz*.3,-1,1)); c=np.repeat([[.60,.060,.050]],len(p),0); c=mix(c,[.76,.135,.09],np.clip(v,0,1)*.75); c=mix(c,[.34,.018,.028],np.clip(-v,0,1)*.8); wht=[.88,.84,.79]
        band=lambda d,w:1-ss(w*.8,w,abs(d)); h=y-HS; up=ss(.022,.026,h)
        for d in(.018,.035): c=mix(c,wht,band(h-d,.0058)*.95)
        for d in(-.010,.010): c=mix(c,wht,band(arc-d,.0048)*ss(.012,.018,h)*.95)
        c=mix(c,[.30,.015,.025],np.exp(-(x/.0022)**2)*(y>.86)*.6); c=mix(c,[.42,.03,.035],np.exp(-((h-.006)/.0012)**2)*.6)
        c=mix(c,[.26,.012,.022],np.exp(-((y-.845)/.03)**2)*(1-ss(.02,.07,abs(x)))*.6)
    im=np.zeros((T,T,3)); im[M]=np.clip(c,0,1); mm=M.copy()
    for _ in range(12):
        s=np.zeros_like(im);k=np.zeros((T,T))
        for dy,dx in((0,1),(0,-1),(1,0),(-1,0)): s+=np.roll(im*mm[...,None],(dy,dx),(0,1)); k+=np.roll(mm,(dy,dx),(0,1))
        w=(~mm)&(k>0); im[w]=s[w]/k[w][:,None]; mm|=w
    im[~mm]=c.mean(0); Image.fromarray((im*255).astype('uint8')).save(f't_{name}.png')
paint(vest,'vest'); paint(shorts,'shorts')
# covered skin: faces that never show
cv=np.minimum(np.minimum(arm(P),neck(P)),np.minimum(.5-W[:,ar].sum(1),1)); hid=((cv>.017)&(P[:,1]>.98))|((P[:,1]>.86)&(P[:,1]<=.99)&(W[:,ar].sum(1)<.3)&(abs(P[:,0])<.25)); fh=np.array([all(hid[i] for i in f) for f in F]); print('hidden body faces',fh.sum(),'of',len(F))
out={'hid':fh}
for n_,m in(('vest',vest),('shorts',shorts)):
    t=[];pos={};vv=[];nn=[];ww=[];uu=[]
    for f,u in zip(m['f'],m['uv']):
        ids=[]
        for i,q in zip(f,u):
            k=(i,round(float(q[0]),5),round(float(q[1]),5))
            if k not in pos: pos[k]=len(vv); vv.append(m['p'][i]); nn.append(m['n'][i]); ww.append(m['w'][i]); uu.append((q[0],1-q[1]))
            ids.append(pos[k])
        t+=[[ids[0],ids[i],ids[i+1]] for i in range(1,len(ids)-1)]
    out.update({n_+'_p':np.array(vv),n_+'_n':np.array(nn),n_+'_w':np.array(ww),n_+'_uv':np.array(uu),n_+'_t':np.array(t)}); print(n_,len(vv),'verts',len(t),'tris')
np.savez('cloth.npz',**out)

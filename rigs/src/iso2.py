# Strain solve with smooth weights. Dense smoothing chooses the 4 bones; gradient steps remove stretch and collapse.
import sys,time; from g import *
def solve(w,P,t,PM,lock,pn,stages=6,iters=30,lr=.04,hi=1.4,lo=.62,reg=.01,sm=.5,tsm=.3,soft=None):
    n=len(P); e=np.concatenate((t[:,[0,1]],t[:,[1,2]],t[:,[2,0]])); e=np.unique(np.sort(e,1),axis=0); i,j=e.T; L=np.linalg.norm(P[i]-P[j],axis=1); med=np.median(L); keep=L>med*.15
    ee=np.concatenate((e,e[:,::-1])); ee=ee[np.argsort(ee[:,0],kind='stable')]; has_n=np.bincount(ee[:,0],minlength=n); st=np.minimum(np.searchsorted(ee[:,0],np.arange(n)),len(ee)-1)
    def avg(x):
        r=np.add.reduceat(x[ee[:,1]],st,axis=0); r[has_n==0]=0; d=np.maximum(has_n,1); return r/(d[:,None] if x.ndim>1 else d)
    i,j,L=i[keep],j[keep],L[keep]; imp=np.minimum(L/med,1); h=np.concatenate((P,np.ones((n,1))),1)
    used=np.where(w.max(0)>0)[0]; w=w[:,used].astype(np.float32); PMu=PM[:,used]
    A0=np.linalg.norm(np.cross(P[t[:,1]]-P[t[:,0]],P[t[:,2]]-P[t[:,0]]),axis=1); big=A0>np.percentile(A0,10); el=[np.maximum(np.linalg.norm(P[t[:,q]]-P[t[:,(q+1)%3]],axis=1),1e-6) for q in range(3)]; lap0=P-avg(P); free=(~lock)
    def pick(w):
        k=np.argpartition(-w,3,axis=1)[:,:4]; v=np.take_along_axis(w,k,1); v[v<2e-3]=0; v/=v.sum(1,keepdims=True); return k,v
    def XX(k): return np.stack([np.einsum('vkij,vj->vki',M[k][:,:,:3,:],h) for M in PMu]).astype(np.float32)
    def met(v,X,show=False):
        tot=0; rough=0; st_=np.zeros(n); rows=[]
        for a,nm in enumerate(pn):
            p=np.einsum('vk,vki->vi',v,X[a]); d=np.stack([np.linalg.norm(p[t[:,q]]-p[t[:,(q+1)%3]],axis=1)/el[q] for q in range(3)],1).max(1); ar=np.linalg.norm(np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]]),axis=1)/np.maximum(A0,1e-10)
            b=int((big&((ar<.25)|(d>2.2))).sum()); r=np.abs(np.linalg.norm(p-avg(p),axis=1)-np.linalg.norm(lap0,axis=1)).mean()/med; tot+=b; rough+=r; rows.append((str(nm),b,round(float(r),3)))
            np.maximum.at(st_,t.ravel(),np.repeat(np.where(big,np.clip((d-1.4)/.8,0,1)+np.clip((.6-ar)/.35,0,1),0),3))
        if show: print(rows)
        return tot,round(float(rough/len(pn)),4),np.clip(st_,0,1)
    k,v=pick(w); X=XX(k); print('start',met(v,X)[:2],flush=True)
    for s in range(stages):
        _,_,sr=met(v,X); m=sr
        for _ in range(10): m=np.maximum(m,avg(m)*1.02)
        for _ in range(4): m=avg(m)
        m=(np.clip(m*1.4,0,1)*free*(1-s/stages*.6))[:,None].astype(np.float32)
        w=np.zeros_like(w); np.put_along_axis(w,k,v.astype(np.float32),1)
        for _ in range(6): w+=.6*m*(avg(w)-w)
        k,v=pick(w); v=v.astype(np.float64); X=XX(k); has=v>0; v0=v.copy(); mm=np.zeros_like(v); ss=np.zeros_like(v); fr=free[:,None]*has
        for it in range(iters):
            g=reg*(v-v0)
            for a in range(len(PM)):
                p=np.einsum('vk,vki->vi',v,X[a]); d=p[i]-p[j]; l=np.linalg.norm(d,axis=1)+1e-9; r=l/L; c=np.where(r>hi,r-hi,np.where(r<lo,2*(r-lo),0))*imp; f=(c/l/L)[:,None]*d; G=np.stack([np.bincount(i,f[:,q],n)-np.bincount(j,f[:,q],n) for q in range(3)],1); g+=np.einsum('vi,vki->vk',G,X[a])*med
            g=(g-(g*has).sum(1,keepdims=True)/np.maximum(has.sum(1,keepdims=True),1))*fr; mm=.85*mm+.15*g; ss=.97*ss+.03*g*g
            q=lr*(1-it/iters*.8)*mm/(1-.85**(it+1))/(np.sqrt(ss/(1-.97**(it+1)))+3e-3); v=np.clip(v-np.clip(q,-.04,.04),0,None)*has; v/=np.maximum(v.sum(1,keepdims=True),1e-9)
            if it%4==3:
                w=np.zeros_like(w); np.put_along_axis(w,k,v.astype(np.float32),1); u=np.take_along_axis(avg(w),k,1)*has; u/=np.maximum(u.sum(1,keepdims=True),1e-6); a_=(sm*np.clip(m,tsm,1))*fr; v=v+a_*(u-v); v/=np.maximum(v.sum(1,keepdims=True),1e-9)
        print('stage',s,met(v,X)[:2],flush=True)
    met(v,X,True); w=np.zeros((n,PM.shape[1])); np.put_along_axis(w,used[k],v,1); return w
def clip_mats(gpath,cfile,frames,names):
    g=G(gpath); hs=[G(c) for c in cfile]; by={x['name']:i for i,x in enumerate(g.j['nodes']) if 'name' in x}; I=g.ibm(); nm=g.names(); o=[]
    for c,t in frames:
        h=next(q for q in hs if any(a['name']==c for a in q.j['animations'])); W=g.world(h.clip(c,[t*h.length(c)],by)[0]); M=np.stack([W[n]@I[k] for k,n in enumerate(g.joints())]); o.append(np.stack([M[nm.index(x)] for x in names]))
    return np.stack(o)
if __name__=='__main__':
    z=np.load(sys.argv[1]); names=[str(x) for x in z['names']]; fr=[('idle_breathe',.5),('gallop',.2),('gallop',.6),('kick_hind',.35),('turn_right_run',.5),('trot',.3),('jink_left',.5)]
    P,t,lock,w=z['P'],z['t'],z['lock'].copy(),z['w']; hd=w[:,names.index('head')]>.97; soft=~hd
    e=np.concatenate((t[:,[0,1]],t[:,[1,2]],t[:,[2,0]],t[:,[1,0]],t[:,[2,1]],t[:,[0,2]]))
    for _ in range(9): b=np.zeros(len(P),bool); b[e[soft[e[:,1]],0]]=True; soft|=b
    hornear=sum(w[:,names.index(q)] for q in ('horn_L','horn_R','ear_L','ear_R'))>.02; lock&=~(hd&soft&~hornear)
    pn=list(z['pn'])+[f'{a}@{b}' for a,b in fr]; PM=np.concatenate((z['PM'],clip_mats('bull_src.glb',['/Volumes/ViKiSSD/VELAPPS/VaadiVaasal-3.0/'+q for q in ('bull/clips_trellis.glb','bull/clips_codex.glb','Stride03.glb')],fr,names))); t0=time.time()
    np.savez(sys.argv[2],w=solve(w,P,t,PM,lock,pn)); print('sec',round(time.time()-t0,1))

# Player weights from a solid volume. Output: weights per body vertex and a smooth shoulder surface.
import sys,time; from g import *
def shift(a,ax,d):
    r=np.zeros_like(a); s=[slice(None)]*a.ndim; q=[slice(None)]*a.ndim
    s[ax]=slice(1,None) if d>0 else slice(None,-1); q[ax]=slice(None,-1) if d>0 else slice(1,None); r[tuple(s)]=a[tuple(q)]; return r
def dil(a,n):
    for _ in range(n):
        b=a.copy()
        for ax in range(3): b|=shift(a,ax,1)|shift(a,ax,-1)
        a=b
    return a
def flood(free):
    o=np.zeros_like(free); o[0]=o[-1]=True; o[:,0]=o[:,-1]=True; o[:,:,0]=o[:,:,-1]=True; o&=free
    while True:
        b=o.copy()
        for ax in range(3):   # sweeping keeps the pass count low
            for d in(1,-1):
                for _ in range(3): b|=shift(b,ax,d)&free
        if b.sum()==o.sum(): return o
        o=b
class Vol:
    def __init__(s,P,t,h,pad=8):
        s.h=h; s.lo=P.min(0)-pad*h; s.n=np.ceil((P.max(0)+pad*h-s.lo)/h).astype(int)+1; g=np.zeros(s.n,bool); A,B,C=(P[t[:,i]] for i in range(3)); L=np.maximum(np.linalg.norm(B-A,axis=1),np.linalg.norm(C-A,axis=1)); k=np.ceil(L/h*2.2).astype(int)+1
        for m in np.unique(k):
            q=k==m
            for i in range(m+1):
                for j in range(m+1-i): c=((A[q]+(B[q]-A[q])*(i/m)+(C[q]-A[q])*(j/m)-s.lo)/h+.5).astype(int); g[c[:,0],c[:,1],c[:,2]]=True
        s.shell=g
    def solid(s,r): c=max(1,round(r/s.h)); d=dil(s.shell,c); inn=~flood(~d); return (~dil(~inn,c))|s.shell
    def centre(s): return np.stack(np.meshgrid(*[s.lo[i]+np.arange(s.n[i])*s.h for i in range(3)],indexing='ij'),-1)
def seg(p,a,b): u=b-a; t=np.clip(((p-a)@u)/(u@u),0,1); return np.linalg.norm(p-a-t[...,None]*u,axis=-1)
def sm(x,a,b): u=np.clip((x-a)/(b-a),0,1); return u*u*(3-2*u)
def main(out):
    g=G('man_src.glb'); pr=next(m for m in g.j['meshes'] if m['name']=='SuperHero_Male')['primitives'][0]; P=g.get(pr['attributes']['POSITION']).astype(np.float64); t=g.get(pr['indices']).reshape(-1,3).astype(int); nm=g.names(); Wd=g.world(); J={n:Wd[k][:3,3] for k,n in zip(g.joints(),nm)}
    h=.009; v=Vol(P,t,h); X=v.centre(); sol=v.shell|v.solid(.009)|(v.solid(.027)&(X[...,1]>1.35)); print('grid',v.n,'solid litres',round(sol.sum()*h**3*1000,1))
    top=np.array((0,1.72,.0)); S=[]
    def add(b,a,c,r): S.append((b,np.array(a,float),np.array(c,float),r))
    # Segments follow the flesh, not the joint line: the limbs sit up to 7 cm behind the joints.
    add('pelvis',(-.07,.93,-.01),(.07,.93,-.01),.125); add('pelvis',(0,.86,-.01),(0,1.0,-.01),.12); add('spine_01',(-.05,1.09,-.01),(.05,1.09,-.01),.125); add('spine_02',(-.055,1.21,-.02),(.055,1.21,-.02),.125); add('spine_03',(-.07,1.32,-.03),(.07,1.32,-.03),.12); add('neck_01',(0,1.43,-.03),J['Head']+np.array((0,0,-.02)),.065); add('Head',(0,1.57,0),top,.1)
    SH,EL,WR,HA=(np.array(q) for q in((.212,1.375,-.07),(.298,1.13,-.055),(.343,.868,.0),(.35,.76,.0))); HP,KN,AN,BA,TO=(np.array(q) for q in((.115,.86,-.01),(.145,.5,-.022),(.19,.095,-.045),(.205,.03,.112),(.21,.02,.165)))
    for s in ('_l','_r'):
        f=np.array((1 if s=='_l' else -1,1,1)); add('clavicle'+s,(f[0]*.07,1.40,-.04),(f[0]*.15,1.40,-.055),.07)
        for b,a,c,r in(('upperarm',SH,EL,.062),('lowerarm',EL,WR,.055),('hand',WR,HA,.06),('thigh',HP,KN,.1),('calf',KN,AN,.075),('foot',AN+[0,-.04,-.02],BA,.06),('ball',BA,TO,.05)): add(b+s,a*f,c*f,r)
    pts=X[sol]; B=sorted({s[0] for s in S}); d=np.full((len(pts),len(B)),9.)
    for b,a,c,r in S:
        e=seg(pts,a,c)/r; side=1 if b.endswith('_l') else -1 if b.endswith('_r') else 0
        if side: e=e+np.where(pts[:,0]*side<-.004,3,0)
        k=B.index(b); d[:,k]=np.minimum(d[:,k],e)
    hard=d.argmin(1); pl=dict(e=np.array((.25,-.965,.08)),w=np.array((.1,-.99,.1)),k=np.array((.09,-.99,-.05)),a=np.array((.03,-.93,.36)),b=np.array((0,-.1,1.)))
    for s in ('_l','_r'):
        f=np.array((1 if s=='_l' else -1,1,1)); q=pts*f; side=q[:,0]>0
        for chain,cuts in((('upperarm','lowerarm','hand'),((EL,pl['e']),(WR,pl['w']))),(('thigh','calf','foot','ball'),((KN,pl['k']),(AN,pl['a']),(BA,pl['b'])))):
            ids=[B.index(c+s) for c in chain]; m=np.isin(hard,ids); lev=np.zeros(len(pts),int)
            for c,(o,n_) in enumerate(cuts): lev=np.where((q-o)@n_>0,np.where(lev==c,c+1,lev),lev)
            hard[m]=np.array(ids)[lev[m]]
    idx=-np.ones(v.n,int); idx[sol]=np.arange(len(pts)); W=np.zeros((len(pts)+1,len(B)),np.float32); W[np.arange(len(pts)),hard]=1
    # nearest neighbours inside the flesh; a missing one points at the vertex itself
    nb=[]
    for ax in range(3):
        for dd in(1,-1): q=np.roll(idx,dd,ax)[sol]; nb.append(np.where(q<0,np.arange(len(pts)),q))
    D=lambda j:np.linalg.norm(pts-j,axis=1); k=np.full(len(pts),.45); 
    for s in ('_l','_r'):
        k=np.maximum(k,.95*(1-sm(D(SH*[1 if s=='_l' else -1,1,1]),.09,.19))); k=np.maximum(k,.95*(1-sm(D(J['thigh'+s]),.12,.24))); k=np.maximum(k,.5*(1-sm(D(J['hand'+s]),.05,.1))); k=np.where(D(J['ball'+s])<.06,.12,k); k=np.where(D(J['foot'+s])<.07,.22,k)
    k=np.maximum(k,.9*((pts[:,1]>1.0)&(pts[:,1]<1.38)&(abs(pts[:,0])<.19))); k=k[:,None].astype(np.float32); W=W[:-1]
    arm=np.isin(np.array(B)[hard],[q+s_ for q in('upperarm','lowerarm','hand') for s_ in('_l','_r')]); trunk=np.isin(np.array(B)[hard],['pelvis','spine_01','spine_02','thigh_l','thigh_r']); low=pts[:,1]<1.27
    for q in range(6): j_=nb[q]; cutm=low&low[j_]&((arm&trunk[j_])|(trunk&arm[j_])); nb[q]=np.where(cutm,np.arange(len(pts)),j_)
    for _ in range(26): W+=k*(sum(W[q] for q in nb)/6-W)
    # trilinear sample at the body vertices, solid cells only
    def sample(Q):
        c=(Q-v.lo)/h; i=np.floor(c).astype(int); f=c-i; o=np.zeros((len(Q),len(B))); a=np.zeros(len(Q)); ne=idx[tuple(np.round(c).astype(int).T)]; armq=arm[np.maximum(ne,0)]
        for q in range(8):
            o3=np.array([(q>>z)&1 for z in range(3)]); j=idx[tuple((i+o3).T)]; w=np.prod(np.where(o3,f,1-f),axis=1)*(j>=0)*((Q[:,1]>1.27)|(armq==arm[np.maximum(j,0)])); o+=w[:,None]*W[np.maximum(j,0)]; a+=w
        bad=a<1e-3; o[~bad]/=a[~bad,None]
        if bad.any(): k_=np.array([np.argmin(((pts-p)**2).sum(1)) for p in Q[bad]]); o[bad]=W[k_]
        return o,bad.sum()
    w,miss=sample(P); print('outside samples',miss)
    np.savez(out,w=w,B=np.array(B),lo=v.lo,h=h); return v,sample,P,t,g,B,w
if __name__=='__main__': main('man_w.npz')

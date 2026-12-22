from g import *
def topo(P,t,q=20000):
    _,inv=np.unique(np.round(P*q).astype(np.int64),axis=0,return_inverse=True); inv=inv.ravel(); n=inv.max()+1; c=np.bincount(inv,minlength=n); W=np.stack([np.bincount(inv,P[:,k],n)/c for k in range(3)],1); f=inv[t]
    f_ok=(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,0]!=f[:,2]); return W,inv,f,f_ok
def comps(n,e):
    p=np.arange(n)
    while True:
        a=np.minimum(p[e[:,0]],p[e[:,1]]); q=p.copy(); np.minimum.at(q,e[:,0],a); np.minimum.at(q,e[:,1],a); np.minimum.at(q,p[e[:,0]],a); np.minimum.at(q,p[e[:,1]],a); q=q[q]
        if (q==p).all(): return p
        p=q
def edges(f): return np.concatenate((f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]))
def loops(f):
    e=edges(f); n=e.max()+1; k=e[:,0]*n+e[:,1]; r=e[:,1]*n+e[:,0]; b=e[~np.isin(k,r)]; nx={}
    for a,c in b: nx.setdefault(a,[]).append(c)
    out=[]
    while nx:
        s=next(iter(nx)); L=[s]; c=s
        while c in nx:
            d=nx[c].pop(); 
            if not nx[c]: del nx[c]
            if d==s: break
            L.append(d); c=d
            if len(L)>5000: break
        out.append(L)
    return out

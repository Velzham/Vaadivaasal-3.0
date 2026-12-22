# Repair Stride03 skin weights. Reads a copy, writes a new .glb. Only JOINTS_0/WEIGHTS_0 of the body change.
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from lab import *; from g import G; import bull_poses as BP
src,dst=sys.argv[sys.argv.index('--')+1:][:2]
arm=load(src); body=bpy.data.objects['Bull']
for k in body.data.shape_keys.key_blocks: k.value=0
rest=coords(body);T=tris(body);names,W=weights(body,arm);W=W.astype(np.float64); ix={n:i for i,n in enumerate(names)}
Ci=np.array(C.inverted()); Cn=np.array(C)
def mats():
    return np.stack([Ci@np.array(arm.matrix_world@arm.pose.bones[n].matrix@arm.data.bones[n].matrix_local.inverted())@Cn for n in names])
extra=dict(ears=lambda a:[rot(a,e,ax,d) for e,s in (('ear_L',1),('ear_R',-1)) for ax,d in (((0,1,0),25*s),((0,0,1),-20*s))])
def mir(f):
    # same pose with left and right exchanged
    def go(a):
        o=globals()['rot'] if False else BP.rot; sw={'N':'F','F':'N'}
        def r(a_,nm,ax,d):
            if nm[:2] in('fF','fN','hF','hN'): nm=nm[0]+sw[nm[1]]+nm[2:]
            elif nm in('ear_L','ear_R'): nm='ear_R' if nm=='ear_L' else 'ear_L'
            o(a_,nm,ax,d if ax==(1,0,0) else -d)
        BP.rot=r
        try: f(a)
        finally: BP.rot=o
    return go
extra.update({k+'_m':mir(BP.POSES[k]) for k in ('gallop_out','gallop_in','kick','hook','follow')})
PM={}
for nm,f in {**BP.POSES,**extra}.items(): reset(arm); f(arm); PM[nm]=mats()
# weld
_,inv=np.unique(np.round(rest*20000).astype(np.int64),axis=0,return_inverse=True); inv=inv.ravel(); n=inv.max()+1; cnt=np.bincount(inv,minlength=n)
P=np.stack([np.bincount(inv,rest[:,j],n)/cnt for j in range(3)],1); w=np.stack([np.bincount(inv,W[:,j],n)/cnt for j in range(len(names))],1)
t=inv[T]; t=t[(t[:,0]!=t[:,1])&(t[:,1]!=t[:,2])&(t[:,0]!=t[:,2])]
e=np.concatenate((t[:,[0,1]],t[:,[1,2]],t[:,[2,0]])); e=np.unique(np.concatenate((e,e[:,::-1])),axis=0); st=np.searchsorted(e[:,0],np.arange(n)); deg=np.maximum(np.bincount(e[:,0],minlength=n),1)
def avg(x): r=np.add.reduceat(x[e[:,1]],np.minimum(st,len(e)-1),axis=0); r[np.bincount(e[:,0],minlength=n)==0]=0; return r/(deg[:,None] if x.ndim>1 else deg)
def flood(seed,allow):
    m=np.zeros(n,bool); m[seed]=True
    while True:
        k=m|(allow&(avg(m.astype(float))>0))
        if k.sum()==m.sum(): return m
        m=k
def sm(x,a,b): u=np.clip((x-a)/(b-a),0,1); return u*u*(3-2*u)
x,y,z=P.T
def give(mask,frm,to):
    for f in frm: w[mask,ix[to]]+=w[mask,ix[f]]; w[mask,ix[f]]=0
horn={}
for s,g in (('L',1),('R',-1)):
    c=np.where((y>1.2)&(z>.45)&(x*g>-.02 if s=='L' else x<-.02))[0]
    if len(c)==0: print('no horn seed',s); continue
    horn[s]=flood([c[np.argmax(y[c])]],(y>1.035)&(z>.45)&(y+(z-.5)*.3>1.05)); q=P[horn[s]]; print('horn',s,horn[s].sum(),q.min(0).round(2),q.max(0).round(2))
H=np.zeros(n,bool)
for s in horn: H|=horn[s]
others=[k for k in names if k not in('head','horn_L','horn_R')]
give(H,others,'head')
ear={}
for s,g in (('L',1),('R',-1)):
    c=np.where((x*g>.13)&(y>.88)&(z>.45))[0]; tip=c[np.argmax(x[c]*g)]
    base=.095 if s=='L' else .115
    ear[s]=flood([tip],(x*g>base)&(y>.88)&(y<1.09)&(z>.45)&~H); L=np.linalg.norm(P-P[tip],axis=1); q=P[ear[s]]; print('ear',s,ear[s].sum(),q.min(0).round(2),q.max(0).round(2),'tip',P[tip].round(3))
    D=L[ear[s]].max(); m=ear[s]; b='ear_'+s
    near=(w[:,ix[b]]>0)&~m; give(near,[b],'neck2' if s=='R' else 'head')
    w[m]=0; k=1-L[m]/D; w[m,ix[b]]=sm(k,.05,.6) if s=='R' else sm(k,-.1,.6); w[m,ix['head']]=1-w[m,ix[b]]
E_=ear['L']|ear['R']
# hump: smooth crown, full at the top, none at the withers line
d=np.sqrt(((z-.165)/.20)**2+((x+.019)/.17)**2); hw=.92*sm(y,.97,1.15)*(1-sm(d,.55,1.1)); hm=(hw>0)&~H&~E_&(z<.42)
old=w[:,ix['hump']].copy(); w[:,ix['hump']]=0; r=w.sum(1,keepdims=True); bad0=r[:,0]<.02; w[bad0,ix['spine2b']]=1; w/=w.sum(1,keepdims=True)
w*=(1-np.where(hm,hw,0))[:,None]; w[:,ix['hump']]=np.where(hm,hw,0)
# a leg must not pull the other side
for s,g in (('F',-1),('N',1)):
    for k in names:
        if k.startswith(('f'+s+'_','h'+s+'_')): w[:,ix[k]]*=1-sm(-x*g,.0,.05)
w/=np.maximum(w.sum(1,keepdims=True),1e-9)
rigid=['fF_hoof','fN_hoof','hF_hoof','hN_hoof']
lock=H|E_|(sum(w[:,ix[k]] for k in rigid)>.9)|(w[:,ix['head']]>.97)
def top4(w):
    q=w.copy(); th=np.partition(q,-4,axis=1)[:,-4][:,None]; q[q<th]=0; q[q<.004]=0
    k=np.argsort(-q,axis=1)[:,:4]; v=np.take_along_axis(q,k,1); v/=v.sum(1,keepdims=True); o=np.zeros_like(q); np.put_along_axis(o,k,v,1); return o
A0=np.linalg.norm(np.cross(P[t[:,1]]-P[t[:,0]],P[t[:,2]]-P[t[:,0]]),axis=1); big=A0>np.percentile(A0,10); h=np.concatenate((P,np.ones((n,1))),1)
def pose(w,M): return np.einsum('vb,bij,vj->vi',w,M[:,:3,:],h,optimize=True)
def vol(p): return np.einsum('ij,ij->i',p[t[:,0]],np.cross(p[t[:,1]],p[t[:,2]])).sum()/6
V0=vol(P)
def score(w,show=False):
    st_=np.zeros(n); tot=0
    for nm,M in PM.items():
        p=pose(w,M); a,mx,mn=quality(P,p,t); bad=big&((a<.25)|(mx>2.2)); tot+=bad.sum()
        v=np.where(big,np.clip((mx-1.5)/.7,0,1)+np.clip((.5-a)/.3,0,1),0); np.maximum.at(st_,t.ravel(),np.repeat(v,3))
        if show: print('  %-11s bad=%5d vol=%.3f p99.9=%.2f'%(nm,bad.sum(),vol(p)/V0,np.percentile(mx[big],99.9)))
    return tot,st_
print('before (welded)',score(top4(w),True)[0]); best=(1e9,None)
for r in range(7):
    q=top4(w); s,strain=score(q)
    if s<best[0]: best=(s,q)
    print('round',r,s)
    m=np.clip(strain,0,1)
    for _ in range(14): m=np.maximum(m,avg(m)*1.0)
    for _ in range(4): m=avg(m)
    m=np.clip(m*1.5,0,1)*(~lock)
    for _ in range(16): w+=(.6*m)[:,None]*(avg(w)-w)
    w/=w.sum(1,keepdims=True)
s,q=best; print('BEST',s); score(q,True)
np.savez(dst+'.npz',w=q,P=P,t=t,lock=lock,inv=inv,names=np.array(names),pn=np.array(list(PM)),PM=np.stack(list(PM.values())))
g=G(src); prim=next(m for m in g.j['meshes'] if m['name']=='geometry_0.006')['primitives'][0]['attributes']
J,_=g.view(prim['JOINTS_0']); WW,_=g.view(prim['WEIGHTS_0']); assert len(J)==len(rest) and np.abs(g.get(prim['POSITION'])-rest).max()<1e-4
gi=np.array([g.names().index(k) for k in names]); f=q[inv]; k=np.argsort(-f,axis=1)[:,:4]; v=np.take_along_axis(f,k,1); v/=v.sum(1,keepdims=True); jj=gi[k]; jj[v==0]=0
J[:]=jj; WW[:]=v; g.save(dst); print('saved',dst,'min sum',v.sum(1).min())

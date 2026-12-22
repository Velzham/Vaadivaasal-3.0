import numpy as np
d=np.load('base.npz'); P=d['base'].copy(); B=d['isbody']; bi=np.where(B)[0]
s=.32/900; hz=P[B][:,2].max(); cz=hz-.13; cy=-.1
bz=d['base'][:,2]; t_=np.clip((bz-1.43)/.075,0,1); z_=(t_*t_*(3-2*t_)); z_=np.where(abs(d['base'][:,0])>.13,0,z_)[:,None]
body_=.8*d['m_muscle']+.4*d['m_lean']; yng=1.1*d['m_young']; nk=B&(abs(bz-1.47)<.02)&(abs(d['base'][:,0])<.09); sh_=body_[nk].mean(0)-yng[nk].mean(0)
P=P+.45*d['m_prop']+(1-z_)*body_+z_*(yng+sh_)     # long legs, young adult, athletic
D0=P-d['base']; P0=d['base']
def fr(px,py):      # front landmark (base render pixels) -> vertex
    X=(px-453)*s; Z=cz-(py-453)*s; q=P0[bi]; m=(abs(q[:,0]-X)<.006)&(abs(q[:,2]-Z)<.006)&(q[:,1]<-.09); c=bi[m]; r=np.hypot(P0[c,0]-X,P0[c,2]-Z)+.25*(P0[c,1]-P0[c,1].min()); return c[r.argmin()]
def si(px,py):      # side landmark on the midline
    Y=cy+(px-1359)*s; Z=cz-(py-453)*s; c=bi[abs(P0[bi,0])<.0015]; return c[np.hypot(P0[c,1]-Y,P0[c,2]-Z).argmin()]
R=.000372
L=[] # vertex, axis, target offset from eye line / midline / subnasale depth, weight
eye=[fr(364,390),fr(364,412)]
ez=P[eye,2].mean(); sub=si(1188,537); sy=P[sub,1]
def F(px,py,x,z,w=1):
    v=fr(px,py); 
    if x is not None:L.append((v,0,-x*R,w))
    if z is not None:L.append((v,2,ez+z*R,w))
def S(px,py,y,z,w=1):
    v=si(px,py)
    if y is not None:L.append((v,1,sy-y*R,w))
    if z is not None:L.append((v,2,ez+z*R,w))
F(404,408,61,-16,2);F(330,402,148,5,2);F(364,390,99,14,3);F(364,412,97,-19,2.5)
F(405,515,41,-107,2.5);F(387,603,64,-184,3)
def J(px_z,x,z,w=1):   # jaw outline: widest point of the face in front of the ear at this height
    Z=cz-(px_z-453)*s; q=P0[bi]; m=(abs(q[:,2]-Z)<.005)&(q[:,1]<-.088)&(q[:,0]<0)&(q[:,1]>-.25); c=bi[m]; v=c[P0[c,0].argmin()]; L.append((v,0,-x*R,w)); 
    if z is not None:L.append((v,2,ez+z*R,w))
J(440,197,None,1);J(520,181,None,1.5);J(590,167,-150,2);J(640,133,-203,2.2);F(345,690,80,-250,2);F(400,714,35,-284,2)
S(1158,510,41,-97,3);S(1213,398,-15,12,1.5);S(1188,537,0,-127,2);S(1178,580,2,-166,1);S(1190,615,-3,-202,2);S(1210,650,-22,-224,1.5);S(1207,680,-11,-254,2);S(1240,718,-40,-285,2)
np.save('mid.npy',np.array([si(*q) for q in((1158,510),(1188,537),(1178,580),(1190,615),(1210,650),(1207,680),(1240,718))]))
S(1203,345,-2,55,.5)
# skull: slightly smaller cranium under the hair

names=[k[2:] for k in d.files if k.startswith('t_')]
use=[n for n in names if any(t in n for t in('head-','forehead','eyebrows','eye-','nose','mouth','chin','cheek')) and not any(t in n for t in('head-age','trans-in','trans-out','volume','cheek','chin-bones','eyebrows','forehead','flaring','nose-scale-depth','mouth-scale-depth','mouth-trans-back','lip-height','head-trans','head-diamond','head-oval','head-round','head-square','head-angle','head-rect','head-tri','head-inv','head-back','greek','convex','jaw-drop','philtrum','push','septum','head-fat','eye-trans-in-','asym','laugh','dimples','cleft','epicanthus','nubian'))]
V={}
for n in use:
    k=n[2:] if n[:2] in('l-','r-') else n
    V[k]=V.get(k,0)+d['t_'+n]
K=sorted(V); A=np.array([[V[k][v,ax]*w for k in K] for v,ax,t,w in L]); b=np.array([(t-P[v,ax])*w for v,ax,t,w in L])
sc=1000; A*=sc;b*=sc; lam=4.; x=np.zeros(len(K)); step=1/(np.linalg.norm(A,2)**2+lam)
ub=np.array([.5 if ('eye' in k or 'nose' in k or 'mouth' in k) else .6 for k in K])
for _ in range(20000): x=np.clip(x-step*(A.T@(A@x-b)+lam*x),0,ub)
r=(A@x-b); print('error before mm %.2f after %.2f'%(np.abs(b).mean(),np.abs(r).mean()))
for (v,ax,t,w),e in zip(L,r/np.array([l[3] for l in L])):
    if abs(e)>2: print('  residual',v,'xyz'[ax],round(e,1),'mm')
print({k:round(float(v),2) for k,v in zip(K,x) if v>.04})
Q=P+sum(V[k]*v for k,v in zip(K,x))
# smooth local warp for the rest (both sides), with fixed anchors on skull, ears and neck
mir={}
C=[];Dv=[]
from collections import defaultdict
dd=defaultdict(lambda:np.zeros(3))
for v,ax,t,w in L: dd[v][ax]=t-Q[v,ax]
for v,e in dd.items():
    C.append(P[v]);Dv.append(e)
    if abs(P[v,0])>.002: C.append(P[v]*[-1,1,1]);Dv.append(e*[-1,1,1])
hd=bi[(P[bi,2]>1.45)]; far=[i for i in hd[::9] if min(np.linalg.norm(P[i]-c) for c in C)>.045]
for i in far: C.append(P[i]);Dv.append(np.zeros(3))
C=np.array(C);Dv=np.array(Dv); sg=.030; k=lambda a,b:np.exp(-((a[:,None]-b[None])**2).sum(2)/(2*sg*sg))
W=np.linalg.solve(k(C,C)+.06*np.eye(len(C)),Dv); h2=np.where(P[:,2]>1.40)[0]; dl=k(P[h2],C)@W; Q[h2]+=dl; print('warp max mm',np.abs(dl).max()*1000)
rr=[abs(Q[v,ax]-t)*1000 for v,ax,t,w in L]; print('final landmark error mm mean %.2f max %.2f'%(np.mean(rr),max(rr)))
# taller, slightly wider cranium, as in the reference
u=np.clip((Q[:,2]-(ez+.032)),0,None); k_=np.where((abs(Q[:,0])<.13),1,0); Q[:,2]+=k_*.42*u*np.clip(u/.03,0,1); ww=np.clip(u/.05,0,1)*k_; Q[:,0]*=1+.05*ww
# body
def T(n,w):
    global Q
    for p in ('l-','r-') if 't_l-'+n in d.files else ('',): Q=Q+w*d['t_'+p+n]
body={'torso-vshape-incr':.35,'measure-shoulder-dist-incr':.3,'measure-waist-circ-decr':.3,'torso-muscle-dorsi-incr':.2,'torso-muscle-pectoral-incr':.45,'upperarm-shoulder-muscle-incr':.8,'upperarm-muscle-incr':.6,'lowerarm-muscle-incr':.5,'hip-scale-horiz-decr':.2,'stomach-tone-incr':.8,'pelvis-tone-incr':.5,'bulge-decr':1.0,'upperleg-muscle-incr':.45,'lowerleg-muscle-incr':.6,'measure-neck-circ-incr':.25,'ear-scale-incr':.35,'ear-wing-incr':.35,'hand-scale-incr':.25,'foot-scale-incr':.2}
import json,os
if os.path.exists('body.json'): body.update(json.load(open('body.json')))
for k,w in body.items():
    if 't_'+k in d.files or 't_l-'+k in d.files: T(k,w)
    else: print('missing',k)
Q[:,2]-=Q[B][:,2].min(); np.save('p1.npy',Q); np.save('eyez.npy',np.array([ez-(0)])); print('height',Q[B][:,2].max())

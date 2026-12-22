# Pose the MPFB mesh to the rest pose of the 65-bone game rig. The bones do not move. Vertex order stays.
# Writes p2.npy (Blender axes) and joints.npz (new joint positions, glTF axes).
import numpy as np
P=np.load('p1.npy'); r=np.load('rig.npz'); w=np.load('rigw.npz'); W=w['W']; nm=list(w['names']); drop=float(w['drop']); B=np.load('base.npz')['isbody']
g=lambda p:np.stack([p[...,0],p[...,2]-drop,-p[...,1]],-1); X=g(P); hd=dict(zip(r['names'],g(r['head']))); tl=dict(zip(r['names'],g(r['tail'])))
un=lambda v:v/np.linalg.norm(v)
def axrot(a,t): a=un(a); K=np.array([[0,-a[2],a[1]],[a[2],0,-a[0]],[-a[1],a[0],0]]); return np.eye(3)+np.sin(t)*K+(1-np.cos(t))*K@K
def minrot(a,b): a,b=un(a),un(b); c=np.cross(a,b); s=np.linalg.norm(c); return np.eye(3) if s<1e-9 else axrot(c,np.arctan2(s,a@b))
W=W/np.maximum(W.sum(1,keepdims=True),1e-9); out=np.zeros_like(X); J={k:v.copy() for k,v in hd.items()}
T={n:(np.eye(3),np.zeros(3)) for n in nm}                      # x -> R x + t
def seg(n,R,h0,h1,L0,L1,d0):                                    # rotate, scale along the bone, move the head
    S=np.eye(3)+(L1/L0-1)*np.outer(un(d0),un(d0)); A=R@S; T[n]=(A,h1-A@h0)
tw={}
for s,q in(('_l',1),('_r',-1)):
    m=np.array([q,1,1.]); S=hd['upperarm'+s]; E=hd['lowerarm'+s]; H=hd['hand'+s]; e1=m*[.303,1.112,.010]; h1=m*[.356,.846,.020]
    Ru=minrot(E-S,e1-S); seg('upperarm'+s,Ru,S,S,np.linalg.norm(E-S),np.linalg.norm(e1-S),E-S)
    Rf=minrot(Ru@(H-E),h1-e1)@Ru; k1=np.linalg.norm(h1-e1); k0=np.linalg.norm(H-E); seg('lowerarm'+s,Rf,E,e1,k0,k1,H-E)
    # hand: fingers down, index in front, palm to the body
    M,I,K_=hd['middle_01'+s],hd['index_01'+s],hd['pinky_01'+s]; fr=lambda y,a:(lambda y,z:np.stack([np.cross(y,z),y,z],1))(un(y),un(a-un(y)*(a@un(y))))
    a=fr(M-H,I-K_); b=fr(m*[.02,-1,.05],np.array([0,0,1.])+m*[-.12,0,0]); Rh=b@a.T; ax=un(h1-e1); D=Rh@Rf.T; f=un(ax); v=np.cross(f,[0,0,1]); v=un(v); v2=D@v; v2=un(v2-f*(v2@f)); th=np.arctan2(np.cross(v,v2)@f,v@v2); print('forearm twist',s,np.degrees(th).round(1))
    tw['lowerarm'+s]=(E,un(H-E),k0,e1,ax,th)
    for n in nm:
        if n.endswith(s) and any(n.startswith(t) for t in('hand','index','middle','ring','pinky','thumb')): T[n]=(Rh,h1-Rh@H)
    A,C,F,O=hd['thigh'+s],hd['calf'+s],hd['foot'+s],hd['ball'+s]; c1=m*[.150,.505,.008]; f1=m*[.186,F[1],-.012]
    Rt=minrot(C-A,c1-A); seg('thigh'+s,Rt,A,A,np.linalg.norm(C-A),np.linalg.norm(c1-A),C-A); Rc=minrot(Rt@(F-C),f1-c1)@Rt; seg('calf'+s,Rc,C,c1,np.linalg.norm(F-C),np.linalg.norm(f1-c1),F-C)
    yaw=lambda v:np.arctan2(v[0],v[2]); Ry=axrot([0,1,0],yaw(m*[.03,0,.14])-yaw(O-F)); 
    for n in('foot','ball'): T[n+s]=(Ry,f1-Ry@F)
for i,n in enumerate(nm):
    m=W[:,i]>0
    if not m.any(): continue
    A,t=T[n]; y=X[m]@A.T+t
    if n in tw:
        E,d,k0,e1,ax,th=tw[n]; u=np.clip((X[m]-E)@d/k0,0,1); u=u*u*(3-2*u)*th; q=y-e1; q=q*np.cos(u)[:,None]+np.cross(ax,q)*np.sin(u)[:,None]+ax*(q@ax)[:,None]*(1-np.cos(u))[:,None]; y=q+e1
    out[m]+=W[m,i][:,None]*y
un_=W.sum(1)<.5; out[un_]=X[un_]
for n in nm: A,t=T[n]; J[n]=A@hd[n]+t; tl[n]=A@tl[n]+t
lo=out[B][:,1].min(); print('sole',lo.round(4)); 
np.save('p2.npy',np.stack([out[:,0],-out[:,2],out[:,1]],-1)); np.savez('joints.npz',names=nm,head=np.array([J[n] for n in nm]),tail=np.array([tl[n] for n in nm]))
for n in nm:
    if n.endswith('_l'): print(n,J[n].round(3))

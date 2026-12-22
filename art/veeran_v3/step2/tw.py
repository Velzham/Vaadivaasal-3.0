import numpy as np; from g import *
import sys
g=G(sys.argv[1]); nm=g.names(); by={x['name']:i for i,x in enumerate(g.j['nodes']) if 'name' in x}; R0=g.world()
def tw(R,ax): # twist angle of R about ax
    q=np.array([R[2,1]-R[1,2],R[0,2]-R[2,0],R[1,0]-R[0,1]])/2; w=np.sqrt(max(0,1+np.trace(R)))/2; v=q/(2*max(w,1e-6)); return np.degrees(2*np.arctan2(v@ax,w))
def rel(W,a,p): # deformation of bone a relative to its parent's deformation
    f=lambda n:(W[by[n]]@np.linalg.inv(R0[by[n]]))[:3,:3]; return f(p).T@f(a)
for a in g.j['animations']:
    out=[]
    for W in [g.world(o) for o in g.clip(a['name'],np.linspace(0,g.length(a['name']),9))]:
        r=[]
        for s in('_l','_r'):
            for b,p,c in(('upperarm','clavicle','lowerarm'),('lowerarm','upperarm','hand'),('hand','lowerarm','middle_01'),('thigh','pelvis','calf')):
                x=R0[by[c+s]][:3,3]-R0[by[b+s]][:3,3]; x/=np.linalg.norm(x); r.append(tw(rel(W,b+s,p+(s if p in('clavicle','upperarm','lowerarm') else '')),x))
        out.append(r)
    o=np.array(out); print(a['name'].ljust(18),'min',o.min(0).round().astype(int),'max',o.max(0).round().astype(int))

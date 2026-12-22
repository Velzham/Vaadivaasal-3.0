import sys; from g import *
g=G(sys.argv[1]); a=next(m for m in g.j['meshes'] if m['name']=='geometry_0.006')['primitives'][0]['attributes']; P=g.get(a['POSITION']); J,_=g.view(a['JOINTS_0']); W,_=g.view(a['WEIGHTS_0']); nm=g.names()
x,y,z=P.T; hj=[nm.index(q) for q in('head','horn_L','horn_R')]; rig=(W*np.isin(J,hj)).sum(1)>.98; m=rig&(z>.45)&(y+(z-.5)*.3>1.1)
J[m]=0; W[m]=0; J[m,0]=np.where(x[m]>-.03,hj[1],hj[2]); W[m,0]=1; g.save(sys.argv[2])
print('horn verts',m.sum()); W=g.get(a['WEIGHTS_0']); print('weight sum',W.sum(1).min(),W.sum(1).max(),'unweighted',(W.sum(1)<.5).sum(),'influences max',(W>0).sum(1).max())
b=G(sys.argv[3]); d=np.flatnonzero(np.frombuffer(bytes(b.bin),np.uint8)!=np.frombuffer(bytes(g.bin),np.uint8)); rg=[(lambda v:(v.get('byteOffset',0),v.get('byteOffset',0)+v['byteLength']))(g.j['bufferViews'][g.j['accessors'][a[k]]['bufferView']]) for k in('JOINTS_0','WEIGHTS_0')]
print('changed bytes',len(d),'outside the skin data',int((~np.any([(d>=x)&(d<y) for x,y in rg],axis=0)).sum()),'json identical',b.j==g.j)
# Joint direction over every clip. Signed bend about model X between successive leg bones, relative to straight.
R='/Volumes/ViKiSSD/VELAPPS/VaadiVaasal-3.0/'; by={x['name']:i for i,x in enumerate(g.j['nodes']) if 'name' in x}
def ang(W,a,b,c):
    p,q,r=[W[by[k]][:3,3] for k in(a,b,c)]; u,v=q-p,r-q; return np.degrees(np.arctan2(u[1]*v[2]-u[2]*v[1],u[1]*v[1]+u[2]*v[2]))
js={'elbow':('hum','rad','can'),'knee(carpus)':('rad','can','pas'),'stifle':('fem','tib','mt'),'hock':('tib','mt','pas')}; r0=g.world(); out={}
for f in('Stride03.glb','bull/clips_trellis.glb','bull/clips_codex.glb'):
    h=G(R+f)
    for an in h.j['animations']:
        for k,o in enumerate(h.clip(an['name'],np.linspace(0,h.length(an['name']),9),by)):
            w=g.world(o)
            for s in 'FN':
                for j,t in js.items(): p=('f' if t[0] in('hum','rad') else 'h')+s+'_'; out.setdefault(j,[]).append((ang(w,*[p+q for q in t]),an['name'],s))
for j,l in out.items(): l.sort(); p='f' if js[j][0] in('hum','rad') else 'h'; print(j,'rest',round(ang(r0,*[p+'F_'+q for q in js[j]]),1),'min',[(round(a[0]),a[1]) for a in l[:3]],'max',[(round(a[0]),a[1]) for a in l[-3:]])

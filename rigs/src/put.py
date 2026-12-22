import sys; from g import *
def put(src,npz,wfile,dst,mesh):
    z=np.load(npz); w=np.load(wfile)['w'][z['inv']]; g=G(src); a=next(m for m in g.j['meshes'] if m['name']==mesh)['primitives'][0]['attributes']; J,_=g.view(a['JOINTS_0']); W,_=g.view(a['WEIGHTS_0'])
    gi=np.array([g.names().index(k) for k in z['names']]); k=np.argsort(-w,axis=1)[:,:4]; v=np.take_along_axis(w,k,1).astype(np.float32); v[v<1e-3]=0; v/=v.sum(1,keepdims=True); j=gi[k]; j[v==0]=0; J[:]=j; W[:]=v; g.save(dst)
if __name__=='__main__': put(*sys.argv[1:6])

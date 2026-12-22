# Minimal glTF access: read, evaluate clips, patch skin weights in place in a copy.
import json,struct,numpy as np
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}; NC=dict(SCALAR=1,VEC2=2,VEC3=3,VEC4=4,MAT4=16)
class G:
    def __init__(s,path):
        d=open(path,'rb').read(); n=struct.unpack_from('<I',d,12)[0]; s.j=json.loads(d[20:20+n]); o=20+n; m=struct.unpack_from('<I',d,o)[0]; s.head=d[:o]; s.bin=bytearray(d[o+8:o+8+m]); s.tail=d[o:o+8]
    def view(s,i):
        a=s.j['accessors'][i]; bv=s.j['bufferViews'][a['bufferView']]; dt=np.dtype(CT[a['componentType']]); c=NC[a['type']]; st=bv.get('byteStride',0) or dt.itemsize*c
        return np.ndarray((a['count'],c),dt,s.bin,bv.get('byteOffset',0)+a.get('byteOffset',0),(st,dt.itemsize)),a
    def get(s,i):
        v,a=s.view(i); x=np.array(v)
        if a.get('normalized'): x=x.astype(np.float32)/np.iinfo(CT[a['componentType']]).max
        return x
    def save(s,path): open(path,'wb').write(s.head+s.tail+bytes(s.bin))
    def joints(s,k=0): return s.j['skins'][k]['joints']
    def names(s,k=0): return [s.j['nodes'][n]['name'] for n in s.joints(k)]
    def local(s,n,over=None):
        d=s.j['nodes'][n]; t=d.get('translation',[0,0,0]);r=d.get('rotation',[0,0,0,1]);c=d.get('scale',[1,1,1])
        if 'matrix' in d and not over: return np.array(d['matrix']).reshape(4,4).T
        if over: t=over.get('translation',t);r=over.get('rotation',r);c=over.get('scale',c)
        x,y,z,w=np.array(r)/np.linalg.norm(r); R=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
        M=np.eye(4); M[:3,:3]=R*np.array(c); M[:3,3]=t; return M
    def world(s,over={}):
        W={}; 
        def go(n,P):
            W[n]=P@s.local(n,over.get(n)); [go(c,W[n]) for c in s.j['nodes'][n].get('children',[])]
        for r in s.j['scenes'][s.j.get('scene',0)]['nodes']: go(r,np.eye(4))
        return W
    def ibm(s,k=0): return s.get(s.j['skins'][k]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
    def clip(s,name,ts,by=None):
        """Node overrides at times ts. by maps node name -> node index of another file."""
        an=next(a for a in s.j['animations'] if a['name']==name); out=[{} for _ in ts]
        for c in an['channels']:
            p=c['target']['path']
            if p=='weights' or 'node' not in c['target']: continue
            n=c['target']['node']; n=by.get(s.j['nodes'][n]['name']) if by else n
            if n is None: continue
            sm=an['samplers'][c['sampler']]; T=s.get(sm['input'])[:,0]; Y=s.get(sm['output']); 
            if sm.get('interpolation')=='CUBICSPLINE': Y=Y.reshape(len(T),3,-1)[:,1]
            for k,t in enumerate(ts):
                i=int(np.clip(np.searchsorted(T,t)-1,0,max(0,len(T)-2))); 
                if len(T)==1: y=Y[0]
                else:
                    u=np.clip((t-T[i])/max(T[i+1]-T[i],1e-6),0,1); a,b=Y[i],Y[i+1]
                    if p=='rotation' and a@b<0: b=-b
                    y=a*(1-u)+b*u
                out[k].setdefault(n,{})[p]=y
        return out
    def length(s,name):
        an=next(a for a in s.j['animations'] if a['name']==name); return max(s.get(x['input']).max() for x in an['samplers'])
def lbs(P,J,W,M):
    h=np.concatenate((P,np.ones((len(P),1))),1); A=np.einsum('vk,vkij->vij',W,M[J][:,:,:3,:]); return np.einsum('vij,vj->vi',A,h)

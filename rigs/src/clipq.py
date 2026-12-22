# Skin quality of real clips: before and after weights, 5 frames of each clip. argv: base mesh src... 
import sys; from g import *
def ev(srcs,mesh,clipfiles,nf=5,step=1):
    gs=[G(p) for p in srcs]; g=gs[0]; pr=next(m for m in g.j['meshes'] if m['name']==mesh)['primitives'][0]; P=g.get(pr['attributes']['POSITION']); t=g.get(pr['indices']).reshape(-1,3); I=g.ibm(); jn=g.joints(); by={x['name']:i for i,x in enumerate(g.j['nodes']) if 'name' in x}
    JW=[(x.get(next(m for m in x.j['meshes'] if m['name']==mesh)['primitives'][0]['attributes']['JOINTS_0']).astype(int),x.get(next(m for m in x.j['meshes'] if m['name']==mesh)['primitives'][0]['attributes']['WEIGHTS_0'])) for x in gs]
    A0=np.linalg.norm(np.cross(P[t[:,1]]-P[t[:,0]],P[t[:,2]]-P[t[:,0]]),axis=1); big=A0>np.percentile(A0,10); L=[np.maximum(np.linalg.norm(P[t[:,q]]-P[t[:,(q+1)%3]],axis=1),1e-6) for q in range(3)]; tot=np.zeros(len(gs)); rows=[]
    for cf in clipfiles:
        h=G(cf)
        for a in h.j['animations']:
            T=h.length(a['name']); r=[0]*len(gs)
            for ov in h.clip(a['name'],np.linspace(0,T,nf),by):
                w=g.world(ov); M=np.stack([w[n]@I[k] for k,n in enumerate(jn)])
                for q,(J,W) in enumerate(JW):
                    p=lbs(P,J,W,M); d=np.stack([np.linalg.norm(p[t[:,k]]-p[t[:,(k+1)%3]],axis=1)/L[k] for k in range(3)],1).max(1); ar=np.linalg.norm(np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]]),axis=1)/np.maximum(A0,1e-10); r[q]=max(r[q],int((big&((ar<.25)|(d>2.2))).sum()))
            tot+=r; rows.append((a['name'],r))
    return tot,rows
if __name__=='__main__':
    k=sys.argv.index('--'); tot,rows=ev(sys.argv[2:k],sys.argv[1],sys.argv[k+1:],3)
    print('clips',len(rows),'TOTAL worst-frame bad tris',tot); print('worst after',sorted(rows,key=lambda x:-x[1][-1])[:8]); print('worse than before',[r for r in rows if r[1][-1]>r[1][0]+15])

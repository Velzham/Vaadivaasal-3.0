import bpy,sys,math,random,numpy as np,mathutils
from mathutils import Vector as V, Quaternion
from mathutils.bvhtree import BVHTree
d=np.load('base.npz'); P=np.load('p2.npy'); B=d['isbody']; F=[[int(i) for i in f if i>=0] for f in d['faces']]; UV=d['uv']
# stylised head: 8 percent larger, blended through the neck
z=P[:,2]; cen=np.array([0,-.03,1.475]); t=np.clip((z-1.45)/.07,0,1); t=t*t*(3-2*t); t=np.where(abs(P[:,0])>.14,0,t); P=cen+(P-cen)*(1+.08*t[:,None])
eg=np.load('eyeg.npz')
keep=np.where(B)[0]; mp=-np.ones(len(P),int); mp[keep]=np.arange(len(keep)); bf=[(k,[int(mp[i]) for i in f]) for k,f in enumerate(F) if all(B[i] for i in f)]
BP=P[keep]; FF=[f for _,f in bf]
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
def mesh(n,v,f,uv=None,mat=0,smooth=True):
    me=bpy.data.meshes.new(n); me.from_pydata([tuple(map(float,x)) for x in v],[],f); 
    if uv is not None:
        l=me.uv_layers.new(name='UVMap'); 
        k=0
        for poly,u in zip(me.polygons,uv):
            for li,q in zip(poly.loop_indices,u): l.data[li].uv=(float(q[0]),float(q[1]))
    for p in me.polygons:p.use_smooth=smooth
    o=bpy.data.objects.new(n,me); sc.collection.objects.link(o); return o
body=mesh('Body',BP,FF,[UV[k][:len(f)] for k,f in bf])
bv=BVHTree.FromPolygons([V(p) for p in BP],FF)
N=np.array([v.normal for v in body.data.vertices])
# ---------- eyes
eyes={}
for s in 'lr':
    g=P[eg[f'helper-{s}-eye']]; c=(g.max(0)+g.min(0))/2; r=(g.max(0)-g.min(0)).mean()/2; eyes[s]=(c,r); print('OUT eye',s,c.round(4),round(r,4))
eyez=(eyes['l'][0][2]+eyes['r'][0][2])/2; R=.000372*1.08
def eyeball(s):
    c,r=eyes[s]; vs=[];uv=[];fs=[];n,m=20,28
    for i in range(n+1):
        a=math.pi*i/n*.62
        for j in range(m):
            b=2*math.pi*j/m; bulge=1+.035*math.exp(-(a/.42)**4); vs.append((c[0]+r*bulge*math.sin(a)*math.cos(b),c[1]-r*bulge*math.cos(a),c[2]+r*bulge*math.sin(a)*math.sin(b))); uv.append((.5+a/math.pi*math.cos(b),.5+a/math.pi*math.sin(b)))
    for i in range(n):
        for j in range(m): fs.append([i*m+j,(i+1)*m+j,(i+1)*m+(j+1)%m,i*m+(j+1)%m])
    # aim slightly inward and level
    return vs,fs,uv
ev=[];ef=[];eu=[]
for s in 'lr':
    v,f,u=eyeball(s); o=len(ev); ev+=v; ef+=[[i+o for i in q] for q in f]; eu+=u
ob_e=mesh('Eyes',ev,ef,[[eu[i] for i in f] for f in ef])
# ---------- front projection helper
def front(x,z,off=0):
    h=bv.ray_cast(V((x,-1,z)),V((0,1,0))); 
    return (h[0]+h[1]*off,h[1]) if h[0] else (None,None)
# ---------- brows: tapered solid strips laid on the skin (determined, not angry)
bvx=[];bfs=[]
low=[(21,12),(58,22),(100,35),(138,45),(172,38)]; top=[(24,36),(60,50),(102,63),(142,64),(175,41)]
def curve(p,t):
    x=[q[0] for q in p]; return np.interp(t,np.linspace(0,1,len(p)),x),np.interp(t,np.linspace(0,1,len(p)),[q[1] for q in p])
for sg in(1,-1):
    n=26; o=len(bvx)
    for i in range(n+1):
        t=i/n; xl,zl=curve(low,t); xt,zt=curve(top,t); j=(2.2 if i%2 else -1.2)*(1-t)*.9+(1.2 if i%3==0 else 0)
        for k,(w,h) in enumerate(((0,.0002),(.3,.0026),(.7,.0026),(1,.0002))):
            x=(xl+(xt-xl)*w+(5 if k==3 else 0)*(1-t))*R*sg; zz=eyez+(zl+(zt-zl)*w+(j if k==3 else 0))*R; p,_=front(x,zz,h*(1-.5*t)); bvx.append(p)
    for i in range(n):
        for k in range(3):
            q=[o+i*4+k,o+(i+1)*4+k,o+(i+1)*4+k+1,o+i*4+k+1]; bfs.append(q if sg>0 else q[::-1])
brow=mesh('Brows',bvx,bfs,[[(.5,.02)]*4 for _ in bfs])
# ---------- lash line on the upper lid: find the lid edge (body boundary loop of each eye opening)
from collections import Counter
ec=Counter(); 
for f in FF:
    for a,b in zip(f,f[1:]+f[:1]): ec[(min(a,b),max(a,b))]+=1
bd=[e for e,c in ec.items() if c==1]; bset=set(i for e in bd for i in e); print('OUT boundary verts',len(bset))
# ---------- scalp frame
yc=float((BP[(BP[:,2]>eyez+.03)][:,1].min()+BP[(BP[:,2]>eyez+.03)][:,1].max())/2); topz=float(BP[:,2].max()); C=V((0,yc,eyez+.035)); print('OUT skull',yc,topz-eyez,BP[(BP[:,2]>eyez+.06)][:,0].max(), 'eyez',eyez)
def scalp(az,el):  # az 0 = front, + = left side of the character; el degrees above horizontal through C
    a,e=math.radians(az),math.radians(el); dr=V((math.sin(a)*math.cos(e),-math.cos(a)*math.cos(e),math.sin(e)))
    h=bv.ray_cast(C+dr*.4,-dr); return h[0],dr
random.seed(5)
# ---------- headband: tilted band, higher at the front, with folds
def band_z(az): return eyez+(.0480+.0165*math.cos(math.radians(az))) # centre height
hv=[];hf=[];hu=[]; nb,mb=72,9; half=.0235
for i in range(nb):
    az=360*i/nb; a=math.radians(az); dr=V((math.sin(a),-math.cos(a),0))
    for k in range(mb):
        w=k/(mb-1)*2-1; zz=band_z(az)+w*half*(1+.06*math.sin(a*3+1)); o=V((0,yc,zz)); h=bv.ray_cast(o+dr*.4,-dr); r=(h[0]-o).length if h[0] else .09
        fold=.0011*math.sin(w*7+a*2.0)+.0008*math.sin(w*13-a*3+1); off=.0095+.0035*(1-w**4)+fold*(1-w**6)-(.006 if abs(w)==1 else 0); hv.append(o+dr*(r+off)); hu.append((i/nb*3,k/(mb-1)))
# smooth radius around the ring
hv=np.array(hv).reshape(nb,mb,3)
for _ in range(3): hv=(np.roll(hv,1,0)+2*hv+np.roll(hv,-1,0))/4
hv=hv.reshape(-1,3)
for i in range(nb):
    for k in range(mb-1): hf.append([i*mb+k,((i+1)%nb)*mb+k,((i+1)%nb)*mb+k+1,i*mb+k+1])
band=mesh('Headband',hv,hf,[[((q//mb)/nb*3+(3 if (i//(mb-1))==nb-1 and q//mb==0 else 0),(q%mb)/(mb-1)) for q in f] for i,f in enumerate(hf)])
# knot at the back, slightly to the right side of the character
kz=198; a=math.radians(kz); kd=V((math.sin(a),-math.cos(a),0)); o=V((0,yc,band_z(kz))); h=bv.ray_cast(o+kd*.4,-kd); kc=h[0]+kd*.018
bpy.ops.mesh.primitive_uv_sphere_add(segments=14,ring_count=8,radius=1,location=kc); kn=bpy.context.object; kn.name='Knot'; kn.scale=(.014,.011,.017); kn.rotation_euler=(0,0,a); bpy.ops.object.transform_apply(scale=True,rotation=True,location=True)
for p in kn.data.polygons:p.use_smooth=True
# ---------- hair locks
lv=[];lf=[];lu=[]
def lock(root,n0,flow,L,W,lift,curl,rows=7,tone=.5,sink=.006,hook=None):
    """tapered curved lock. hook bends it sideways, curl lifts the tip"""
    flow=(flow-n0*flow.dot(n0)).normalized(); hook=random.choice((-1,1))*random.uniform(.35,.95) if hook is None else hook
    p=root-n0*sink; o=len(lv); side0=flow.cross(n0).normalized()
    for i in range(rows+1):
        t=i/rows; f=(flow*math.cos(hook*(t-.25))+side0*math.sin(hook*(t-.25))).normalized()
        up_=lift*(1-t)**1.5*1.15-.42*math.sin(math.pi*min(t*1.15,1))*lift+curl*t**2.2; dirn=(f+n0*up_*1.35).normalized()
        if i: p=p+dirn*(L/rows)
        side=dirn.cross(n0).normalized(); up=side.cross(dirn).normalized(); w=W*(.80+.75*t-.35*t*t if t<.3 else 1.0*(1-((t-.3)/.7)**1.55)+.0)
        if i==rows: lv.append(tuple(p)); lu.append((tone,1)); break
        th=w*.50
        for (sx,uy,uu) in ((-1,0,0),(-.62,.62,.2),(.0,.86,.5),(.62,.62,.8),(1,0,1),(0,-.7,.5)):
            lv.append(tuple(p+side*(sx*w*.5)+up*(uy*th))); lu.append((uu,t))
    for i in range(rows-1):
        for j in range(6): lf.append([o+i*6+j,o+i*6+(j+1)%6,o+(i+1)*6+(j+1)%6,o+(i+1)*6+j])
    q=o+(rows-1)*6
    for j in range(6): lf.append([q+j,q+(j+1)%6,o+rows*6])
J=lambda a,b:random.uniform(a,b)
def flow_out(az,el,swirl=0):
    a=math.radians(az+swirl); e=math.radians(el); return V((math.sin(a)*math.sin(e)*1.0,-math.cos(a)*math.sin(e),-math.cos(e)))   # downhill from the crown
# crown and top layers: swept from a swirl at the back of the crown towards the front and sides
sw=V((.018,yc+.030,0))
for el,n,L,W,lift,curl in ((84,5,.074,.026,.75,.25),(72,10,.082,.027,.80,.35),(60,14,.086,.028,.80,.42),(48,18,.084,.028,.74,.46),(37,22,.076,.026,.64,.48),(28,25,.062,.024,.50,.45)):
    for i in range(n):
        az=360*(i+.5*((el//12)%2))/n+J(-7,7); e=el+J(-4,4); fz=math.cos(math.radians(az)); p,dr=scalp(az,e)
        if p is None: continue
        nn=((p-C).normalized()+V((0,0,.10))).normalized(); a=V((p.x-sw.x,p.y-sw.y,0)); a=a.normalized() if a.length>.004 else V((0,-1,0)); q=math.radians(24+J(-22,22)); a=V((a.x*math.cos(q)-a.y*math.sin(q),a.x*math.sin(q)+a.y*math.cos(q),0)); down=math.cos(math.radians(e)); fl=a*(1-.55*down)+V((0,0,-1))*down
        k=J(.82,1.22); lock(p,nn,fl,L*k,W*J(.8,1.2),lift*J(.8,1.15),curl*J(.2,1.5))
# fringe: pointed locks over the top half of the headband
for az,dx in ((-60,-.5),(-49,.35),(-38,-.45),(-27,.4),(-16,-.35),(-5,.45),(6,-.3),(17,.4),(28,-.4),(39,.45),(50,-.3),(61,.5)):
    p,dr=scalp(az+J(-2,2),36+J(-2,3)); nn=(p-C).normalized(); fl=V((dx*.5+math.sin(math.radians(az))*.3,-.10,-1)); lock(p+nn*.012,nn,fl,.058*J(.85,1.2),.021*J(.85,1.2),.62,.16+J(-.05,.2),sink=0,hook=-dx*1.7)
# short tufts below the headband at the forehead
for x,dx,L in ((-66,-.45,.021),(-50,.3,.026),(-34,-.2,.024),(-17,.35,.029),(-2,-.25,.025),(14,.3,.028),(30,-.3,.024),(46,.25,.027),(64,.5,.022)):
    p,nn=front(x*R*1.55,eyez+.0400); lock(p,nn,V((dx,0,-1)),L*.95,.0115,.22,.10,rows=5,sink=.002,hook=-dx*1.6)
# temples and sideburns, nape
for sg in(1,-1):
    for az,z0,L,W,yy in ((93,.030,.040,.016,.5),(100,.022,.042,.017,.6),(107,.010,.040,.016,.6),(62,.040,.036,.016,-.35),(70,.034,.042,.016,-.25),(77,.030,.046,.017,-.15),(84,.022,.040,.015,-.1),(72,.012,.030,.013,-.2),(80,.004,.028,.012,-.1)):
        a=math.radians(az*sg); dr=V((math.sin(a),-math.cos(a),0)); o=V((0,yc,eyez+z0)); h=bv.ray_cast(o+dr*.3,-dr); lock(h[0],h[1],V((0,yy,-1)),L,W,.28,.16*J(.3,1.8),rows=5,sink=.003)
for z0,n,L in ((.034,17,.044),(.012,16,.046),(-.012,14,.046),(-.036,11,.044),(-.056,8,.038)):
    for i in range(n):
        az=112+(248-112)*(i+J(.2,.8))/n
        if z0<.0 : az=126+(234-126)*(i+J(.2,.8))/n
        if z0<-.03: az=140+(220-140)*(i+J(.2,.8))/n
        a=math.radians(az); dr=V((math.sin(a),-math.cos(a),0)); o=V((0,yc+.01,eyez+z0)); h=bv.ray_cast(o+dr*.3,-dr)
        if h[0] is None: continue
        side=math.sin(a); lock(h[0],h[1],V((side*.35+J(-.25,.25),.25,-1)),L*J(.85,1.25),.018*J(.85,1.2),.42,.55*J(.2,1.6),rows=6,sink=.004)
hair=mesh('Hair',lv,lf,[[(lu[i][0],lu[i][1]) for i in f] for f in lf])
bpy.context.view_layer.objects.active=hair; bpy.ops.object.select_all(action='DESELECT'); hair.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
for o in (brow,band,ob_e):
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
# front-facing check for open shells
for o in (brow,ob_e):
    if sum(p.normal.y for p in o.data.polygons)>0: o.data.flip_normals()
# ---------- occlusion per body vertex (body, hair, band)
allv=[V(p) for p in BP]; allf=list(FF)
for o in (hair,band):
    k=len(allv); allv+=[v.co.copy() for v in o.data.vertices]; allf+=[[i+k for i in p.vertices] for p in o.data.polygons]
bva=BVHTree.FromPolygons(allv,allf); dirs=[]
for i in range(40):
    y=1-2*(i+.5)/40; rr=math.sqrt(1-y*y); th=i*2.399963; dirs.append(V((math.cos(th)*rr,math.sin(th)*rr,y)))
def ao(p,n,dist):
    hit=tot=0
    for q in dirs:
        w=q.dot(n)
        if w<=.05: continue
        tot+=w
        h=bva.ray_cast(p+n*.0012,q,dist)
        if h[0] is not None: hit+=w*(1-h[3]/dist)
    return 1-hit/max(tot,1e-6)
A1=np.array([ao(V(p),V(n),.02) for p,n in zip(BP,N)]); A2=np.array([ao(V(p),V(n),.12) for p,n in zip(BP,N)])
np.savez('body.npz',P=BP,N=N,F=np.array([f+[-1]*(4-len(f)) for f in FF]),UV=np.array([UV[k] for k,f in bf]),A1=A1,A2=A2,eyez=eyez,R=R,eyes=np.array([np.r_[eyes[s][0],eyes[s][1]] for s in 'lr']),bset=np.array(sorted(bset)))
print('OUT tris',{o.name:sum(len(p.vertices)-2 for p in o.data.polygons) for o in sc.objects})
bpy.ops.wm.save_as_mainfile(filepath='stage.blend')

import bpy,sys,math,random,numpy as np,mathutils
from mathutils import Vector as V, Quaternion
from mathutils.bvhtree import BVHTree
d=np.load('base.npz'); P=np.load('p2.npy'); B=d['isbody']; F=[[int(i) for i in f if i>=0] for f in d['faces']]; UV=d['uv']
# stylised head: 8 percent larger, blended through the neck
z=P[:,2]; cen=np.array([0,-.03,1.475]); t=np.clip((z-1.45)/.07,0,1); t=t*t*(3-2*t); t=np.where(abs(P[:,0])>.14,0,t); P=cen+(P-cen)*(1+.08*t[:,None])
eg=np.load('eyeg.npz')
R_=.000372*1.08; ez_=np.mean([P[eg[f'helper-{q}-eye']][:,2].mean() for q in 'lr']); _dx=np.abs(P[:,0])/R_; _dz=(P[:,2]-ez_)/R_; _f=(P[:,1]<-.055)&(np.abs(P[:,0])<.095)
_g=lambda X,Z,sx,sz:np.exp(-((_dx-X)/sx)**2-((_dz-Z)/sz)**2)*_f; _s=np.sign(P[:,0])
_c=.0018*_g(112,-95,44,38)       # soft young cheek, high on the face
P=P+np.stack([_s*_c*.75,-_c*.65,0*_c],1); P[:,1]+=.0016*_g(0,-38,15,30)      # softer, slightly concave nose bridge
exec(open('jaw.py').read())
ss=lambda a,b,v:(lambda t:t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1))
for s_,sg in(('l',1),('r',-1)):      # almond eyes: lower the upper lid, lift the outer corner; lids slide on the eyeball
    g=P[eg[f'helper-{s_}-eye']]; c=(g.max(0)+g.min(0))/2; r0=(g.max(0)-g.min(0)).mean()/2
    q=P-c; q[:,0]*=sg; d0=np.linalg.norm(q,axis=1); w=np.exp(-(np.clip(d0-r0,0,None)/.0045)**2)*(q[:,1]<0); w[eg[f'helper-{s_}-eye']]=0; u,z_=q[:,0],q[:,2]
    up=ss(-.0005,.0045,z_)*np.exp(-(np.clip(z_-.007,0,None)/.007)**2); lo=ss(.0005,-.0045,z_) if False else ss(.0005,.0045,-z_)*np.exp(-(np.clip(-z_-.007,0,None)/.005)**2)
    dz=up*(-.0024*np.clip(1-((u+.002)/.021)**2,0,1)-.0007*ss(-.004,-.015,u) if False else -.0021*np.clip(1-((u-.001)/.021)**2,0,1))+lo*.0007*np.clip(1-(u/.018)**2,0,1)+.0013*(u/.017)*np.exp(-(z_/.011)**2)
    q[:,2]+=w*dz; d1=np.linalg.norm(q,axis=1); k=1+(d0/np.maximum(d1,1e-6)-1)*w; q*=k[:,None]; q[:,0]*=sg; P=c+q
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
    c,r=eyes[s]; vs=[];uv=[];fs=[];n,m=10,24
    for i in range(n+1):
        a=math.pi*i/n*.62
        for j in range(m):
            b=2*math.pi*j/m; bulge=1+.012*math.exp(-(a/.42)**4); vs.append((c[0]+r*bulge*math.sin(a)*math.cos(b),c[1]-r*bulge*math.cos(a),c[2]+r*bulge*math.sin(a)*math.sin(b))); uv.append((.5+a/math.pi*math.cos(b),.5+a/math.pi*math.sin(b)))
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
BZ=np.interp(np.arange(-40,221,5),[-40,0,50,98,130,155,180,220],[.060,.062,.056,.0455,.031,.018,.011,.013]); BZ=np.convolve(BZ,np.ones(5)/5,'same')[8:45]
# ---------- headband: tilted band, higher at the front, with folds
def band_z(az): a=abs((az+180)%360-180); return eyez+float(np.interp(a,np.arange(0,181,5),BZ)) # centre height
hv=[];hf=[];hu=[]; nb,mb=72,9; half=.0215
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
# ---------- lash line: a dark tapered strip on the edge of the upper lid
lv=[];lf=[];margins={}
for s_,sg in(('l',1),('r',-1)):
    c,r=eyes[s_]; row=[]
    for i in range(33):
        u=-.0165+.0350*i/32; x=c[0]+sg*u; zs=[]
        for j in range(90):
            z=c[2]-.010+.022*j/89; h=bv.ray_cast(V((x,-1,z)),V((0,1,0))); yb=c[1]-math.sqrt(max(r*r-u*u-(z-c[2])**2,0))
            zs.append((z,h[0].y if h[0] else 9,(h[0] is None) or h[0].y>yb+.0006))
        op=[z for z,_,o_ in zs if o_]; 
        if op: row.append((u,x,max(op),min(op)))
    margins[s_]=row; print('OUT lid',s_,[(round(a*1000,1),round((t-c[2])*1000,1),round((b_-c[2])*1000,1)) for a,_,t,b_ in row[::4]])
    o=len(lv); us=[q[0] for q in row]; tops=np.convolve(np.pad([q[2] for q in row],2,'edge'),np.ones(5)/5,'valid'); m=len(row); u0,u1=us[0],us[-1]
    for i in range(m+3):
        t=min(i/(m-1),1); e=max(i-m+1,0); u=us[min(i,m-1)]+e*.0011; zt=(tops[min(i,m-1)]+e*.0009); th=(.0006+.0013*t**.8)*(1 if e==0 else 1-e/3.2); x=c[0]+sg*u
        for dz,off in((-.0004,.0004),(.35*th,.0017*(.5+.5*t)),(th,.0004)):
            h=bv.ray_cast(V((x,-1,zt+dz+.0005)),V((0,1,0))); y=min(h[0].y if h[0] else 9,c[1]-math.sqrt(max(r*r-u*u-(zt-c[2])**2,0))); lv.append((x,y-off,zt+dz))
    for i in range(m+2):
        for k in range(2):
            q=[o+i*3+k,o+(i+1)*3+k,o+(i+1)*3+k+1,o+i*3+k+1]; lf.append(q if sg>0 else q[::-1])
lash=mesh('Lashes',lv,lf,[[(.5,.02)]*4 for _ in lf]); brow=lash
# ---------- hair: large curved locks on a rounded volume; tight sides, height on the top and crown
bandv=np.array([v.co[:] for v in band.data.vertices]).reshape(nb,mb,3); band_r=np.hypot(bandv[...,0],bandv[...,1]-yc).max(1)
def az_of(p): return math.degrees(math.atan2(p[0],-(p[1]-yc)))%360
def rb(az): return float(np.interp(az%360,np.arange(nb+1)*360/nb,np.r_[band_r,band_r[0]]))
AX,AF,AB,AZ,PW=.1015,.121,.122,.160,2.45
def env(d):
    k=(abs(d.x)/AX)**PW+(abs(d.y)/(AF if d.y<0 else AB))**PW+((max(d.z,0))/AZ)**PW; r=k**(-1/PW); h=bv.ray_cast(C+d*.4,-d); return max(r,((h[0]-C).length+.013) if h[0] else 0)
pe=math.radians(66); p0=V((.10,math.cos(pe),math.sin(pe))).normalized(); e1=V((0,-math.sin(pe),math.cos(pe))); e1=(e1-p0*e1.dot(p0)).normalized(); e2=p0.cross(e1); e2=e2 if e2.x>0 else -e2
def dirp(th,ph): return (p0*math.cos(th)+(e1*math.cos(ph)+e2*math.sin(ph))*math.sin(th)).normalized()
def top_z(az): return band_z(az)+half*.55
def thmax(ph):
    for i in range(200):
        th=.2+i*.012; d=dirp(th,ph); p=C+d*env(d)
        if p.z<=top_z(az_of(p)): return th
    return 2.4
lv=[];lf=[];lu=[];SEC=((-1,0,0),(-.52,.74,.22),(-.06,.52,.48),(.42,.84,.72),(1,0,1),(0,-.55,.5))
def ribbon(pts,nrm,W,thick=.40,roll=0,var=0,peak=.38,tip=1.9):
    rows=len(pts)-1; o=len(lv)
    for i,(p,n) in enumerate(zip(pts,nrm)):
        t=i/rows; T=(pts[min(i+1,rows)]-pts[max(i-1,0)]).normalized(); side=T.cross(n).normalized(); up=side.cross(T).normalized()
        if up.dot(n)<0: side,up=-side,-up
        q=Quaternion(T,roll); side=q@side; up=q@up
        if i==rows: lv.append(tuple(p)); lu.append(((var+.5)/4,1)); break
        w=W*(.62+.38*math.sin(math.pi/2*t/peak) if t<peak else 1-((t-peak)/(1-peak))**tip)
        for sx,uy,uu in SEC: lv.append(tuple(p+side*(sx*w*.5)+up*(uy*w*thick*.5))); lu.append(((var+.04+.92*uu)/4,t))
    for i in range(rows-1):
        for j in range(6): lf.append([o+i*6+j,o+i*6+(j+1)%6,o+(i+1)*6+(j+1)%6,o+(i+1)*6+j])
    q=o+(rows-1)*6
    for j in range(6): lf.append([q+j,q+(j+1)%6,o+rows*6])
J=lambda a,b:random.uniform(a,b)
def curl(root,head,L,W,kap,flick,rows=7,over=0,roll=0,lift=0,try_=0,up=0):
    """curled lock: walks over the hair volume, and turns more and more towards the tip (C-curl)"""
    d=root.normalized(); f=(head-d*head.dot(d)).normalized(); P_=[];N_=[]; zlim=None
    for i in range(rows+1):
        t=i/rows; r=env(d); p=C+d*(r-.012+.017*min(t*1.6,1)+lift+flick*t**2.5)+V((0,0,up*t**3)); az=az_of(p); zt=top_z(az)
        if p.z<zt+.012:
            h=V((p.x,p.y-yc,0)); need=rb(az)+.0045+.003*math.sin(math.pi*t)
            if h.length<need: h=h.normalized()*need; p=V((h.x,h.y+yc,p.z))
        h=V((p.x,p.y-yc,0)); lim=rb(az)+.0085+max(p.z-zt,0)*1.1+(max(0,(t-.6)/.4)*flick*.9 if not over else 0)
        if h.length>lim: h=h.normalized()*lim; p=V((h.x,h.y+yc,p.z))
        P_.append(p); N_.append(d.copy())
        ang=kap*(t**1.6)*3.0/rows; f=Quaternion(d,ang)@f
        st=L/rows/max(r,.08)
        d2=(d+f*st).normalized(); f=(f-d2*f.dot(d2)).normalized(); d=d2
    if P_[-1].z<top_z(az_of(P_[-1]))+.004-over and try_<9: return curl(root,head,L*.90,W*.985,kap,flick,rows,over,roll,lift,try_+1,up)
    ribbon(P_,N_,W,roll=roll,var=random.randrange(4),peak=.30,thick=.40,tip=1.35)
# roots: even spiral spread over the whole volume. Rows further down lie under the rows above.
pole=p0; NL=205; k=0
for i in range(NL):
    cz_=1-(i+.5)/NL*1.62; th=math.acos(max(cz_,-1)); ph=i*2.399963; d=dirp(th,ph); p=C+d*env(d)
    if p.z<top_z(az_of(p))+.010: continue
    away=(d*pole.dot(d)-pole); away=away.normalized() if away.length>1e-4 else e1
    whorl=math.radians(75*math.exp(-th/.45)+14); f=Quaternion(d,-whorl+J(-.35,.35))@away
    sg=1 if math.sin(3.1*ph+4*th)+J(-.7,.7)>0 else -1; low=min(1,abs(d.x)*1.2)*(1-ss(.05,.11,p.z-C.z))
    fl_=J(.013,.021) if (i*7)%16<8 else J(.002,.007)      # half of the locks turn up at the tip
    curl(d,f,J(.062,.082)*(.85 if th<.5 else 1),J(.026,.033),sg*J(.9,1.75),fl_*(.75 if th<.6 else 1),roll=sg*J(.05,.30)*(.2 if th<.6 else 1),lift=-.005*(1-float(ss(.35,.75,th))),up=.55*fl_); k+=1
print('OUT locks',k)
# curls that fall over the headband
for phd,ov,L,W,kp in((-56,.026,.062,.024,1.5),(-41,.036,.070,.027,-1.6),(-27,.028,.062,.024,1.7),(-13,.040,.074,.029,-1.5),(1,.030,.064,.025,1.8),(14,.042,.074,.029,1.5),(28,.030,.064,.025,-1.7),(42,.038,.070,.027,1.5),(57,.026,.062,.024,-1.6),(78,.016,.054,.023,1.5),(-78,.016,.054,.023,-1.5),(104,.012,.050,.023,-1.4),(-104,.012,.050,.023,1.4),(140,.014,.054,.025,1.4),(-140,.014,.054,.025,-1.4),(176,.014,.054,.025,1.5)):
    ph=math.radians(phd); tm=thmax(ph); d=dirp(tm-.36,ph); away=(d*pole.dot(d)-pole).normalized(); curl(d,Quaternion(d,-.30*(1 if kp>0 else -1))@away,L*1.08,W,kp,.002,over=ov*1.25,lift=.004,roll=.2*(1 if kp>0 else -1))
# short hair on the skin: forehead, temples, nape
def skinlock(p0_,step_,n_,L,W,bend,lift0,flick):
    """follow the skin: p0_ start, step_ main direction, bend = sideways curve"""
    P_=[];N_=[];p=V(p0_);D=V(step_).normalized()
    for i in range(n_+1):
        t=i/n_; o=V((0,yc+.012,p.z)); dr=p-o; dr.z=0; dr.normalize(); h=bv.ray_cast(o+dr*.4,-dr); q=h[0] if h[0] else p; P_.append(q+dr*(-.003+lift0*min(t*2.2,1)+flick*t**2.5)); N_.append(dr)
        tn=V((0,0,1)).cross(dr); p=q+(D+tn*bend*(t*3.0-.7)).normalized()*(L/n_)
    ribbon(P_,N_,W,var=random.randrange(4),peak=.30,thick=.34)
def at(az,z): a=math.radians(az); return V((math.sin(a)*.09,yc+.012-math.cos(a)*.09,eyez+z))
for az,L,W,bd in((-40,.026,.015,-.5),(-27,.034,.017,.6),(-13,.027,.015,-.5),(1,.036,.018,.55),(15,.028,.015,-.6),(28,.034,.017,.5),(41,.027,.015,.7)): skinlock(at(az,.047),(0,0,-1),5,L,W,bd,.0045,.002)
for sg in(1,-1):
    for az,z0,L,W,bd in((52,.044,.034,.017,.3),(62,.042,.046,.019,-.4),(72,.038,.054,.020,.4),(80,.034,.046,.017,-.08)): skinlock(at(az*sg,z0),(0,0,-1),6,L,W,bd*sg,.0055,.003)
for sg in(1,-1):
    for az,L,bd in((88,.022,.5),(97,.017,-.5),(106,.026,.6)): skinlock(at(az*sg,band_z(az)-eyez-.015),(0,0,-1),5,L,.018,bd*sg,.005,.003)
for z0,n,L,a0 in((None,12,.054,110),(-.020,11,.054,126),(-.044,9,.050,138)):
    for i in range(n): az=a0+(360-2*a0)*(i+.5+J(-.12,.12))/n; zs=band_z(az)-eyez-.017 if z0 is None else z0; skinlock(at(az,zs),(0,0,-1),6,L*J(.9,1.15),J(.024,.030),J(.4,.9)*(1 if math.sin(az/14+zs*90)>0 else -1),.008,J(.016,.026) if (i*5)%8<5 else J(.004,.010))
hair=mesh('Hair',lv,lf,[[lu[i] for i in f] for f in lf])
# dark inner volume, so no gap shows skin or sky between the locks
cv=[];cf=[];na,ne=36,11
for j in range(ne):
    for i in range(na):
        a=2*math.pi*i/na; az=360*i/na; e0=math.atan2(band_z(az)-C.z,.1); e=e0+(math.pi/2-e0)*j/(ne-1); d=V((math.sin(a)*math.cos(e),-math.cos(a)*math.cos(e),math.sin(e))); h=bv.ray_cast(C+d*.4,-d); rs=(h[0]-C).length+.003 if h[0] else .08; w=min(j/3,1); cv.append(C+d*(rs*(1-w)+max(rs,env(d)-.0075)*w))
for j in range(ne-1):
    for i in range(na): cf.append([j*na+i,j*na+(i+1)%na,(j+1)*na+(i+1)%na,(j+1)*na+i])
cap=mesh('HairCap',cv,cf,[[(.625,.12)]*4 for _ in cf])
bpy.ops.object.select_all(action='DESELECT'); hair.select_set(True); bpy.context.view_layer.objects.active=hair; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
for o in (cap,band,ob_e):
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
# front-facing check for open shells
for o in (lash,ob_e):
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
np.savez('body.npz',sy=sy_,mg=np.array([[(0 if s_=='l' else 1),u,x,t,b_] for s_ in 'lr' for u,x,t,b_ in margins[s_]]),P=BP,N=N,F=np.array([f+[-1]*(4-len(f)) for f in FF]),UV=np.array([UV[k] for k,f in bf]),A1=A1,A2=A2,eyez=eyez,R=R,eyes=np.array([np.r_[eyes[s][0],eyes[s][1]] for s in 'lr']),bset=np.array(sorted(bset)))
print('OUT tris',{o.name:sum(len(p.vertices)-2 for p in o.data.polygons) for o in sc.objects})
bpy.ops.wm.save_as_mainfile(filepath='stage.blend')

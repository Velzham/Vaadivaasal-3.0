import bpy, math, os
import numpy as np
from mathutils import Vector, Matrix

ROOT="/Volumes/ViKiSSD/VELAPPS/VaadiVaasal-3.0"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=f"{ROOT}/art/veeran-free-source.glb")
mesh=[o for o in bpy.context.scene.objects if o.type=='MESH'][0]
mesh.name="SuperHero_Male"; mesh.data.name="SuperHero_Male"
# scale to 1.78m, feet at 0
mesh.scale=(1.78,1.78,1.78); mesh.location.z=0.89
bpy.context.view_layer.objects.active=mesh; mesh.select_set(True)
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
print("bounds",mesh.dimensions[:], "verts",len(mesh.data.vertices))
# decimate to ~20k tris
mod=mesh.modifiers.new("dec","DECIMATE"); mod.ratio=0.24; mod.use_collapse_triangulate=True
bpy.ops.object.modifier_apply(modifier=mod.name)
print("decimated",len(mesh.data.vertices),len(mesh.data.polygons))
for p in mesh.data.polygons: p.use_smooth=True
try:
 bpy.context.view_layer.objects.active=mesh; bpy.ops.object.shade_auto_smooth(angle=0.6)
except Exception as e: print('autosmooth',e)


# --- geometry surgery: shoulders relax, feet reshape, face/hands/feet smoothing ---
import bmesh
def laplacian(mesh, pred, iters=6, lam=0.45):
    me=mesh.data
    adj=[[] for _ in me.vertices]
    for e in me.edges:
        a,b=e.vertices; adj[a].append(b); adj[b].append(a)
    for _ in range(iters):
        old=[v.co.copy() for v in me.vertices]; new={}
        for v in me.vertices:
            if not pred(v.co): continue
            if not adj[v.index]: continue
            avg=sum((old[i] for i in adj[v.index]), Vector())/len(adj[v.index])
            new[v.index]=old[v.index].lerp(avg,lam)
        for i,p in new.items(): me.vertices[i].co=p
    me.update()
# shoulder fin relax: strap/deltoid junction
laplacian(mesh, lambda p: abs(p.x)>0.16 and p.z>1.32 and p.z<1.47, 6, 0.35)
# clamp shoulder spikes: pull extreme outward verts at strap height inward/down
for v in mesh.data.vertices:
    p=v.co
    if 1.36<p.z<1.48 and abs(p.x)>0.205 and abs(p.y)<0.075:
        p.x=math.copysign(0.205+(abs(p.x)-0.205)*0.35,p.x); p.z-=0.012
    if p.z>1.42 and abs(p.x)>0.17 and abs(p.y)<0.09:
        p.z=1.42+(p.z-1.42)*0.35; p.x*=0.92
# feet: shorten pointed toe, widen forefoot, flatten sole
for v in mesh.data.vertices:
    p=v.co
    if p.z<0.16 and abs(p.x)>0.04:
        cx=math.copysign(0.210,p.x)
        if p.y<-0.05:  # forefoot/toe zone (front -Y)
            t=min(1.0,(-p.y-0.05)/0.11)
            p.y=-0.05+(p.y+0.05)*0.86          # shorten point
            p.x=cx+(p.x-cx)*(1.0+0.22*t)       # widen ball/toes
            if p.z<0.035: p.z*=0.45            # flat sole
            # toe groove suggestion: indent at groove x offsets near front
            if p.y<-0.115:
                for g in (-0.030,-0.010,0.010,0.030):
                    d=abs((p.x-cx)-g)
                    if d<0.006: p.y+=(0.006-d)*1.4
        if p.z<0.012: p.z=0.004+abs(p.z)*0.3
# face + hands gentle smoothing (appeal, no melt)
mesh.data.update()
print("surgery done")
# fill small decimation holes (shoulder/arm)
try:
    bpy.context.view_layer.objects.active=mesh; mesh.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.fill_holes(sides=12)
    bpy.ops.object.mode_set(mode='OBJECT'); mesh.select_set(False)
    print("holes filled")
except Exception as e: print("fill holes",e)

# --- texture: 1K painterly + zebra headband + eye darken via UV mask ---
mat=mesh.data.materials[0]
try: mat.use_backface_culling=False
except Exception: pass
nt=mat.node_tree
bsdf=[n for n in nt.nodes if n.type=='BSDF_PRINCIPLED'][0]
bsdf.inputs['Metallic'].default_value=0.0
bsdf.inputs['Roughness'].default_value=0.78
tex=[n for n in nt.nodes if n.type=='TEX_IMAGE']
base_node=None
for n in tex:
    if bsdf.inputs['Base Color'].links and bsdf.inputs['Base Color'].links[0].from_node==n: base_node=n
img=base_node.image
img.scale(1024,1024)
W,H=img.size
px=np.array(img.pixels[:],dtype=np.float32).reshape(H,W,4)
# 3x3 median despeckle (kills UV seam speckle) then painterly blur
stack=np.stack([np.roll(np.roll(px,dy,0),dx,1) for dy in (-1,0,1) for dx in (-1,0,1)])
px=np.median(stack,axis=0)
blur=(np.roll(px,1,0)+np.roll(px,-1,0)+np.roll(px,1,1)+np.roll(px,-1,1)+2*px)/6.0
px=px*0.45+blur*0.55
# skin recolor: orange -> warm painterly brown, preserve luminance/detail
r,g,b=px[...,0],px[...,1],px[...,2]
skin=((r>g)&(g>b)&(r>0.22)&(r-b>0.06)).astype(np.float32)
lum=(px[...,:3]@[0.299,0.587,0.114])
target=np.stack([lum*1.06+0.020,lum*0.78+0.010,lum*0.58],axis=-1)
px[...,:3]=px[...,:3]*(1-skin[...,None]*0.85)+np.clip(target,0,1)*(skin[...,None]*0.85)
# gentle overall saturation
lum2=(px[...,:3]@[0.299,0.587,0.114])[...,None]
px[...,:3]=np.clip(lum2+(px[...,:3]-lum2)*0.96,0,1)
uvlayer=mesh.data.uv_layers.active.data
verts=mesh.data.vertices
def paint_soft(pred,color_fn,radius=5,alpha=0.85):
    count=0
    for loop in mesh.data.loops:
        v=verts[loop.vertex_index].co
        c=color_fn(v)
        if c is None: continue
        u,vv=uvlayer[loop.index].uv
        cx,cy=int(u*(W-1)),int(vv*(H-1))
        for dy in range(-radius,radius+1):
            for dx in range(-radius,radius+1):
                fall=max(0.0,1.0-(dx*dx+dy*dy)/(radius*radius+1))
                a=alpha*fall
                x,y=(cx+dx)%W,(cy+dy)%H
                px[y,x,:3]=px[y,x,:3]*(1-a)+np.array(c)*a; count+=1
    print("painted soft",count)
def cheeks(v):
    if 1.575<v.z<1.625 and v.y<-0.075 and 0.028<abs(v.x)<0.072:
        return (0.62,0.34,0.24)
    return None
paint_soft(None,cheeks,6,0.35)
def moustache(v):
    if 1.558<v.z<1.592 and v.y<-0.062 and 0.004<abs(v.x)<0.058:
        return (0.045,0.035,0.03)
    return None
paint_soft(None,moustache,3,0.8)
def finger_grooves(v):
    # dark grooves between fingers on hand front/back
    if abs(v.x)>0.315 and 0.64<v.z<0.80:
        s=1 if v.x>0 else -1
        rel=(abs(v.x)-0.345)
        for g in (-0.027,-0.009,0.009,0.027):
            if abs(rel-g)<0.0035: return (0.16,0.09,0.06)
    return None
paint_soft(None,finger_grooves,2,0.7)
def toe_grooves(v):
    if v.z<0.07 and v.y<-0.105 and abs(v.x)>0.04:
        cx=math.copysign(0.210,v.x)
        for g in (-0.030,-0.010,0.010,0.030):
            if abs((v.x-cx)-g)<0.009: return (0.18,0.10,0.07)
    return None
paint_soft(None,toe_grooves,2,0.7)
img.pixels[:]=px.reshape(-1).tolist(); img.update()
img.filepath_raw=f"{ROOT}/art/veeran_free_albedo.png"; img.file_format='PNG'; img.save()

# subtle normal map from albedo luminance
lum_img=(px[...,:3]@[0.299,0.587,0.114])
gx=(np.roll(lum_img,-1,1)-np.roll(lum_img,1,1))*1.6
gy=(np.roll(lum_img,-1,0)-np.roll(lum_img,1,0))*1.6
nz=np.ones_like(gx)
inv=1.0/np.sqrt(gx*gx+gy*gy+nz*nz)
npx=np.stack([(-gx*inv*0.5+0.5),(-gy*inv*0.5+0.5),(nz*inv*0.5+0.5),np.ones_like(gx)],axis=-1).astype(np.float32)
nimg=bpy.data.images.new("veeran_normal",W,H)
nimg.pixels[:]=npx.reshape(-1).tolist(); nimg.update()
nimg.filepath_raw=f"{ROOT}/art/veeran_free_normal.png"; nimg.file_format='PNG'; nimg.save()
ntex=nt.nodes.new('ShaderNodeTexImage'); ntex.image=nimg
try: ntex.image.colorspace_settings.name='Non-Color'
except Exception: pass
nmap=nt.nodes.new('ShaderNodeNormalMap'); nmap.inputs['Strength'].default_value=0.0
nt.links.new(ntex.outputs['Color'],nmap.inputs['Color'])
# normal map not linked (shard artefacts); file kept for later
# drop metallic-roughness texture (was making skin glossy/metallic)
for link in list(nt.links):
    if link.to_node==bsdf and link.to_socket.name in ('Metallic','Roughness'):
        nt.links.remove(link)

# --- new armature fitted to A-pose, same bone names/hierarchy as old ---
before=set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=f"{ROOT}/art/veeran-anim-source.glb")  # main-branch Veeran: real actions (later exports static)
new_objs=[o for o in bpy.data.objects if o not in before]
old_arm=[o for o in new_objs if o.type=='ARMATURE'][0]
old_arm.name="OldArmature"
for o in new_objs:
    if o.type=='MESH': bpy.data.objects.remove(o,do_unlink=True)
old_actions=list(bpy.data.actions)
print("old actions",[a.name for a in old_actions])

# bone head/tail landmarks (x right? +x = character left when facing -Y)
B={}
def bone(name,head,tail,parent):
    B[name]=(Vector(head),Vector(tail),parent)
bone('root',(0,0,0.02),(0,0,0.16),None)
bone('pelvis',(0,0,0.90),(0,0,1.03),'root')
bone('spine_01',(0,0,1.03),(0,0,1.15),'pelvis')
bone('spine_02',(0,0,1.15),(0,0,1.27),'spine_01')
bone('spine_03',(0,0,1.27),(0,0,1.41),'spine_02')
bone('neck_01',(0,0,1.41),(0,0,1.53),'spine_03')
bone('Head',(0,0,1.53),(0,0,1.74),'neck_01')
for side,s in (('l',1),('r',-1)):
    bone(f'clavicle_{side}',(0.03*s,0,1.40),(0.190*s,0,1.420),'spine_03')
    bone(f'upperarm_{side}',(0.190*s,0,1.420),(0.290*s,-0.01,1.13),f'clavicle_{side}')
    bone(f'lowerarm_{side}',(0.290*s,-0.01,1.13),(0.345*s,-0.02,0.86),f'upperarm_{side}')
    bone(f'hand_{side}',(0.345*s,-0.02,0.86),(0.365*s,-0.03,0.71),f'lowerarm_{side}')
    for i,fname in enumerate(['index','middle','pinky','ring']):
        fx=(0.345+ (i-1.5)*0.018)*s
        prev=f'hand_{side}'
        for j in range(1,5):
            nm=f'{fname}_0{j}_{side}' if j<4 else f'{fname}_04_leaf_{side}'
            z0=0.71-(j-1)*0.035
            bone(nm,(fx,-0.03,z0),(fx,-0.03,z0-0.035),prev); prev=nm
    prev=f'hand_{side}'
    for j in range(1,5):
        nm=f'thumb_0{j}_{side}' if j<4 else f'thumb_04_leaf_{side}'
        bone(nm,(0.33*s,-0.055-(j-1)*0.02,0.80-(j-1)*0.03),(0.33*s,-0.075-(j-1)*0.02,0.77-(j-1)*0.03),prev); prev=nm
    bone(f'thigh_{side}',(0.10*s,0,0.92),(0.145*s,-0.01,0.50),'pelvis')
    bone(f'calf_{side}',(0.145*s,-0.01,0.50),(0.185*s,0.02,0.11),f'thigh_{side}')
    bone(f'foot_{side}',(0.185*s,0.02,0.11),(0.205*s,-0.12,0.03),f'calf_{side}')
    bone(f'ball_{side}',(0.205*s,-0.12,0.03),(0.210*s,-0.19,0.02),f'foot_{side}')
    bone(f'ball_leaf_{side}',(0.210*s,-0.19,0.02),(0.210*s,-0.23,0.02),f'ball_{side}')

arm_data=bpy.data.armatures.new("Armature")
arm=bpy.data.objects.new("Armature",arm_data)
bpy.context.scene.collection.objects.link(arm)
bpy.context.view_layer.objects.active=arm; arm.select_set(True); mesh.select_set(False)
bpy.ops.object.mode_set(mode='EDIT')
for name,(head,tail,parent) in B.items():
    eb=arm_data.edit_bones.new(name); eb.head=head; eb.tail=tail
    if parent: eb.parent=arm_data.edit_bones[parent]
bpy.ops.object.mode_set(mode='OBJECT')
print("new bones",len(arm_data.bones))

# --- weights: nearest bone segment, smooth top-3, region rules ---
def seg_dist(p,a,b):
    ab=b-a; t=max(0,min(1,(p-a).dot(ab)/max(ab.length_squared,1e-9)))
    return (p-(a+ab*t)).length
groups={name:mesh.vertex_groups.new(name=name) for name in B}
# candidate bones (exclude fingers/root leaves for body weights)
cand=[n for n in B if not any(k in n for k in ('index','middle','pinky','ring','thumb','leaf')) and n!='root']
for v in mesh.data.vertices:
    p=v.co
    if p.z>1.47: pool=['Head','neck_01','spine_03']
    elif (abs(p.x)>0.24 and p.z>0.60) or (abs(p.x)>0.195 and p.z>1.15):
        s='l' if p.x>0 else 'r'; pool=[f'clavicle_{s}',f'upperarm_{s}',f'lowerarm_{s}',f'hand_{s}']+(['spine_03'] if p.z>1.28 else [])
    elif p.z<0.94 and abs(p.x)>0.035:
        s='l' if p.x>0 else 'r'; pool=[f'thigh_{s}',f'calf_{s}',f'foot_{s}',f'ball_{s}','pelvis']
    else:
        pool=['pelvis','spine_01','spine_02','spine_03','neck_01','clavicle_l','clavicle_r']+(['thigh_l','thigh_r'] if p.z<1.02 else [])
    ds=sorted(((seg_dist(p,B[n][0],B[n][1]),n) for n in pool))[:4]
    ws=[1.0/max(d,0.030)**2 for d,_ in ds]; tot=sum(ws)
    for (d,n),w in zip(ds,ws):
        if w/tot>0.02: groups[n].add([v.index],w/tot,'REPLACE')

# weight caps: strap stays with torso, forefoot stays with foot (no fins / ballet toes)
for v in mesh.data.vertices:
    p=v.co; s='l' if p.x>0 else 'r'
    def cap(bone_name,maxw,fallback):
        g=groups.get(bone_name)
        if not g: return
        try: w=g.weight(v.index)
        except RuntimeError: return
        if w>maxw:
            g.add([v.index],maxw,'REPLACE')
            groups[fallback].add([v.index],w-maxw,'ADD')
    if p.z>1.29 and abs(p.x)<0.215:
        cap(f'upperarm_{s}',0.12,'spine_03'); cap(f'clavicle_{s}',0.45,'spine_03')
    if p.z>1.35 and abs(p.x)<0.275 and abs(p.y)<0.07:
        cap(f'upperarm_{s}',0.22,'spine_03')
    if p.z<0.16 and abs(p.x)>0.04:
        cap(f'ball_{s}',0.35,f'foot_{s}'); cap(f'calf_{s}',0.25,f'foot_{s}')
    if p.z>1.50:
        cap('neck_01',0.35,'Head')
# renormalize-ish: limit total influences
bpy.context.view_layer.objects.active=mesh; mesh.select_set(True)
try: bpy.ops.object.vertex_group_limit_total(limit=4)
except Exception as e: print('limit total',e)
try: bpy.ops.object.vertex_group_normalize_all(lock_active=False)
except Exception as e: print('normalize',e)
mesh.select_set(False)

mod=mesh.modifiers.new("Armature",'ARMATURE'); mod.object=arm
mesh.parent=arm

# --- retarget actions: world copy-rotation constraints + visual bake ---
bpy.ops.object.select_all(action='DESELECT')
arm.select_set(True); bpy.context.view_layer.objects.active=arm
if not arm.animation_data: arm.animation_data_create()
if not old_arm.animation_data: old_arm.animation_data_create()
for pb in arm.pose.bones:
    if pb.name not in old_arm.pose.bones: continue
    c=pb.constraints.new('COPY_ROTATION'); c.target=old_arm; c.subtarget=pb.name
    if pb.name.startswith(('foot_','ball_')): c.influence=0.55
    elif pb.name.startswith('clavicle_'): c.influence=0.80
    c.owner_space='WORLD'; c.target_space='WORLD'
    if pb.name in ('root','pelvis'):
        c2=pb.constraints.new('COPY_LOCATION'); c2.target=old_arm; c2.subtarget=pb.name
        c2.owner_space='WORLD'; c2.target_space='WORLD'
baked=[]
for act in old_actions: act.name='old_'+act.name
for act in old_actions:
    old_arm.animation_data.action=act
    # Blender 5 layered actions: ensure slot
    try:
        if act.slots: old_arm.animation_data.action_slot=act.slots[0]
    except Exception as e: print("slot",e)
    f0,f1=int(act.frame_range[0]),int(act.frame_range[1])
    bpy.context.scene.frame_start=f0; bpy.context.scene.frame_end=f1
    bpy.ops.object.select_all(action='DESELECT'); arm.select_set(True)
    bpy.context.view_layer.objects.active=arm
    bpy.ops.nla.bake(frame_start=f0,frame_end=f1,step=1,only_selected=False,visual_keying=True,clear_constraints=False,clear_parents=False,use_current_action=False,bake_types={'POSE'})
    newact=arm.animation_data.action
    newact.name=act.name[4:]+"_free"
    baked.append(newact); print("baked",act.name,f0,f1)
for pb in arm.pose.bones:
    for c in list(pb.constraints): pb.constraints.remove(c)
for act in baked: act.name=act.name.replace("_free","")
# remove old armature + old actions duplicates handling: rename old first
old_arm.animation_data.action=None
bpy.data.objects.remove(old_arm,do_unlink=True)
# actions now: baked have original names? old actions may have forced .001; report
print("final actions",[a.name for a in bpy.data.actions])
# push baked to NLA so exporter includes all
arm.animation_data.action=None
for act in baked:
    tr=arm.animation_data.nla_tracks.new(); tr.name=act.name
    st=tr.strips.new(act.name,int(act.frame_range[0]),act)


# clear pose + mute NLA so GLB bind/rest pose is clean A-pose
arm.animation_data.action=None
for tr in arm.animation_data.nla_tracks: tr.mute=True
for pb in arm.pose.bones:
    pb.rotation_mode='QUATERNION'; pb.rotation_quaternion=(1,0,0,0); pb.location=(0,0,0); pb.scale=(1,1,1)
bpy.context.view_layer.update()

# --- accessories: wrapped zebra headband, eyes, brows, toes ---
def skin_mat(name,color,rough=0.72):
    m=bpy.data.materials.new(name); m.use_nodes=True
    b=[n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED'][0]
    b.inputs['Base Color'].default_value=(*color,1); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=0
    return m
MAT_SKIN=skin_mat("SkinWarm",(0.13,0.045,0.024))
MAT_DARK=skin_mat("HairDark",(0.035,0.028,0.025),0.85)
MAT_WHITE=skin_mat("EyeWhite",(0.62,0.57,0.49),0.35)
MAT_IRIS=skin_mat("Iris",(0.16,0.08,0.04),0.3)
MAT_PUPIL=skin_mat("Pupil",(0.01,0.01,0.01),0.25)
accessories=[]
def add_obj(obj,mat,bone_name):
    bpy.ops.object.select_all(action='DESELECT'); obj.select_set(True)
    bpy.context.view_layer.objects.active=obj
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    if mat: obj.data.materials.append(mat)
    g=obj.vertex_groups.new(name=bone_name); g.add(list(range(len(obj.data.vertices))),1.0,'REPLACE')
    mm=obj.modifiers.new("Armature",'ARMATURE'); mm.object=arm; obj.parent=arm
    accessories.append(obj); return obj
# zebra texture
zimg=bpy.data.images.new("zebra",256,64)
zp=np.zeros((64,256,4),dtype=np.float32)
for yy in range(64):
    for xx in range(256):
        zp[yy,xx]=[0.93,0.89,0.79,1] if math.sin((xx+yy*1.7)/256*math.pi*13)>0 else [0.06,0.05,0.045,1]
zimg.pixels[:]=zp.reshape(-1).tolist(); zimg.update()
zmat=bpy.data.materials.new("ZebraBand"); zmat.use_nodes=True
zb=[n for n in zmat.node_tree.nodes if n.type=='BSDF_PRINCIPLED'][0]; zb.inputs['Roughness'].default_value=0.85; zb.inputs['Metallic'].default_value=0
zt=zmat.node_tree.nodes.new('ShaderNodeTexImage'); zt.image=zimg
zmat.node_tree.links.new(zt.outputs['Color'],zb.inputs['Base Color'])
# wrapped band: open elliptical tube hugging skull, diagonal
import bmesh as _bm
band_mesh=bpy.data.meshes.new("VV_Bandana")
band=bpy.data.objects.new("VV_Bandana",band_mesh)
bpy.context.scene.collection.objects.link(band)
bm=_bm.new(); SEG=48; rings=[]
for ring,(dz,rad) in enumerate([(-0.026,1.0),(0.0,1.03),(0.026,0.99)]):
    row=[]
    for i in range(SEG):
        a=i/SEG*math.tau
        x=math.cos(a)*0.089*rad; y=math.sin(a)*0.103*rad+0.008
        z=1.690+dz+math.cos(a)*0.008  # diagonal wrap
        row.append(bm.verts.new((x,y,z)))
    rings.append(row)
for r in range(2):
    for i in range(SEG):
        bm.faces.new((rings[r][i],rings[r][(i+1)%SEG],rings[r+1][(i+1)%SEG],rings[r+1][i]))
_bm.ops.recalc_face_normals(bm,faces=bm.faces)
bm.to_mesh(band_mesh); bm.free()
uv=band_mesh.uv_layers.new(name="UVMap")
for loop in band_mesh.loops:
    v=band_mesh.vertices[loop.vertex_index].co
    uv.data[loop.index].uv=((math.atan2(v.y-0.008,v.x)/math.tau)%1.0,(v.z-1.66)/0.07)
for p in band_mesh.polygons: p.use_smooth=True
add_obj(band,zmat,'Head')

# zebra crown wrap (bandana covers crown like reference, hair at sides)
bpy.ops.mesh.primitive_uv_sphere_add(segments=40,ring_count=24,radius=0.117,location=(0,0.010,1.688))
dome=bpy.context.active_object; dome.name="VV_BandCrown"; dome.scale=(0.98,1.12,0.95); dome.rotation_euler=(0.06,0,-0.10)
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
import bmesh as _bm2
_b=_bm2.new(); _b.from_mesh(dome.data)
_bm2.ops.delete(_b,geom=[v for v in _b.verts if v.co.z<1.668],context='VERTS')
_b.to_mesh(dome.data); _b.free()
for p in dome.data.polygons: p.use_smooth=True
if dome.data.uv_layers.active:
    for _l in dome.data.uv_layers.active.data: _l.uv=(_l.uv[0]*1.2,_l.uv[1]*1.2)
add_obj(dome,zmat,'Head')
# knot + tails at left side (+x)
bpy.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=12,radius=0.020,location=(0.092,-0.010,1.694))
knot=bpy.context.active_object; knot.name="VV_BandKnot"; knot.scale=(0.8,1.1,0.9)
bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
add_obj(knot,zmat,'Head')
for i,(dy,rz) in enumerate([(0.0,0.25),(0.028,-0.15)]):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(0.100,dy,1.632))
    tail=bpy.context.active_object; tail.name=f"VV_BandTail{i}"; tail.scale=(0.010,0.020,0.055); tail.rotation_euler=(0,rz,0.12)
    bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
    bev=tail.modifiers.new("bev",'BEVEL'); bev.width=0.006; bev.segments=2
    bpy.context.view_layer.objects.active=tail; bpy.ops.object.modifier_apply(modifier=bev.name)
    add_obj(tail,zmat,'Head')
# eyes: almond white + iris + pupil + sparkle; groomed brows
for side,s in (('l',1),('r',-1)):
    ex=0.034*s
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=16,radius=0.0095,location=(ex,-0.080,1.640))
    eye=bpy.context.active_object; eye.name=f"VV_Eye_{side}"; eye.scale=(1.28,0.48,0.74)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    add_obj(eye,MAT_WHITE,'Head')
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20,ring_count=12,radius=0.0060,location=(ex,-0.0840,1.640))
    iris=bpy.context.active_object; iris.name=f"VV_Iris_{side}"; iris.scale=(1.0,0.45,1.05)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    add_obj(iris,MAT_IRIS,'Head')
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=10,radius=0.0024,location=(ex,-0.0858,1.640))
    pupil=bpy.context.active_object; pupil.name=f"VV_Pupil_{side}"; pupil.scale=(1.0,0.4,1.0)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    add_obj(pupil,MAT_PUPIL,'Head')
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10,ring_count=8,radius=0.0012,location=(ex-0.002*s,-0.0875,1.6430))
    spark=bpy.context.active_object; spark.name=f"VV_Spark_{side}"
    add_obj(spark,MAT_WHITE,'Head')

    bpy.ops.mesh.primitive_uv_sphere_add(segments=20,ring_count=10,radius=0.010,location=(ex,-0.081,1.6470))
    lid=bpy.context.active_object; lid.name=f"VV_Lid_{side}"; lid.scale=(1.15,0.45,0.34)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    add_obj(lid,MAT_SKIN,'Head')
    # brow: tapered capsule (scaled sphere), arched
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20,ring_count=10,radius=0.0085,location=(ex,-0.079,1.660))
    brow=bpy.context.active_object; brow.name=f"VV_Brow_{side}"; brow.scale=(1.65,0.55,0.50); brow.rotation_euler=(0,0,0.10*s)
    bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
    add_obj(brow,MAT_DARK,'Head')
# toes: 5 capsules per foot
for side,s in (('l',1),('r',-1)):
    cx=0.210*s
    for i,(off,length,rad) in enumerate([]):  # toe capsules removed: beads; foot geometry+grooves instead
        # big toe on inner side
        ox=off*s if s>0 else -off*s
        # inner = toward centre: for +x foot inner is -x
        ox = -off if s>0 else off
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=10,radius=rad,location=(cx+ox*0.82,-0.162-length*0.18,0.020))
        toe=bpy.context.active_object; toe.name=f"VV_Toe_{side}{i}"; toe.scale=(1.05,length/(2*rad),0.95)
        bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
        add_obj(toe,MAT_SKIN,f'ball_{side}')
print("accessories",[o.name for o in accessories])

bpy.ops.object.select_all(action='DESELECT')
mesh.select_set(True); arm.select_set(True)
for _o in accessories: _o.select_set(True)
bpy.context.view_layer.objects.active=arm
bpy.ops.export_scene.gltf(filepath=f"{ROOT}/art/Veeran_free.glb",export_format='GLB',use_selection=True,export_animations=True,export_animation_mode='NLA_TRACKS',export_apply=False,export_yup=True)
print("EXPORTED",os.path.getsize(f"{ROOT}/art/Veeran_free.glb"))
bpy.ops.wm.save_as_mainfile(filepath=f"{ROOT}/art/veeran-free.blend")

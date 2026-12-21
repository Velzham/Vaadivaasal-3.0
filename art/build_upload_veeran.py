import bpy, math, os
import numpy as np
from mathutils import Vector, Matrix

ROOT="/Volumes/ViKiSSD/VELAPPS/VaadiVaasal-3.0"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=f"{ROOT}/art/veeran-upload-source.glb")
mesh=[o for o in bpy.context.scene.objects if o.type=='MESH'][0]
mesh.name="SuperHero_Male"; mesh.data.name="SuperHero_Male"
# scale to 1.78m, feet at 0
mesh.scale=(1.797,1.797,1.797); mesh.location.z=0.89; 
bpy.context.view_layer.objects.active=mesh; mesh.select_set(True)
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
for v in mesh.data.vertices: v.co.x*=-1; v.co.y*=-1  # face -Y like rig (vertex-level, parent-proof)
mesh.data.update()
print("bounds",mesh.dimensions[:], "verts",len(mesh.data.vertices))
for v in mesh.data.vertices:
    p=v.co
    if (abs(p.x)>0.145 and 0.98<p.z<1.44) or (abs(p.x)>0.225 and 0.60<p.z<1.44):
        t=max(0.0,min(1.0,(abs(p.x)-0.17)/0.06)); t=t*t*(3-2*t)
        ang=math.radians(81)*t*(1 if p.x>0 else -1)
        sx=math.copysign(0.17,p.x); dx,dz=p.x-sx,p.z-1.40
        ca,sa=math.cos(ang),math.sin(ang)
        p.x=sx+dx*ca-dz*sa; p.z=1.40+dx*sa+dz*ca
mesh.data.update()
# collapse armpit sheet toward arm segment
for v in mesh.data.vertices:
    p=v.co
    if 0.19<abs(p.x)<0.52 and 0.95<p.z<1.375:
        p.z=p.z+(1.40-p.z)*0.72; p.y*=0.35
mesh.data.update()
# cut fused hand-to-hip webbing: delete faces with long edges created by arm raise
import bmesh as _bmw
_bw=_bmw.new(); _bw.from_mesh(mesh.data)
_long=[f for f in _bw.faces if any((e.verts[0].co-e.verts[1].co).length>0.045 for e in f.edges)]
print("webbing faces cut",len(_long))
_bmw.ops.delete(_bw,geom=_long,context='FACES')
_bw.to_mesh(mesh.data); _bw.free(); mesh.data.update()
# decimate to ~20k tris
mod=mesh.modifiers.new("dec","DECIMATE"); mod.ratio=1.0; mod.use_collapse_triangulate=True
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
# gentle smoothing only: face + hands (appeal, no melt); anatomy already clean
# no laplacian: seam-duplicated verts tear; original anatomy clean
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
skin=((r>g+0.08)&(g>b)&(r>0.22)&(r-b>0.06)).astype(np.float32)
lum=(px[...,:3]@[0.299,0.587,0.114])
target=np.stack([lum*1.06+0.020,lum*0.78+0.010,lum*0.58],axis=-1)
px[...,:3]=px[...,:3]*(1-skin[...,None]*0.55)+np.clip(target,0,1)*(skin[...,None]*0.55)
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
    if 1.575<v.z<1.625 and v.y<-0.052 and 0.028<abs(v.x)<0.072:
        return (0.62,0.34,0.24)
    return None
paint_soft(None,cheeks,6,0.35)
def moustache(v):
    if 1.558<v.z<1.592 and v.y<-0.048 and 0.004<abs(v.x)<0.058:
        return (0.045,0.035,0.03)
    return None
paint_soft(None,moustache,3,0.8)
def finger_grooves(v):
    # dark grooves between fingers on hand front/back
    if abs(v.x)>0.720 and 1.34<v.z<1.50:
        s=1 if v.x>0 else -1
        rel=(abs(v.x)-0.800)
        for g in (-0.027,-0.009,0.009,0.027):
            if abs(rel-g)<0.0035: return (0.16,0.09,0.06)
    return None
paint_soft(None,finger_grooves,2,0.7)
def toe_grooves(v):
    if v.z<0.07 and v.y<-0.085 and abs(v.x)>0.04:
        cx=math.copysign(0.120,v.x)
        for g in (-0.030,-0.010,0.010,0.030):
            if abs((v.x-cx)-g)<0.009: return (0.18,0.10,0.07)
    return None
paint_soft(None,toe_grooves,2,0.7)
def forehead(v):
    if 1.655<v.z<1.705 and v.y<-0.045 and abs(v.x)<0.052: return (0.52,0.33,0.22)
    return None
paint_soft(None,forehead,4,0.45)
def eyewhite(v):
    if 1.628<v.z<1.648 and v.y<-0.052 and 0.020<abs(v.x)<0.048: return (0.78,0.72,0.64)
    return None
paint_soft(None,eyewhite,2,0.55)
def iris(v):
    if 1.632<v.z<1.645 and v.y<-0.055 and 0.028<abs(v.x)<0.042: return (0.08,0.05,0.035)
    return None
paint_soft(None,iris,2,0.8)
img.pixels[:]=px.reshape(-1).tolist(); img.update()
img.filepath_raw=f"{ROOT}/art/veeran_upload_albedo.png"; img.file_format='PNG'; img.save()

# subtle normal map from albedo luminance
lum_img=(px[...,:3]@[0.299,0.587,0.114])
gx=(np.roll(lum_img,-1,1)-np.roll(lum_img,1,1))*1.6
gy=(np.roll(lum_img,-1,0)-np.roll(lum_img,1,0))*1.6
nz=np.ones_like(gx)
inv=1.0/np.sqrt(gx*gx+gy*gy+nz*nz)
npx=np.stack([(-gx*inv*0.5+0.5),(-gy*inv*0.5+0.5),(nz*inv*0.5+0.5),np.ones_like(gx)],axis=-1).astype(np.float32)
nimg=bpy.data.images.new("veeran_normal",W,H)
nimg.pixels[:]=npx.reshape(-1).tolist(); nimg.update()
nimg.filepath_raw=f"{ROOT}/art/veeran_upload_normal.png"; nimg.file_format='PNG'; nimg.save()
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
bone('neck_01',(0,0,1.40),(0,0,1.50),'spine_03')
bone('Head',(0,0,1.50),(0,0,1.74),'neck_01')
for side,s in (('l',1),('r',-1)):
    bone(f'clavicle_{side}',(0.03*s,0,1.38),(0.170*s,0,1.40),'spine_03')
    bone(f'upperarm_{side}',(0.170*s,0,1.42),(0.440*s,-0.01,1.42),f'clavicle_{side}')
    bone(f'lowerarm_{side}',(0.440*s,-0.01,1.42),(0.680*s,-0.02,1.42),f'upperarm_{side}')
    bone(f'hand_{side}',(0.680*s,-0.02,1.42),(0.800*s,-0.03,1.42),f'lowerarm_{side}')
    for i,fname in enumerate(['index','middle','pinky','ring']):
        fx=(0.800+ (i-1.5)*0.016)*s
        prev=f'hand_{side}'
        for j in range(1,5):
            nm=f'{fname}_0{j}_{side}' if j<4 else f'{fname}_04_leaf_{side}'
            z0=1.42
            bone(nm,(fx+(j-1)*0.032*s,-0.03,z0),(fx+j*0.032*s,-0.03,z0),prev); prev=nm
    prev=f'hand_{side}'
    for j in range(1,5):
        nm=f'thumb_0{j}_{side}' if j<4 else f'thumb_04_leaf_{side}'
        bone(nm,((0.700+(j-1)*0.03)*s,-0.055-(j-1)*0.02,1.42),((0.730+(j-1)*0.03)*s,-0.075-(j-1)*0.02,1.42),prev); prev=nm
    bone(f'thigh_{side}',(0.09*s,0,0.92),(0.110*s,-0.01,0.50),'pelvis')
    bone(f'calf_{side}',(0.110*s,-0.01,0.50),(0.120*s,0.02,0.11),f'thigh_{side}')
    bone(f'foot_{side}',(0.120*s,0.02,0.11),(0.120*s,-0.10,0.03),f'calf_{side}')
    bone(f'ball_{side}',(0.120*s,-0.10,0.03),(0.120*s,-0.17,0.02),f'foot_{side}')
    bone(f'ball_leaf_{side}',(0.120*s,-0.17,0.02),(0.120*s,-0.21,0.02),f'ball_{side}')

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
    elif abs(p.x)>0.165 and p.z>1.22:
        s='l' if p.x>0 else 'r'; pool=[f'clavicle_{s}',f'upperarm_{s}',f'lowerarm_{s}',f'hand_{s}']+(['spine_03'] if p.z>1.28 else [])
    elif p.z<0.98 and abs(p.x)>0.035:
        s='l' if p.x>0 else 'r'; pool=[f'thigh_{s}',f'calf_{s}',f'foot_{s}',f'ball_{s}','pelvis']
    else:
        pool=['pelvis','spine_01','spine_02','spine_03','neck_01']+(['clavicle_l','clavicle_r'] if p.z>1.30 else [])+(['thigh_l','thigh_r'] if p.z<1.02 else [])
    ds=sorted(((seg_dist(p,B[n][0],B[n][1]),n) for n in pool))[:4]
    ws=[1.0/max(d,0.025)**3 for d,_ in ds]; tot=sum(ws)
    for (d,n),w in zip(ds,ws):
        if w/tot>0.03: groups[n].add([v.index],w/tot,'REPLACE')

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
    if p.z>1.29 and abs(p.x)<0.185:
        cap(f'upperarm_{s}',0.12,'spine_03'); cap(f'clavicle_{s}',0.45,'spine_03')
    if p.z>1.35 and abs(p.x)<0.235 and abs(p.y)<0.07:
        cap(f'upperarm_{s}',0.22,'spine_03')
    if p.z<0.16 and abs(p.x)>0.04:
        cap(f'ball_{s}',0.35,f'foot_{s}'); cap(f'calf_{s}',0.25,f'foot_{s}')
    if p.z>1.50:
        cap('neck_01',0.35,'Head')
    if p.z>0.72:
        cap(f'thigh_{s}',0.35,'pelvis')
    if p.z>0.85:
        cap(f'thigh_{s}',0.15,'pelvis')
    if abs(p.x)>0.20 and p.z>1.22:
        cap(f'clavicle_{s}',0.20,f'upperarm_{s}')
# weight diffusion across adjacency (+ coincident seam verts) to heal pool-boundary tears
from collections import defaultdict
adj=[set() for _ in mesh.data.vertices]
for e in mesh.data.edges:
    a,b=e.vertices; adj[a].add(b); adj[b].add(a)
posmap=defaultdict(list)
for v in mesh.data.vertices: posmap[tuple(round(c,4) for c in v.co)].append(v.index)
for idxs in posmap.values():
    for i in idxs:
        for j in idxs:
            if i!=j: adj[i].add(j)
gnames=[g.name for g in mesh.vertex_groups]
W=[]
for v in mesh.data.vertices:
    W.append({gnames[g.group]:g.weight for g in v.groups if g.weight>0.001})
for _ in range(20):
    NW=[]
    for i,w in enumerate(W):
        acc=dict(w); tot=1.0
        for j in adj[i]:
            tot+=0.55
            for k,val in W[j].items(): acc[k]=acc.get(k,0)+0.55*val
        NW.append({k:val/tot for k,val in acc.items() if val/tot>0.004})
    W=NW
for v in mesh.data.vertices:
    top=sorted(W[v.index].items(),key=lambda kv:-kv[1])[:4]
    tot=sum(val for _,val in top)
    for name in gnames:
        try: groups[name].remove([v.index])
        except Exception: pass
    for name,val in top: groups[name].add([v.index],val/tot,'REPLACE')
print("weights diffused")
# renormalize-ish: limit total influences
bpy.context.view_layer.objects.active=mesh; mesh.select_set(True)
try: bpy.ops.object.vertex_group_limit_total(limit=4)
except Exception as e: print('limit total',e)
try: bpy.ops.object.vertex_group_normalize_all(lock_active=False)
except Exception as e: print('normalize',e)
mesh.select_set(False)

mod=mesh.modifiers.new("Armature",'ARMATURE'); mod.object=arm
mesh.parent=arm

# --- retarget actions: delta-rotation bake (rest poses differ: old T-pose, new A-pose) ---
bpy.ops.object.select_all(action='DESELECT')
arm.select_set(True); bpy.context.view_layer.objects.active=arm
if not arm.animation_data: arm.animation_data_create()
if not old_arm.animation_data: old_arm.animation_data_create()
old_rest={n:old_arm.matrix_world @ old_arm.data.bones[n].matrix_local for n in old_arm.data.bones.keys()}
new_rest={n:arm.matrix_world @ arm.data.bones[n].matrix_local for n in arm.data.bones.keys()}
order=[]
def visit(n):
    order.append(n)
    for c in arm.data.bones[n].children: visit(c.name)
for b in arm.data.bones:
    if b.parent is None: visit(b.name)
baked=[]
for act in old_actions: act.name='old_'+act.name
for act in old_actions:
    old_arm.animation_data.action=act
    try:
        if act.slots: old_arm.animation_data.action_slot=act.slots[0]
    except Exception as e: print("slot",e)
    f0,f1=int(act.frame_range[0]),int(act.frame_range[1])
    newact=bpy.data.actions.new(act.name[4:])
    arm.animation_data.action=newact
    try:
        if newact.slots: arm.animation_data.action_slot=newact.slots[0]
    except Exception: pass
    for f in range(f0,f1+1):
        bpy.context.scene.frame_set(f); bpy.context.view_layer.update()
        desired={}
        for n in order:
            if n not in old_arm.pose.bones:
                desired[n]=new_rest[n].copy(); continue
            old_pose=old_arm.matrix_world @ old_arm.pose.bones[n].matrix
            def rot_only(m):
                r=m.to_3x3()
                for i in range(3): r[i]=r[i].normalized()
                return r
            delta=(rot_only(old_pose) @ rot_only(old_rest[n]).inverted()).to_4x4()
            parent=arm.data.bones[n].parent
            if parent is None:
                head=new_rest[n].translation + (old_pose.translation-old_rest[n].translation)
            else:
                head=desired[parent.name] @ (new_rest[parent.name].inverted() @ new_rest[n].translation)
            rot=(delta.to_3x3() @ rot_only(new_rest[n])).to_4x4()
            desired[n]=Matrix.Translation(head) @ rot
        for n in order:
            pb=arm.pose.bones[n]; parent=arm.data.bones[n].parent
            if parent is None:
                rest_local=new_rest[n]; parent_world=Matrix.Identity(4)
            else:
                rest_local=new_rest[parent.name].inverted() @ new_rest[n]
                parent_world=desired[parent.name]
            basis=rest_local.inverted() @ parent_world.inverted() @ desired[n]
            loc,quat,scale=basis.decompose()
            pb.rotation_mode='QUATERNION'; pb.location=loc; pb.rotation_quaternion=quat; pb.scale=(1,1,1)
            pb.keyframe_insert('location',frame=f); pb.keyframe_insert('rotation_quaternion',frame=f)
    baked.append(newact); print("baked",act.name,f0,f1)
print("final actions",[a.name for a in bpy.data.actions])
arm.animation_data.action=None
for act in baked:
    tr=arm.animation_data.nla_tracks.new(); tr.name=act.name
    st=tr.strips.new(act.name,int(act.frame_range[0]),act)

# remove old armature + old actions duplicates handling: rename old first
old_arm.animation_data.action=None
bpy.data.objects.remove(old_arm,do_unlink=True)
# actions now: baked have original names? old actions may have forced .001; report
print("final actions",[a.name for a in bpy.data.actions])


# clear pose + mute NLA so GLB bind/rest pose is clean A-pose
arm.animation_data.action=None
for tr in arm.animation_data.nla_tracks: tr.mute=True
for pb in arm.pose.bones:
    pb.rotation_mode='QUATERNION'; pb.rotation_quaternion=(1,0,0,0); pb.location=(0,0,0); pb.scale=(1,1,1)
bpy.context.view_layer.update()

accessories=[]
for o in list(bpy.data.objects):
    if o not in (mesh,arm): bpy.data.objects.remove(o,do_unlink=True)
bpy.ops.object.select_all(action='DESELECT')
mesh.select_set(True); arm.select_set(True)
for _o in accessories: _o.select_set(True)
bpy.context.view_layer.objects.active=arm
bpy.ops.export_scene.gltf(filepath=f"{ROOT}/art/Veeran_upload.glb",export_format='GLB',use_selection=True,export_animations=True,export_animation_mode='NLA_TRACKS',export_apply=False,export_yup=True)
print("EXPORTED",os.path.getsize(f"{ROOT}/art/Veeran_upload.glb"))
bpy.ops.wm.save_as_mainfile(filepath=f"{ROOT}/art/veeran-upload.blend")

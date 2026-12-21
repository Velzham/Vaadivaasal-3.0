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
mod=mesh.modifiers.new("dec","DECIMATE"); mod.ratio=0.15; mod.use_collapse_triangulate=True
bpy.ops.object.modifier_apply(modifier=mod.name)
print("decimated",len(mesh.data.vertices),len(mesh.data.polygons))
for p in mesh.data.polygons: p.use_smooth=True
try:
 bpy.context.view_layer.objects.active=mesh; bpy.ops.object.shade_auto_smooth(angle=0.6)
except Exception as e: print('autosmooth',e)

# --- texture: 1K painterly + zebra headband + eye darken via UV mask ---
mat=mesh.data.materials[0]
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
# painterly soften: 3x3 blur blend + gentle warm/saturation
blur=(np.roll(px,1,0)+np.roll(px,-1,0)+np.roll(px,1,1)+np.roll(px,-1,1)+px)/5.0
px=px*0.55+blur*0.45
lum=(px[...,:3]@[0.299,0.587,0.114])[...,None]
px[...,:3]=np.clip(lum+(px[...,:3]-lum)*0.94,0,1)
px[...,0]=np.clip(px[...,0]*1.03,0,1); px[...,2]=np.clip(px[...,2]*0.97,0,1)
# UV masks from loop vertices
uvlayer=mesh.data.uv_layers.active.data
verts=mesh.data.vertices
def paint_mask(pred,color_fn,radius=2):
    count=0
    for loop in mesh.data.loops:
        v=verts[loop.vertex_index].co
        c=color_fn(v)
        if c is None: continue
        u,vv=uvlayer[loop.index].uv
        cx,cy=int(u*(W-1)),int(vv*(H-1))
        for dy in range(-radius,radius+1):
            for dx in range(-radius,radius+1):
                x,y=(cx+dx)%W,(cy+dy)%H
                px[y,x,:3]=c; count+=1
    print("painted",count)
def zebra(v):
    if v.z<1.635: return None
    ang=math.atan2(v.y,v.x)
    s=math.sin(ang*7.0+v.z*22.0)
    return (0.92,0.88,0.78) if s>0 else (0.05,0.045,0.04)
# zebra via accessory band below (UV paint muddled)
def eyes(v):
    # front is -Y; eye band
    if not (1.632<v.z<1.652 and v.y<-0.088 and 0.025<abs(v.x)<0.065): return None
    return (0.08,0.045,0.03)
paint_mask(None,eyes,1)
img.pixels[:]=px.reshape(-1).tolist(); img.update()
img.filepath_raw=f"{ROOT}/art/veeran_free_albedo.png"; img.file_format='PNG'; img.save()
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
    bone(f'clavicle_{side}',(0.03*s,0,1.40),(0.165*s,0,1.415),'spine_03')
    bone(f'upperarm_{side}',(0.165*s,0,1.415),(0.275*s,-0.01,1.13),f'clavicle_{side}')
    bone(f'lowerarm_{side}',(0.275*s,-0.01,1.13),(0.345*s,-0.02,0.86),f'upperarm_{side}')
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
    bone(f'thigh_{side}',(0.09*s,0,0.90),(0.105*s,-0.01,0.48),'pelvis')
    bone(f'calf_{side}',(0.105*s,-0.01,0.48),(0.115*s,0.01,0.10),f'thigh_{side}')
    bone(f'foot_{side}',(0.115*s,0.01,0.10),(0.115*s,-0.13,0.03),f'calf_{side}')
    bone(f'ball_{side}',(0.115*s,-0.13,0.03),(0.115*s,-0.20,0.02),f'foot_{side}')
    bone(f'ball_leaf_{side}',(0.115*s,-0.20,0.02),(0.115*s,-0.24,0.02),f'ball_{side}')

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
    ds=sorted(((seg_dist(p,B[n][0],B[n][1]),n) for n in pool))[:3]
    ws=[1.0/max(d,0.012)**4 for d,_ in ds]; tot=sum(ws)
    for (d,n),w in zip(ds,ws):
        if w/tot>0.02: groups[n].add([v.index],w/tot,'REPLACE')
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

# zebra headband: torus band weighted to Head, procedural stripe texture
bpy.ops.mesh.primitive_torus_add(major_radius=0.084,minor_radius=0.026,major_segments=40,minor_segments=12,location=(0,0.012,1.712),rotation=(math.radians(10),0,math.radians(-10)))
band=bpy.context.active_object; band.name="VV_Bandana"; band.data.name="VV_Bandana"; band.scale=(1.0,1.16,0.80)
bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
zimg=bpy.data.images.new("zebra",256,64)
zp=np.zeros((64,256,4),dtype=np.float32)
for yy in range(64):
    for xx in range(256):
        zp[yy,xx]=[0.93,0.89,0.79,1] if math.sin((xx+yy*1.7)/256*math.pi*10)>0 else [0.06,0.05,0.045,1]
zimg.pixels[:]=zp.reshape(-1).tolist(); zimg.update()
zmat=bpy.data.materials.new("ZebraBand"); zmat.use_nodes=True
zb=[n for n in zmat.node_tree.nodes if n.type=='BSDF_PRINCIPLED'][0]; zb.inputs['Roughness'].default_value=0.85; zb.inputs['Metallic'].default_value=0
zt=zmat.node_tree.nodes.new('ShaderNodeTexImage'); zt.image=zimg
zmat.node_tree.links.new(zt.outputs['Color'],zb.inputs['Base Color'])
band.data.materials.append(zmat)
bg=band.vertex_groups.new(name='Head'); bg.add(list(range(len(band.data.vertices))),1.0,'REPLACE')
bm=band.modifiers.new("Armature",'ARMATURE'); bm.object=arm; band.parent=arm

bpy.ops.object.select_all(action='DESELECT')
mesh.select_set(True); band.select_set(True); arm.select_set(True)
bpy.context.view_layer.objects.active=arm
bpy.ops.export_scene.gltf(filepath=f"{ROOT}/art/Veeran_free.glb",export_format='GLB',use_selection=True,export_animations=True,export_animation_mode='NLA_TRACKS',export_apply=False,export_yup=True)
print("EXPORTED",os.path.getsize(f"{ROOT}/art/Veeran_free.glb"))
bpy.ops.wm.save_as_mainfile(filepath=f"{ROOT}/art/veeran-free.blend")

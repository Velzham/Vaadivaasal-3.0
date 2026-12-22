# Pose lab. Blender headless. Model axes are glTF: +Y up, +Z forward, +X left.
import bpy,sys,math,json,os
import numpy as np
from mathutils import Matrix,Vector,Quaternion
C=Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1)))   # glTF -> Blender
def V(x,y,z): return Vector((x,-z,y))
def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    arm=next(o for o in bpy.data.objects if o.type=='ARMATURE')
    for t in list(arm.animation_data.nla_tracks) if arm.animation_data else []: t.mute=True
    if arm.animation_data: arm.animation_data.action=None
    reset(arm); return arm
def reset(arm):
    for b in arm.pose.bones: b.matrix_basis=Matrix()
    bpy.context.view_layer.update()
def rot(arm,name,axis,deg):
    """Rotate a bone about a model-space axis through its head. Children follow."""
    b=arm.pose.bones[name]; m=b.matrix.copy(); h=m.to_translation()
    R=Matrix.Translation(h)@Matrix.Rotation(math.radians(deg),4,V(*axis))@Matrix.Translation(-h)
    b.matrix=R@m; bpy.context.view_layer.update()
def move(arm,name,d):
    b=arm.pose.bones[name]; b.matrix=Matrix.Translation(V(*d))@b.matrix; bpy.context.view_layer.update()
def head(arm,n):
    h=arm.pose.bones[n].head; return np.array((h.x,h.z,-h.y))
def coords(o):
    dg=bpy.context.evaluated_depsgraph_get(); e=o.evaluated_get(dg); m=e.data
    a=np.empty(len(m.vertices)*3,np.float32); m.vertices.foreach_get('co',a); a=a.reshape(-1,3)
    M=np.array(e.matrix_world); a=a@M[:3,:3].T+M[:3,3]
    return np.stack((a[:,0],a[:,2],-a[:,1]),1)
def tris(o):
    m=o.data; m.calc_loop_triangles(); t=np.empty(len(m.loop_triangles)*3,np.int32); m.loop_triangles.foreach_get('vertices',t); return t.reshape(-1,3)
def weights(o,arm):
    names=[g.name for g in o.vertex_groups]; W=np.zeros((len(o.data.vertices),len(names)),np.float32)
    for v in o.data.vertices:
        for g in v.groups: W[v.index,g.group]=g.weight
    return names,W
def quality(r,p,t):
    """Per triangle: area ratio, worst edge ratio both ways."""
    def ed(x): return np.stack([np.linalg.norm(x[t[:,i]]-x[t[:,(i+1)%3]],axis=1) for i in range(3)],1)
    def ar(x): return np.linalg.norm(np.cross(x[t[:,1]]-x[t[:,0]],x[t[:,2]]-x[t[:,0]]),axis=1)
    e=ed(p)/np.maximum(ed(r),1e-6); a=ar(p)/np.maximum(ar(r),1e-10); return a,e.max(1),e.min(1)
def setup_render(w=900,h=700):
    s=bpy.context.scene; s.render.engine='BLENDER_WORKBENCH'; s.render.resolution_x=w; s.render.resolution_y=h
    sh=s.display.shading; sh.light='STUDIO'; sh.color_type='VERTEX'; sh.show_cavity=True; sh.show_shadows=False
    s.display.render_aa='8'; s.render.film_transparent=False
    if not s.world: s.world=bpy.data.worlds.new('w')
    cam=bpy.data.objects.new('cam',bpy.data.cameras.new('cam')); s.collection.objects.link(cam); s.camera=cam; cam.data.type='ORTHO'; return cam
def shot(cam,path,frm,at,scale):
    cam.location=V(*at)+V(*frm)*6; d=(V(*at)-cam.location); cam.rotation_euler=d.to_track_quat('-Z','Y').to_euler(); cam.data.ortho_scale=scale
    bpy.context.scene.render.filepath=path; bpy.ops.render.render(write_still=True)
def colour(o,c):
    a=o.data.color_attributes.get('lab') or o.data.color_attributes.new('lab','FLOAT_COLOR','POINT')
    a.data.foreach_set('color',np.concatenate((c,np.ones((len(c),1))),1).astype(np.float32).ravel()); o.data.color_attributes.active_color=a
    o.data.color_attributes.render_color_index=list(o.data.color_attributes).index(a)

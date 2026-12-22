import bpy,numpy as np,math,mathutils
bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
from bl_ext.user_default.mpfb.services.humanservice import HumanService
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
h=HumanService.create_human(scale=0.1,mask_helpers=False,detailed_helpers=True,extra_vertex_groups=False)
from bl_ext.user_default.mpfb.services.targetservice import TargetService
TargetService.bake_targets(h)
P=np.load('p1.npy'); h.data.vertices.foreach_set('co',P.ravel()); h.data.update()
rig=HumanService.add_builtin_rig(h,'game_engine')
print('OUT bones',len(rig.data.bones),[b.name for b in rig.data.bones])
bpy.context.view_layer.objects.active=rig; bpy.ops.object.mode_set(mode='POSE')
M=mathutils
def rot(n,axis,deg):
    b=rig.pose.bones[n]; bpy.context.view_layer.update(); m=b.matrix.copy(); R=M.Matrix.Rotation(math.radians(deg),4,axis); L=m.to_translation(); b.matrix=M.Matrix.Translation(L)@R@M.Matrix.Translation(-L)@m; bpy.context.view_layer.update()
for s,g in (('_l',1),('_r',-1)):
    rot('upperarm'+s,'Y',g*20); rot('lowerarm'+s,'Y',g*4); rot('thigh'+s,'Y',-g*6); rot('foot'+s,'Y',g*6)
bpy.ops.object.mode_set(mode='OBJECT')
dg=bpy.context.evaluated_depsgraph_get(); e=h.evaluated_get(dg); m=e.to_mesh(); c=np.empty(len(m.vertices)*3); m.vertices.foreach_get('co',c); c=c.reshape(-1,3)
print('OUT',len(c),h.matrix_world.translation[:], [v.name for v in h.vertex_groups if 'eye' in v.name or 'scalp' in v.name])
B=np.load('base.npz')['isbody']; drop_=c[B][:,2].min(); c[:,2]-=drop_; np.save('p2.npy',c)
bpy.context.view_layer.update()
wn=[v.name for v in h.vertex_groups]; W=np.zeros((len(h.data.vertices),len(rig.data.bones)),np.float32); bi={b.name:i for i,b in enumerate(rig.data.bones)}
for q in h.data.vertices:
    for x in q.groups:
        n=wn[x.group]
        if n in bi: W[q.index,bi[n]]=x.weight
mz=P[B][:,2].min()*0
np.savez('rigw.npz',W=W,names=[b.name for b in rig.data.bones],par=[b.parent.name if b.parent else '' for b in rig.data.bones],head=np.array([rig.matrix_world@b.head for b in rig.pose.bones]),tail=np.array([rig.matrix_world@b.tail for b in rig.pose.bones]),drop=drop_)
np.savez('rig.npz',names=[b.name for b in rig.data.bones],head=np.array([rig.matrix_world@b.head_local for b in rig.data.bones]),tail=np.array([rig.matrix_world@b.tail_local for b in rig.data.bones]))
vg={}
for v in h.vertex_groups:
    if 'eye' in v.name: vg[v.name]=np.array([q.index for q in h.data.vertices if any(x.group==v.index for x in q.groups)])
np.savez('eyeg.npz',**vg)

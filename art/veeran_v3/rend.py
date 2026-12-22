import bpy,sys,numpy as np,mathutils
# rend.py verts.npy prefix : grey ortho views at fixed scale
a=sys.argv[sys.argv.index('--')+1:]
d=np.load('base.npz'); P=np.load(a[0]); F=d['faces']; B=d['isbody']
F=[[int(i) for i in f if i>=0] for f in F if B[f[0]]]
bpy.ops.wm.read_factory_settings(use_empty=True)
me=bpy.data.meshes.new('m'); me.from_pydata(P.tolist(),[],F); o=bpy.data.objects.new('m',me); sc=bpy.context.scene; sc.collection.objects.link(o)
for p in me.polygons:p.use_smooth=True
sc.render.engine='BLENDER_WORKBENCH'; sh=sc.display.shading; sh.light='STUDIO'; sh.color_type='SINGLE'; sh.show_cavity=True; sc.view_settings.view_transform='Standard'
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.type='ORTHO'
V=mathutils.Vector; hz=float(P[B][:,2].max())
def shot(n,dr,c,s,w,h,wire=False):
    dr=V(dr).normalized(); cam.location=V(c)+dr*5; cam.rotation_euler=(-dr).to_track_quat('-Z','Y').to_euler(); cam.data.ortho_scale=s; sc.render.resolution_x=w; sc.render.resolution_y=h; sc.render.filepath=f'{a[1]}_{n}.png'; bpy.ops.render.render(write_still=True)
hc=(0,-.1,hz-.13)
shot('hf',(0,-1,0),hc,.32,900,900); shot('hs',(1,0,0),hc,.32,900,900)
if len(a)<3: shot('F',(0,-1,0),(0,0,.9),1.9,700,1000); shot('S',(1,0,0),(0,0,.9),1.9,500,1000); shot('B',(0,1,0),(0,0,.9),1.9,700,1000)
print('HZ',hz)

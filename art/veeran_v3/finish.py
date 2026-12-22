import bpy,sys,math
from mathutils import Vector as V
import os; W=os.getcwd()+'/'
bpy.ops.wm.open_mainfile(filepath=W+'stage.blend')
def mat(n,img,rough,spec=.3):
    m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; b=next(x for x in nt.nodes if x.type=='BSDF_PRINCIPLED'); t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(W+img); nt.links.new(t.outputs[0],b.inputs['Base Color']); b.inputs['Roughness'].default_value=rough; b.inputs['Specular IOR Level'].default_value=spec; m.use_backface_culling=False; return m
ms={'Body':mat('Skin','t_body.png',.62),'Eyes':mat('Eye','t_eye.png',.18,.5),'Hair':mat('Hair','t_hair.png',.55),'Brows':None,'Headband':mat('Cloth','t_band.png',.85,.1)}; ms['Knot']=ms['Headband']; ms['Brows']=ms['Hair']
for n,m in ms.items(): o=bpy.data.objects[n]; o.data.materials.clear(); o.data.materials.append(m)
bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.gltf(filepath=W+'veeran_v3.glb',export_format='GLB',use_selection=True,export_yup=True,export_image_format='AUTO')
print('OUT exported',os.path.getsize(W+'veeran_v3.glb'))
if '--nor' in sys.argv: sys.exit()
sc=bpy.context.scene; sc.render.engine='BLENDER_EEVEE' if 'BLENDER_EEVEE' in [e.identifier for e in type(sc.render).bl_rna.properties['engine'].enum_items] else sc.render.engine
try: sc.eevee.taa_render_samples=16
except Exception: pass
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.55,.5,.47,1); w.node_tree.nodes['Background'].inputs[1].default_value=.75; sc.view_settings.view_transform='Standard'
def sun(e,r,c):
    l=bpy.data.lights.new('s','SUN'); l.energy=e; l.color=c; l.angle=.1; o=bpy.data.objects.new('s',l); o.rotation_euler=[math.radians(q) for q in r]; sc.collection.objects.link(o)
sun(2.6,(48,0,-38),(1,.94,.84)); sun(.5,(60,0,120),(.7,.8,1))
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.lens=85
def shot(n,d,c,dist,rx,ry):
    d=V(d).normalized(); cam.location=V(c)+d*dist; cam.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler(); sc.render.resolution_x=rx; sc.render.resolution_y=ry; sc.render.filepath=W+f'r_{n}.png'; bpy.ops.render.render(write_still=True)
fc=(0,-.06,1.64)
shot('face',(0,-1,.02),fc,1.02,800,800); shot('faceq',(-.62,-.8,.05),fc,1.02,800,800); shot('faces',(-1,-.02,.0),fc,1.02,800,800); shot('facebk',(.3,1,.1),fc,1.02,800,800)
if '--face' not in sys.argv:
    for n,d in(('f',(0,-1,0)),('s',(-1,0,0)),('b',(0,1,0)),('q',(-.62,-.8,.05))): shot('b'+n,d,(0,0,.9),5.0,600,900)

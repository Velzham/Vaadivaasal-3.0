import bpy,sys,mathutils
a=sys.argv[sys.argv.index('--')+1:];p,n=a[:2]; rot=float(a[2]) if len(a)>2 else 0
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=p)
ms=[o for o in bpy.data.objects if o.type=='MESH']
V=mathutils.Vector; pts=[o.matrix_world@v.co for o in ms for v in o.data.vertices]
lo=[min(q[i] for q in pts) for i in range(3)];hi=[max(q[i] for q in pts) for i in range(3)];c=V([(lo[i]+hi[i])/2 for i in range(3)]);h=hi[2]-lo[2]
print('SIZE',[round(hi[i]-lo[i],3) for i in range(3)],'tris',sum(len(o.data.polygons) for o in ms),[tuple(i.size) for i in bpy.data.images])
sc=bpy.context.scene; sc.render.engine='BLENDER_WORKBENCH'; sh=sc.display.shading; sh.light='FLAT'; sh.color_type='TEXTURE'; sc.view_settings.view_transform='Standard'
w=bpy.data.worlds.new('w'); sc.world=w; w.color=(.095,.185,.4); sh.background_type='WORLD'
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.type='ORTHO'
hd=[q for q in pts if q.z>hi[2]-h*.15]; hc=V((sum(q.x for q in hd)/len(hd),sum(q.y for q in hd)/len(hd),hi[2]-h*.085))
def shot(k,d,ctr,sc_,rx,ry,mode):
    sh.light='FLAT' if mode=='t' else 'STUDIO'; sh.color_type='TEXTURE' if mode=='t' else 'SINGLE'; sh.show_cavity=mode!='t'
    d=V(d).normalized(); cam.location=ctr+d*5; cam.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler(); cam.data.ortho_scale=sc_; sc.render.resolution_x=rx; sc.render.resolution_y=ry; sc.render.filepath=f'out/{n}_{k}{mode}.png'; bpy.ops.render.render(write_still=True)
for m in 'tg':
    for k,d in(('front',(0,-1,0)),('side',(-1,0,0)),('back',(0,1,0)),('q',(-.6,-.8,0))): shot(k,d,c,h*1.06,480,720,m)
    for k,d in(('face',(0,-1,0)),('faceq',(-.6,-.8,0)),('faces',(-1,0,0))): shot(k,d,hc,h*.24,700,700,m)

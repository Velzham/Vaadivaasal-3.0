import sys,os; sys.path.insert(0,os.path.dirname(__file__)); from lab import *
a=sys.argv[sys.argv.index('--')+1:]; arm=load(a[0]); out=a[1]; tag=a[2]; ico=bpy.data.objects.get('Icosphere'); 
if ico: bpy.data.objects.remove(ico)
body=bpy.data.objects['SuperHero_Male']; cam=setup_render(700,700); sh=bpy.context.scene.display.shading; sh.color_type='TEXTURE'
hl=head(arm,'hand_l'); c=(.34,.78,.02)
# joint markers
for n in ['hand_l','index_01_l','index_02_l','index_03_l','index_04_leaf_l','middle_01_l','middle_03_l','pinky_01_l','pinky_03_l','ring_01_l','thumb_01_l','thumb_02_l','thumb_03_l','upperarm_l','lowerarm_l','ball_l','foot_l','ball_leaf_l']:
    bpy.ops.mesh.primitive_uv_sphere_add(radius=.004,location=V(*head(arm,n)))
views=[('h1',(1,0,0),c,.3),('h2',(-1,.0,.2),c,.3),('h3',(0,0,1),c,.3),('h4',(0,-1,.3),c,.3),('s1',(.5,.2,1),(.2,1.36,0),.42),('s2',(1,.3,-.3),(.2,1.36,0),.42),('s3',(-.3,.2,-1),(.2,1.36,0),.42),('f1',(1,.35,.6),(.2,.06,.03),.45)]
for n,f,at,s in views: shot(cam,'%s/%s_%s.png'%(out,tag,n),f,at,s)

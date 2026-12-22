extends SceneTree
# Arena shot, then one still per clip, with the new player in the arena light.
var out:=OS.get_environment("VV_OUT")
func _initialize():run.call_deferred()
func save(n):
	await process_frame
	RenderingServer.force_draw();root.get_texture().get_image().save_png(out+"/"+n+".png")
func run():
	var a=load("res://arena.tscn").instantiate();root.add_child(a)
	for i in 40:await process_frame
	await save("arena")
	a.set_process(false);a.set_physics_process(false)
	for c in a.find_children("*","CanvasLayer",true,false):c.visible=false
	a.bull.visible=false;var o:Vector3=a.veeran.global_position;a.veeran.visible=false
	var m:Node3D=load(PlayerV3.path()).instantiate();a.add_child(m);PlayerV3.dress(m);m.global_position=o
	var sun:DirectionalLight3D=a.find_children("*","DirectionalLight3D",true,false)[0];var l:=sun.global_basis.z;l.y=0;l=l.normalized()
	var cam:=Camera3D.new();root.add_child(cam);cam.fov=26;cam.current=true;var c:=l.rotated(Vector3.UP,.5)
	cam.global_position=o+Vector3(0,1.1,0)+c*4.9;cam.look_at(o+Vector3(0,.95,0))
	var ap:AnimationPlayer=m.find_child("AnimationPlayer",true,false);var yaw:=atan2(c.x,c.z)
	ap.play("Idle")
	for v in [["front",0.0],["side",PI/2],["back",PI],["q",-.75]]:
		m.rotation.y=yaw+v[1]
		for i in 25:await process_frame
		await save("v_"+v[0])
	m.rotation.y=yaw-.8
	for k in ap.get_animation_list():
		ap.play(k)
		for i in int(ap.get_animation(k).length*30*.45)+1:await process_frame
		await save("clip_"+k)
	quit()

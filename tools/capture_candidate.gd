extends SceneTree
# Review stills of a player candidate in the real arena light. It does not change the game.
# SUN=1: head stills in direct sun only.
# GLB=/abs/file.glb [GLB_TURN=/abs/head_turned.glb] VV_OUT=/abs/dir VV_NO_SAVE=1 godot --path . --resolution 1280x960 --fixed-fps 30 -s tools/capture_candidate.gd
var a
var out:=OS.get_environment("VV_OUT")
func _initialize():
	a=load("res://arena.tscn").instantiate();root.add_child(a);run.call_deferred()
func save(n:String):
	await process_frame
	RenderingServer.force_draw();root.get_texture().get_image().save_png("%s/%s.png"%[out,n])
# glTF cannot carry the low shine, so set it here. The game loader must do the same (hair .05, skin .15).
func glb(path:String)->Node3D:
	var doc:=GLTFDocument.new();var st:=GLTFState.new();print("load ",doc.append_from_file(path,st));var n:Node3D=doc.generate_scene(st)
	for q in n.find_children("*","MeshInstance3D",true,false):
		for i in q.mesh.get_surface_count():
			var k:StandardMaterial3D=q.mesh.surface_get_material(i)
			k.metallic_specular={"Hair":.05,"Skin":.15,"SkinHead":.15,"Cloth":.05,"Eye":0.0}.get(k.resource_name,.3)
			if OS.has_environment("PLAIN"):k.metallic_specular=.5
	return n
func run():
	var m:=glb(OS.get_environment("GLB"));var turned:Node3D=glb(OS.get_environment("GLB_TURN")) if OS.has_environment("GLB_TURN") else null
	for i in 40:await process_frame
	var game_cam:=root.get_viewport().get_camera_3d();print("camera ",game_cam.global_position," fov ",game_cam.fov," man ",a.veeran.global_position," scale ",a.veeran.scale)
	await save("arena_current")
	a.add_child(m);m.global_transform=a.veeran.global_transform;a.veeran.visible=false
	await save("arena_new")
	a.set_process(false);a.set_physics_process(false)
	for c in a.find_children("*","CanvasLayer",true,false):c.visible=false
	for c in a.find_children("*","CanvasItem",true,false):c.visible=false
	a.bull.visible=false
	var cam:=Camera3D.new();root.add_child(cam);cam.fov=26;cam.current=true;var o:=m.global_position
	var sun:DirectionalLight3D=a.find_children("*","DirectionalLight3D",true,false)[0];var l:=sun.global_basis.z;l.y=0;m.global_rotation=Vector3(0,atan2(l.x,l.z)-.5,0)
	var f:=m.global_basis.z.normalized();var r:=m.global_basis.x.normalized();var s:=m.global_basis.y.length()
	if OS.has_environment("SUN"): # head stills, every view in direct sun: the camera stays, the model turns
		var c:=Vector3(l.x,0,l.z).normalized().rotated(Vector3.UP,.55)
		for v in [["sun_front",0.0],["sun_side",PI/2],["sun_three_quarter",-.42],["sun_back",PI]]:
			var n:Node3D=turned if v[0]=="sun_three_quarter" and turned else m
			if n==turned:a.add_child(turned)
			m.visible=n==m
			n.global_position=o;n.global_rotation=Vector3(0,atan2(c.x,c.z)+v[1],0)
			cam.global_position=o+Vector3(0,1.67*s,0)+c*1.25*s;cam.look_at(o+Vector3(0,1.665*s,0));await save(v[0])
		print("done");quit();return
	for v in [["front",f],["side",-r],["back",-f],["three_quarter",(f+r*.45).normalized() if turned else (f-r*.75).normalized()]]:
		if v[0]=="three_quarter" and turned:
			a.add_child(turned);turned.global_transform=m.global_transform;m.visible=false
		cam.global_position=o+Vector3(0,1.0*s,0)+v[1]*4.7*s;cam.look_at(o+Vector3(0,.93*s,0));await save(v[0])
	m.visible=true
	if turned:turned.visible=false
	for v in [["face",f],["face_side",-r],["face_back",-f],["face_three_quarter",(f+r*.45).normalized() if turned else (f-r*.75).normalized()]]:
		if v[0]=="face_three_quarter" and turned:
			turned.visible=true;m.visible=false
		cam.global_position=o+Vector3(0,1.67*s,0)+v[1]*1.25*s;cam.look_at(o+Vector3(0,1.665*s,0));await save(v[0])
	print("done");quit()

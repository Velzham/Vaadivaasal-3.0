extends SceneTree
# Review stills of a player candidate in the real arena light. It does not change the game.
# GLB=/abs/file.glb VV_OUT=/abs/dir VV_NO_SAVE=1 godot --path . --resolution 1280x960 --fixed-fps 30 -s tools/capture_candidate.gd
var a
var out:=OS.get_environment("VV_OUT")
func _initialize():
	a=load("res://arena.tscn").instantiate();root.add_child(a);run.call_deferred()
func save(n:String):
	await process_frame
	RenderingServer.force_draw();root.get_texture().get_image().save_png("%s/%s.png"%[out,n])
func run():
	var doc:=GLTFDocument.new();var st:=GLTFState.new();print("load ",doc.append_from_file(OS.get_environment("GLB"),st));var m:Node3D=doc.generate_scene(st)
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
	for v in [["front",f],["side",-r],["back",-f],["three_quarter",(f-r*.75).normalized()]]:
		cam.global_position=o+Vector3(0,1.0*s,0)+v[1]*4.7*s;cam.look_at(o+Vector3(0,.93*s,0));await save(v[0])
	for v in [["face",f],["face_three_quarter",(f-r*.75).normalized()]]:
		cam.global_position=o+Vector3(0,1.67*s,0)+v[1]*1.05*s;cam.look_at(o+Vector3(0,1.655*s,0));await save(v[0])
	print("done");quit()

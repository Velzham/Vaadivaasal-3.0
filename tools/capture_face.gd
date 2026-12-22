extends SceneTree
## Face-only review captures -> /tmp/vv-face/face_*.png (run windowed).
## Loads Veeran.glb via GLTFDocument (headless import cache can be stale),
## applies CharacterSkin, frames head front / three-quarter / profile.
var _ran := false
func _process(_dt: float) -> bool:
	if _ran: return false
	_ran = true
	run_all()
	return false
func shot(name: String) -> void:
	RenderingServer.force_draw(false)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/vv-face/%s.png" % name)
	print("CAPTURED ", name)
func load_glb(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(path), state)
	print("GLB ", path, " err=", err)
	return doc.generate_scene(state)
func run_all() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/vv-face")
	var pal = root.get_node("RevampTheme").tokens
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = pal.color("base").lerp(pal.color("ice"), 0.25)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = pal.color("base")
	env.ambient_light_energy = 0.55
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -55, 0)
	sun.light_color = pal.color("gold").lerp(Color.WHITE, 0.55)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 0.65
	root.add_child(sun)
	var veeran = load_glb("res://rigs/player_rig.glb")
	root.add_child(veeran)
	CharacterSkin.apply_player(veeran)
	var cam := Camera3D.new(); cam.fov = 32.0; root.add_child(cam)
	var head := Vector3(0, 1.685, 0.02)
	cam.look_at_from_position(Vector3(0, 1.70, 0.85), head)
	for i in 25: await process_frame
	await shot("face_front")
	cam.look_at_from_position(Vector3(0.48, 1.72, 0.68), head)
	for i in 12: await process_frame
	await shot("face_three_quarter")
	cam.look_at_from_position(Vector3(0.85, 1.70, 0.06), head)
	for i in 12: await process_frame
	await shot("face_profile")
	# Zoomed smile close-ups (teeth grin + single-moustache verification).
	var mouth := Vector3(0, 1.636, 0.05)
	cam.look_at_from_position(Vector3(0, 1.643, 0.42), mouth)
	for i in 12: await process_frame
	await shot("mouth_front")
	cam.look_at_from_position(Vector3(0.27, 1.653, 0.34), mouth)
	for i in 12: await process_frame
	await shot("mouth_three_quarter")
	cam.look_at_from_position(Vector3(0.42, 1.643, 0.07), mouth)
	for i in 12: await process_frame
	await shot("mouth_profile")
	quit()

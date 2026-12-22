extends SceneTree
## Painterly verification capture: loads GLBs directly via GLTFDocument
## (editor import cache on Katana is stale headless), applies CharacterSkin.
var _ran := false
func _process(_dt: float) -> bool:
	if _ran: return false
	_ran = true
	run_all()
	return false
func shot(name: String) -> void:
	RenderingServer.force_draw(false)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/vv-arena/%s.png" % name)
	print("CAPTURED ", name)
func load_glb(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(path), state)
	print("GLB ", path, " err=", err)
	return doc.generate_scene(state)
func run_all() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/vv-arena")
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
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new(); plane.size = Vector2(30, 30)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = pal.color("dust").lerp(pal.color("base"), 0.35)
	gm.roughness = 0.95
	plane.material = gm
	ground.mesh = plane
	root.add_child(ground)
	var bull = load_glb("res://rigs/bull_rig.glb")
	root.add_child(bull)
	CharacterSkin.apply_bull(bull)
	var veeran = load_glb("res://rigs/player_rig.glb")
	veeran.position = Vector3(1.35, 0, 0.55)
	veeran.rotation.y = deg_to_rad(18.0)
	root.add_child(veeran)
	CharacterSkin.apply_player(veeran)
	var cam := Camera3D.new(); cam.fov = 38.0; root.add_child(cam)
	cam.look_at_from_position(Vector3(2.9, 1.65, 3.6), Vector3(0.35, 0.85, 0.1))
	for i in 25: await process_frame
	await shot("skin_pair")
	cam.look_at_from_position(Vector3(1.05, 1.35, 2.05), Vector3(0.0, 0.95, 0.55))
	for i in 12: await process_frame
	await shot("skin_bull_head")
	cam.look_at_from_position(Vector3(2.15, 1.35, 3.1), Vector3(1.35, 0.95, 0.55))
	for i in 12: await process_frame
	await shot("skin_player")
	cam.look_at_from_position(Vector3(1.85, 1.72, 1.85), Vector3(1.35, 1.55, 0.55))
	for i in 12: await process_frame
	await shot("skin_player_face_close")
	cam.look_at_from_position(Vector3(-2.6, 1.3, 2.6), Vector3(0, 0.8, 0))
	for i in 12: await process_frame
	await shot("skin_bull_body")
	quit()

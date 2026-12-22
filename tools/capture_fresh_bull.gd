extends SceneTree
## Character skin review captures -> /tmp/vv-fresh/fresh_*.png (run windowed).
## Bull + player close-ups in arena-matched sunrise light, posed mid-action.
var _ran := false

func _process(_dt: float) -> bool:
	if _ran:
		return false
	_ran = true
	run_all()
	return false

func shot(name: String) -> void:
	RenderingServer.force_draw(false)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("/tmp/vv-fresh/%s.png" % name)
	print("CAPTURED ", name, " ", img.get_size())

func run_all() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/vv-fresh")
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
	var plane := PlaneMesh.new()
	plane.size = Vector2(30, 30)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = pal.color("dust").lerp(pal.color("base"), 0.35)
	gm.roughness = 0.95
	plane.material = gm
	ground.mesh = plane
	root.add_child(ground)

	var bull = load("res://bull/kangayam_bull_fresh.glb").instantiate()
	root.add_child(bull)
	CharacterSkin.apply_bull(bull)
	var bap: AnimationPlayer = bull.get_node("AnimationPlayer")
	bap.play("idle_alert")
	bap.seek(0.5, true)

	var veeran = load("res://rigs/player_rig.glb").instantiate()
	veeran.position = Vector3(1.35, 0, 0.55)
	veeran.rotation.y = deg_to_rad(18.0)
	root.add_child(veeran)
	CharacterSkin.apply_player(veeran)
	var vap: AnimationPlayer = veeran.find_child("AnimationPlayer", true, false)
	if vap and vap.has_animation("Idle"):
		vap.play("Idle")
		vap.seek(0.4, true)

	var cam := Camera3D.new()
	cam.fov = 38.0
	root.add_child(cam)
	# Pair, three-quarter front (bull head toward camera-left).
	cam.look_at_from_position(Vector3(2.9, 1.65, 3.6), Vector3(0.35, 0.85, 0.1))
	for i in 25:
		await process_frame
	await shot("fresh_pair")
	# Bull head close-up: horns, eyes, garland, muzzle.
	cam.look_at_from_position(Vector3(1.05, 1.35, 2.05), Vector3(0.0, 0.95, 0.55))
	for i in 12:
		await process_frame
	await shot("fresh_bull_head")
	# Player full body.
	cam.look_at_from_position(Vector3(1.75, 1.15, 3.15), Vector3(1.35, 0.92, 0.55))
	for i in 12:
		await process_frame
	await shot("fresh_player")
	# Player face: bandana, eyes, moustache.
	cam.look_at_from_position(Vector3(1.62, 1.78, 1.62), Vector3(1.35, 1.66, 0.55))
	for i in 12:
		await process_frame
	await shot("fresh_player_face")
	# Player face close-up (round 2): bandana cloth, eyes, moustache, scoop.
	cam.fov = 30.0
	cam.look_at_from_position(Vector3(1.52, 1.74, 1.42), Vector3(1.35, 1.66, 0.55))
	for i in 12:
		await process_frame
	await shot("fresh_player_face_close")
	cam.fov = 38.0
	# Bull body side: cape gradient, flank, garland, dust socks.
	cam.look_at_from_position(Vector3(-2.7, 1.20, 0.75), Vector3(0.0, 0.78, 0.0))
	for i in 12:
		await process_frame
	await shot("fresh_bull_body")
	# Player back three-quarter: bandana knot/tails.
	veeran.rotation.y = deg_to_rad(155.0)
	cam.look_at_from_position(Vector3(1.9, 1.5, 2.2), Vector3(1.35, 1.25, 0.55))
	for i in 12:
		await process_frame
	await shot("fresh_player_back")
	veeran.visible=false
	cam.fov=42.0
	for pair in [["fresh_rear","rear",1.1],["fresh_buck","buck",0.65],["fresh_horn_hook","horn_hook_left",0.7],["fresh_stomp","stomp",0.55]]:
		bap.play(pair[1]); bap.seek(pair[2], true)
		cam.look_at_from_position(Vector3(3.2,1.7,3.8), Vector3(0,0.9,0))
		for i in 12: await process_frame
		await shot(pair[0])
	quit(0)

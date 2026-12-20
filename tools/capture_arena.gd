extends SceneTree
## Capture arena north-star views to /tmp/vv-arena/*.png (run windowed).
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
	img.save_png("/tmp/vv-arena/%s.png" % name)
	print("CAPTURED ", name, " ", img.get_size())
func run_all() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/vv-arena")
	var arena = load("res://arena.tscn").instantiate()
	root.add_child(arena)
	for i in 90:
		await process_frame
	await shot("arena_gate")
	# Action zoom: freeze gameplay, place the pair mid-lane, cut to iso cam.
	arena.set_physics_process(false)
	arena.bull.position = Vector3(0.5, 0, 0)
	arena.bull.rotation.y = PI / 2
	arena.bull.visible = true
	arena.veeran.position = Vector3(0.2, 0, 1.1)
	arena.veeran.rotation.y = -PI / 2
	arena.rig.cut(arena.bull.position, arena.veeran.position, Vector3.RIGHT, 5.0)
	for i in 30:
		arena.rig.update(1.0 / 60.0, {"b": arena.bull.position, "p": arena.veeran.position,
			"hv": Vector3.RIGHT, "st": "carry", "caught": true, "air": 0.0, "spd": 4.0, "started": true})
		await process_frame
	await shot("arena_action_zoom")
	# Wide telecast with the pair mid-lane (default shot, no action zoom).
	arena.rig.cut_t = 0.0
	for i in 240:
		arena.rig.update(1.0 / 60.0, {"b": arena.bull.position, "p": arena.veeran.position,
			"hv": Vector3.RIGHT, "st": "stalk", "caught": false, "air": 0.0, "spd": 0.0, "started": true})
		await process_frame
	await shot("arena_telecast_wide")
	quit(0)

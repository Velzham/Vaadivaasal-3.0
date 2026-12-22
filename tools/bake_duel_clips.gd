extends SceneTree
# Bakes the 2.0 warning clips that were never exported into bull/duel_clips.res. The rig is not changed. grounding is left out: the head folds under the chest.
#   They exist only as key poses in VaadiVaasal-2.0 b75bab2 tools/blender/clips_m1c.py. On a copy of its Kangayam_Master.blend:
#   blender -b Kangayam_Master.blend --python tools/blender/clips_m1c.py -- --export-glb /tmp/x/bull20.glb
#   godot --headless --path . --script res://tools/bake_duel_clips.gd -- /tmp/x/bull20.glb
func _initialize():
	var args := OS.get_cmdline_user_args()
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(args[0], state) != OK:
		quit(1)
		return
	var scene := doc.generate_scene(state)
	var ap: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	var sk: Skeleton3D = scene.find_child("Skeleton3D", true, false)
	var lib := AnimationLibrary.new()
	for id in ["pawing", "rooting", "stomp_right"]:
		var src := ap.get_animation(id)
		var out := Animation.new()
		out.length = src.length
		for i in src.get_track_count():
			var kind := src.track_get_type(i)
			if not kind in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D]: continue
			var j := out.add_track(kind)
			out.track_set_path(j, NodePath("Rig/Skeleton3D:" + String(src.track_get_path(i).get_subname(0))))
			for n in src.track_get_key_count(i):
				out.track_insert_key(j, src.track_get_key_time(i, n), src.track_get_key_value(i, n))
		lib.add_animation(id, out)
		if id == "pawing": lib.add_animation("pawing_m", load("res://tools/bake_launch_reversal.gd").mirrored(out, sk))
	lib.set_meta("source", "VaadiVaasal-2.0 b75bab2 clips_m1c.py, glb sha256 " + FileAccess.get_sha256(args[0]))
	print("save ", ResourceSaver.save(lib, "res://bull/duel_clips.res", ResourceSaver.FLAG_COMPRESS), " ", lib.get_animation_list())
	scene.free()
	quit()

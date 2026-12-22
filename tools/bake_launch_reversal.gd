extends SceneTree
# Copies one clip and its root path out of VaadiVaasal-2.0 (branch bull-move-1, commit b75bab2) into bull/launch_reversal.res.
#   git show b75bab2:runtime/bull/kangayam_bull.glb > /tmp/x/bull.glb     (same for runtime/bull/moves.json)
#   godot --headless --path . --script res://tools/bake_launch_reversal.gd -- /tmp/x/bull.glb /tmp/x/moves.json
# Metadata: root = [x, z, yaw] in rig metres at 60 Hz, plants and dust as authored, source = commit and hash.
func _initialize():
	var args := OS.get_cmdline_user_args()
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(args[0], state) != OK:
		quit(1)
		return
	var scene := doc.generate_scene(state)
	var src: Animation = scene.find_children("*", "AnimationPlayer", true, false)[0].get_animation("launch_reversal")
	var move: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1])).launch_reversal
	var k := float(move.duration) / src.length      # stored at half speed, see bull_actor.gd _retime_move()
	var out := Animation.new()
	out.length = float(move.duration)
	for i in src.get_track_count():
		var kind := src.track_get_type(i)
		if kind == Animation.TYPE_SCALE_3D:
			continue
		var j := out.add_track(kind)
		var path := src.track_get_path(i)
		out.track_set_path(j, NodePath("Rig/Skeleton3D:" + String(path.get_subname(0))))
		for n in src.track_get_key_count(i):
			out.track_insert_key(j, src.track_get_key_time(i, n) * k, src.track_get_key_value(i, n))
	var root := PackedVector3Array()
	for r in move.root:
		root.append(Vector3(r[0], r[1], r[2]))
	out.set_meta("root", root)
	out.set_meta("plants", move.plants)
	out.set_meta("dust", move.dust)
	out.set_meta("source", "VaadiVaasal-2.0 b75bab2 runtime/bull/kangayam_bull.glb sha256 " + FileAccess.get_sha256(args[0]))
	print("tracks ", out.get_track_count(), " length ", out.length, " root ", root.size(), " save ", ResourceSaver.save(out, "res://bull/launch_reversal.res", ResourceSaver.FLAG_COMPRESS))
	var sk: Skeleton3D = scene.find_child("Skeleton3D", true, false)
	print("mirror save ", ResourceSaver.save(mirrored(out, sk), "res://bull/launch_reversal_m.res", ResourceSaver.FLAG_COMPRESS))
	scene.free()
	quit()

static func partner(bone: String) -> String:
	for pair in [["fN", "fF"], ["hN", "hF"], ["_L", "_R"]]:
		if pair[0] in bone: return bone.replace(pair[0], pair[1])
		if pair[1] in bone: return bone.replace(pair[1], pair[0])
	return bone

# The same move turning the other way. Works on the deformation from rest, so it does not depend on bone roll.
static func mirrored(src: Animation, sk: Skeleton3D) -> Animation:
	var flip := Basis.from_scale(Vector3(-1, 1, 1))
	var n := sk.get_bone_count()
	var rot := []
	var pos := []
	var other := []
	for i in n:
		var path := NodePath("Rig/Skeleton3D:" + sk.get_bone_name(i))
		rot.append(src.find_track(path, Animation.TYPE_ROTATION_3D))
		pos.append(src.find_track(path, Animation.TYPE_POSITION_3D))
		other.append(sk.find_bone(partner(sk.get_bone_name(i))))
	var out := Animation.new()
	out.length = src.length
	var track_r := []
	var track_p := []
	for i in n:
		track_r.append(out.add_track(Animation.TYPE_ROTATION_3D))
		out.track_set_path(track_r[i], NodePath("Rig/Skeleton3D:" + sk.get_bone_name(i)))
		track_p.append(-1)
		if pos[i] >= 0 or pos[other[i]] >= 0:
			track_p[i] = out.add_track(Animation.TYPE_POSITION_3D)
			out.track_set_path(track_p[i], NodePath("Rig/Skeleton3D:" + sk.get_bone_name(i)))
	for f in int(round(src.length * 60.0)) + 1:
		var t := f / 60.0
		var g := []
		for i in n:
			var rest := sk.get_bone_rest(i)
			var l := Transform3D(Basis(src.rotation_track_interpolate(rot[i], t)) if rot[i] >= 0 else rest.basis.orthonormalized(),
				src.position_track_interpolate(pos[i], t) if pos[i] >= 0 else rest.origin)
			g.append(l if sk.get_bone_parent(i) < 0 else g[sk.get_bone_parent(i)] * l)
		var m := []
		for i in n:
			var d: Transform3D = g[other[i]] * sk.get_bone_global_rest(other[i]).affine_inverse()
			m.append(Transform3D(flip * d.basis * flip, flip * d.origin) * sk.get_bone_global_rest(i))
		for i in n:
			var up := sk.get_bone_parent(i)
			var l: Transform3D = m[i] if up < 0 else m[up].affine_inverse() * m[i]
			out.rotation_track_insert_key(track_r[i], t, l.basis.orthonormalized().get_rotation_quaternion())
			if track_p[i] >= 0:
				out.position_track_insert_key(track_p[i], t, l.origin)
	return out

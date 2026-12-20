class_name BullMotionExporter
extends RefCounted
## Handles Pose Library persistence and exporting synthesized motions into
## editable Godot Animation resources + compact BullMotionClipMeta files.

const POSE_DIR := "res://data/poses"
const CLIP_DIR := "res://data/motion_clips"
const PROFILE_PATH := "res://data/anatomy/kangayam_profile.tres"

static func ensure_dirs() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(POSE_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CLIP_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data/anatomy"))

static func load_or_create_profile() -> BullAnatomyProfile:
	ensure_dirs()
	if ResourceLoader.exists(PROFILE_PATH):
		var loaded := ResourceLoader.load(PROFILE_PATH) as BullAnatomyProfile
		if loaded != null:
			return loaded
	var prof := BullAnatomyProfile.create_kangayam_default()
	ResourceSaver.save(prof, PROFILE_PATH)
	return prof

static func save_pose(pose: BullPose, pose_name: String) -> Dictionary:
	ensure_dirs()
	var clean := _sanitize_name(pose_name)
	if clean == "":
		clean = "pose_" + str(Time.get_unix_time_from_system())
	var copy := pose.duplicate_pose()
	copy.pose_name = clean
	var path := "%s/%s.tres" % [POSE_DIR, clean]
	var err := ResourceSaver.save(copy, path)
	if err != OK:
		DirAccess.make_dir_recursive_absolute("user://poses")
		path = "user://poses/%s.tres" % clean
		err = ResourceSaver.save(copy, path)
	return {"ok": err == OK, "path": path, "name": clean, "error": error_string(err)}

static func load_pose(name_or_path: String) -> BullPose:
	var path := name_or_path
	if not path.contains("://") and not path.ends_with(".tres"):
		path = "%s/%s.tres" % [POSE_DIR, name_or_path]
	if not ResourceLoader.exists(path) and not name_or_path.contains("://"):
		path = "user://poses/%s.tres" % name_or_path
	if not ResourceLoader.exists(path):
		return null
	var p := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as BullPose
	return p.duplicate_pose() if p != null else null

static func list_poses() -> Array[String]:
	ensure_dirs()
	var out: Array[String] = []
	var da := DirAccess.open(POSE_DIR)
	if da != null:
		da.list_dir_begin()
		var f := da.get_next()
		while f != "":
			if not da.current_is_dir() and f.ends_with(".tres"):
				out.append(f.trim_suffix(".tres"))
			f = da.get_next()
		da.list_dir_end()
	out.sort()
	return out

static func delete_pose(name: String) -> bool:
	var path := "%s/%s.tres" % [POSE_DIR, name]
	if FileAccess.file_exists(path):
		return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK
	return false

static func seed_default_poses(solver: BullConstraintSolver) -> void:
	ensure_dirs()
	var existing := list_poses()
	var seeds := {
		"neutral_stand": func() -> BullPose:
			return solver.create_neutral_pose(),
		"alert_ready": func() -> BullPose:
			var p := solver.create_neutral_pose()
			p.pose_name = "alert_ready"
			solver.set_joint_angles_deg(p, "com", Vector3(2.0, 0.0, 0.0))
			solver.set_joint_angles_deg(p, "neck1", Vector3(-12.0, 0.0, 0.0))
			solver.set_joint_angles_deg(p, "neck2", Vector3(-10.0, 0.0, 0.0))
			solver.set_joint_angles_deg(p, "head", Vector3(8.0, 0.0, 0.0))
			solver.set_joint_angles_deg(p, "tail1", Vector3(-16.0, 0.0, 0.0))
			return solver.validate_and_project(p).projected_pose,
		"paw_lift": func() -> BullPose:
			var p := solver.create_neutral_pose()
			p.pose_name = "paw_lift"
			p.posture_mode = BullPose.POSTURE_DYNAMIC
			p.hoof_contacts = [false, true, true, true]
			p.com_offset = Vector3(-0.04, -0.015, -0.025)
			solver.set_joint_angles_deg(p, "neck1", Vector3(14.0, 0.0, 4.0))
			solver.set_joint_angles_deg(p, "neck2", Vector3(12.0, 0.0, 4.0))
			var tgt := Vector3(0.18, 0.24, 0.62)
			solver.solve_constrained_limb_ik(p, 0, tgt, Transform3D.IDENTITY, 0.72)
			return solver.validate_and_project(p).projected_pose,
		"head_toss_dip": func() -> BullPose:
			var p := solver.create_neutral_pose()
			p.pose_name = "head_toss_dip"
			p.com_offset = Vector3(0.0, -0.028, -0.018)
			solver.set_joint_angles_deg(p, "chest", Vector3(3.5, 0.0, 0.0))
			solver.set_joint_angles_deg(p, "neck1", Vector3(24.0, 0.0, 0.0))
			solver.set_joint_angles_deg(p, "neck2", Vector3(22.0, 0.0, 0.0))
			solver.set_joint_angles_deg(p, "head", Vector3(18.0, 0.0, 0.0))
			return solver.validate_and_project(p).projected_pose,
		"head_toss_peak": func() -> BullPose:
			var p := solver.create_neutral_pose()
			p.pose_name = "head_toss_peak"
			p.com_offset = Vector3(0.0, 0.015, 0.015)
			solver.set_joint_angles_deg(p, "com", Vector3(-4.0, 0.0, 0.0))
			solver.set_joint_angles_deg(p, "neck1", Vector3(-28.0, 0.0, 14.0))
			solver.set_joint_angles_deg(p, "neck2", Vector3(-26.0, 0.0, 12.0))
			solver.set_joint_angles_deg(p, "head", Vector3(-22.0, 10.0, 8.0))
			return solver.validate_and_project(p).projected_pose,
		"sidestep_left": func() -> BullPose:
			var p := solver.create_neutral_pose()
			p.pose_name = "sidestep_left"
			p.com_offset = Vector3(0.24, -0.01, 0.0)
			solver.set_joint_angles_deg(p, "com", Vector3(0.0, 0.0, -4.0))
			solver.set_joint_angles_deg(p, "neck1", Vector3(-4.0, 0.0, -10.0))
			var soles: Array = solver.validate_and_project(solver.create_neutral_pose()).hoof_soles
			for j in 4:
				var s: Vector3 = soles[j] + Vector3(0.36, 0.0, 0.0)
				solver.solve_constrained_limb_ik(p, j, s, Transform3D.IDENTITY, 0.0)
			return solver.validate_and_project(p).projected_pose,
		"rear_peak": func() -> BullPose:
			var p := solver.create_neutral_pose()
			p.pose_name = "rear_peak"
			p.posture_mode = BullPose.POSTURE_REARING
			p.hoof_contacts = [false, false, true, true]
			p.com_offset = Vector3(0.0, 0.10, -0.12)
			solver.set_joint_angles_deg(p, "com", Vector3(-28.0, 0.0, 0.0))
			solver.set_joint_angles_deg(p, "pelvis", Vector3(6.0, 0.0, 0.0))
			solver.set_joint_angles_deg(p, "neck1", Vector3(-8.0, 0.0, 0.0))
			solver.set_joint_angles_deg(p, "neck2", Vector3(6.0, 0.0, 0.0))
			solver.set_joint_angles_deg(p, "head", Vector3(12.0, 0.0, 0.0))
			var soles: Array = solver.validate_and_project(solver.create_neutral_pose()).hoof_soles
			solver.solve_constrained_limb_ik(p, 2, soles[2], Transform3D.IDENTITY, 0.0)
			solver.solve_constrained_limb_ik(p, 3, soles[3], Transform3D.IDENTITY, 0.0)
			solver.solve_constrained_limb_ik(p, 0, soles[0] + Vector3(0.02, 0.85, -0.15), Transform3D.IDENTITY, 0.92)
			solver.solve_constrained_limb_ik(p, 1, soles[1] + Vector3(-0.02, 0.80, -0.12), Transform3D.IDENTITY, 0.88)
			return solver.validate_and_project(p).projected_pose,
		"buck_airborne": func() -> BullPose:
			var p := solver.create_neutral_pose()
			p.pose_name = "buck_airborne"
			p.posture_mode = BullPose.POSTURE_AIRBORNE
			p.hoof_contacts = [false, false, false, false]
			p.com_offset = Vector3(0.0, 0.28, 0.0)
			solver.set_joint_angles_deg(p, "com", Vector3(18.0, 0.0, 0.0))
			var soles: Array = solver.validate_and_project(solver.create_neutral_pose()).hoof_soles
			solver.solve_constrained_limb_ik(p, 0, soles[0] + Vector3(0.0, 0.22, 0.0), Transform3D.IDENTITY, 0.6)
			solver.solve_constrained_limb_ik(p, 1, soles[1] + Vector3(0.0, 0.22, 0.0), Transform3D.IDENTITY, 0.6)
			solver.solve_constrained_limb_ik(p, 2, soles[2] + Vector3(0.0, 0.65, -0.35), Transform3D.IDENTITY, 0.35)
			solver.solve_constrained_limb_ik(p, 3, soles[3] + Vector3(0.0, 0.65, -0.35), Transform3D.IDENTITY, 0.35)
			return solver.validate_and_project(p).projected_pose,
	}

	for nm in seeds:
		if not (nm in existing):
			var pose: BullPose = seeds[nm].call()
			save_pose(pose, nm)

static func build_godot_animation(synth: Dictionary, spec: BullMotionSpec, solver: BullConstraintSolver) -> Animation:
	var frames: Array[BullPose] = []
	frames.assign(synth.frames)
	var times: PackedFloat32Array = synth.times
	var dur: float = float(synth.duration)

	var anim := Animation.new()
	anim.length = dur
	anim.loop_mode = Animation.LOOP_LINEAR if spec.loop else Animation.LOOP_NONE
	anim.step = 1.0 / float(maxi(15, spec.fps))

	var bones := solver.get_anatomical_bones()
	var rot_tracks := {}
	for bnm in bones:
		var t_idx := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(t_idx, NodePath("Rig/Skeleton3D:" + bnm))
		anim.track_set_interpolation_type(t_idx, Animation.INTERPOLATION_CUBIC)
		rot_tracks[bnm] = t_idx

	var com_pos_track := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(com_pos_track, NodePath("Rig/Skeleton3D:com"))
	anim.track_set_interpolation_type(com_pos_track, Animation.INTERPOLATION_CUBIC)

	var bs_names := ["Flank expansion", "Triceps bearing N", "Triceps bearing F"]
	var bs_tracks := {}
	for bs in bs_names:
		var b_idx := anim.add_track(Animation.TYPE_BLEND_SHAPE)
		anim.track_set_path(b_idx, NodePath("Rig/Skeleton3D/Bull:" + bs))
		bs_tracks[bs] = b_idx

	var com_id := solver.get_bone_id("com")
	var base_com_offset := frames[0].com_offset
	var final_com_offset := frames[frames.size() - 1].com_offset
	var in_place := spec.root_motion_mode == "in_place_plus_meta"

	for i in frames.size():
		var t := times[i]
		var f := frames[i]
		for bnm in bones:
			anim.rotation_track_insert_key(rot_tracks[bnm], t, f.get_bone_rot(bnm))
		var offset := f.com_offset
		if in_place and dur > 0.0:
			# Strip linear horizontal travel so arena BullBrain/BullMotor can drive world XZ without double root motion.
			var u := clampf(t / dur, 0.0, 1.0)
			var xz_drift := Vector3(
				lerpf(base_com_offset.x, final_com_offset.x, u),
				0.0,
				lerpf(base_com_offset.z, final_com_offset.z, u)
			)
			offset -= xz_drift
		# Godot Animation TYPE_POSITION_3D stores full local position of com bone
		var rest_origin := Vector3(0.0, 0.45, 0.8) if com_id >= 0 else Vector3.ZERO
		anim.position_track_insert_key(com_pos_track, t, rest_origin + offset)
		for bs in bs_names:
			anim.blend_shape_track_insert_key(bs_tracks[bs], t, float(f.blend_shapes.get(bs, 0.0)))

	return anim

static func export_clip(clip_id: String, synth: Dictionary, spec: BullMotionSpec, solver: BullConstraintSolver) -> Dictionary:
	ensure_dirs()
	if not bool(synth.get("feasible", false)) or synth.frames.is_empty():
		return {"ok": false, "error": "Cannot export infeasible or empty motion."}

	var clean := _sanitize_name(clip_id)
	if clean == "":
		clean = "%s_%d" % [spec.action_type, int(Time.get_unix_time_from_system())]

	var anim := build_godot_animation(synth, spec, solver)
	var anim_path := "%s/%s.res" % [CLIP_DIR, clean]
	var err := ResourceSaver.save(anim, anim_path)
	if err != OK:
		DirAccess.make_dir_recursive_absolute("user://motion_clips")
		anim_path = "user://motion_clips/%s.res" % clean
		err = ResourceSaver.save(anim, anim_path)
	if err != OK:
		return {"ok": false, "error": "Failed to save Animation: " + error_string(err)}

	var tmpl := BullMotionTemplates.get_template(spec.action_type)
	var meta := BullMotionClipMeta.new()
	meta.clip_id = clean
	meta.rig_version = solver.profile.rig_version
	meta.breed = solver.profile.breed_name
	meta.action_type = spec.action_type
	meta.duration = float(synth.duration)
	meta.fps = int(synth.fps)
	meta.loop = spec.loop
	meta.contact_phases = synth.contact_phases
	meta.root_motion_delta = Vector3(synth.root_motion_delta)
	meta.root_yaw_delta = (spec.end_pose.root_yaw - spec.start_pose.root_yaw) if (spec.start_pose and spec.end_pose) else 0.0
	meta.root_motion_mode = spec.root_motion_mode
	meta.applicable_speed_range = tmpl.get("speed_range", Vector2(0.0, 1.0))
	meta.transition_info = {
		"entry_posture": spec.start_pose.posture_mode if spec.start_pose else BullPose.POSTURE_GROUNDED,
		"exit_posture": spec.end_pose.posture_mode if spec.end_pose else BullPose.POSTURE_GROUNDED,
		"blend_in_s": minf(0.22, meta.duration * 0.18),
		"blend_out_s": minf(0.25, meta.duration * 0.20),
		"interruptible_after_s": meta.duration * 0.72,
	}
	meta.director_params = {
		"energy": spec.energy,
		"speed": spec.speed,
		"anticipation": spec.anticipation,
		"follow_through": spec.follow_through,
		"recovery": spec.recovery,
		"body_compression": spec.body_compression,
		"weight_transfer": spec.weight_transfer,
	}
	meta.validation_summary = synth.metrics
	meta.animation_resource_path = anim_path
	meta.source_start_pose_name = spec.start_pose.pose_name if spec.start_pose else ""
	meta.source_end_pose_name = spec.end_pose.pose_name if spec.end_pose else ""

	var meta_path := anim_path.trim_suffix(".res") + "_meta.tres"
	var merr := ResourceSaver.save(meta, meta_path)
	var json_path := anim_path.trim_suffix(".res") + "_meta.json"
	var jf := FileAccess.open(json_path, FileAccess.WRITE)
	if jf != null:
		jf.store_string(JSON.stringify(meta.to_dict(), "  "))
		jf.close()

	return {
		"ok": merr == OK,
		"clip_id": clean,
		"anim_path": anim_path,
		"meta_path": meta_path,
		"json_path": json_path,
		"animation": anim,
		"meta": meta,
	}

static func _sanitize_name(raw: String) -> String:
	var out := ""
	for i in raw.length():
		var c := raw[i].to_lower()
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "_" or c == "-":
			out += c
		elif c == " ":
			out += "_"
	return out.strip_edges()

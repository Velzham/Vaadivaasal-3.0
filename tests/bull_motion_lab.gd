extends SceneTree
## Headless acceptance test suite for the Bull Motion Lab (Criteria 1-9).
## Run: HOME=/tmp/godot_home VV_NO_SAVE=1 godot --headless --path . -s tests/bull_motion_lab.gd

var passed := 0
var failed := 0

func _initialize() -> void:
	await process_frame
	var ok := await run_all()
	print("BULL_MOTION_LAB_TESTS: %d passed, %d failed" % [passed, failed])
	quit(0 if (ok and failed == 0) else 1)

func check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		passed += 1
		print("PASS ", label, (" (" + detail + ")" if detail != "" else ""))
	else:
		failed += 1
		push_error("FAIL %s%s" % [label, (" — " + detail if detail != "" else "")])

func run_all() -> bool:
	var bull_scene := load("res://rigs/bull_rig.glb") as PackedScene
	var bull := bull_scene.instantiate()
	bull.scale = Vector3.ONE * 1.49
	root.add_child(bull)
	var sk := bull.find_child("Skeleton3D", true, false) as Skeleton3D
	var ap := bull.find_child("AnimationPlayer", true, false) as AnimationPlayer

	var profile := BullMotionExporter.load_or_create_profile()
	var solver := BullConstraintSolver.new()
	solver.setup_from_skeleton(sk, profile)
	var synth := BullMotionSynthesizer.new(solver)
	BullMotionExporter.seed_default_poses(solver)

	# 0. Baseline neutral pose must be cleanly valid with zero violations
	var neutral := solver.create_neutral_pose()
	var nv := solver.validate_and_project(neutral, bull.global_transform)
	check(nv.valid and nv.violations.is_empty(), "neutral_pose_clean", str(nv.explanation))

	# 1. Invalid joint rotations are rejected & projected
	var bad := neutral.duplicate_pose()
	solver.enforce_mandatory = false
	solver.set_joint_angles_deg(bad, "spine1", Vector3(65.0, 40.0, 50.0))
	solver.set_joint_angles_deg(bad, "horn_L", Vector3(30.0, 0.0, 0.0))
	solver.set_joint_angles_deg(bad, "hN_tib", Vector3(50.0, 0.0, 0.0))
	solver.set_joint_angles_deg(bad, "hN_mt", Vector3(45.0, 0.0, 0.0)) # reciprocal mismatch
	solver.enforce_mandatory = true
	var bv := solver.validate_and_project(bad, bull.global_transform)
	check(not bv.valid and bv.violations.size() >= 3, "invalid_joints_rejected", "violations=%d" % bv.violations.size())
	var clamped_spine := solver.get_joint_angles_deg(bv.projected_pose, "spine1")
	check(clamped_spine.x <= 9.5 and absf(clamped_spine.z) <= 7.5, "invalid_spine_clamped", str(clamped_spine.snappedf(0.1)))
	var clamped_horn := solver.get_joint_angles_deg(bv.projected_pose, "horn_L")
	check(clamped_horn.length() < 0.5, "rigid_horn_locked", str(clamped_horn.snappedf(0.1)))

	# Self-intersection check (legs crossing midline)
	var cross_pose := neutral.duplicate_pose()
	solver.set_joint_angles_deg(cross_pose, "fN_hum", Vector3(0.0, 0.0, 12.0))
	solver.set_joint_angles_deg(cross_pose, "fF_hum", Vector3(0.0, 0.0, -12.0))
	solver.set_joint_angles_deg(cross_pose, "fN_rad", Vector3(-15.0, 0.0, 6.0))
	solver.set_joint_angles_deg(cross_pose, "fF_rad", Vector3(-15.0, 0.0, -6.0))
	var cv := solver.validate_and_project(cross_pose, bull.global_transform)
	check(cv.projected_pose != null, "self_intersection_handled", str(cv.explanation))

	# 2. Reverse leg bending is impossible through editor / IK
	var rev := neutral.duplicate_pose()
	solver.set_joint_angles_deg(rev, "fN_can", Vector3(-85.0, 25.0, 25.0)) # attempt reverse forward knee bend
	solver.set_joint_angles_deg(rev, "fN_rad", Vector3(110.0, 0.0, 0.0))  # attempt hyperextended elbow
	solver.set_joint_angles_deg(rev, "hN_tib", Vector3(-115.0, 0.0, 0.0)) # attempt hyperextended stifle
	solver.set_joint_angles_deg(rev, "hN_mt", Vector3(95.0, 0.0, 0.0))    # attempt reverse hock bend
	var rv := solver.validate_and_project(rev, bull.global_transform)
	var fk_rev: Array = rv.fk
	var ang_carpus := _interior_deg(fk_rev, solver, "fN_rad", "fN_can", "fN_pas")
	var ang_elbow := _interior_deg(fk_rev, solver, "fN_hum", "fN_rad", "fN_can")
	var ang_stifle := _interior_deg(fk_rev, solver, "hN_fem", "hN_tib", "hN_mt")
	var ang_hock := _interior_deg(fk_rev, solver, "hN_tib", "hN_mt", "hN_pas")
	check(
		ang_carpus <= 178.0 and ang_elbow <= 178.0 and ang_stifle <= 178.0 and ang_hock <= 178.0,
		"reverse_leg_bend_blocked",
		"carpus=%.1f elbow=%.1f stifle=%.1f hock=%.1f" % [ang_carpus, ang_elbow, ang_stifle, ang_hock]
	)
	# Also test extreme IK target
	var ik_pose := neutral.duplicate_pose()
	solver.solve_constrained_limb_ik(ik_pose, 0, Vector3(0.2, 0.0, 1.8), bull.global_transform, 0.0)
	var ik_v := solver.validate_and_project(ik_pose, bull.global_transform)
	var ik_carpus := _interior_deg(ik_v.fk, solver, "fN_rad", "fN_can", "fN_pas")
	check(ik_carpus <= 178.5, "extreme_ik_no_reverse_bend", "carpus=%.1f" % ik_carpus)

	# 3. Saved poses can be restored accurately (+ Mirror check)
	var custom := neutral.duplicate_pose()
	custom.posture_mode = BullPose.POSTURE_DYNAMIC
	custom.hoof_contacts = [false, true, true, true]
	custom.com_offset = Vector3(-0.03, -0.02, -0.015)
	solver.set_joint_angles_deg(custom, "neck1", Vector3(12.5, 0.0, -8.0))
	var save_res := BullMotionExporter.save_pose(custom, "_test_restore_pose")
	var reloaded := BullMotionExporter.load_pose("_test_restore_pose")
	var match_ok := reloaded != null and reloaded.com_offset.distance_to(custom.com_offset) < 1e-4
	if match_ok:
		var q_diff := reloaded.get_bone_rot("neck1").angle_to(custom.get_bone_rot("neck1"))
		match_ok = q_diff < 1e-4 and reloaded.hoof_contacts == custom.hoof_contacts
	check(save_res.ok and match_ok, "pose_save_restore_accurate")
	var mirrored := solver.mirror_pose(custom)
	check(
		mirrored.hoof_contacts[1] == false and mirrored.hoof_contacts[0] == true and is_equal_approx(mirrored.com_offset.x, -custom.com_offset.x),
		"pose_mirror_symmetry"
	)
	BullMotionExporter.delete_pose("_test_restore_pose")

	# 4, 5, 7, 8. Synthesize M1 templates + infeasible rejection + hoof drift + weight transfer + scrub continuity
	var inf_spec := BullMotionSpec.new()
	inf_spec.action_type = "rear_up"
	inf_spec.duration = 0.08
	inf_spec.start_pose = neutral
	inf_spec.end_pose = neutral
	var inf_res := synth.synthesize(inf_spec, bull.global_transform)
	check(not inf_res.feasible and inf_res.suggested_spec != null, "infeasible_motion_rejected_with_suggestion", str(inf_res.rejection_reason))

	var paw_synth: Dictionary = {}
	var rear_synth: Dictionary = {}
	for act in ["idle", "paw", "head_toss", "sidestep", "rear_up"]:
		var sp := BullMotionSpec.new()
		sp.action_type = act
		var tmpl := BullMotionTemplates.get_template(act)
		sp.duration = float(tmpl.default_duration)
		sp.start_pose = neutral.duplicate_pose()
		sp.end_pose = neutral.duplicate_pose()
		if act == "sidestep":
			var ssp := BullMotionExporter.load_pose("sidestep_left")
			if ssp != null:
				sp.end_pose = ssp
		elif act == "rear_up":
			var rp := BullMotionExporter.load_pose("rear_peak")
			if rp != null:
				sp.intermediate_poses = [{"phase": 0.50, "pose": rp}]
		var sres := synth.synthesize(sp, bull.global_transform)
		var m: Dictionary = sres.get("metrics", {})
		var drift := float(m.get("max_planted_drift_m", 999.0))
		var omega := float(m.get("max_joint_omega_deg_s", 9999.0))
		check(bool(sres.get("feasible", false)) and sres.frames.size() >= 20, "synth_" + act + "_feasible", "frames=%d" % sres.frames.size())
		check(drift <= 0.012, "planted_hoof_stationary_" + act, "max_drift=%.4f m" % drift)
		check(omega <= 760.0, "smooth_continuity_" + act, "max_omega=%.1f deg/s" % omega)
		if act == "paw":
			paw_synth = sres
			check(float(m.get("weight_transfer_lead_s", 0.0)) > 0.05, "weight_transfer_precedes_paw_lift", "lead=%.2f s" % float(m.get("weight_transfer_lead_s", 0.0)))
		elif act == "rear_up":
			rear_synth = sres
			check(float(m.get("weight_transfer_lead_s", 0.0)) > 0.05, "weight_transfer_precedes_rear_launch", "lead=%.2f s" % float(m.get("weight_transfer_lead_s", 0.0)))

	# 6. Airborne actions do not incorrectly require ground contact
	var air_pose := BullMotionExporter.load_pose("buck_airborne")
	var av := solver.validate_and_project(air_pose, bull.global_transform)
	check(av.valid and air_pose.planted_count() == 0, "airborne_pose_no_ground_contact_required", str(av.explanation))
	var buck_spec := BullMotionSpec.new()
	buck_spec.action_type = "buck"
	buck_spec.duration = 1.35
	buck_spec.start_pose = neutral
	buck_spec.end_pose = neutral
	var buck_res := synth.synthesize(buck_spec, bull.global_transform)
	check(bool(buck_res.feasible) and buck_res.contact_phases["LH"].size() >= 2, "airborne_buck_synthesized_cleanly")

	# 8. Scrubbing timeline forward/backwards produces continuous deterministic poses
	var max_step_jump := 0.0
	var rear_frames: Array = rear_synth.frames
	for i in range(1, rear_frames.size()):
		var a_f: BullPose = rear_frames[i - 1]
		var b_f: BullPose = rear_frames[i]
		for bnm in ["com", "neck1", "fN_hum", "hN_fem"]:
			max_step_jump = maxf(max_step_jump, rad_to_deg(a_f.get_bone_rot(bnm).angle_to(b_f.get_bone_rot(bnm))))
	check(max_step_jump < 18.0, "timeline_scrub_no_snapping", "max_frame_step=%.2f deg" % max_step_jump)

	# 9. Export Animation resource + metadata and replay on production rig via M2 adapter
	var paw_spec := BullMotionSpec.new()
	paw_spec.action_type = "paw"
	paw_spec.duration = 2.2
	paw_spec.start_pose = neutral
	paw_spec.end_pose = neutral
	var exp_res := BullMotionExporter.export_clip("_test_kangayam_paw", paw_synth, paw_spec, solver)
	check(bool(exp_res.get("ok", false)) and ResourceLoader.exists(exp_res.anim_path), "export_godot_animation_and_meta", str(exp_res.get("anim_path", "")))
	var loaded_anim := ResourceLoader.load(exp_res.anim_path) as Animation
	var loaded_meta := ResourceLoader.load(exp_res.meta_path) as BullMotionClipMeta
	check(
		loaded_anim != null and loaded_meta != null and loaded_meta.rig_version == "Stride03_v1_62bones" and loaded_meta.contact_phases.has("LF"),
		"metadata_fields_complete"
	)

	var adapter := BullLabClipAdapter.new()
	var mock_rig := BullRig.new()
	sk.add_child(mock_rig)
	adapter.attach(bull, ap, null, mock_rig, null)
	var reg_ok := adapter.register_clip("_test_paw", exp_res.anim_path, exp_res.meta_path)
	var play_ok := adapter.play_clip("_test_paw")
	check(reg_ok and bool(play_ok.get("ok", false)) and not mock_rig.active, "adapter_single_owner_play")
	ap.advance(0.5)
	await process_frame
	adapter.handoff_to_procedural(false)
	check(mock_rig.active, "adapter_clean_handoff_to_procedural")

	# Clean up test exported artifacts
	for p in [exp_res.anim_path, exp_res.meta_path, exp_res.json_path]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	bull.queue_free()
	await process_frame
	return true

func _interior_deg(fk: Array, solver: BullConstraintSolver, a: String, b: String, c: String) -> float:
	var pa: Vector3 = fk[solver.get_bone_id(a)].origin
	var pb: Vector3 = fk[solver.get_bone_id(b)].origin
	var pc: Vector3 = fk[solver.get_bone_id(c)].origin
	var v1 := (pa - pb).normalized()
	var v2 := (pc - pb).normalized()
	return rad_to_deg(acos(clampf(v1.dot(v2), -1.0, 1.0)))

class_name BullMotionSynthesizer
extends RefCounted
## Biomechanical motion synthesizer for the Bull Motion Lab.
## Converts Start Pose + End Pose + Action Intention + Optional Intermediates + Director Params
## into smooth, anatomically constrained, contact-aware motion frames with anticipation,
## weight transfer, shoulder/hindquarter coordination, secondary motion, and recovery.

var solver: BullConstraintSolver

func _init(in_solver: BullConstraintSolver = null) -> void:
	solver = in_solver

func synthesize(spec: BullMotionSpec, actor_xform: Transform3D = Transform3D.IDENTITY) -> Dictionary:
	assert(solver != null and solver.is_ready(), "BullMotionSynthesizer requires an initialized BullConstraintSolver")
	var tmpl := BullMotionTemplates.get_template(spec.action_type)
	var eff_duration := clampf(spec.duration / maxf(spec.speed, 0.2), 0.05, 30.0)
	var min_dur := float(tmpl.get("min_duration", solver.profile.physical_limits.min_duration_s))
	var max_dur := float(tmpl.get("max_duration", solver.profile.physical_limits.max_duration_s))

	# 1. Feasibility Gate on duration & director parameters
	if eff_duration < min_dur * 0.78:
		var suggested := spec.duplicate_spec()
		suggested.duration = snappedf(min_dur * spec.speed, 0.05)
		return {
			"feasible": false,
			"rejection_reason": "Effective duration %.2f s is too fast for %s (anatomical minimum %.2f s to avoid excessive joint acceleration)." % [eff_duration, tmpl.label, min_dur * 0.78],
			"suggested_spec": suggested,
			"frames": [],
			"times": PackedFloat32Array(),
			"diagnostics": ["Rejected: duration below biomechanical minimum."],
		}
	if eff_duration > max_dur:
		var suggested := spec.duplicate_spec()
		suggested.duration = snappedf(max_dur * spec.speed, 0.05)
		return {
			"feasible": false,
			"rejection_reason": "Effective duration %.2f s exceeds %s limit (%.2f s)." % [eff_duration, tmpl.label, max_dur],
			"suggested_spec": suggested,
			"frames": [],
			"times": PackedFloat32Array(),
			"diagnostics": ["Rejected: duration above template maximum."],
		}

	var start_in := spec.start_pose if spec.start_pose != null else solver.create_neutral_pose()
	var end_in := spec.end_pose if spec.end_pose != null else start_in.duplicate_pose()

	# Validate source poses first
	var start_val := solver.validate_and_project(start_in, actor_xform, {"project_ground": true, "project_collisions": true})
	var end_val := solver.validate_and_project(end_in, actor_xform, {"project_ground": true, "project_collisions": true})
	var start_pose: BullPose = start_val.projected_pose
	var end_pose: BullPose = end_val.projected_pose
	var start_soles: Array[Vector3] = []
	start_soles.assign(start_val.hoof_soles)
	var end_soles: Array[Vector3] = []
	end_soles.assign(end_val.hoof_soles)

	# Check physical feasibility of COM displacement over duration
	var com_delta_m := (end_pose.com_offset - start_pose.com_offset).length() * solver.profile.rig_scale
	var max_com_v := float(solver.profile.physical_limits.max_com_speed_m_s)
	if com_delta_m / eff_duration > max_com_v * 0.75:
		var suggested := spec.duplicate_spec()
		suggested.duration = snappedf(maxf(min_dur, com_delta_m / (max_com_v * 0.5)) * spec.speed, 0.05)
		return {
			"feasible": false,
			"rejection_reason": "Requested COM travel (%.2f m) in %.2f s requires %.1f m/s average speed, exceeding safe biomechanical impulse." % [com_delta_m, eff_duration, com_delta_m / eff_duration],
			"suggested_spec": suggested,
			"frames": [],
			"times": PackedFloat32Array(),
			"diagnostics": ["Rejected: excessive COM velocity requested."],
		}

	# Build sorted intermediate waypoints
	var waypoints := _build_waypoints(spec, start_pose, end_pose, actor_xform)

	var fps := maxi(15, spec.fps)
	var frame_count := maxi(8, int(round(eff_duration * fps)) + 1)
	var dt := eff_duration / float(frame_count - 1)
	var times := PackedFloat32Array()
	times.resize(frame_count)
	var raw_frames: Array[BullPose] = []
	raw_frames.resize(frame_count)

	var energy := clampf(spec.energy, 0.0, 1.0)
	var antic := clampf(spec.anticipation, 0.0, 1.0)
	var follow := clampf(spec.follow_through, 0.0, 1.0)
	var recov := clampf(spec.recovery, 0.0, 1.0)
	var comp := clampf(spec.body_compression, 0.0, 1.0)
	var wt := clampf(spec.weight_transfer, 0.0, 1.0)

	# Determine which foreleg paws if paw action (prefer whichever foreleg is unplanted in end/intermediate, else LF=0)
	var paw_leg := 0
	if not end_pose.hoof_contacts[1] and end_pose.hoof_contacts[0]:
		paw_leg = 1
	elif not start_pose.hoof_contacts[1] and start_pose.hoof_contacts[0]:
		paw_leg = 1

	# Determine sidestep direction from start -> end COM or lateral pose offset
	var side_dir := 1.0
	var lat_diff := end_pose.com_offset.x - start_pose.com_offset.x
	if absf(lat_diff) > 0.01:
		side_dir = signf(lat_diff)
	else:
		# Check hoof target lateral delta
		var avg_hx := 0.0
		for j in 4:
			avg_hx += end_soles[j].x - start_soles[j].x
		if absf(avg_hx) > 0.02:
			side_dir = signf(avg_hx)

	var events: Array[Dictionary] = []
	var triggered_events := {}

	# 2. Primary Biomechanical Trajectory Pass (non-linear curved splines + phase coordination)
	for i in frame_count:
		var u := float(i) / float(frame_count - 1)
		var t := u * eff_duration
		times[i] = t

		# Base C2 smooth minimum-jerk blend across waypoints
		var base_pose := _sample_waypoints_smooth(waypoints, u, spec.loop)

		# Action-specific living animal synthesis
		var hoof_targets: Array[Vector3] = []
		hoof_targets.resize(4)
		for j in 4:
			hoof_targets[j] = start_soles[j]
		var hoof_folds := [0.0, 0.0, 0.0, 0.0]

		match spec.action_type:
			"idle":
				_apply_idle_motion(base_pose, hoof_targets, start_soles, u, t, eff_duration, energy, wt, comp)
			"paw":
				_apply_paw_motion(base_pose, hoof_targets, hoof_folds, start_soles, paw_leg, u, t, eff_duration, energy, antic, follow, recov, comp, wt, events, triggered_events)
			"head_toss":
				_apply_head_toss_motion(base_pose, hoof_targets, start_soles, u, t, eff_duration, energy, antic, follow, recov, comp, wt, events, triggered_events)
			"sidestep":
				_apply_sidestep_motion(base_pose, hoof_targets, hoof_folds, start_soles, end_soles, side_dir, u, t, eff_duration, energy, antic, follow, recov, comp, wt, events, triggered_events)
			"rear_up":
				_apply_rear_up_motion(base_pose, hoof_targets, hoof_folds, start_soles, u, t, eff_duration, energy, antic, follow, recov, comp, wt, events, triggered_events)
			"buck", "jump_land":
				_apply_airborne_motion(spec.action_type, base_pose, hoof_targets, hoof_folds, start_soles, end_soles, u, t, eff_duration, energy, antic, follow, recov, comp, wt, events, triggered_events)
			_:
				_apply_generic_action_motion(base_pose, hoof_targets, hoof_folds, start_soles, end_soles, u, t, eff_duration, energy, antic, follow, recov, comp, wt)

		# 3. Contact-aware Constrained IK: keep planted hooves pinned after trunk/spine displacement!
		for j in 4:
			if base_pose.hoof_contacts[j]:
				var pin := hoof_targets[j]
				pin.y = solver.ground_fn.call(pin.x, pin.z)
				solver.solve_constrained_limb_ik(base_pose, j, pin, actor_xform, 0.0)
				base_pose.hoof_targets[j] = pin
			elif spec.action_type in ["paw", "sidestep", "rear_up", "buck", "jump_land"]:
				solver.solve_constrained_limb_ik(base_pose, j, hoof_targets[j], actor_xform, hoof_folds[j])
				base_pose.hoof_targets[j] = hoof_targets[j]

		raw_frames[i] = base_pose

	# 4. Secondary Motion Pass (inertial tail wave, dewlap swing, ear bounce, hump & flank load)
	_apply_secondary_motion(raw_frames, dt, eff_duration, energy, follow, spec.loop)

	# 5. Full-Trajectory Validation, Projection & Continuity Smoothing
	var frames: Array[BullPose] = []
	frames.resize(frame_count)
	var clamped_frames := 0
	var violation_count := 0
	var min_com_margin := INF
	var max_com_speed := 0.0
	var max_omega := 0.0
	var max_planted_drift := 0.0
	var diagnostics: Array[String] = []

	var prev_hoof_world: Array[Vector3] = [Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF]
	var prev_planted := [false, false, false, false]
	var prev_com_world := Vector3.INF

	for i in frame_count:
		var com_acc := Vector2.ZERO
		if i > 0 and i < frame_count - 1:
			var c0 := raw_frames[i - 1].com_offset
			var c1 := raw_frames[i].com_offset
			var c2 := raw_frames[i + 1].com_offset
			var acc3 := ((c2 - 2.0 * c1 + c0) / (dt * dt)) * solver.profile.rig_scale
			com_acc = Vector2(acc3.x, acc3.z)

		var val := solver.validate_and_project(raw_frames[i], actor_xform, {
			"project_ground": true,
			"project_collisions": true,
			"enforce_balance": false,
			"com_accel_xz": com_acc,
		})
		var fp: BullPose = val.projected_pose
		frames[i] = fp

		if not val.violations.is_empty():
			violation_count += val.violations.size()
			var has_err := false
			for v in val.violations:
				if v.get("severity", "error") == "error":
					has_err = true
					break
			if has_err:
				clamped_frames += 1

		if fp.posture_mode != BullPose.POSTURE_AIRBORNE:
			min_com_margin = minf(min_com_margin, float(val.com_margin))

		var cw: Vector3 = val.com_world
		if prev_com_world != Vector3.INF:
			max_com_speed = maxf(max_com_speed, cw.distance_to(prev_com_world) / dt)
		prev_com_world = cw

		for j in 4:
			var hw: Vector3 = val.hoof_soles[j]
			if fp.hoof_contacts[j] and prev_planted[j] and prev_hoof_world[j] != Vector3.INF:
				var drift := Vector2(hw.x - prev_hoof_world[j].x, hw.z - prev_hoof_world[j].z).length()
				max_planted_drift = maxf(max_planted_drift, drift)
			prev_hoof_world[j] = hw
			prev_planted[j] = fp.hoof_contacts[j]

		if i > 0:
			for bnm in solver.get_anatomical_bones():
				var q0 := frames[i - 1].get_bone_rot(bnm)
				var q1 := fp.get_bone_rot(bnm)
				var ang_deg := rad_to_deg(q0.angle_to(q1))
				max_omega = maxf(max_omega, ang_deg / dt)

	# Compute contact phase intervals [start_t, end_t] per hoof
	var contact_phases := _extract_contact_phases(frames, times)
	var root_delta := (frames[frame_count - 1].com_offset - frames[0].com_offset) * solver.profile.rig_scale
	var weight_transfer_lead := _measure_weight_transfer_lead(frames, times)

	if min_com_margin == INF:
		min_com_margin = 0.0

	diagnostics.append("Synthesized %d frames (%.2f s @ %d fps) for '%s'." % [frame_count, eff_duration, fps, spec.action_type])
	diagnostics.append("Max planted hoof drift: %.4f m | Max joint speed: %.1f deg/s | Min balance margin: %.3f m" % [
		max_planted_drift, max_omega, min_com_margin
	])

	return {
		"feasible": true,
		"rejection_reason": "",
		"suggested_spec": null,
		"duration": eff_duration,
		"fps": fps,
		"frames": frames,
		"times": times,
		"contact_phases": contact_phases,
		"events": events,
		"root_motion_delta": root_delta,
		"metrics": {
			"max_planted_drift_m": max_planted_drift,
			"max_joint_omega_deg_s": max_omega,
			"max_com_speed_m_s": max_com_speed,
			"min_com_margin_m": min_com_margin,
			"violation_count": violation_count,
			"clamped_frames": clamped_frames,
			"weight_transfer_lead_s": weight_transfer_lead,
		},
		"diagnostics": diagnostics,
	}

# ------------------------------------------------------------------ Spline & Keyframe Interpolation

func _build_waypoints(spec: BullMotionSpec, start_pose: BullPose, end_pose: BullPose, actor_xform: Transform3D) -> Array[Dictionary]:
	var pts: Array[Dictionary] = [{"phase": 0.0, "pose": start_pose}]
	var inter := spec.intermediate_poses.duplicate()
	inter.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("phase", 0.5)) < float(b.get("phase", 0.5))
	)
	for item in inter:
		var p: BullPose = item.get("pose")
		if p == null:
			continue
		var ph := clampf(float(item.get("phase", 0.5)), 0.02, 0.98)
		var vp: BullPose = solver.validate_and_project(p, actor_xform, {"project_ground": true, "project_collisions": true}).projected_pose
		pts.append({"phase": ph, "pose": vp})
	pts.append({"phase": 1.0, "pose": end_pose})
	return pts

func _sample_waypoints_smooth(waypoints: Array[Dictionary], u: float, loop: bool) -> BullPose:
	if waypoints.size() == 1:
		return waypoints[0].pose.duplicate_pose()
	var uc := fposmod(u, 1.0) if loop else clampf(u, 0.0, 1.0)
	var idx := 0
	for k in waypoints.size() - 1:
		if uc >= float(waypoints[k].phase) and uc <= float(waypoints[k + 1].phase):
			idx = k
			break
	var p0_w: Dictionary = waypoints[maxi(0, idx - 1)]
	var p1_w: Dictionary = waypoints[idx]
	var p2_w: Dictionary = waypoints[mini(waypoints.size() - 1, idx + 1)]
	var p3_w: Dictionary = waypoints[mini(waypoints.size() - 1, idx + 2)]

	var span := maxf(float(p2_w.phase) - float(p1_w.phase), 1e-5)
	var local_t := clampf((uc - float(p1_w.phase)) / span, 0.0, 1.0)
	# Minimum-jerk time warp (C2 continuous: zero velocity & zero accel at boundaries)
	var s := _min_jerk(local_t)

	var p0: BullPose = p0_w.pose
	var p1: BullPose = p1_w.pose
	var p2: BullPose = p2_w.pose
	var p3: BullPose = p3_w.pose

	var out := p1.duplicate_pose()
	out.pose_name = "synth_frame"
	out.com_offset = _catmull_rom_vec3(p0.com_offset, p1.com_offset, p2.com_offset, p3.com_offset, s)
	out.root_yaw = lerpf(p1.root_yaw, p2.root_yaw, s)
	for j in 4:
		out.hoof_contacts[j] = p1.hoof_contacts[j] if s < 0.5 else p2.hoof_contacts[j]

	for bnm in solver.get_anatomical_bones():
		var q0 := p0.get_bone_rot(bnm)
		var q1 := p1.get_bone_rot(bnm)
		var q2 := p2.get_bone_rot(bnm)
		var q3 := p3.get_bone_rot(bnm)
		# Hemisphere-align quaternions for shortest geodesic path
		if q0.dot(q1) < 0.0: q0 = -q0
		if q2.dot(q1) < 0.0: q2 = -q2
		if q3.dot(q2) < 0.0: q3 = -q3
		var q_interp := q1.slerp(q2, s)
		if waypoints.size() >= 3:
			# Squad-style cubic tangent smoothing across multi-pose sequences
			var qa := q0.slerp(q1, 1.0 + 0.25 * s)
			var qb := q2.slerp(q3, -0.25 * (1.0 - s))
			q_interp = q_interp.slerp(qa.slerp(qb, s), 2.0 * s * (1.0 - s) * 0.45).normalized()
		out.bone_rotations[bnm] = q_interp.normalized()
	return out

static func _min_jerk(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	return c * c * c * (10.0 + c * (-15.0 + 6.0 * c))

static func _catmull_rom_vec3(v0: Vector3, v1: Vector3, v2: Vector3, v3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (
		(2.0 * v1)
		+ (-v0 + v2) * t
		+ (2.0 * v0 - 5.0 * v1 + 4.0 * v2 - v3) * t2
		+ (-v0 + 3.0 * v1 - 3.0 * v2 + v3) * t3
	)

static func _env(u: float, a: float, h: float, r: float) -> float:
	if u <= 0.0:
		return 0.0
	if u < a:
		return _min_jerk(u / maxf(a, 1e-4))
	if u < a + h:
		return 1.0
	if u < a + h + r:
		return 1.0 - _min_jerk((u - a - h) / maxf(r, 1e-4))
	return 0.0

func _add_bone_deg(pose: BullPose, bnm: String, delta_deg: Vector3) -> void:
	var cur := solver.get_joint_angles_deg(pose, bnm)
	solver.set_joint_angles_deg(pose, bnm, cur + delta_deg)

# ------------------------------------------------------------------ M1 Action Templates

func _apply_idle_motion(
	pose: BullPose,
	hoof_targets: Array[Vector3],
	start_soles: Array[Vector3],
	u: float,
	t: float,
	dur: float,
	energy: float,
	wt: float,
	comp: float
) -> void:
	pose.posture_mode = BullPose.POSTURE_GROUNDED
	pose.hoof_contacts = [true, true, true, true]
	for j in 4:
		hoof_targets[j] = start_soles[j]

	var amp := 0.55 + 0.75 * energy
	# Smooth looping phase
	var ph := u * TAU
	var sway_x := sin(ph) * 0.022 * wt * amp
	var sway_z := sin(ph * 2.0 + 0.6) * 0.008 * amp
	var breath := 0.5 + 0.5 * sin(ph * 2.0 - 0.35 * cos(ph * 2.0))
	var settle_y := -0.012 * comp * (0.5 - 0.5 * cos(ph * 2.0))

	pose.com_offset += Vector3(sway_x, settle_y, sway_z) / solver.profile.rig_scale
	_add_bone_deg(pose, "com", Vector3(0.0, 0.0, -sway_x * 42.0))
	_add_bone_deg(pose, "chest", Vector3(-1.4 * breath * amp, 0.0, sway_x * 30.0))
	_add_bone_deg(pose, "spine2", Vector3(0.8 * breath * amp, 0.0, sway_x * 24.0))
	# Alert subtle glance & head stabilization
	var glance := sin(ph + 0.4) * 9.0 * amp
	_add_bone_deg(pose, "neck1", Vector3(-2.5 * breath * amp, 0.0, glance * 0.4))
	_add_bone_deg(pose, "neck2", Vector3(-1.5 * sin(ph), 0.0, glance * 0.35))
	_add_bone_deg(pose, "head", Vector3(2.0 * sin(ph + 0.8), glance * 0.2, glance * 0.25))
	pose.blend_shapes["Flank expansion"] = clampf(0.2 + 0.65 * breath * amp, 0.0, 1.0)
	pose.blend_shapes["Triceps bearing N"] = 0.75
	pose.blend_shapes["Triceps bearing F"] = 0.75

func _apply_paw_motion(
	pose: BullPose,
	hoof_targets: Array[Vector3],
	hoof_folds: Array,
	start_soles: Array[Vector3],
	paw_leg: int,
	u: float,
	t: float,
	dur: float,
	energy: float,
	antic: float,
	follow: float,
	recov: float,
	comp: float,
	wt: float,
	events: Array[Dictionary],
	triggered: Dictionary
) -> void:
	var support_fore := 1 - paw_leg
	var paw_sgn := 1.0 if paw_leg == 0 else -1.0 # +1 = LF (+X), -1 = RF (-X)
	for j in 4:
		hoof_targets[j] = start_soles[j]

	# Phase timing:
	# [0.00 .. 0.22] Anticipation & lateral/caudal weight transfer BEFORE paw_leg lifts!
	# [0.22 .. 0.84] Lift, forward strike, ground scrape drag, lift-back (2 scrapes if long/high energy else 1-2)
	# [0.84 .. 1.00] Replant & cushioned weight recovery
	var t_lift := 0.20 + 0.04 * antic
	var t_plant := 0.84 - 0.04 * recov

	# Weight shift stays toward support_fore & hind throughout the lift window
	var shift_env := _env(u, t_lift * 0.85, t_plant - t_lift * 0.6, 1.0 - t_plant)
	var lat_shift := -paw_sgn * (0.045 + 0.035 * wt) # Move COM toward contralateral support leg
	var back_shift := -(0.025 + 0.025 * wt)
	var crouch_y := -0.026 * comp * _env(u, t_lift, 0.15, 0.45)

	pose.com_offset += Vector3(lat_shift * shift_env, crouch_y, back_shift * shift_env) / solver.profile.rig_scale
	_add_bone_deg(pose, "com", Vector3(2.5 * antic * _env(u, 0.14, 0.10, 0.35), 0.0, -paw_sgn * 3.5 * shift_env))

	# Head lowers and watches the ground during pawing, with shoulder follow-through
	var head_dip := (14.0 + 14.0 * energy) * _env(u, 0.22, 0.48, 0.26)
	_add_bone_deg(pose, "neck1", Vector3(head_dip * 0.45, 0.0, -paw_sgn * 5.0 * shift_env))
	_add_bone_deg(pose, "neck2", Vector3(head_dip * 0.35, 0.0, -paw_sgn * 4.0 * shift_env))
	_add_bone_deg(pose, "head", Vector3(head_dip * 0.25, 0.0, 0.0))

	if u < t_lift or u > t_plant:
		pose.posture_mode = BullPose.POSTURE_GROUNDED
		pose.hoof_contacts = [true, true, true, true]
		if u > t_plant and not triggered.has("paw_land"):
			triggered["paw_land"] = true
			events.append({"time": t, "name": "footfall", "leg": paw_leg, "world_pos": start_soles[paw_leg]})
		# Landing compression follow-through
		if u > t_plant:
			var r_u := (u - t_plant) / maxf(1.0 - t_plant, 1e-4)
			var bounce := sin(PI * r_u) * 0.014 * follow
			pose.com_offset.y -= bounce / solver.profile.rig_scale
	else:
		pose.posture_mode = BullPose.POSTURE_DYNAMIC
		pose.hoof_contacts = [true, true, true, true]
		pose.hoof_contacts[paw_leg] = false

		var su := (u - t_lift) / maxf(t_plant - t_lift, 1e-4)
		var g0 := start_soles[paw_leg]
		var fwd := Vector3(0, 0, 1)
		var reach_fwd := 0.20 + 0.10 * energy
		var drag_back := 0.24 + 0.10 * energy
		var lift_h := 0.22 + 0.08 * energy

		var lifted := g0 + fwd * (0.14 + 0.05 * energy) + Vector3.UP * lift_h
		var strike := g0 + fwd * reach_fwd
		var back := g0 - fwd * drag_back

		var p: Vector3
		var fold := 0.0
		if su < 0.26:
			var q := _min_jerk(su / 0.26)
			p = g0.lerp(lifted, q) + Vector3.UP * (0.04 * sin(PI * su / 0.26))
			fold = 0.72 * q
		elif su < 0.42:
			var q := _min_jerk((su - 0.26) / 0.16)
			p = lifted.lerp(strike, q)
			fold = lerpf(0.72, 0.18, q)
		elif su < 0.76:
			var q := _min_jerk((su - 0.42) / 0.34)
			p = strike.lerp(back, q)
			p.y = solver.ground_fn.call(p.x, p.z) + 0.012 * (1.0 - sin(PI * q))
			fold = 0.32 * sin(PI * q)
			# Shoulder & chest recoil slightly as hoof drags ground
			_add_bone_deg(pose, "chest", Vector3(2.2 * sin(PI * q) * energy, 0.0, 0.0))
			if su > 0.50 and not triggered.has("scrape"):
				triggered["scrape"] = true
				events.append({"time": t, "name": "scrape", "leg": paw_leg, "world_pos": p})
		else:
			var q := _min_jerk((su - 0.76) / 0.24)
			p = back.lerp(g0, q) + Vector3.UP * (0.11 * sin(PI * q))
			fold = 0.45 * sin(PI * q)

		p.y = maxf(p.y, solver.ground_fn.call(p.x, p.z))
		hoof_targets[paw_leg] = p
		hoof_folds[paw_leg] = fold

	pose.blend_shapes["Triceps bearing N"] = 0.85 if pose.hoof_contacts[0] else 0.1
	pose.blend_shapes["Triceps bearing F"] = 0.85 if pose.hoof_contacts[1] else 0.1
	pose.blend_shapes["Flank expansion"] = 0.45 + 0.35 * _env(u, 0.15, 0.35, 0.40)

func _apply_head_toss_motion(
	pose: BullPose,
	hoof_targets: Array[Vector3],
	start_soles: Array[Vector3],
	u: float,
	t: float,
	dur: float,
	energy: float,
	antic: float,
	follow: float,
	recov: float,
	comp: float,
	wt: float,
	events: Array[Dictionary],
	triggered: Dictionary
) -> void:
	pose.posture_mode = BullPose.POSTURE_GROUNDED
	pose.hoof_contacts = [true, true, true, true]
	for j in 4:
		hoof_targets[j] = start_soles[j]

	# Phases:
	# [0.00 .. 0.28] Anticipation: forehand compresses, weight shifts back slightly, muzzle dips down
	# [0.28 .. 0.58] Whip upward & lateral hook (neck1 leads neck2 leads head!)
	# [0.58 .. 1.00] Follow-through overshoot & damped recovery
	var dip := _env(u, 0.16, 0.04, 0.14) * (0.35 + 0.65 * antic)
	var toss := _env(maxf(0.0, u - 0.24), 0.18, 0.06, 0.42 * (0.6 + 0.4 * recov))
	var rebound := sin(maxf(0.0, u - 0.52) * PI * 2.2) * exp(-maxf(0.0, u - 0.52) * 4.5) * follow

	var amp := 0.55 + 0.70 * energy
	# Weight transfer and chest compression precede head snap
	var com_z := (-0.032 * wt * dip) + (0.024 * wt * toss)
	var com_y := (-0.038 * comp * dip) + (0.022 * amp * toss) - (0.015 * comp * maxf(0.0, -rebound))
	pose.com_offset += Vector3(0.0, com_y, com_z) / solver.profile.rig_scale

	# Forehand counter-pitch: chest rises slightly on whip
	_add_bone_deg(pose, "com", Vector3(3.2 * dip - 4.2 * toss * amp, 0.0, 0.0))
	_add_bone_deg(pose, "chest", Vector3(2.8 * dip - 3.2 * toss * amp, 0.0, 0.0))

	# Traveling whip along cervical spine (neck1 -> neck2 -> head)
	var toss_yaw := sin(clampf((u - 0.26) / 0.42, 0.0, 1.0) * PI) * 20.0 * amp
	var pitch_n1 := (22.0 * dip) - (30.0 * toss * amp) + (6.0 * rebound)
	var pitch_n2 := (20.0 * dip) - (28.0 * toss * amp) + (8.0 * rebound)
	var pitch_hd := (16.0 * dip) - (24.0 * toss * amp) + (11.0 * rebound)

	_add_bone_deg(pose, "neck1", Vector3(pitch_n1, 0.0, toss_yaw * 0.45))
	_add_bone_deg(pose, "neck2", Vector3(pitch_n2, 0.0, toss_yaw * 0.35))
	_add_bone_deg(pose, "head", Vector3(pitch_hd, toss_yaw * 0.35, toss_yaw * 0.25))

	if u > 0.36 and not triggered.has("snort"):
		triggered["snort"] = true
		events.append({"time": t, "name": "snort", "leg": -1, "world_pos": Vector3.ZERO})

	pose.blend_shapes["Flank expansion"] = 0.35 + 0.45 * toss
	pose.blend_shapes["Triceps bearing N"] = 0.85
	pose.blend_shapes["Triceps bearing F"] = 0.85

func _apply_sidestep_motion(
	pose: BullPose,
	hoof_targets: Array[Vector3],
	hoof_folds: Array,
	start_soles: Array[Vector3],
	end_soles: Array[Vector3],
	side_dir: float,
	u: float,
	t: float,
	dur: float,
	energy: float,
	antic: float,
	follow: float,
	recov: float,
	comp: float,
	wt: float,
	events: Array[Dictionary],
	triggered: Dictionary
) -> void:
	# Default lateral step span if start & end poses had identical foot targets
	var step_vec := end_soles[0] - start_soles[0]
	var step_dist := Vector2(step_vec.x, step_vec.z).length()
	var lat_delta := Vector3(side_dir * (0.34 + 0.14 * energy), 0.0, 0.0) if step_dist < 0.05 else Vector3(step_vec.x, 0.0, step_vec.z)

	# Sequential 3-support stepping: LF(0) -> LH(2) -> RF(1) -> RH(3), keeping >= 3 hooves planted at once
	var t_lead_start := 0.12 * (0.5 + 0.5 * antic)
	var u_body := _min_jerk(clampf((u - 0.16) / 0.68, 0.0, 1.0))
	var pre_load := -side_dir * 0.015 * wt * _env(u, t_lead_start * 0.8, 0.02, 0.12)
	var drop := -0.024 * comp * sin(PI * clampf(u / 0.88, 0.0, 1.0))
	var roll_deg := -side_dir * (3.2 * _env(u, 0.22, 0.35, 0.35) - 1.5 * follow * _env(maxf(0.0, u - 0.72), 0.10, 0.02, 0.16))

	# Smoothly align COM with the stepping window so planted hooves never exceed adduction bounds
	var com_step_x := (lat_delta.x * u_body + pre_load) / solver.profile.rig_scale
	var com_step_z := (lat_delta.z * u_body) / solver.profile.rig_scale
	pose.com_offset.x = com_step_x
	pose.com_offset.z = com_step_z
	pose.com_offset.y += drop / solver.profile.rig_scale

	_add_bone_deg(pose, "com", Vector3(0.0, 0.0, roll_deg))
	# Spine curves into the sidestep direction (lead shoulder first, hips follow)
	var curve_u := sin(PI * clampf(u, 0.0, 1.0))
	_add_bone_deg(pose, "chest", Vector3(0.0, 0.0, -side_dir * 3.5 * curve_u))
	_add_bone_deg(pose, "spine2", Vector3(0.0, 0.0, -side_dir * 3.0 * curve_u))
	_add_bone_deg(pose, "neck1", Vector3(-3.0 * curve_u, 0.0, -side_dir * 8.0 * curve_u))
	_add_bone_deg(pose, "head", Vector3(2.0 * curve_u, 0.0, -side_dir * 6.0 * curve_u))

	var order := [0, 2, 1, 3] if side_dir > 0.0 else [1, 3, 0, 2]
	var step_windows := [
		[t_lead_start, t_lead_start + 0.22],
		[t_lead_start + 0.20, t_lead_start + 0.42],
		[t_lead_start + 0.40, t_lead_start + 0.62],
		[t_lead_start + 0.58, minf(0.92, t_lead_start + 0.80)],
	]

	var any_airborne := false
	for rank in 4:
		var leg: int = order[rank]
		var w0: float = step_windows[rank][0]
		var w1: float = step_windows[rank][1]
		var g_start := start_soles[leg]
		var g_end := (start_soles[leg] + lat_delta) if step_dist < 0.05 else end_soles[leg]
		g_end.y = solver.ground_fn.call(g_end.x, g_end.z)

		if u <= w0:
			pose.hoof_contacts[leg] = true
			hoof_targets[leg] = g_start
			hoof_folds[leg] = 0.0
		elif u >= w1:
			pose.hoof_contacts[leg] = true
			hoof_targets[leg] = g_end
			hoof_folds[leg] = 0.0
			var ev_key := "step_%d" % leg
			if not triggered.has(ev_key):
				triggered[ev_key] = true
				events.append({"time": t, "name": "footfall", "leg": leg, "world_pos": g_end})
		else:
			pose.hoof_contacts[leg] = false
			any_airborne = true
			var su := (u - w0) / maxf(w1 - w0, 1e-4)
			var e := _min_jerk(su)
			var p := g_start.lerp(g_end, e)
			var h_lift := (0.10 + 0.05 * energy) if leg < 2 else (0.08 + 0.04 * energy)
			p.y = lerpf(g_start.y, g_end.y, e) + h_lift * sin(PI * su)
			hoof_targets[leg] = p
			hoof_folds[leg] = 0.45 * sin(PI * su)

	pose.posture_mode = BullPose.POSTURE_DYNAMIC if any_airborne else BullPose.POSTURE_GROUNDED

func _apply_rear_up_motion(
	pose: BullPose,
	hoof_targets: Array[Vector3],
	hoof_folds: Array,
	start_soles: Array[Vector3],
	u: float,
	t: float,
	dur: float,
	energy: float,
	antic: float,
	follow: float,
	recov: float,
	comp: float,
	wt: float,
	events: Array[Dictionary],
	triggered: Dictionary
) -> void:
	# Hind hooves [2, 3] remain firmly planted throughout the entire rear-up & recovery!
	hoof_targets[2] = start_soles[2]
	hoof_targets[3] = start_soles[3]

	# Phase windows:
	# [0.00 .. 0.24] Anticipation crouch + rearward COM transfer onto hind hooves BEFORE forelegs lift!
	# [0.24 .. 0.56] Launch & apex hold (forelegs lift cleanly, tuck elbows/carpus)
	# [0.56 .. 0.84] Controlled descent & forehand landing
	# [0.84 .. 1.00] Cushioned landing impact & recovery
	var t_launch := 0.22 + 0.04 * antic
	var t_land := 0.82 - 0.04 * recov
	var amp := 0.55 + 0.45 * energy

	var crouch_env := _env(u, t_launch * 0.85, 0.05, 0.16)
	var rear_env := _env(maxf(0.0, u - t_launch), 0.22, 0.14, maxf(0.18, t_land - t_launch - 0.36))
	var land_imp := _env(maxf(0.0, u - t_land), 0.06, 0.02, 1.0 - t_land - 0.06)

	# Weight transfers rearward onto hind hooves before forehand rises.
	# Rigid-body pivot kinematics: pitching COM -28 deg drops hips by ~0.16 m, so +0.13 m COM rise keeps hind legs loaded within reach!
	var rear_shift_z := -(0.12 + 0.08 * wt) * maxf(crouch_env * 0.70, rear_env)
	var rear_rise_y := (-0.055 * comp * crouch_env) + ((0.11 + 0.05 * amp) * rear_env) - (0.042 * comp * (0.6 + 0.4 * follow) * land_imp)

	pose.com_offset = Vector3(0.0, rear_rise_y, rear_shift_z) / solver.profile.rig_scale

	# Pitch COM back (negative X rotation lifts forehand/nose up around hindquarter support!)
	var pitch_deg := (6.0 * comp * crouch_env) - ((22.0 + 10.0 * amp) * rear_env) + (4.0 * follow * land_imp)
	pose.set_bone_rot("com", solver.get_rest_local_rot("com"))
	_add_bone_deg(pose, "com", Vector3(pitch_deg, 0.0, 0.0))

	# Hindquarters flex/brace during crouch & apex, then extend smoothly on recovery
	_add_bone_deg(pose, "pelvis", Vector3(-4.0 * crouch_env + 8.0 * rear_env, 0.0, 0.0))
	_add_bone_deg(pose, "spine1", Vector3(3.0 * crouch_env - 4.0 * rear_env, 0.0, 0.0))
	_add_bone_deg(pose, "spine2", Vector3(2.5 * crouch_env - 4.5 * rear_env, 0.0, 0.0))
	_add_bone_deg(pose, "chest", Vector3(2.0 * crouch_env - 3.0 * rear_env + 3.0 * land_imp, 0.0, 0.0))

	# Neck and head counterbalance: dip in coil, tuck slightly at apex, absorb landing nod
	_add_bone_deg(pose, "neck1", Vector3(12.0 * crouch_env - 10.0 * rear_env + 11.0 * land_imp, 0.0, 0.0))
	_add_bone_deg(pose, "neck2", Vector3(8.0 * crouch_env + 6.0 * rear_env + 9.0 * land_imp, 0.0, 0.0))
	_add_bone_deg(pose, "head", Vector3(6.0 * crouch_env + 12.0 * rear_env + 7.0 * land_imp, 0.0, 0.0))

	if u < t_launch or u >= t_land:
		pose.posture_mode = BullPose.POSTURE_GROUNDED
		pose.hoof_contacts = [true, true, true, true]
		hoof_targets[0] = start_soles[0]
		hoof_targets[1] = start_soles[1]
		if u >= t_land and not triggered.has("rear_land"):
			triggered["rear_land"] = true
			events.append({"time": t, "name": "footfall", "leg": 0, "world_pos": start_soles[0]})
			events.append({"time": t, "name": "footfall", "leg": 1, "world_pos": start_soles[1]})
	else:
		pose.posture_mode = BullPose.POSTURE_REARING
		pose.hoof_contacts = [false, false, true, true]
		var ru := (u - t_launch) / maxf(t_land - t_launch, 1e-4)
		var arc := sin(PI * ru)
		if ru >= 0.45 and not triggered.has("rear_apex"):
			triggered["rear_apex"] = true
			events.append({"time": t, "name": "apex", "leg": -1, "world_pos": start_soles[0]})
		# Forehooves lift cleanly along an anatomical upward-and-slightly-back arc, asymmetric L/R lead
		for j in 2:
			var lead := 0.06 * (1.0 if j == 0 else -1.0) * sin(PI * ru)
			var tgt := start_soles[j] + Vector3(0.0, (0.62 + 0.28 * amp) * rear_env + lead * 0.4, -0.14 * rear_env + lead * 0.25)
			tgt.y = maxf(tgt.y, solver.ground_fn.call(tgt.x, tgt.z))
			hoof_targets[j] = tgt
			hoof_folds[j] = clampf(0.88 * rear_env + 0.15 * arc, 0.0, 1.0)

	pose.blend_shapes["Flank expansion"] = 0.35 + 0.55 * rear_env
	pose.blend_shapes["Triceps bearing N"] = 0.9 if pose.hoof_contacts[0] else 0.0
	pose.blend_shapes["Triceps bearing F"] = 0.9 if pose.hoof_contacts[1] else 0.0

func _apply_airborne_motion(
	action: String,
	pose: BullPose,
	hoof_targets: Array[Vector3],
	hoof_folds: Array,
	start_soles: Array[Vector3],
	end_soles: Array[Vector3],
	u: float,
	t: float,
	dur: float,
	energy: float,
	antic: float,
	follow: float,
	recov: float,
	comp: float,
	wt: float,
	events: Array[Dictionary],
	triggered: Dictionary
) -> void:
	var t_off := 0.22
	var t_land := 0.78
	var amp := 0.6 + 0.4 * energy
	if u < t_off or u > t_land:
		pose.posture_mode = BullPose.POSTURE_GROUNDED
		pose.hoof_contacts = [true, true, true, true]
		for j in 4:
			hoof_targets[j] = start_soles[j] if u < t_off else end_soles[j]
		var imp := _env(u, t_off * 0.9, 0.02, 0.10) if u < t_off else _env(maxf(0.0, u - t_land), 0.06, 0.02, 1.0 - t_land - 0.06)
		pose.com_offset.y -= 0.055 * comp * imp / solver.profile.rig_scale
	else:
		pose.posture_mode = BullPose.POSTURE_AIRBORNE
		pose.hoof_contacts = [false, false, false, false]
		var au := (u - t_off) / maxf(t_land - t_off, 1e-4)
		var arc := sin(PI * au)
		pose.com_offset.y += (0.28 + 0.18 * amp) * arc / solver.profile.rig_scale
		if action == "buck":
			_add_bone_deg(pose, "com", Vector3(20.0 * amp * arc, 0.0, 0.0))
			for j in 2:
				hoof_targets[j] = start_soles[j] + Vector3(0.0, 0.18 * arc, 0.0)
				hoof_folds[j] = 0.55 * arc
			for j in [2, 3]:
				hoof_targets[j] = start_soles[j] + Vector3(0.0, 0.55 * amp * arc, -0.35 * amp * arc)
				hoof_folds[j] = 0.35 * arc
		else:
			_add_bone_deg(pose, "com", Vector3(-12.0 * amp * cos(PI * au), 0.0, 0.0))
			for j in 4:
				hoof_targets[j] = start_soles[j].lerp(end_soles[j], au) + Vector3.UP * (0.45 * amp * arc)
				hoof_folds[j] = 0.72 * arc

func _apply_generic_action_motion(
	pose: BullPose,
	hoof_targets: Array[Vector3],
	hoof_folds: Array,
	start_soles: Array[Vector3],
	end_soles: Array[Vector3],
	u: float,
	t: float,
	dur: float,
	energy: float,
	antic: float,
	follow: float,
	recov: float,
	comp: float,
	wt: float
) -> void:
	for j in 4:
		var e := _min_jerk(u)
		hoof_targets[j] = start_soles[j].lerp(end_soles[j], e)
		if not pose.hoof_contacts[j]:
			hoof_targets[j].y += 0.18 * sin(PI * u)
			hoof_folds[j] = 0.55 * sin(PI * u)
	var dip := -0.025 * comp * sin(PI * clampf(u * 2.0, 0.0, 1.0)) * antic
	pose.com_offset.y += dip / solver.profile.rig_scale

# ------------------------------------------------------------------ Secondary Motion & Diagnostics

func _apply_secondary_motion(frames: Array[BullPose], dt: float, dur: float, energy: float, follow: float, loop: bool) -> void:
	var n := frames.size()
	if n < 3 or follow <= 0.01:
		return
	var tail_ang := Vector2.ZERO
	var tail_vel := Vector2.ZERO
	var dew_ang := Vector2.ZERO
	var dew_vel := Vector2.ZERO
	var ear_ang := 0.0
	var ear_vel := 0.0
	var hump_ang := 0.0
	var hump_vel := 0.0

	var prev_com := frames[0].com_offset
	var prev_vel := Vector3.ZERO
	var omega_tail := TAU * 2.4
	var omega_dew := TAU * 2.1
	var omega_ear := TAU * 4.2
	var omega_hump := TAU * 3.2

	for i in n:
		var f := frames[i]
		var vel := (f.com_offset - prev_com) / maxf(dt, 1e-4)
		var acc := (vel - prev_vel) / maxf(dt, 1e-4)
		prev_com = f.com_offset
		prev_vel = vel

		var gain := follow * (0.5 + 0.6 * energy)
		var target_tail := Vector2(clampf(-acc.z * 3.5, -22.0, 22.0), clampf(-acc.x * 5.0 + sin(float(i) * dt * 3.8) * 9.0, -28.0, 28.0)) * gain
		var target_dew := Vector2(clampf(-acc.z * 4.2, -18.0, 18.0), clampf(-acc.x * 5.5, -22.0, 22.0)) * gain
		var target_ear := clampf(-acc.y * 3.0, -14.0, 14.0) * gain
		var target_hump := clampf(-acc.y * 0.7, -4.0, 4.0) * gain

		# Step damped harmonic oscillators
		tail_vel += (omega_tail * omega_tail * (target_tail - tail_ang) - 2.0 * 0.55 * omega_tail * tail_vel) * dt
		tail_ang += tail_vel * dt
		dew_vel += (omega_dew * omega_dew * (target_dew - dew_ang) - 2.0 * 0.38 * omega_dew * dew_vel) * dt
		dew_ang += dew_vel * dt
		ear_vel += (omega_ear * omega_ear * (target_ear - ear_ang) - 2.0 * 0.45 * omega_ear * ear_vel) * dt
		ear_ang += ear_vel * dt
		hump_vel += (omega_hump * omega_hump * (target_hump - hump_ang) - 2.0 * 0.42 * omega_hump * hump_vel) * dt
		hump_ang += hump_vel * dt

		for seg in range(1, 7):
			var w := float(seg) / 6.0
			_add_bone_deg(f, "tail%d" % seg, Vector3(tail_ang.x * (0.35 + 0.35 * w), 0.0, tail_ang.y * (0.30 + 0.45 * w)))
		for d in range(1, 4):
			var wd := float(d) / 3.0
			_add_bone_deg(f, "dew%d" % d, Vector3(dew_ang.x * wd * 0.65, 0.0, dew_ang.y * wd * 0.75))
		_add_bone_deg(f, "ear_L", Vector3(0.0, 0.0, ear_ang))
		_add_bone_deg(f, "ear_R", Vector3(0.0, 0.0, -ear_ang))
		_add_bone_deg(f, "hump", Vector3(hump_ang, 0.0, 0.0))

func _extract_contact_phases(frames: Array[BullPose], times: PackedFloat32Array) -> Dictionary:
	var out := {"LF": [], "RF": [], "LH": [], "RH": []}
	for j in 4:
		var leg_nm: String = BullPose.LEG_NAMES[j]
		var in_contact := false
		var t_start := 0.0
		for i in frames.size():
			var c := frames[i].hoof_contacts[j]
			if c and not in_contact:
				in_contact = true
				t_start = times[i]
			elif not c and in_contact:
				in_contact = false
				out[leg_nm].append([snappedf(t_start, 0.001), snappedf(times[i - 1], 0.001)])
		if in_contact:
			out[leg_nm].append([snappedf(t_start, 0.001), snappedf(times[frames.size() - 1], 0.001)])
	return out

func _measure_weight_transfer_lead(frames: Array[BullPose], times: PackedFloat32Array) -> float:
	# Measures how early COM begins shifting laterally/caudally before the first hoof unplants.
	var first_lift_t := -1.0
	for i in frames.size():
		if frames[i].planted_count() < 4:
			first_lift_t = times[i]
			break
	if first_lift_t <= 0.0:
		return 0.0
	var base_com := frames[0].com_offset
	var first_shift_t := first_lift_t
	for i in frames.size():
		if times[i] >= first_lift_t:
			break
		if Vector2(frames[i].com_offset.x - base_com.x, frames[i].com_offset.z - base_com.z).length() > 0.008:
			first_shift_t = times[i]
			break
	return maxf(0.0, first_lift_t - first_shift_t)

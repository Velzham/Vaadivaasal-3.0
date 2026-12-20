class_name BullConstraintSolver
extends RefCounted
## Mandatory anatomical constraint engine and constrained analytical limb IK
## for the Kangayam (Stride03) 62-bone skeleton.
##
## Operates purely on bone math + cached rest geometry so full motion trajectories
## can be validated fast and headlessly without mutating scene nodes until applied.

const LEG_NAMES := ["LF", "RF", "LH", "RH"]
const LEG_PREFIXES := ["fN", "fF", "hN", "hF"]
const SPINE_CHAIN := ["spine1", "spine1b", "spine2", "spine2b", "chest", "chestb"]
const NECK_CHAIN := ["neck1", "neck2", "head"]
const NON_ANATOMICAL_PREFIXES := ["ctl_", "Cannon.", "IK."]

var profile: BullAnatomyProfile
var enforce_mandatory: bool = true ## Always true in normal authoring mode
var ground_fn: Callable = func(_x: float, _z: float) -> float: return 0.0

var _ready := false
var _bone_count := 0
var _bone_names: Array[String] = []
var _id_by_name: Dictionary = {}
var _parents: PackedInt32Array = PackedInt32Array()
var _children: Array[Array] = []
var _rest_local: Array[Transform3D] = []
var _rest_local_rot: Array[Quaternion] = []
var _rest_global: Array[Transform3D] = []
var _legs: Array[Dictionary] = []
var _anatomical_bones: Array[String] = []

func setup_from_skeleton(sk: Skeleton3D, in_profile: BullAnatomyProfile = null) -> void:
	profile = in_profile if in_profile != null else BullAnatomyProfile.create_kangayam_default()
	_bone_count = sk.get_bone_count()
	_bone_names.clear()
	_id_by_name.clear()
	_parents.resize(_bone_count)
	_children.clear()
	_rest_local.clear()
	_rest_local_rot.clear()
	_rest_global.clear()
	_anatomical_bones.clear()

	for i in _bone_count:
		var nm := sk.get_bone_name(i)
		_bone_names.append(nm)
		_id_by_name[nm] = i
		_parents[i] = sk.get_bone_parent(i)
		_children.append([])
		var rl := sk.get_bone_rest(i)
		_rest_local.append(rl)
		_rest_local_rot.append(rl.basis.get_rotation_quaternion().normalized())
		_rest_global.append(sk.get_bone_global_rest(i))
		if not _is_helper_bone(nm) and nm != "root":
			_anatomical_bones.append(nm)

	for i in _bone_count:
		var p := _parents[i]
		if p >= 0:
			_children[p].append(i)

	_build_leg_geometry()
	_ready = true

func is_ready() -> bool:
	return _ready

func get_anatomical_bones() -> Array[String]:
	return _anatomical_bones

func get_bone_id(bone_name: String) -> int:
	return int(_id_by_name.get(bone_name, -1))

func get_rest_local_rot(bone_name: String) -> Quaternion:
	var id := get_bone_id(bone_name)
	return _rest_local_rot[id] if id >= 0 else Quaternion.IDENTITY

func get_rest_global(bone_name: String) -> Transform3D:
	var id := get_bone_id(bone_name)
	return _rest_global[id] if id >= 0 else Transform3D.IDENTITY

func create_neutral_pose() -> BullPose:
	var p := BullPose.new()
	p.pose_name = "neutral_stand"
	p.rig_version = profile.rig_version
	p.breed = profile.breed_name
	p.posture_mode = BullPose.POSTURE_GROUNDED
	p.com_offset = Vector3.ZERO
	p.hoof_contacts = [true, true, true, true]
	for i in _bone_count:
		var nm := _bone_names[i]
		if not _is_helper_bone(nm) and nm != "root":
			p.bone_rotations[nm] = _rest_local_rot[i]
	var fk := compute_fk(p)
	for j in 4:
		var hid := int(_legs[j].hoof_id)
		var sole := (fk[hid].origin - Vector3(0.0, profile.hoof_sole_offset, 0.0)) * profile.rig_scale
		sole.y = ground_fn.call(sole.x, sole.z)
		p.hoof_targets[j] = sole
	return p

func _is_helper_bone(nm: String) -> bool:
	for pre in NON_ANATOMICAL_PREFIXES:
		if nm.begins_with(pre):
			return true
	return false

func _build_leg_geometry() -> void:
	_legs.clear()
	for j in 4:
		var front := j < 2
		var pre: String = LEG_PREFIXES[j]
		var names := ["scap", "hum", "rad", "can", "pas", "hoof"] if front else ["fem", "tib", "mt", "pas", "hoof"]
		var ids: Array[int] = []
		var origins: Array[Vector3] = []
		for nm in names:
			var bid := get_bone_id(pre + "_" + nm)
			ids.append(bid)
			origins.append(_rest_global[bid].origin)
		var k := 1 if front else 0 # shoulder or hip index
		var top := origins[k]
		var fet := origins[k + 3]
		var d := (fet - top).normalized()
		var f := Vector3(0, 0, 1).slide(d).normalized()
		var a := [
			_ang(origins[k + 1] - origins[k], d, f),
			_ang(origins[k + 2] - origins[k + 1], d, f),
			_ang(origins[k + 3] - origins[k + 2], d, f),
		]
		var L := [
			(origins[k + 1] - origins[k]).length(),
			(origins[k + 2] - origins[k + 1]).length(),
			(origins[k + 3] - origins[k + 2]).length(),
		]
		var pastern := origins[k + 4] - origins[k + 3]
		var g := {
			"front": front,
			"pre": pre,
			"ids": ids,
			"k": k,
			"hoof_id": ids[ids.size() - 1],
			"L": L,
			"pastern": pastern,
			"neutral_skel": Vector3(origins[k + 4].x, profile.hoof_sole_offset, origins[k + 4].z),
			"top_rest": top,
			"scap_ang0": atan2(origins[k + 4].z - origins[0].z, -(origins[k + 4].y - origins[0].y)) if front else 0.0,
		}
		if front:
			g["kappa0"] = a[2] - a[1]
			g["hum_rest"] = atan2(origins[k + 1].z - top.z, top.y - origins[k + 1].y)
			g["max_len"] = (L[0] + _lower(L[1], L[2], g["kappa0"]).x) * 0.985 + pastern.length()
		else:
			g["delta"] = a[2] - a[0]
			var w := Vector2(L[0] * cos(a[0]) + L[2] * cos(a[2]), L[0] * sin(a[0]) + L[2] * sin(a[2]))
			g["a1"] = w.length()
			g["eps"] = a[0] - atan2(w.y, w.x)
			g["max_len"] = (g["a1"] + L[1]) * 0.985 + pastern.length()
		_legs.append(g)

static func _lower(l2: float, l3: float, kappa: float) -> Vector2:
	var v := Vector2(l2 + l3 * cos(kappa), l3 * sin(kappa))
	return Vector2(v.length(), atan2(v.y, v.x))

static func _ang(x: Vector3, d: Vector3, f: Vector3) -> float:
	return atan2(x.dot(f), x.dot(d))

static func _rot_vec(x: Vector3, n: Vector3, a: float) -> Vector3:
	return x * cos(a) + n.cross(x) * sin(a)

# ------------------------------------------------------------------ Swing-Twist Anatomical Decomposition

## Extracts anatomical rest-relative angles in degrees: Vector3(pitch_x, twist_y, yaw_z).
func get_joint_angles_deg(pose: BullPose, bone_name: String) -> Vector3:
	var id := get_bone_id(bone_name)
	if id < 0:
		return Vector3.ZERO
	var q_rest := _rest_local_rot[id]
	var q_pose := pose.get_bone_rot(bone_name, q_rest)
	var q_delta := (q_rest.inverse() * q_pose).normalized()
	return _quat_to_anatomical_deg(q_delta)

## Sets anatomical rest-relative angles in degrees, immediately clamping to joint limits if mandatory.
func set_joint_angles_deg(pose: BullPose, bone_name: String, angles_deg: Vector3) -> Dictionary:
	var id := get_bone_id(bone_name)
	if id < 0:
		return {"clamped": false, "angles": angles_deg, "violation": null}
	var lim: Dictionary = profile.joint_limits.get(bone_name, {})
	var target := angles_deg
	var violation = null
	if enforce_mandatory and not lim.is_empty():
		var cx := clampf(target.x, float(lim.min_pitch_deg), float(lim.max_pitch_deg))
		var cy := clampf(target.y, float(lim.min_twist_deg), float(lim.max_twist_deg))
		var cz := clampf(target.z, float(lim.min_yaw_deg), float(lim.max_yaw_deg))
		if absf(cx - target.x) > 0.25 or absf(cy - target.y) > 0.25 or absf(cz - target.z) > 0.25:
			violation = {
				"code": "JOINT_LIMIT",
				"severity": "error",
				"bone": bone_name,
				"message": "%s clamped from (%.1f, %.1f, %.1f) deg to (%.1f, %.1f, %.1f) deg (%s)" % [
					bone_name, target.x, target.y, target.z, cx, cy, cz, str(lim.get("notes", ""))
				],
				"clamped_from": target,
				"clamped_to": Vector3(cx, cy, cz),
			}
		target = Vector3(cx, cy, cz)
	var q_delta := _anatomical_deg_to_quat(target)
	pose.set_bone_rot(bone_name, (_rest_local_rot[id] * q_delta).normalized())
	return {"clamped": violation != null, "angles": target, "violation": violation}

static func _quat_to_anatomical_deg(q_in: Quaternion) -> Vector3:
	var q := q_in.normalized()
	if q.w < 0.0:
		q = -q
	var q_twist := Quaternion(0.0, q.y, 0.0, q.w)
	if q_twist.length_squared() < 1e-8:
		q_twist = Quaternion.IDENTITY
	else:
		q_twist = q_twist.normalized()
	var q_swing := (q * q_twist.inverse()).normalized()
	if q_swing.w < 0.0:
		q_swing = -q_swing
	var twist_rad := wrapf(2.0 * atan2(q_twist.y, q_twist.w), -PI, PI)
	var half_ang := acos(clampf(q_swing.w, -1.0, 1.0))
	var swing_rad := 2.0 * half_ang
	var xz := Vector2(q_swing.x, q_swing.z)
	var pitch_rad := 0.0
	var yaw_rad := 0.0
	if xz.length_squared() > 1e-10 and swing_rad > 1e-6:
		var dir := xz.normalized()
		pitch_rad = dir.x * swing_rad
		yaw_rad = dir.y * swing_rad
	return Vector3(rad_to_deg(pitch_rad), rad_to_deg(twist_rad), rad_to_deg(yaw_rad))

static func _anatomical_deg_to_quat(deg: Vector3) -> Quaternion:
	var pitch := deg_to_rad(deg.x)
	var twist := deg_to_rad(deg.y)
	var yaw := deg_to_rad(deg.z)
	var sv := Vector2(pitch, yaw)
	var sang := sv.length()
	var q_swing := Quaternion.IDENTITY
	if sang > 1e-7:
		var axis := Vector3(sv.x / sang, 0.0, sv.y / sang)
		q_swing = Quaternion(axis, sang)
	var q_twist := Quaternion(Vector3.UP, twist)
	return (q_swing * q_twist).normalized()

# ------------------------------------------------------------------ Forward Kinematics & Application

## Pure-math forward kinematics in skeleton space (fixed bone lengths enforced).
func compute_fk(pose: BullPose) -> Array[Transform3D]:
	var fk: Array[Transform3D] = []
	fk.resize(_bone_count)
	for i in _bone_count:
		var nm := _bone_names[i]
		var loc := _rest_local[i]
		if pose.bone_rotations.has(nm):
			loc.basis = Basis(pose.bone_rotations[nm])
		if nm == "com":
			loc.origin = _rest_local[i].origin + pose.com_offset
		var p := _parents[i]
		fk[i] = (fk[p] * loc) if p >= 0 else loc
	return fk

## Applies a validated pose onto a live Skeleton3D, locking all non-COM bone lengths.
func apply_pose_to_skeleton(sk: Skeleton3D, pose: BullPose) -> void:
	sk.reset_bone_poses()
	for i in _bone_count:
		var nm := _bone_names[i]
		if _is_helper_bone(nm) or nm == "root":
			continue
		sk.set_bone_pose_position(i, _rest_local[i].origin + (pose.com_offset if nm == "com" else Vector3.ZERO))
		if pose.bone_rotations.has(nm):
			sk.set_bone_pose_rotation(i, pose.bone_rotations[nm])

## Captures a BullPose from a Skeleton3D's current pose.
func capture_from_skeleton(sk: Skeleton3D, pose_name: String = "captured") -> BullPose:
	var p := create_neutral_pose()
	p.pose_name = pose_name
	var com_id := get_bone_id("com")
	if com_id >= 0:
		p.com_offset = sk.get_bone_pose_position(com_id) - _rest_local[com_id].origin
	for nm in _anatomical_bones:
		var id := get_bone_id(nm)
		p.bone_rotations[nm] = sk.get_bone_pose_rotation(id).normalized()
	return p

# ------------------------------------------------------------------ Mandatory Full Pose Validation & Projection

## Validates and projects `in_pose` onto the nearest anatomically and physically valid pose.
## Never allows invalid joint bends, reverse leg angles, broken bone lengths, or ground sinking.
func validate_and_project(in_pose: BullPose, actor_xform: Transform3D = Transform3D.IDENTITY, options: Dictionary = {}) -> Dictionary:
	var pose := in_pose.duplicate_pose()
	var violations: Array[Dictionary] = []
	var scale := profile.rig_scale
	var basis_world := actor_xform.basis.orthonormalized()
	var world_xform := Transform3D(basis_world * Basis.from_scale(Vector3.ONE * scale), actor_xform.origin)
	var adjust_ground: bool = bool(options.get("project_ground", true))
	var adjust_self_collision: bool = bool(options.get("project_collisions", true))
	var enforce_balance: bool = bool(options.get("enforce_balance", false))
	var com_accel_xz: Vector2 = options.get("com_accel_xz", Vector2.ZERO)

	# 1. Fixed bone lengths are implicit in BullPose (only com_offset translates).
	#    Ensure every anatomical bone exists and is normalized.
	for nm in _anatomical_bones:
		if not pose.bone_rotations.has(nm):
			pose.bone_rotations[nm] = get_rest_local_rot(nm)
		else:
			pose.bone_rotations[nm] = pose.bone_rotations[nm].normalized()

	# 2. Per-joint rotational limits on anatomical local axes (blocks reverse bending & twist).
	for nm in _anatomical_bones:
		var ang := get_joint_angles_deg(pose, nm)
		var res := set_joint_angles_deg(pose, nm, ang)
		if res.violation != null:
			violations.append(res.violation)

	# 3. Coupled constraints: hind reciprocal apparatus, spine chain, neck chain, fore clearance.
	_enforce_coupled_constraints(pose, violations)

	# 4. Self-intersection checks across major body regions.
	var fk := compute_fk(pose)
	_check_and_project_self_intersections(pose, fk, world_xform, adjust_self_collision, violations)
	fk = compute_fk(pose)

	# 5. Hoof-ground collision and contact constraints.
	_check_and_project_ground_contacts(pose, fk, world_xform, adjust_ground, violations)
	fk = compute_fk(pose)

	# 6. Centre-of-mass, weight distribution, and balance check.
	var balance := _evaluate_balance(pose, fk, world_xform, com_accel_xz)
	if not balance.balanced:
		violations.append({
			"code": "BALANCE_WARNING",
			"severity": "error" if enforce_balance else "warning",
			"bone": "com",
			"message": balance.reason,
			"world_pos": balance.com_world,
		})
		if enforce_balance and balance.support_hull.size() >= 2:
			_project_com_toward_support(pose, balance, world_xform)
			fk = compute_fk(pose)
			balance = _evaluate_balance(pose, fk, world_xform, com_accel_xz)

	var has_error := false
	for v in violations:
		if v.get("severity", "error") == "error":
			has_error = true
			break

	var explanations: PackedStringArray = []
	for v in violations:
		explanations.append(str(v.get("message", "")))

	return {
		"valid": not has_error,
		"projected_pose": pose,
		"violations": violations,
		"explanation": "\n".join(explanations) if not explanations.is_empty() else "Anatomically valid pose.",
		"fk": fk,
		"com_world": balance.com_world,
		"com_proj": balance.com_proj,
		"support_hull": balance.support_hull,
		"com_margin": balance.com_margin,
		"limb_weights": balance.limb_weights,
		"hoof_soles": balance.hoof_soles,
	}

func _enforce_coupled_constraints(pose: BullPose, violations: Array[Dictionary]) -> void:
	# A. Hind reciprocal apparatus (stifle +X flex coupled with hock -X flex)
	var max_disc: float = float(profile.coupled_limits.hind_reciprocal.max_discrepancy_deg)
	for side_idx in [2, 3]:
		var pre: String = LEG_PREFIXES[side_idx]
		var tib_ang := get_joint_angles_deg(pose, pre + "_tib")
		var mt_ang := get_joint_angles_deg(pose, pre + "_mt")
		var disc := tib_ang.x + mt_ang.x
		if absf(disc) > max_disc:
			var excess := (absf(disc) - max_disc) * signf(disc)
			tib_ang.x -= excess * 0.5
			mt_ang.x -= excess * 0.5
			set_joint_angles_deg(pose, pre + "_tib", tib_ang)
			set_joint_angles_deg(pose, pre + "_mt", mt_ang)
			violations.append({
				"code": "COUPLED_RECIPROCAL_APPARATUS",
				"severity": "error",
				"bone": pre + "_mt",
				"message": "%s stifle-hock reciprocal apparatus discrepancy %.1f deg exceeded +-%.1f deg; projected to compatible flex." % [LEG_NAMES[side_idx], disc, max_disc],
			})

	# B. Forelimb shoulder-elbow clearance
	var max_hum_rad: float = float(profile.coupled_limits.fore_clearance.max_hum_plus_rad_deg)
	for side_idx in [0, 1]:
		var pre: String = LEG_PREFIXES[side_idx]
		var hum_ang := get_joint_angles_deg(pose, pre + "_hum")
		var rad_ang := get_joint_angles_deg(pose, pre + "_rad")
		if hum_ang.x + rad_ang.x > max_hum_rad:
			var ex := (hum_ang.x + rad_ang.x - max_hum_rad)
			hum_ang.x -= ex * 0.5
			rad_ang.x -= ex * 0.5
			set_joint_angles_deg(pose, pre + "_hum", hum_ang)
			set_joint_angles_deg(pose, pre + "_rad", rad_ang)
			violations.append({
				"code": "COUPLED_FORE_CLEARANCE",
				"severity": "error",
				"bone": pre + "_rad",
				"message": "%s shoulder retraction + elbow extension jammed against thorax; projected." % LEG_NAMES[side_idx],
			})

	# C. Spinal chain cumulative limits + adjacent S-kink damping
	var sp_cfg: Dictionary = profile.coupled_limits.spine_chain
	_enforce_chain_limits(
		pose,
		sp_cfg.bones,
		float(sp_cfg.max_total_extension_deg),
		float(sp_cfg.max_total_flexion_deg),
		float(sp_cfg.max_total_lateral_deg),
		float(sp_cfg.max_total_twist_deg),
		float(sp_cfg.get("max_adjacent_pitch_reversal_deg", 12.0)),
		"SPINE_CHAIN_LIMIT",
		violations
	)

	# D. Neck + Head cumulative limits
	var nk_cfg: Dictionary = profile.coupled_limits.neck_chain
	_enforce_chain_limits(
		pose,
		nk_cfg.bones,
		float(nk_cfg.max_total_extension_deg),
		float(nk_cfg.max_total_flexion_deg),
		float(nk_cfg.max_total_lateral_deg),
		float(nk_cfg.max_total_twist_deg),
		999.0,
		"NECK_CHAIN_LIMIT",
		violations
	)

func _enforce_chain_limits(
	pose: BullPose,
	bones: Array,
	max_ext: float,
	max_flex: float,
	max_lat: float,
	max_twist: float,
	max_adj_rev: float,
	code: String,
	violations: Array[Dictionary]
) -> void:
	var angs: Array[Vector3] = []
	var sum_p := 0.0
	var sum_y := 0.0
	var sum_t := 0.0
	for b in bones:
		var a := get_joint_angles_deg(pose, str(b))
		angs.append(a)
		sum_p += a.x
		sum_t += a.y
		sum_y += a.z

	var changed := false
	if sum_p < -max_ext and sum_p < -0.01:
		var k := -max_ext / sum_p
		for i in angs.size():
			if angs[i].x < 0.0:
				angs[i].x *= k
		changed = true
	elif sum_p > max_flex and sum_p > 0.01:
		var k := max_flex / sum_p
		for i in angs.size():
			if angs[i].x > 0.0:
				angs[i].x *= k
		changed = true

	if absf(sum_y) > max_lat:
		var k := max_lat / absf(sum_y)
		for i in angs.size():
			angs[i].z *= k
		changed = true

	if absf(sum_t) > max_twist:
		var k := max_twist / absf(sum_t)
		for i in angs.size():
			angs[i].y *= k
		changed = true

	if max_adj_rev < 180.0:
		for i in angs.size() - 1:
			if angs[i].x * angs[i + 1].x < 0.0 and absf(angs[i].x - angs[i + 1].x) > max_adj_rev:
				var avg := (angs[i].x + angs[i + 1].x) * 0.5
				angs[i].x = lerpf(angs[i].x, avg, 0.55)
				angs[i + 1].x = lerpf(angs[i + 1].x, avg, 0.55)
				changed = true

	if changed:
		for i in bones.size():
			set_joint_angles_deg(pose, str(bones[i]), angs[i])
		violations.append({
			"code": code,
			"severity": "error",
			"bone": str(bones[bones.size() - 1]),
			"message": "%s cumulative curvature exceeded anatomical limit; distributed & clamped." % code,
		})

func _check_and_project_self_intersections(
	pose: BullPose,
	fk: Array[Transform3D],
	world_xform: Transform3D,
	project: bool,
	violations: Array[Dictionary]
) -> void:
	var regions: Array[Dictionary] = []
	for r in profile.body_regions:
		var ia := get_bone_id(str(r.bone_a))
		var ib := get_bone_id(str(r.bone_b))
		if ia < 0 or ib < 0:
			continue
		var pa := fk[ia] * Vector3(r.offset_a)
		var pb := fk[ib] * Vector3(r.offset_b)
		regions.append({
			"id": str(r.id),
			"group": str(r.group),
			"pa": pa,
			"pb": pb,
			"radius": float(r.radius),
		})

	for i in regions.size():
		for k in range(i + 1, regions.size()):
			var ra: Dictionary = regions[i]
			var rb: Dictionary = regions[k]
			if not _should_collide_pair(ra, rb):
				continue
			var res := _closest_points_segments(ra.pa, ra.pb, rb.pa, rb.pb)
			var dist: float = res.dist
			var min_dist: float = ra.radius + rb.radius
			if dist < min_dist - 0.012:
				var pen := min_dist - dist
				var mid_world: Vector3 = world_xform * ((res.p1 + res.p2) * 0.5)
				violations.append({
					"code": "SELF_INTERSECTION",
					"severity": "error",
					"bone": _group_driver_bone(rb.group),
					"region_a": ra.id,
					"region_b": rb.id,
					"penetration_m": pen * profile.rig_scale,
					"world_pos": mid_world,
					"message": "Self-intersection between %s and %s (%.1f cm overlap)." % [ra.id, rb.id, pen * profile.rig_scale * 100.0],
				})
				if project:
					_resolve_group_collision(pose, ra, rb, pen)

func _should_collide_pair(ra: Dictionary, rb: Dictionary) -> bool:
	var ga: String = ra.group
	var gb: String = rb.group
	if ga == gb:
		return false
	# Upper limb segments attach directly to torso sockets; tail attaches directly to pelvis.
	if (ga == "torso" and ra.id != "brisket_mass" and rb.id.ends_with("_upper")) or (gb == "torso" and rb.id != "brisket_mass" and ra.id.ends_with("_upper")):
		return false
	if (ra.id == "trunk_pelvis" and gb == "tail") or (rb.id == "trunk_pelvis" and ga == "tail"):
		return false
	if (ra.id == "brisket_mass" and rb.id.ends_with("_upper")) or (rb.id == "brisket_mass" and ra.id.ends_with("_upper")):
		return false
	return _should_collide_groups(ga, gb)

func _should_collide_groups(ga: String, gb: String) -> bool:
	if ga == gb:
		return false
	var pair := [ga, gb]
	pair.sort()
	# Adjacent anatomical joints naturally meet at sockets; exclude immediate neighbors.
	var key: String = str(pair[0]) + "|" + str(pair[1])
	match key:
		"neck|torso", "head|neck":
			return false
		"leg_LF|torso", "leg_RF|torso":
			return true # Only lower legs vs torso should trigger (upper legs attach to shoulder)
		"leg_LH|torso", "leg_RH|torso":
			return true
		"leg_LF|leg_RF", "leg_LH|leg_RH", "leg_LF|leg_LH", "leg_RF|leg_RH":
			return true
		"head|torso", "head|leg_LF", "head|leg_RF":
			return true
		"leg_LH|tail", "leg_RH|tail", "tail|torso":
			return true
	return false

func _group_driver_bone(grp: String) -> String:
	match grp:
		"head": return "head"
		"neck": return "neck2"
		"leg_LF": return "fN_hum"
		"leg_RF": return "fF_hum"
		"leg_LH": return "hN_fem"
		"leg_RH": return "hF_fem"
		"tail": return "tail1"
	return "com"

func _resolve_group_collision(pose: BullPose, ra: Dictionary, rb: Dictionary, pen: float) -> void:
	# Skip upper-leg vs torso socket proximity
	if (ra.group == "torso" and rb.id.ends_with("_upper")) or (rb.group == "torso" and ra.id.ends_with("_upper")):
		return
	var push_deg := clampf(rad_to_deg(pen / 0.35), 4.0, 28.0)
	if (ra.group == "leg_LF" and rb.group == "leg_RF") or (ra.group == "leg_RF" and rb.group == "leg_LF"):
		var fN := get_joint_angles_deg(pose, "fN_hum")
		var fF := get_joint_angles_deg(pose, "fF_hum")
		fN.z -= push_deg * 0.5 # LF abducts with -Z
		fF.z += push_deg * 0.5 # RF abducts with +Z
		set_joint_angles_deg(pose, "fN_hum", fN)
		set_joint_angles_deg(pose, "fF_hum", fF)
	elif (ra.group == "leg_LH" and rb.group == "leg_RH") or (ra.group == "leg_RH" and rb.group == "leg_LH"):
		var hN := get_joint_angles_deg(pose, "hN_fem")
		var hF := get_joint_angles_deg(pose, "hF_fem")
		hN.z -= push_deg * 0.5
		hF.z += push_deg * 0.5
		set_joint_angles_deg(pose, "hN_fem", hN)
		set_joint_angles_deg(pose, "hF_fem", hF)
	elif ra.group == "head" or rb.group == "head":
		var nk := get_joint_angles_deg(pose, "neck2")
		nk.x -= push_deg * 0.8 # lift head out of brisket/legs
		set_joint_angles_deg(pose, "neck2", nk)
	elif ra.group == "tail" or rb.group == "tail":
		var tl := get_joint_angles_deg(pose, "tail1")
		tl.x -= push_deg
		set_joint_angles_deg(pose, "tail1", tl)

static func _closest_points_segments(p1: Vector3, q1: Vector3, p2: Vector3, q2: Vector3) -> Dictionary:
	var d1 := q1 - p1
	var d2 := q2 - p2
	var r := p1 - p2
	var a := d1.dot(d1)
	var e := d2.dot(d2)
	var f := d2.dot(r)
	var s := 0.0
	var t := 0.0
	if a <= 1e-8 and e <= 1e-8:
		return {"p1": p1, "p2": p2, "dist": p1.distance_to(p2)}
	if a <= 1e-8:
		t = clampf(f / e, 0.0, 1.0)
	else:
		var c := d1.dot(r)
		if e <= 1e-8:
			s = clampf(-c / a, 0.0, 1.0)
		else:
			var b := d1.dot(d2)
			var denom := a * e - b * b
			if denom != 0.0:
				s = clampf((b * f - c * e) / denom, 0.0, 1.0)
			t = (b * s + f) / e
			if t < 0.0:
				t = 0.0
				s = clampf(-c / a, 0.0, 1.0)
			elif t > 1.0:
				t = 1.0
				s = clampf((b - c) / a, 0.0, 1.0)
	var c1 := p1 + d1 * s
	var c2 := p2 + d2 * t
	return {"p1": c1, "p2": c2, "dist": c1.distance_to(c2)}

func _check_and_project_ground_contacts(
	pose: BullPose,
	fk: Array[Transform3D],
	world_xform: Transform3D,
	project: bool,
	violations: Array[Dictionary]
) -> void:
	var tol: float = float(profile.physical_limits.ground_penetration_tol_m)
	var max_pen := 0.0
	var pen_legs: Array[int] = []
	var sole_worlds: Array[Vector3] = []
	sole_worlds.resize(4)

	for j in 4:
		var hid := int(_legs[j].hoof_id)
		var sole_w := world_xform * (fk[hid].origin - Vector3(0.0, profile.hoof_sole_offset, 0.0))
		sole_worlds[j] = sole_w
		var gy: float = ground_fn.call(sole_w.x, sole_w.z)
		if sole_w.y < gy - tol:
			var pen := gy - sole_w.y
			max_pen = maxf(max_pen, pen)
			pen_legs.append(j)
			violations.append({
				"code": "GROUND_PENETRATION",
				"severity": "error",
				"bone": LEG_PREFIXES[j] + "_hoof",
				"world_pos": sole_w,
				"message": "%s hoof penetrates ground by %.1f cm." % [LEG_NAMES[j], pen * 100.0],
			})

	# Check head / distal joints against ground too
	var head_id := get_bone_id("head")
	if head_id >= 0:
		var muzzle_w := world_xform * (fk[head_id] * Vector3(0.0, 0.20, 0.06))
		var hgy: float = ground_fn.call(muzzle_w.x, muzzle_w.z)
		if muzzle_w.y < hgy - tol:
			violations.append({
				"code": "GROUND_PENETRATION",
				"severity": "error",
				"bone": "head",
				"world_pos": muzzle_w,
				"message": "Head/muzzle penetrates ground by %.1f cm." % [(hgy - muzzle_w.y) * 100.0],
			})
			if project:
				var nk := get_joint_angles_deg(pose, "neck2")
				nk.x -= 12.0
				set_joint_angles_deg(pose, "neck2", nk)

	if project and not pen_legs.is_empty():
		if pose.posture_mode == BullPose.POSTURE_AIRBORNE or pen_legs.size() >= 2:
			pose.com_offset.y += max_pen / profile.rig_scale
		else:
			for j in pen_legs:
				var tgt := sole_worlds[j]
				tgt.y = ground_fn.call(tgt.x, tgt.z)
				solve_constrained_limb_ik(pose, j, tgt, world_xform, 0.25)

	# Airborne poses must not require or keep planted ground flags
	if pose.posture_mode == BullPose.POSTURE_AIRBORNE:
		for j in 4:
			pose.hoof_contacts[j] = false
	elif pose.posture_mode == BullPose.POSTURE_REARING:
		pose.hoof_contacts[0] = false
		pose.hoof_contacts[1] = false

func _evaluate_balance(
	pose: BullPose,
	fk: Array[Transform3D],
	world_xform: Transform3D,
	com_accel_xz: Vector2
) -> Dictionary:
	# Compute weighted world COM
	var com_skel := Vector3.ZERO
	var total_m := 0.0
	for bname in profile.segment_masses:
		var bid := get_bone_id(str(bname))
		if bid < 0:
			continue
		var m: float = float(profile.segment_masses[bname])
		com_skel += fk[bid].origin * m
		total_m += m
	if total_m > 0.0:
		com_skel /= total_m
	var com_world := world_xform * com_skel
	var gy_com: float = ground_fn.call(com_world.x, com_world.z)
	var com_h := maxf(0.2, com_world.y - gy_com)
	# Dynamic Zero-Moment Point (ZMP) shift when accelerating
	var zmp_xz := Vector2(com_world.x, com_world.z) - (com_h / 9.81) * com_accel_xz

	var hoof_soles: Array[Vector3] = []
	var planted_pts: PackedVector2Array = PackedVector2Array()
	var planted_ids: Array[int] = []
	for j in 4:
		var hid := int(_legs[j].hoof_id)
		var sole := world_xform * (fk[hid].origin - Vector3(0.0, profile.hoof_sole_offset, 0.0))
		hoof_soles.append(sole)
		var gy: float = ground_fn.call(sole.x, sole.z)
		if pose.hoof_contacts[j] and absf(sole.y - gy) <= 0.06:
			planted_pts.append(Vector2(sole.x, sole.z))
			planted_ids.append(j)

	var hull := _convex_hull_2d(planted_pts)
	var margin := _signed_distance_to_hull(zmp_xz, hull)
	var limb_weights: Array[float] = [0.0, 0.0, 0.0, 0.0]
	if not planted_ids.is_empty():
		var inv_sum := 0.0
		var raw: Array[float] = []
		for idx in planted_ids:
			var p2 := Vector2(hoof_soles[idx].x, hoof_soles[idx].z)
			var w := 1.0 / maxf(0.08, p2.distance_to(zmp_xz))
			raw.append(w)
			inv_sum += w
		for k in planted_ids.size():
			limb_weights[planted_ids[k]] = raw[k] / inv_sum

	var balanced := true
	var reason := ""
	match pose.posture_mode:
		BullPose.POSTURE_AIRBORNE:
			balanced = true
		BullPose.POSTURE_REARING:
			if not (pose.hoof_contacts[2] or pose.hoof_contacts[3]):
				balanced = false
				reason = "Rearing posture requires at least one hind hoof planted."
			elif margin < float(profile.physical_limits.rear_com_margin_min_m):
				balanced = false
				reason = "Rear-up COM too far outside hind support (margin %.2f m)." % margin
		BullPose.POSTURE_DYNAMIC:
			if planted_ids.size() == 1 and margin < -0.22:
				balanced = false
				reason = "Dynamic pose COM/ZMP exceeds recovery margin (%.2f m)." % margin
		_:
			# GROUNDED_STATIC
			if planted_ids.size() < 2:
				balanced = false
				reason = "Grounded static pose requires at least 2 planted hooves (use Airborne or Rearing mode for lifted poses)."
			elif margin < float(profile.physical_limits.static_com_margin_min_m):
				balanced = false
				reason = "COM lies %.1f cm outside planted support polygon; bull would tip." % (-margin * 100.0)

	return {
		"balanced": balanced,
		"reason": reason,
		"com_world": com_world,
		"com_proj": Vector3(zmp_xz.x, gy_com + 0.012, zmp_xz.y),
		"support_hull": hull,
		"com_margin": margin,
		"limb_weights": limb_weights,
		"hoof_soles": hoof_soles,
	}

func _project_com_toward_support(pose: BullPose, balance: Dictionary, world_xform: Transform3D) -> void:
	var hull: PackedVector2Array = balance.support_hull
	if hull.is_empty():
		return
	var centroid := Vector2.ZERO
	for pt in hull:
		centroid += pt
	centroid /= float(hull.size())
	var cur := Vector2(balance.com_world.x, balance.com_world.z)
	var delta_w := centroid - cur
	var move_w := delta_w * 0.55
	var inv_b := world_xform.basis.inverse()
	var move_skel := inv_b * Vector3(move_w.x, 0.0, move_w.y)
	pose.com_offset.x += move_skel.x
	pose.com_offset.z += move_skel.z

# ------------------------------------------------------------------ Constrained Analytical Limb IK

## Solves analytical 3-link leg IK for `leg_idx` (0=LF, 1=RF, 2=LH, 3=RH) toward `target_world`,
## then enforces per-joint and reciprocal apparatus limits so IK never reverse-bends the limb.
func solve_constrained_limb_ik(
	pose: BullPose,
	leg_idx: int,
	target_world: Vector3,
	actor_xform: Transform3D = Transform3D.IDENTITY,
	fold_amount: float = 0.0
) -> Dictionary:
	var scale := profile.rig_scale
	var basis_world := actor_xform.basis.orthonormalized()
	var world_xform := Transform3D(basis_world * Basis.from_scale(Vector3.ONE * scale), actor_xform.origin)
	var inv := world_xform.affine_inverse()

	var g: Dictionary = _legs[leg_idx]
	var ids: Array[int] = g.ids
	var k: int = int(g.k)
	var L: Array = g.L
	var fk := compute_fk(pose)

	var target_skel := inv * (target_world + Vector3.UP * profile.hoof_sole_offset * scale)
	var swing := clampf(fold_amount, 0.0, 1.0)
	var curl := 0.85 * pow(swing, 1.25)
	var pastern: Vector3 = Basis(Vector3.RIGHT, curl) * g.pastern
	var fet := target_skel - pastern
	var top := fk[ids[k]].origin
	var hp := fet - top

	var a1: float = float(g.get("a1", 0.0))
	var eps: float = float(g.get("eps", 0.0))
	var delta: float = float(g.get("delta", 0.0))
	var len_low := 0.0
	var lam := 0.0
	var flex := 0.0

	if g.front:
		flex = 1.20 * pow(swing, 1.15)
		var lw := _lower(L[1], L[2], g.kappa0 - flex)
		len_low = lw.x
		lam = lw.y
		var reach: float = (float(L[0]) + len_low) * 0.992
		if hp.length() > reach:
			hp = hp.limit_length(reach)
		var min_r := absf(L[0] - len_low) + 0.02
		if hp.length() < min_r:
			hp = hp.normalized() * min_r
	else:
		var hf := 0.55 * swing
		var w2 := Vector2(L[0] + L[2] * cos(g.delta - hf), L[2] * sin(g.delta - hf))
		a1 = w2.length()
		eps = -atan2(w2.y, w2.x)
		delta = g.delta - hf
		var reach: float = (a1 + float(L[1])) * 0.992
		if hp.length() > reach:
			hp = hp.limit_length(reach)
		var min_r := absf(a1 - L[1]) + 0.02
		if hp.length() < min_r:
			hp = hp.normalized() * min_r

	var c := maxf(hp.length(), 0.05)
	var d := hp / c
	var f := Vector3(0, 0, 1).slide(d)
	if f.length_squared() < 1e-6:
		f = Vector3(0, 1, 0).slide(d)
	f = f.normalized()
	var n := d.cross(f).normalized()

	var p1: Vector3
	var p2: Vector3
	var p3: Vector3
	if g.front:
		c = clampf(c, absf(L[0] - len_low) + 0.002, L[0] + len_low - 0.001)
		var alpha := acos(clampf((L[0] * L[0] + c * c - len_low * len_low) / (2.0 * L[0] * c), -1.0, 1.0))
		var hum := _rot_vec(d, n, -alpha)
		p1 = top + hum * L[0]
		var low := ((top + d * c) - p1).normalized()
		var rad := _rot_vec(low, n, -lam)
		p2 = p1 + rad * L[1]
		var can := _rot_vec(rad, n, g.kappa0 - flex)
		p3 = p2 + can * L[2]
	else:
		c = clampf(c, absf(a1 - L[1]) + 0.002, a1 + L[1] - 0.001)
		var alpha := acos(clampf((a1 * a1 + c * c - L[1] * L[1]) / (2.0 * a1 * c), -1.0, 1.0))
		var wdir := _rot_vec(d, n, alpha)
		var u := _rot_vec(wdir, n, eps)
		p1 = top + u * L[0]
		var wend := top + wdir * a1
		var tib := ((top + d * c) - wend).normalized()
		p2 = p1 + tib * L[1]
		var m := _rot_vec(u, n, delta)
		p3 = p2 + m * L[2]

	# Convert solved global segments back into local bone rotations aligned cleanly to the hinge plane (-n = +X)
	var x_plane := -n
	_aim_pose_bone_in_plane(pose, fk, ids[k], top, p1, x_plane)
	fk = compute_fk(pose)
	_aim_pose_bone_in_plane(pose, fk, ids[k + 1], p1, p2, x_plane)
	fk = compute_fk(pose)
	_aim_pose_bone_in_plane(pose, fk, ids[k + 2], p2, p3, x_plane)
	fk = compute_fk(pose)
	_aim_pose_bone_in_plane(pose, fk, ids[k + 3], p3, p3 + pastern, x_plane)

	# Keep hoof sole level with ground when planted
	fk = compute_fk(pose)
	var hoof_id := ids[k + 4]
	var hoof_parent := _parents[hoof_id]
	var parent_b := fk[hoof_parent].basis.orthonormalized()
	var rest_hoof_b := _rest_global[hoof_id].basis.orthonormalized()
	var desired_hoof_b := Basis(Vector3.RIGHT, curl * 0.5) * rest_hoof_b
	pose.set_bone_rot(_bone_names[hoof_id], (parent_b.inverse() * desired_hoof_b).get_rotation_quaternion().normalized())

	# Mandatory clamp through joint + coupled limits (without re-calling IK infinitely)
	var v_list: Array[Dictionary] = []
	for bid in ids:
		var bnm := _bone_names[bid]
		var ang := get_joint_angles_deg(pose, bnm)
		var r := set_joint_angles_deg(pose, bnm, ang)
		if r.violation != null:
			v_list.append(r.violation)
	_enforce_coupled_constraints(pose, v_list)
	pose.hoof_targets[leg_idx] = target_world
	return {"clamped": not v_list.is_empty(), "violations": v_list}

func _aim_pose_bone_in_plane(pose: BullPose, fk: Array[Transform3D], bone_id: int, a: Vector3, b: Vector3, plane_x: Vector3) -> void:
	var want_y := (b - a)
	if want_y.length_squared() < 1e-8:
		return
	want_y = want_y.normalized()
	var x_axis := plane_x.slide(want_y)
	if x_axis.length_squared() < 1e-8:
		x_axis = Vector3.RIGHT.slide(want_y)
	x_axis = x_axis.normalized()
	var z_axis := x_axis.cross(want_y).normalized()
	var new_global := Basis(x_axis, want_y, z_axis).orthonormalized()
	var p := _parents[bone_id]
	var parent_global := fk[p].basis.orthonormalized() if p >= 0 else Basis.IDENTITY
	var new_local_q := (parent_global.inverse() * new_global).get_rotation_quaternion().normalized()
	pose.set_bone_rot(_bone_names[bone_id], new_local_q)

# ------------------------------------------------------------------ Mirror Pose

## Symmetrically mirrors a pose across the sagittal (YZ) plane: swaps LF<->RF, LH<->RH,
## ear_L<->ear_R, horn_L<->horn_R, and negates lateral yaw (Z) & axial twist (Y) on midline bones.
func mirror_pose(in_pose: BullPose) -> BullPose:
	var out := in_pose.duplicate_pose()
	out.com_offset.x = -out.com_offset.x
	out.root_yaw = -out.root_yaw

	var c0 := out.hoof_contacts[0]
	out.hoof_contacts[0] = out.hoof_contacts[1]
	out.hoof_contacts[1] = c0
	var c2 := out.hoof_contacts[2]
	out.hoof_contacts[2] = out.hoof_contacts[3]
	out.hoof_contacts[3] = c2

	var t0 := out.hoof_targets[0]
	out.hoof_targets[0] = Vector3(-out.hoof_targets[1].x, out.hoof_targets[1].y, out.hoof_targets[1].z)
	out.hoof_targets[1] = Vector3(-t0.x, t0.y, t0.z)
	var t2 := out.hoof_targets[2]
	out.hoof_targets[2] = Vector3(-out.hoof_targets[3].x, out.hoof_targets[3].y, out.hoof_targets[3].z)
	out.hoof_targets[3] = Vector3(-t2.x, t2.y, t2.z)

	var mirrored_angles: Dictionary = {}
	for bnm in _anatomical_bones:
		var ang := get_joint_angles_deg(in_pose, bnm)
		var dst := bnm
		if bnm.begins_with("fN_"):
			dst = "fF_" + bnm.substr(3)
		elif bnm.begins_with("fF_"):
			dst = "fN_" + bnm.substr(3)
		elif bnm.begins_with("hN_"):
			dst = "hF_" + bnm.substr(3)
		elif bnm.begins_with("hF_"):
			dst = "hN_" + bnm.substr(3)
		elif bnm == "ear_L":
			dst = "ear_R"
		elif bnm == "ear_R":
			dst = "ear_L"
		elif bnm == "horn_L":
			dst = "horn_R"
		elif bnm == "horn_R":
			dst = "horn_L"
		# Sagittal X stays identical; lateral Z and axial twist Y negate!
		mirrored_angles[dst] = Vector3(ang.x, -ang.y, -ang.z)

	for dst in mirrored_angles:
		set_joint_angles_deg(out, dst, mirrored_angles[dst])
	return out

# ------------------------------------------------------------------ 2D Hull & Signed Distance Helpers

static func _convex_hull_2d(pts: PackedVector2Array) -> PackedVector2Array:
	if pts.size() <= 2:
		return pts
	var sorted: Array[Vector2] = []
	for p in pts:
		sorted.append(p)
	sorted.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.x < b.x or (is_equal_approx(a.x, b.x) and a.y < b.y)
	)
	var lower: Array[Vector2] = []
	for p in sorted:
		while lower.size() >= 2 and _cross2(lower[lower.size() - 2], lower[lower.size() - 1], p) <= 0.0:
			lower.pop_back()
		lower.append(p)
	var upper: Array[Vector2] = []
	for idx in range(sorted.size() - 1, -1, -1):
		var p: Vector2 = sorted[idx]
		while upper.size() >= 2 and _cross2(upper[upper.size() - 2], upper[upper.size() - 1], p) <= 0.0:
			upper.pop_back()
		upper.append(p)
	lower.pop_back()
	upper.pop_back()
	var hull := PackedVector2Array()
	for p in lower:
		hull.append(p)
	for p in upper:
		hull.append(p)
	return hull

static func _cross2(o: Vector2, a: Vector2, b: Vector2) -> float:
	return (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)

static func _signed_distance_to_hull(p: Vector2, hull: PackedVector2Array) -> float:
	if hull.is_empty():
		return -999.0
	if hull.size() == 1:
		return -p.distance_to(hull[0])
	if hull.size() == 2:
		var ab := hull[1] - hull[0]
		var t := clampf((p - hull[0]).dot(ab) / maxf(ab.length_squared(), 1e-8), 0.0, 1.0)
		return -p.distance_to(hull[0] + ab * t)
	var inside := true
	var min_edge_dist := INF
	for i in hull.size():
		var a := hull[i]
		var b := hull[(i + 1) % hull.size()]
		var edge := b - a
		if edge.cross(p - a) < 0.0:
			inside = false
		var t := clampf((p - a).dot(edge) / maxf(edge.length_squared(), 1e-8), 0.0, 1.0)
		var d := p.distance_to(a + edge * t)
		min_edge_dist = minf(min_edge_dist, d)
	return min_edge_dist if inside else -min_edge_dist

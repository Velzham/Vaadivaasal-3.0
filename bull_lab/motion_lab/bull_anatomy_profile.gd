class_name BullAnatomyProfile
extends Resource
## Breed-specific anatomical constraint profile for the Kangayam (Stride03) rig.
## Stores per-joint rotational bounds on anatomical local axes, coupled-joint rules,
## body-region collision capsules, segment mass weights, and calibration provenance.
##
## IMPORTANT: Do not present unvalidated estimates as scientifically validated.
## Every constraint group carries a `calibration_source` tag:
##   - "skeleton_rest": measured directly from Stride03.glb rest geometry
##   - "footage_C16515": measured from RTMPose AP-10K analysis of C16515 Kangayam footage
##   - "veterinary_bovine_ref": based on standard bovine/ungulate joint anatomy (e.g. hinge vs ball-socket, reciprocal apparatus)
##   - "provisional_estimate": authored biomechanical bound pending multi-clip Kangayam footage validation

@export var breed_name: String = "Kangayam"
@export var rig_version: String = "Stride03_v1_62bones"
@export var rig_scale: float = 1.49
@export var hoof_sole_offset: float = 0.068 ## Skeleton-space height of hoof bone above mesh sole (measured from Stride03 rest)

## Bone name -> { min_pitch, max_pitch, min_yaw, max_yaw, min_twist, max_twist, source, notes }
## Local axes in Stride03 skeleton:
##   +X = sagittal pitch (for spine/neck/head: +X flexes/noses down, -X extends/raises; for limbs see notes)
##   +Y = longitudinal bone axis (twist)
##   +Z = lateral yaw (+Z bends toward bull's right / -X; -Z bends toward bull's left / +X)
@export var joint_limits: Dictionary = {}

## Coupled constraints (spine cumulative, neck cumulative, reciprocal apparatus, forelimb clearance)
@export var coupled_limits: Dictionary = {}

## Body region capsules/spheres for self-intersection checks in skeleton space
## Each entry: { id, bone_a, offset_a, bone_b, offset_b, radius, group, source }
@export var body_regions: Array[Dictionary] = []

## Approximate anatomical segment mass fractions (summing to 1.0)
## Bone name -> mass fraction. Calibrated to zebu/Kangayam forehand-heavy (~58% fore / 42% hind) distribution.
@export var segment_masses: Dictionary = {}

## Physical director & motion validation limits
@export var physical_limits: Dictionary = {}

@export_multiline var calibration_notes: String = ""

static func create_kangayam_default() -> BullAnatomyProfile:
	var p := BullAnatomyProfile.new()
	p.breed_name = "Kangayam"
	p.rig_version = "Stride03_v1_62bones"
	p.rig_scale = 1.49
	p.hoof_sole_offset = 0.068
	p.calibration_notes = (
		"Kangayam (Stride03 62-bone rig) profile.\n"
		+ "- Hoof sole offset (0.068 skel / 0.1013 m world) and rest joint angles measured from Stride03.glb.\n"
		+ "- Hind hip-hock-hoof range (110-150 deg), fore angle range (128-173 deg), trunk pitch (+-4 deg) calibrated against RTMPose AP-10K C16515.\n"
		+ "- Joint hinge directions and hind reciprocal apparatus (stifle-hock coupling) follow bovine veterinary anatomy.\n"
		+ "- Individual vertebral limits, abduction/twist caps, and speed/acceleration bounds are provisional estimates pending additional Kangayam clips (B35217, C17442)."
	)

	# Joint limits in degrees relative to Stride03 rest orientation.
	# Hinge/plane conventions verified directly on Stride03.glb bone axes:
	# - Spine/Neck/Head: +X = ventroflexion (head down / hunch), -X = dorsiflexion (head up / hollow)
	# - Fore scapula (f*_scap): +X = retract/swing back, -X = protract/swing forward
	# - Fore humerus/shoulder (f*_hum, rest 97.2 deg): +X = flex/retract elbow up-back, -X = extend/protract forward
	# - Fore radius/elbow (f*_rad, rest 117.0 deg): -X = flex (close angle), +X = extend (max +58 deg -> ~175 deg, prevents reverse hyperextension)
	# - Fore carpus/knee (f*_can, rest 153.6 deg): +X = flex (fold cannon back toward forearm, up to +122 deg), -X = extend (max -22 deg -> ~176 deg, prevents reverse forward knee bend!)
	# - Fore pastern/fetlock (f*_pas, rest 164.3 deg): +X = palmar flex (curl hoof back), -X = dorsiflex (sink under weight, max -32 deg)
	# - Hind femur/hip (h*_fem): -X = flex (draw stifle forward/up), +X = extend (drive leg backward in push/kick)
	# - Hind tibia/stifle (h*_tib, rest 100.6 deg): +X = flex (fold stifle), -X = extend (max -68 deg -> ~169 deg, prevents reverse bend!)
	# - Hind metatarsus/hock (h*_mt, rest 123.7 deg): -X = flex (fold hock forward/up), +X = extend (straighten hock, max +50 deg -> ~174 deg, prevents reverse bend!)
	# - Hind pastern/fetlock (h*_pas, rest 175.2 deg): +X = plantar flex (curl), -X = dorsiflex (max -28 deg)
	p.joint_limits = {
		"com": _lim(-62.0, 52.0, -35.0, 35.0, -35.0, 35.0, "provisional_estimate", "Whole-body COM orientation (pitch -X rears nose up)"),
		"pelvis": _lim(-35.0, 35.0, -16.0, 16.0, -16.0, 16.0, "provisional_estimate", "Pelvic tilt & yaw relative to COM"),
		"spine1": _lim(-8.0, 9.0, -7.0, 7.0, -5.0, 5.0, "provisional_estimate", "Caudal lumbar segment"),
		"spine1b": _lim(-8.0, 9.0, -7.0, 7.0, -5.0, 5.0, "provisional_estimate", "Mid lumbar segment"),
		"spine2": _lim(-7.0, 8.0, -6.0, 6.0, -5.0, 5.0, "provisional_estimate", "Lumbar-thoracic transition"),
		"spine2b": _lim(-6.0, 7.0, -6.0, 6.0, -5.0, 5.0, "provisional_estimate", "Mid thoracic / withers"),
		"chest": _lim(-5.0, 6.0, -5.0, 5.0, -4.0, 4.0, "provisional_estimate", "Cranial ribcage (restricted by ribs)"),
		"chestb": _lim(-5.0, 6.0, -5.0, 5.0, -4.0, 4.0, "provisional_estimate", "Cranial thorax / shoulder girdle mount"),
		"neck1": _lim(-38.0, 48.0, -36.0, 36.0, -18.0, 18.0, "provisional_estimate", "Lower cervical (caudal neck base)"),
		"neck2": _lim(-36.0, 44.0, -34.0, 34.0, -20.0, 20.0, "provisional_estimate", "Upper cervical"),
		"head": _lim(-38.0, 42.0, -28.0, 28.0, -24.0, 24.0, "provisional_estimate", "Atlanto-occipital + cranial head pose"),
		"hump": _lim(-5.0, 5.0, -4.0, 4.0, -3.0, 3.0, "veterinary_bovine_ref", "Cervicothoracic hump tissue wobble only"),
		"brisket": _lim(-4.0, 4.0, -3.0, 3.0, -2.0, 2.0, "veterinary_bovine_ref", "Sternal brisket mass"),
		"groin": _lim(-3.0, 3.0, -3.0, 3.0, -2.0, 2.0, "veterinary_bovine_ref", "Inguinal tissue"),
		"horn_L": _lim(0.0, 0.0, 0.0, 0.0, 0.0, 0.0, "veterinary_bovine_ref", "Rigid bony horn core"),
		"horn_R": _lim(0.0, 0.0, 0.0, 0.0, 0.0, 0.0, "veterinary_bovine_ref", "Rigid bony horn core"),
		"ear_L": _lim(-35.0, 35.0, -45.0, 45.0, -25.0, 25.0, "provisional_estimate", "Pinna mobility"),
		"ear_R": _lim(-35.0, 35.0, -45.0, 45.0, -25.0, 25.0, "provisional_estimate", "Pinna mobility"),
		"dew1": _lim(-25.0, 25.0, -28.0, 28.0, -15.0, 15.0, "provisional_estimate", "Upper dewlap pendulum"),
		"dew2": _lim(-28.0, 28.0, -32.0, 32.0, -15.0, 15.0, "provisional_estimate", "Mid dewlap"),
		"dew3": _lim(-30.0, 30.0, -35.0, 35.0, -15.0, 15.0, "provisional_estimate", "Lower dewlap"),

		# Forelimbs: Left (fN, +X side: abduct = -Z, adduct = +Z) and Right (fF, -X side: abduct = +Z, adduct = -Z)
		"fN_scap": _lim(-24.0, 22.0, -14.0, 10.0, -10.0, 10.0, "veterinary_bovine_ref", "Scapular glide along ribcage"),
		"fN_hum": _lim(-45.0, 52.0, -22.0, 12.0, -16.0, 16.0, "veterinary_bovine_ref", "Shoulder (glenohumeral) joint"),
		"fN_rad": _lim(-72.0, 58.0, -6.0, 6.0, -6.0, 6.0, "skeleton_rest", "Elbow hinge: -X flexes, +X extends to ~175 deg max"),
		"fN_can": _lim(-22.0, 122.0, -6.0, 6.0, -5.0, 5.0, "skeleton_rest", "Carpus hinge: +X folds back, -X blocked at -22 deg to prevent reverse bend"),
		"fN_pas": _lim(-32.0, 75.0, -8.0, 8.0, -6.0, 6.0, "veterinary_bovine_ref", "Fore fetlock/pastern"),
		"fN_hoof": _lim(-35.0, 40.0, -10.0, 10.0, -10.0, 10.0, "provisional_estimate", "Distal interphalangeal / hoof pitch"),

		"fF_scap": _lim(-24.0, 22.0, -10.0, 14.0, -10.0, 10.0, "veterinary_bovine_ref", "Scapular glide along ribcage"),
		"fF_hum": _lim(-45.0, 52.0, -12.0, 22.0, -16.0, 16.0, "veterinary_bovine_ref", "Shoulder (glenohumeral) joint"),
		"fF_rad": _lim(-72.0, 58.0, -6.0, 6.0, -6.0, 6.0, "skeleton_rest", "Elbow hinge: -X flexes, +X extends to ~175 deg max"),
		"fF_can": _lim(-22.0, 122.0, -6.0, 6.0, -5.0, 5.0, "skeleton_rest", "Carpus hinge: +X folds back, -X blocked at -22 deg to prevent reverse bend"),
		"fF_pas": _lim(-32.0, 75.0, -8.0, 8.0, -6.0, 6.0, "veterinary_bovine_ref", "Fore fetlock/pastern"),
		"fF_hoof": _lim(-35.0, 40.0, -10.0, 10.0, -10.0, 10.0, "provisional_estimate", "Distal interphalangeal / hoof pitch"),

		# Hindlimbs: Left (hN, +X side: abduct = -Z, adduct = +Z) and Right (hF, -X side: abduct = +Z, adduct = -Z)
		"hN_fem": _lim(-55.0, 58.0, -24.0, 12.0, -16.0, 16.0, "footage_C16515", "Hip (coxofemoral) joint"),
		"hN_tib": _lim(-68.0, 55.0, -6.0, 6.0, -6.0, 6.0, "skeleton_rest", "Stifle hinge: +X flexes, -X extends to ~169 deg max"),
		"hN_mt": _lim(-62.0, 50.0, -6.0, 6.0, -5.0, 5.0, "footage_C16515", "Hock (tarsus) hinge: -X flexes, +X extends to ~174 deg max"),
		"hN_pas": _lim(-28.0, 72.0, -8.0, 8.0, -6.0, 6.0, "veterinary_bovine_ref", "Hind fetlock/pastern"),
		"hN_hoof": _lim(-35.0, 40.0, -10.0, 10.0, -10.0, 10.0, "provisional_estimate", "Hind hoof pitch"),

		"hF_fem": _lim(-55.0, 58.0, -12.0, 24.0, -16.0, 16.0, "footage_C16515", "Hip (coxofemoral) joint"),
		"hF_tib": _lim(-68.0, 55.0, -6.0, 6.0, -6.0, 6.0, "skeleton_rest", "Stifle hinge: +X flexes, -X extends to ~169 deg max"),
		"hF_mt": _lim(-62.0, 50.0, -6.0, 6.0, -5.0, 5.0, "footage_C16515", "Hock (tarsus) hinge: -X flexes, +X extends to ~174 deg max"),
		"hF_pas": _lim(-28.0, 72.0, -8.0, 8.0, -6.0, 6.0, "veterinary_bovine_ref", "Hind fetlock/pastern"),
		"hF_hoof": _lim(-35.0, 40.0, -10.0, 10.0, -10.0, 10.0, "provisional_estimate", "Hind hoof pitch"),
	}

	# Tail chain (6 segments)
	for i in range(1, 7):
		var bname := "tail%d" % i
		var flex := 38.0 if i <= 2 else 34.0
		var lat := 42.0 if i <= 2 else 36.0
		p.joint_limits[bname] = _lim(-flex, flex, -lat, lat, -15.0, 15.0, "provisional_estimate", "Coccygeal tail segment %d" % i)

	p.coupled_limits = {
		"spine_chain": {
			"bones": ["spine1", "spine1b", "spine2", "spine2b", "chest", "chestb"],
			"max_total_extension_deg": 24.0, # -X total hollowing
			"max_total_flexion_deg": 30.0,   # +X total arching/hunching
			"max_total_lateral_deg": 32.0,   # |Z| total lateral curve
			"max_total_twist_deg": 20.0,     # |Y| total axial twist
			"max_adjacent_pitch_reversal_deg": 10.0, # prevents sharp S-kinks
			"max_adjacent_yaw_reversal_deg": 9.0,
			"source": "provisional_estimate",
		},
		"neck_chain": {
			"bones": ["neck1", "neck2", "head"],
			"max_total_extension_deg": 82.0, # -X (head up, e.g. head toss / rear)
			"max_total_flexion_deg": 102.0,  # +X (head down, rooting / threat)
			"max_total_lateral_deg": 78.0,   # |Z| look left/right
			"max_total_twist_deg": 48.0,     # |Y| head roll
			"source": "provisional_estimate",
		},
		"hind_reciprocal": {
			# Bovine reciprocal apparatus: stifle flexion (+X on tib) and hock flexion (-X on mt) move together.
			# Thus (tib_pitch_deg + mt_pitch_deg) stays within [-18, +22] deg (since +tib and -mt cancel when flexing together!).
			"max_discrepancy_deg": 22.0,
			"source": "veterinary_bovine_ref",
		},
		"fore_clearance": {
			# Prevents humerus retraction + extreme elbow extension pushing elbow into ribcage/abdomen
			"max_hum_plus_rad_deg": 72.0,
			"source": "veterinary_bovine_ref",
		},
	}

	# Self-intersection capsules in skeleton space (unscaled; multiplied by rig_scale at runtime).
	p.body_regions = [
		{"id": "trunk_thorax", "bone_a": "chest", "offset_a": Vector3(0, 0.05, 0.0), "bone_b": "spine2", "offset_b": Vector3(0, 0.0, 0.0), "radius": 0.14, "group": "torso", "source": "skeleton_rest"},
		{"id": "trunk_pelvis", "bone_a": "pelvis", "offset_a": Vector3(0, 0.08, 0.0), "bone_b": "spine1", "offset_b": Vector3(0, 0.02, 0.0), "radius": 0.135, "group": "torso", "source": "skeleton_rest"},
		{"id": "brisket_mass", "bone_a": "chestb", "offset_a": Vector3(0, 0.04, 0.16), "bone_b": "neck1", "offset_b": Vector3(0, 0.08, 0.16), "radius": 0.075, "group": "torso", "source": "skeleton_rest"},
		{"id": "hump_mass", "bone_a": "spine2b", "offset_a": Vector3(0, 0.05, -0.18), "bone_b": "chest", "offset_b": Vector3(0, 0.05, -0.16), "radius": 0.085, "group": "torso", "source": "skeleton_rest"},
		{"id": "neck_core", "bone_a": "neck1", "offset_a": Vector3(0, 0.04, 0.0), "bone_b": "neck2", "offset_b": Vector3(0, 0.12, 0.0), "radius": 0.12, "group": "neck", "source": "skeleton_rest"},
		{"id": "head_cranium", "bone_a": "head", "offset_a": Vector3(0, 0.04, 0.0), "bone_b": "head", "offset_b": Vector3(0, 0.22, 0.06), "radius": 0.105, "group": "head", "source": "skeleton_rest"},
		{"id": "horn_left", "bone_a": "head", "offset_a": Vector3(0.06, 0.10, -0.06), "bone_b": "head", "offset_b": Vector3(0.16, 0.26, -0.16), "radius": 0.035, "group": "head", "source": "skeleton_rest"},
		{"id": "horn_right", "bone_a": "head", "offset_a": Vector3(-0.06, 0.10, -0.06), "bone_b": "head", "offset_b": Vector3(-0.16, 0.26, -0.16), "radius": 0.035, "group": "head", "source": "skeleton_rest"},

		{"id": "fore_L_upper", "bone_a": "fN_hum", "offset_a": Vector3.ZERO, "bone_b": "fN_rad", "offset_b": Vector3.ZERO, "radius": 0.065, "group": "leg_LF", "source": "skeleton_rest"},
		{"id": "fore_L_lower", "bone_a": "fN_rad", "offset_a": Vector3(0, 0.04, 0), "bone_b": "fN_hoof", "offset_b": Vector3.ZERO, "radius": 0.035, "group": "leg_LF", "source": "skeleton_rest"},
		{"id": "fore_R_upper", "bone_a": "fF_hum", "offset_a": Vector3.ZERO, "bone_b": "fF_rad", "offset_b": Vector3.ZERO, "radius": 0.065, "group": "leg_RF", "source": "skeleton_rest"},
		{"id": "fore_R_lower", "bone_a": "fF_rad", "offset_a": Vector3(0, 0.04, 0), "bone_b": "fF_hoof", "offset_b": Vector3.ZERO, "radius": 0.035, "group": "leg_RF", "source": "skeleton_rest"},

		{"id": "hind_L_upper", "bone_a": "hN_fem", "offset_a": Vector3.ZERO, "bone_b": "hN_tib", "offset_b": Vector3.ZERO, "radius": 0.072, "group": "leg_LH", "source": "skeleton_rest"},
		{"id": "hind_L_lower", "bone_a": "hN_mt", "offset_a": Vector3.ZERO, "bone_b": "hN_hoof", "offset_b": Vector3.ZERO, "radius": 0.035, "group": "leg_LH", "source": "skeleton_rest"},
		{"id": "hind_R_upper", "bone_a": "hF_fem", "offset_a": Vector3.ZERO, "bone_b": "hF_tib", "offset_b": Vector3.ZERO, "radius": 0.072, "group": "leg_RH", "source": "skeleton_rest"},
		{"id": "hind_R_lower", "bone_a": "hF_mt", "offset_a": Vector3.ZERO, "bone_b": "hF_hoof", "offset_b": Vector3.ZERO, "radius": 0.035, "group": "leg_RH", "source": "skeleton_rest"},

		{"id": "tail_mid", "bone_a": "tail2", "offset_a": Vector3.ZERO, "bone_b": "tail5", "offset_b": Vector3.ZERO, "radius": 0.024, "group": "tail", "source": "skeleton_rest"},
	]

	# Mass distribution (forehand ~58%, hindquarters ~42% in standing Kangayam bull)
	p.segment_masses = {
		"pelvis": 0.16,
		"spine1": 0.08,
		"spine1b": 0.08,
		"spine2": 0.09,
		"spine2b": 0.10,
		"chest": 0.13,
		"chestb": 0.11,
		"hump": 0.04,
		"neck1": 0.06,
		"neck2": 0.04,
		"head": 0.05,
		"fN_rad": 0.015,
		"fF_rad": 0.015,
		"hN_tib": 0.015,
		"hF_tib": 0.015,
	}

	p.physical_limits = {
		"min_duration_s": 0.25,
		"max_duration_s": 12.0,
		"max_joint_omega_deg_s": 680.0,  # peak angular velocity limit (e.g. fast kick/head toss)
		"max_com_speed_m_s": 9.2,
		"max_com_vert_speed_m_s": 4.2,
		"max_com_accel_m_s2": 16.0,
		"planted_hoof_drift_tol_m": 0.012,
		"ground_penetration_tol_m": 0.008,
		"static_com_margin_min_m": -0.035,
		"rear_com_margin_min_m": -0.18,
		"source": "provisional_estimate",
	}
	return p

static func _lim(min_p: float, max_p: float, min_y: float, max_y: float, min_t: float, max_t: float, src: String, notes: String) -> Dictionary:
	return {
		"min_pitch_deg": min_p,
		"max_pitch_deg": max_p,
		"min_yaw_deg": min_y,
		"max_yaw_deg": max_y,
		"min_twist_deg": min_t,
		"max_twist_deg": max_t,
		"source": src,
		"notes": notes,
	}

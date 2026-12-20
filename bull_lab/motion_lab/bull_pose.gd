class_name BullPose
extends Resource
## Editable anatomical bull pose stored separately from synthesized animation clips.
## Bone lengths are immutable (enforced by BullConstraintSolver); only local bone rotations
## and the COM translation offset are authored.

const POSTURE_GROUNDED := "grounded_static"
const POSTURE_DYNAMIC := "dynamic_transition"
const POSTURE_REARING := "rearing"
const POSTURE_AIRBORNE := "airborne"

const LEG_NAMES := ["LF", "RF", "LH", "RH"]

@export var pose_name: String = "untitled"
@export var rig_version: String = "Stride03_v1_62bones"
@export var breed: String = "Kangayam"
@export var posture_mode: String = POSTURE_GROUNDED
@export var com_offset: Vector3 = Vector3.ZERO ## Skeleton-space delta from com rest origin
@export var root_yaw: float = 0.0 ## Radians, actor yaw offset in Lab space
@export var bone_rotations: Dictionary = {} ## String (bone name) -> Quaternion (local pose rotation)
@export var hoof_contacts: Array[bool] = [true, true, true, true] ## [LF, RF, LH, RH]
@export var hoof_targets: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO] ## Optional world-space IK targets
@export var blend_shapes: Dictionary = {} ## String -> float
@export_multiline var notes: String = ""

static func create_neutral(rest_rotations: Dictionary = {}) -> BullPose:
	var p := BullPose.new()
	p.pose_name = "neutral_stand"
	p.posture_mode = POSTURE_GROUNDED
	p.com_offset = Vector3.ZERO
	p.hoof_contacts = [true, true, true, true]
	for bname in rest_rotations:
		p.bone_rotations[bname] = rest_rotations[bname]
	return p

func duplicate_pose() -> BullPose:
	var p := BullPose.new()
	p.pose_name = pose_name
	p.rig_version = rig_version
	p.breed = breed
	p.posture_mode = posture_mode
	p.com_offset = com_offset
	p.root_yaw = root_yaw
	p.bone_rotations = bone_rotations.duplicate()
	p.hoof_contacts = hoof_contacts.duplicate()
	p.hoof_targets = hoof_targets.duplicate()
	p.blend_shapes = blend_shapes.duplicate()
	p.notes = notes
	return p

func get_bone_rot(bone_name: String, fallback: Quaternion = Quaternion.IDENTITY) -> Quaternion:
	if bone_rotations.has(bone_name):
		return bone_rotations[bone_name]
	return fallback

func set_bone_rot(bone_name: String, q: Quaternion) -> void:
	bone_rotations[bone_name] = q.normalized()

func planted_count() -> int:
	var n := 0
	for c in hoof_contacts:
		if c:
			n += 1
	return n

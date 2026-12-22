class_name HoldPose
extends SkeletonModifier3D
## The bull's body while a man hangs on him. Last modifier on the bull.
##   clip    a clip at an exact time (launch_reversal, buck, rear), in step with the root path in struggle.gd
##   none    the pose of BullRig, which runs before this one
## On top: the neck reaches for the man. Every change of source is carried over by the last drawn pose, so nothing pops.

var clip: Animation            # null: keep the pose of BullRig
var clip_t := 0.0
var neck := Vector3.ZERO       # rad: x turn (+ to his left), y down, z roll
var bend := 0.0                # rad: the ribcage follows the neck

var _tracks := {}              # clip -> [[bone, rotation track, position track], ...]
var _rot: Array[Quaternion] = []
var _pos: Array[Vector3] = []
var _off_r: Array[Quaternion] = []
var _off_p: Array[Vector3] = []
var _ease := 1.0
var _ease_len := .14
var _jump := false

## Call when the source of the pose changes.
func carry_over(seconds := .14) -> void:
	_jump = true
	_ease_len = seconds

## Forget the last pose: the bull was put on a new place.
func drop() -> void:
	_jump = false
	_ease = 1.0

func _table(sk: Skeleton3D) -> Array:
	if not _tracks.has(clip):
		var rows := []
		for i in sk.get_bone_count():
			var path := NodePath("Rig/Skeleton3D:" + sk.get_bone_name(i))
			rows.append([i, clip.find_track(path, Animation.TYPE_ROTATION_3D), clip.find_track(path, Animation.TYPE_POSITION_3D)])
		_tracks[clip] = rows
	return _tracks[clip]

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if clip != null:
		for r in _table(sk):
			sk.set_bone_pose_rotation(r[0], clip.rotation_track_interpolate(r[1], clip_t) if r[1] >= 0 else sk.get_bone_rest(r[0]).basis.get_rotation_quaternion())
			sk.set_bone_pose_position(r[0], clip.position_track_interpolate(r[2], clip_t) if r[2] >= 0 else sk.get_bone_rest(r[0]).origin)
	if absf(bend) > .001:
		_turn(sk, "spine2", bend, 0.0, 0.0)
	if neck.length_squared() > .00001:
		for share in [["neck1", .42], ["neck2", .28], ["head", .30]]:
			_turn(sk, share[0], neck.x * share[1], neck.y * share[1], neck.z * share[1])
	var n := sk.get_bone_count()
	if _rot.size() != n:
		_rot.resize(n)
		_pos.resize(n)
		_off_r.resize(n)
		_off_p.resize(n)
		_jump = false
		_ease = 1.0
	if _jump:
		_jump = false
		_ease = 0.0
		for i in n:
			_off_r[i] = (_rot[i] * sk.get_bone_pose_rotation(i).inverse()).normalized()
			_off_p[i] = _pos[i] - sk.get_bone_pose_position(i)
	_ease = minf(1.0, _ease + get_process_delta_time() / _ease_len)
	var w := 1.0 - smoothstep(0.0, 1.0, _ease)
	for i in n:
		if w > .001:
			sk.set_bone_pose_rotation(i, Quaternion.IDENTITY.slerp(_off_r[i], w) * sk.get_bone_pose_rotation(i))
			sk.set_bone_pose_position(i, sk.get_bone_pose_position(i) + _off_p[i] * w)
		_rot[i] = sk.get_bone_pose_rotation(i)
		_pos[i] = sk.get_bone_pose_position(i)

func _turn(sk: Skeleton3D, bone: String, yaw: float, down: float, roll: float) -> void:
	var i := sk.find_bone(bone)
	var g := sk.get_bone_global_pose(i)
	g.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, down) * Basis(Vector3.BACK, roll) * g.basis
	sk.set_bone_global_pose(i, g)

class_name BullBody
extends RefCounted
## The layer between the clips and the step rig, for the duel. BullRig calls it twice in each frame:
##   trunk()  before the legs are solved: the clip shapes spine, hips and the leg that acts; lean and weight shift; hips follow late
##   finish() after the head: the neck of the duel, then joint limits on spine and neck
## The hooves always belong to BullRig: they stand on their own spots and step by the real ground speed.

const LEGS := ["fN", "fF", "hN", "hF"]
const TRUNK := ["com", "pelvis", "spine1", "spine1b", "spine2", "spine2b", "chest", "chestb"]
const NECK := ["neck1", "neck2", "head"]
const SPINE := {"spine1": .22, "spine1b": .2, "spine2": .2, "spine2b": .2, "chest": .18}
## Largest turn away from the rest pose, rad. Cattle: a stiff back, a free neck.
const LIMIT := {"pelvis": .50, "spine1": .22, "spine1b": .22, "spine2": .24, "spine2b": .24, "chest": .24, "chestb": .24,
	"neck1": .80, "neck2": .62, "head": .70}

## Leg joints, degrees from the rest pose: least, most. Straight, but never past straight, and never folded flat.
const LEG_LIMIT := [
	{"hum": [-58.0, 35.0], "rad": [-72.0, 48.0], "can": [-26.0, 100.0], "pas": [-50.0, 90.0]},
	{"tib": [-56.0, 56.0], "mt": [-60.0, 44.0], "pas": [-50.0, 88.0]}]
const CHAIN := [["scap", "hum", "rad", "can", "pas", "hoof"], ["fem", "tib", "mt", "pas", "hoof"]]

var clip: Animation
var clip_t := 0.0
var weight := 0.0              # share of the clip in the trunk
var legs := false              # the clip also moves its acting leg (paw, stomp, kick)
var neck := Vector3.ZERO       # rad: x turn (+ to his left), y down, z roll
var bend := 0.0
var pitch := 0.0               # rad, + = nose down
var shift := 0.0               # m, the mass forward (+) or back over the haunches (-)
var sink := Vector2.ZERO       # m lower: fore, hind
var rise := 0.0                # m, the forehooves higher than in the clip
var hop := 0.0                 # m, the whole bull off the sand
var sway := 0.0                # m, the mass to his left (+) or right
var leg_k := 1.0               # size of the clip's leg movement
var travel := false            # a hoof in the air comes down under the body, not on its old spot

var _add := {}                 # bone -> Quaternion now
var _com := Vector3.ZERO
var _own := {}                 # leg -> spot of the acting hoof
var _late := {}                # leg -> the clip that it sits out, it was in the air when the clip began to move it
var _ease := {}                # leg -> offset now
var _rows := {}                # clip -> {"rot": {bone: track}, "com": track, "feet": [[Vector3]]}
var _s := 1.0
var _air := 0.0

func reset() -> void:
	_add.clear()
	_own.clear()
	_ease.clear()
	_late.clear()
	_com = Vector3.ZERO

func _table(sk: Skeleton3D) -> Dictionary:
	if _rows.has(clip): return _rows[clip]
	var row := {"rot": {}, "com": -1, "feet": [[], [], [], []]}
	for b in TRUNK + NECK: row.rot[b] = clip.find_track(NodePath("Rig/Skeleton3D:" + b), Animation.TYPE_ROTATION_3D)
	row.com = clip.find_track(NodePath("Rig/Skeleton3D:com"), Animation.TYPE_POSITION_3D)
	for j in 4:
		var chain := []
		var i := sk.find_bone(LEGS[j] + "_hoof")
		while i >= 0:
			var path := NodePath("Rig/Skeleton3D:" + sk.get_bone_name(i))
			chain.push_front([i, clip.find_track(path, Animation.TYPE_ROTATION_3D), clip.find_track(path, Animation.TYPE_POSITION_3D)])
			i = sk.get_bone_parent(i)
		for n in int(clip.length * 60.0) + 2:
			var g := Transform3D.IDENTITY
			var at := minf(n / 60.0, clip.length)
			for c in chain:
				var local := sk.get_bone_rest(c[0])
				if c[1] >= 0: local.basis = Basis(clip.rotation_track_interpolate(c[1], at))
				if c[2] >= 0: local.origin = clip.position_track_interpolate(c[2], at)
				g = g * local
			row.feet[j].append(g.origin)
	_rows[clip] = row
	return row

func _global(sk: Skeleton3D, b: String, by: Basis) -> void:
	var i := sk.find_bone(b)
	var g := sk.get_bone_global_pose(i)
	g.basis = by * g.basis
	sk.set_bone_global_pose(i, g)

func trunk(rig: BullRig, sk: Skeleton3D, X: Transform3D, dt: float) -> void:
	_s = X.basis.get_scale().x
	var row := _table(sk) if clip != null else {}
	# The clip as a change from the rest pose, eased in and out, so no change of clip can pop.
	var k := 1.0 - exp(-dt * 20.0)
	for b in TRUNK + NECK:
		var to := Quaternion.IDENTITY
		if clip != null and row.rot[b] >= 0:
			var rest := sk.get_bone_rest(sk.find_bone(b)).basis.get_rotation_quaternion()
			to = Quaternion.IDENTITY.slerp((rest.inverse() * clip.rotation_track_interpolate(row.rot[b], clip_t)).normalized(), weight)
		_add[b] = (_add.get(b, Quaternion.IDENTITY) as Quaternion).slerp(to, k)
	for b in TRUNK:
		var i := sk.find_bone(b)
		sk.set_bone_pose_rotation(i, (sk.get_bone_pose_rotation(i) * _add[b]).normalized())
	var ci := sk.find_bone("com")
	var lift := Vector3.ZERO
	if clip != null and row.com >= 0: lift = (clip.position_track_interpolate(row.com, clip_t) - sk.get_bone_rest(ci).origin) * weight
	_com = _com.lerp(lift, k)
	# Weight over the haunches in a brake or a launch, nose down in a stop. The hooves do not move with it.
	var g := sk.get_bone_global_pose(ci)
	g.origin += sk.get_bone_global_pose(sk.get_bone_parent(ci)).basis * _com
	g.origin += Vector3(sway, hop - lerpf(sink.y, sink.x, .4), shift) / _s
	if travel: g.origin.y += maxf(0.0, sin(pitch)) * .95      # in a buck the rump goes up, the shoulders do not go down
	g.basis = Basis(Vector3.RIGHT, pitch + (sink.x - sink.y) * .8) * g.basis
	sk.set_bone_global_pose(ci, g)
	# The shoulders lead, the spine bends, the hips come last. The chest stays over the forelegs.
	var chest := sk.find_bone("chestb")
	var was := sk.get_bone_global_pose(chest).origin
	if absf(rig.hip_yaw) > .0005 or absf(bend) > .0005:
		_global(sk, "pelvis", Basis(Vector3.UP, rig.hip_yaw))
		for b in SPINE: _global(sk, b, Basis(Vector3.UP, (bend - rig.hip_yaw) * SPINE[b]))
		var off := was - sk.get_bone_global_pose(chest).origin
		g = sk.get_bone_global_pose(ci)
		g.origin += Vector3(off.x, 0, off.z)
		sk.set_bone_global_pose(ci, g)
	_limit(sk, TRUNK)
	_act_legs(rig, X, row, dt)

# The leg that paws, stomps or kicks follows its clip, from its own spot and back to it.
func _act_legs(rig: BullRig, X: Transform3D, row: Dictionary, dt: float) -> void:
	var turned := X.basis.orthonormalized()
	for j in 4:
		var to := Vector3.ZERO
		if legs and clip != null:
			var n := mini(int(clip_t * 60.0), row.feet[j].size() - 2)
			to = (row.feet[j][n].lerp(row.feet[j][n + 1], clampf(clip_t * 60.0 - n, 0.0, 1.0)) - row.feet[j][0]) * _s * leg_k
			if Vector2(to.x, to.z).length() < .03 and to.y < .02: to = Vector3.ZERO
			to.y = maxf(to.y, 0.0)
			if to != Vector3.ZERO and not rig.planted[j] and _ease.get(j, Vector3.ZERO) == Vector3.ZERO: _late[j] = clip
			if _late.get(j) == clip: to = Vector3.ZERO
			elif j < 2 and to.y > .02: to += Vector3(0, rise * clampf(to.y / .3, 0.0, 1.0), 0)
			if j < 2 and rise > .15 and to.y > .4:
				# High up he strikes the air, one foreleg after the other.
				_air += dt * 5.5
				to += Vector3(0, .09 * sin(_air + j * PI), .10 * cos(_air + j * PI)) * smoothstep(.4, .7, to.y)
		else: _late.erase(j)
		if hop > .005: to.y += hop
		var now: Vector3 = (_ease.get(j, Vector3.ZERO) as Vector3).lerp(to, 1.0 - exp(-dt * 40.0))
		if now.length() < .004: now = Vector3.ZERO
		if travel and rig.planted[j] and to.y <= 0.0 and now.y < .03 and now != Vector3.ZERO:
			# Out of a leap the hoof stays where it meets the sand.
			rig.foot[j] += turned * Vector3(now.x, 0, now.z)
			now = Vector3.ZERO
		_ease[j] = now
		if j < 2 and not rig.planted[j] and sink.x > .05: rig._s_lift[j] = maxf(rig._s_lift[j], .06 + sink.x * .6)      # low in front: the hoof must clear the sand
		if now == Vector3.ZERO or not rig.planted[j]: continue
		if to == Vector3.ZERO and Vector2(now.x, now.z).length() > .025:
			# The act is over or broken off with the hoof away from its spot: he steps back, he does not drag it.
			rig._swing_from[j] = rig.foot[j] + turned * now
			rig._swing_to[j] = rig.foot[j]
			rig.foot[j] = rig._swing_from[j]
			rig.planted[j] = false
			rig._s_prog[j] = 0.0
			rig._s_dur[j] = .24
			rig._s_lift[j] = .06
			rig._s_rush[j] = false
			_ease[j] = Vector3.ZERO
			continue
		if travel and now.y > .08:
			var under: Vector3 = rig._neutral_world(j, X)
			under.y = rig.foot[j].y
			rig.foot[j] = rig.foot[j].lerp(under, 1.0 - exp(-dt * 16.0))
		_own[j] = rig.foot[j]
		rig.foot[j] = rig.foot[j] + turned * now
		rig.planted[j] = false
		rig._anchors[j] = _own[j]
		rig._fold[j] = clampf(now.y / .22, 0.0, 1.0)

func finish(rig: BullRig, sk: Skeleton3D) -> void:
	for b in NECK:
		var i := sk.find_bone(b)
		sk.set_bone_pose_rotation(i, (sk.get_bone_pose_rotation(i) * _add.get(b, Quaternion.IDENTITY)).normalized())
	if neck.length_squared() > .00001:
		for share in [["neck1", .42], ["neck2", .28], ["head", .30]]:
			_global(sk, share[0], Basis(Vector3.UP, neck.x * share[1]) * Basis(Vector3.RIGHT, neck.y * share[1]) * Basis(Vector3.BACK, neck.z * share[1]))
	_limit(sk, NECK)

# deg in the plane of the leg, + = clockwise seen from his left.
static func bend_at(a: Vector3, b: Vector3, c: Vector3) -> float:
	var up := b - a
	var low := c - b
	return rad_to_deg(atan2(up.cross(low).x, up.y * low.y + up.z * low.z))

var _rest_bend := {}

func _joint(sk: Skeleton3D, ids: Array, k: int) -> float:
	var key: int = ids[k]
	if not _rest_bend.has(key):
		_rest_bend[key] = bend_at(sk.get_bone_global_rest(ids[k - 1]).origin, sk.get_bone_global_rest(key).origin, sk.get_bone_global_rest(ids[k + 1]).origin)
	return wrapf(bend_at(sk.get_bone_global_pose(ids[k - 1]).origin, sk.get_bone_global_pose(key).origin, sk.get_bone_global_pose(ids[k + 1]).origin) - float(_rest_bend[key]), -180.0, 180.0)

func _swing(sk: Skeleton3D, id: int, rad: float) -> void:
	var g := sk.get_bone_global_pose(id)
	g.basis = Basis(Vector3.RIGHT, rad) * g.basis
	sk.set_bone_global_pose(id, g)

## Last word on each leg: no joint leaves its range. What one joint gives up, the others take over, so the hoof keeps its spot.
func limit_legs(sk: Skeleton3D) -> void:
	for j in 4:
		var kind := 0 if j < 2 else 1
		var ids: Array = CHAIN[kind].map(func(n): return sk.find_bone(LEGS[j] + "_" + n))
		var last: int = ids.size() - 1
		var hoof := sk.get_bone_global_pose(ids[last])
		var touched := false
		for turn in 9:
			for k in range(1, last):
				var now := _joint(sk, ids, k)
				var most: Array = LEG_LIMIT[kind][CHAIN[kind][k]]
				var to := clampf(now, most[0], most[1])
				if absf(to - now) < .05: continue
				_swing(sk, ids[k], deg_to_rad(to - now))
				touched = true
			if not touched: break
			var miss := sk.get_bone_global_pose(ids[last]).origin - hoof.origin
			if turn == 8 or Vector2(miss.y, miss.z).length() < .002: break
			# Bring the hoof back, from the pastern up to the hip or the elbow.
			for k in range(last - 1, -1 if kind == 1 else 0, -1):
				var at := sk.get_bone_global_pose(ids[k]).origin
				var is_at := sk.get_bone_global_pose(ids[last]).origin - at
				var want := hoof.origin - at
				_swing(sk, ids[k], clampf(atan2(is_at.y * want.z - is_at.z * want.y, is_at.y * want.y + is_at.z * want.z), -.35, .35))
		if touched:
			var g := sk.get_bone_global_pose(ids[last])
			g.basis = hoof.basis
			sk.set_bone_global_pose(ids[last], g)

## After the legs: give the spots back to the step rig.
func release(rig: BullRig) -> void:
	for j in _own:
		rig.foot[j] = _own[j]
		rig.planted[j] = true
		rig._anchors.erase(j)
	_own.clear()

# A soft stop: free up to 80 % of the range, then it closes on the limit and never passes it.
static func soft(x: float, most: float) -> float:
	var free := most * .8
	if x <= free: return x
	return free + (most - free) * (1.0 - exp(-(x - free) / (most - free)))

func _limit(sk: Skeleton3D, names: Array) -> void:
	for b in names:
		if not LIMIT.has(b): continue
		var i := sk.find_bone(b)
		var rest := sk.get_bone_rest(i).basis.get_rotation_quaternion()
		var q := (rest.inverse() * sk.get_bone_pose_rotation(i)).normalized()
		if q.w < 0.0: q = -q
		var x := q.get_angle()
		if x > float(LIMIT[b]) * .8:
			sk.set_bone_pose_rotation(i, (rest * Quaternion(q.get_axis().normalized(), soft(x, LIMIT[b]))).normalized())

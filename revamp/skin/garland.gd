class_name Garland
extends Node3D
## The bull's flower garland: a loop of 20 points, simulated in world space (Verlet).
## The 7 upper points lie on the neck and move with the hide. The 13 lower points hang free under the dewlap.
## Fixed step of 1/60 s with 3 substeps. The picture is smoothed between two steps, in the frame of the neck,
## so the garland never lags behind the bull. Tuning: data/garland.json. All lengths here are rest metres of the rig.

const N := 20
const TOP := 3                          # points 0..3 and 17..19 lie on the neck, 0 is the crest
const LINK := .0924                      # free part; with the neck part the loop is 1.91, like the old ring
const STEP := 1.0 / 60.0
const SUB := 3
const H := STEP / SUB
const ROUNDS := 4
const MOST := 4.0                       # m/s against the neck
const BELLS := 5
const ROPE_R := .010
const PAD := .024                       # the curve stays this far off the hide, a little more than a flower
const JUMP := 1.0                       # m in one frame, more than 20 m/s: he was put somewhere else

# Points on the hide, rest position. Each one takes the bones and weights of the nearest skin point.
const PINS := [Vector3(.0, 1.172, .308), Vector3(.084, 1.118, .334), Vector3(.150, 1.042, .372), Vector3(.172, .952, .404),
	Vector3(-.180, .968, .398), Vector3(-.166, 1.060, .360), Vector3(-.088, 1.126, .330)]
const PIN_AT := [0, 1, 2, 3, 17, 18, 19]

# Capsules: end a, bone, bone, share; end b, the same; radius.
enum {NECK, CREST, BASE, CHEST, DEWLAP, LEG_L, LEG_R, BRISKET, TRUNK, HEAD, JAW, THROAT}
const SOLID := 11                       # THROAT is not a body: it points from the neck to the throat side
const CAPS := [
	[Vector3(0, .88, .28), "chestb", "neck1", .7, Vector3(0, .87, .46), "neck1", "neck2", .5, .150],
	[Vector3(0, 1.03, .26), "chestb", "neck1", .7, Vector3(0, .97, .50), "neck2", "neck1", .6, .125],
	[Vector3(0, .86, .40), "chestb", "neck1", .7, Vector3(0, .67, .49), "dew1", "chestb", .7, .115],
	[Vector3(.10, .70, .36), "fN_hum", "chestb", .8, Vector3(-.10, .70, .36), "fF_hum", "chestb", .8, .165],
	[Vector3(0, .74, .62), "head", "dew1", .7, Vector3(0, .46, .48), "dew2", "dew3", .6, .080],
	[Vector3(.17, .62, .32), "fN_hum", "fN_hum", 1.0, Vector3(.145, .33, .32), "fN_rad", "fN_rad", 1.0, .125],
	[Vector3(-.17, .62, .32), "fF_hum", "fF_hum", 1.0, Vector3(-.145, .33, .32), "fF_rad", "fF_rad", 1.0, .125],
	[Vector3(.05, .50, .34), "brisket", "brisket", 1.0, Vector3(-.05, .50, .34), "brisket", "brisket", 1.0, .125],
	[Vector3(0, .70, .22), "chestb", "chestb", 1.0, Vector3(0, .70, -.12), "chest", "chest", 1.0, .215],
	[Vector3(0, 1.0, .58), "head", "head", 1.0, Vector3(0, .97, .76), "head", "head", 1.0, .140],
	[Vector3(0, .80, .61), "head", "head", 1.0, Vector3(0, .87, .86), "head", "head", 1.0, .100],
	[Vector3(0, .90, .42), "neck1", "neck2", .6, Vector3(0, .50, .52), "neck1", "neck2", .6, .0]]

static var cfg := {}
static var hang := PackedVector3Array()  # the shape at rest in the neck frame, for the next reset

var skel: Skeleton3D
var x := PackedVector3Array()           # points now, world
var old := PackedVector3Array()         # one substep ago
var loc := PackedVector3Array()         # after the last step, in the neck frame
var loc_old := PackedVector3Array()     # after the step before it
var show_at := PackedVector3Array()     # the drawn points, world
var inv := PackedFloat32Array()         # 1 / mass, 0 on the neck
var pin_f := PackedVector3Array()       # neck points at the last frame
var pin_a := PackedVector3Array()       # at the end of the last step
var pin_c := PackedVector3Array()       # at the end of this step
var pin_b := PackedVector3Array()       # now, in this frame
var pin := PackedVector3Array()         # in this substep
var cap_f := PackedVector3Array()       # capsule ends, two for each, at the same five times
var cap_a := PackedVector3Array()
var cap_c := PackedVector3Array()
var cap_b := PackedVector3Array()
var cap := PackedVector3Array()
var cap_d := PackedVector3Array()       # end b - end a
var cap_i := PackedFloat32Array()       # 1 / length squared
var cap_r := PackedFloat32Array()
var near := PackedInt32Array()          # the three nearest capsules of each point, new in every step
var frame_a := Transform3D.IDENTITY     # the neck at the last frame and now, without scale
var frame_b := Transform3D.IDENTITY
var size := 1.0
var link := LINK
var flowers := 0
var ready_now := false
var pending := 0.0                      # s to simulate
var rest_time := 0.0                    # part of a step that is left
var steps := 0
var cost_us := 0                        # of the last frame, for the test

var _bones := PackedInt32Array()        # the bones in use
var _undo: Array[Transform3D] = []      # their inverse rest
var _move: Array[Transform3D] = []      # rest space to skeleton space, now
static var _pin_skin := []              # for each pin: names of four bones, weights, place
var _pin_bone := PackedInt32Array()     # four for each pin
var _pin_w := PackedFloat32Array()
var _pin_rest := PackedVector3Array()
var _cap_bone := PackedInt32Array()     # four for each capsule
var _neck := 0
var _skull := 0
var _head_side := Vector3.RIGHT         # to the left of the bull
var _drawn := false                     # the pose of this frame has come
var _flowers: Array[MultiMesh] = []
var _rope: MultiMesh
var _bells: Array[Node3D] = []
var _box := AABB(Vector3.ONE * -3.0, Vector3.ONE * 6.0)
# Where each flower sits on the curve: first point and the weights of four points, for place and direction.
var _seg := PackedInt32Array()
var _w := PackedFloat32Array()
var _d := PackedFloat32Array()
var _turn := PackedFloat32Array()       # cos and sin of its own turn
var _r := PackedFloat32Array()

static func tune() -> Dictionary:
	if cfg.is_empty(): cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/garland.json"))
	return cfg

## How many flowers fill the string. The old ring had 38 at full size.
static func count() -> int:
	return roundi(38.0 / float(tune().flower_size))

## flower: the shared marigold mesh. mats: its colours in turn. bells: ready nodes, placed on the lower curve.
func setup(sk: Skeleton3D, flower: Mesh, mats: Array, rope_mat: Material, bells: Array[Node3D], radii: PackedFloat32Array) -> void:
	skel = sk
	flowers = count()
	top_level = true
	for list in [x, old, loc, loc_old, show_at]: list.resize(N)
	for list in [pin_f, pin_a, pin_c, pin_b, pin]: list.resize(PINS.size())
	for list in [cap_f, cap_a, cap_c, cap_b, cap]: list.resize(CAPS.size() * 2)
	cap_d.resize(CAPS.size())
	cap_i.resize(CAPS.size())
	cap_r.resize(CAPS.size())
	inv.resize(N)
	for i in N:
		var low := 1.0 - absf(i - N * .5) / (N * .5)            # 0 at the crest, 1 at the lowest point
		inv[i] = 0.0 if i <= TOP or i >= N - TOP else 1.0 / lerpf(1.0, float(cfg.weight), smoothstep(.45, 1.0, low))
	near.resize(N * 3)
	_find_skin()
	for p in _pin_skin:
		for k in 4:
			_pin_bone.append(_bone(p[0][k]))
			_pin_w.append(p[1][k])
		_pin_rest.append(p[2])
	for c in CAPS:
		for b in [c[1], c[2], c[5], c[6]]: _cap_bone.append(_bone(b))
	_neck = _bone("neck1")
	_skull = _bone("head")
	_move.resize(_bones.size())
	for i in flowers: _place(float(i) / flowers)
	for i in BELLS: _place(.5 + (float(i) - 2.0) * .30 / TAU)
	for i in flowers:
		_turn.append(cos(float(i) * 2.39996))
		_turn.append(sin(float(i) * 2.39996))
		_r.append(radii[i] * float(cfg.flower_size))
	for k in mats.size():
		_flowers.append(_many(flower, mats[k], (flowers - k + mats.size() - 1) / mats.size()))
	var string := CylinderMesh.new()
	string.top_radius = 1.0
	string.bottom_radius = 1.0
	string.height = 1.0
	string.radial_segments = 10
	string.rings = 1
	_rope = _many(string, rope_mat, flowers)
	for b in bells:
		add_child(b)
		_bells.append(b)
	skel.skeleton_updated.connect(_posed)

# Once for each start of the game: the skin under the seven upper points.
func _find_skin() -> void:
	if not _pin_skin.is_empty(): return
	var hide: MeshInstance3D
	for m in skel.find_children("*", "MeshInstance3D", true, false):
		if m.skin and (hide == null or m.mesh.surface_get_array_len(0) > hide.mesh.surface_get_array_len(0)): hide = m
	var a := hide.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for p in PINS:
		var best := 0
		for i in v.size():
			if v[i].distance_squared_to(p) < v[best].distance_squared_to(p): best = i
		var names := []
		var w := []
		for k in 4:
			var b: int = a[Mesh.ARRAY_BONES][best * 4 + k]
			var id := hide.skin.get_bind_name(b)
			names.append(id if id != "" else skel.get_bone_name(hide.skin.get_bind_bone(b)))
			w.append(a[Mesh.ARRAY_WEIGHTS][best * 4 + k])
		_pin_skin.append([names, w, v[best] + n[best] * PAD])

func _bone(id: String) -> int:
	var i := skel.find_bone(id)
	var k := _bones.find(i)
	if k >= 0: return k
	_bones.append(i)
	_undo.append(skel.get_bone_global_rest(i).affine_inverse())
	return _bones.size() - 1

func _many(mesh: Mesh, mat: Material, count: int) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = mesh
	m.instance_count = count
	m.custom_aabb = _box
	var node := MultiMeshInstance3D.new()
	node.multimesh = m
	node.material_override = mat
	add_child(node)
	return m

# A place on the closed curve (Catmull-Rom), u = 0..1 from the crest.
func _place(u: float) -> void:
	var at := fposmod(u, 1.0) * N
	var i := int(at)
	var t := at - i
	_seg.append(i)
	_w.append_array([.5 * (-t + 2 * t * t - t * t * t), .5 * (2 - 5 * t * t + 3 * t * t * t), .5 * (t + 4 * t * t - 3 * t * t * t), .5 * (-t * t + t * t * t)])
	_d.append_array([.5 * (-1 + 4 * t - 3 * t * t), .5 * (-10 * t + 9 * t * t), .5 * (1 + 8 * t - 9 * t * t), .5 * (-2 * t + 3 * t * t)])

# --- one frame ---------------------------------------------------------------------------------

func _process(delta: float) -> void:
	# The signal of the skeleton comes after this. It does not come when the pose stands still.
	if not _drawn and ready_now: _posed()
	_drawn = false
	pending = minf(pending + delta, STEP * 4.0)

func _posed() -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		ready_now = false
		return
	# In the duel the skeleton reports twice in a frame. The first pose is not the final one.
	if pending <= 0.0 and ready_now: return
	var t0 := Time.get_ticks_usec()
	_drawn = true
	_read()
	if not ready_now or frame_a.origin.distance_to(frame_b.origin) > JUMP + 20.0 * pending: reset()
	elif pending > 0.0: _advance(pending)
	pending = 0.0
	_draw_all()
	cost_us = Time.get_ticks_usec() - t0

## Where the neck and the capsules are now.
func _read() -> void:
	var at := skel.global_transform
	size = at.basis.get_scale().x
	link = LINK * size
	for i in _bones.size(): _move[i] = at * skel.get_bone_global_pose(_bones[i]) * _undo[i]
	for i in PINS.size():
		var rest := _pin_rest[i]
		var at_skin := Vector3.ZERO
		for k in 4: at_skin += (_move[_pin_bone[i * 4 + k]] * rest - at.origin) * _pin_w[i * 4 + k]
		pin_b[i] = at.origin + at_skin
	for i in CAPS.size():
		var c: Array = CAPS[i]
		var a: Vector3 = c[0]
		var b: Vector3 = c[4]
		var sa: float = c[3]
		var sb: float = c[7]
		cap_b[i * 2] = (_move[_cap_bone[i * 4]] * a) * sa + (_move[_cap_bone[i * 4 + 1]] * a) * (1.0 - sa)
		cap_b[i * 2 + 1] = (_move[_cap_bone[i * 4 + 2]] * b) * sb + (_move[_cap_bone[i * 4 + 3]] * b) * (1.0 - sb)
		cap_r[i] = (float(c[8]) + PAD) * size
	_head_side = _move[_skull].basis.x.normalized()
	var neck := _move[_neck]
	frame_b = Transform3D(neck.basis.orthonormalized(), pin_b[0])

## Hang still in the pose of now: spawn, teleport, restart.
func reset() -> void:
	ready_now = true
	frame_a = frame_b
	for i in PINS.size():
		pin_f[i] = pin_b[i]
		pin_c[i] = pin_b[i]
	for i in cap_b.size():
		cap_f[i] = cap_b[i]
		cap_c[i] = cap_b[i]
	_aim(1.0)
	_mid = Vector3.ZERO
	for i in 7: _mid += pin_b[i] / 7.0
	var known := hang.size() == N
	if known:
		for i in N: x[i] = frame_b.origin + frame_b.basis * hang[i] * size
	else:
		var left := pin_b[3]
		var right := pin_b[4]
		var ahead := cap_b[DEWLAP * 2 + 1] - cap_b[CHEST * 2].lerp(cap_b[CHEST * 2 + 1], .5)
		ahead = Vector3(ahead.x, 0, ahead.z).normalized()
		for i in range(TOP + 1, N - TOP):
			var u := float(i - TOP) / (N - 2 * TOP)
			x[i] = left.lerp(right, smoothstep(0.0, 1.0, u)) + (Vector3.DOWN * .54 + ahead * .28) * sin(PI * u) * size
	for i in PINS.size(): x[PIN_AT[i]] = pin_b[i]
	for i in N: old[i] = x[i]
	# It falls into its place before anyone sees it.
	for i in 12 if known else 75:
		_step(frame_b)
		for j in N: old[j] = old[j].lerp(x[j], .3 if known else .06)
	for j in N: old[j] = x[j]
	if not known:
		for i in N: hang.append(loc[i] / size)
	for i in N: loc_old[i] = loc[i]
	rest_time = 0.0

func _advance(dt: float) -> void:
	var due := STEP - rest_time                  # s after the last frame
	rest_time += dt
	while rest_time >= STEP:
		rest_time -= STEP
		_aim(clampf(due / dt, 0.0, 1.0))
		_step(frame_a.interpolate_with(frame_b, clampf(due / dt, 0.0, 1.0)))
		due += STEP
	frame_a = frame_b
	for i in PINS.size(): pin_f[i] = pin_b[i]
	for i in cap_b.size(): cap_f[i] = cap_b[i]

# The neck and the capsules at the end of the next step: share u of this frame.
func _aim(u: float) -> void:
	for i in PINS.size():
		pin_a[i] = pin_c[i]
		pin_c[i] = pin_f[i].lerp(pin_b[i], u)
	for i in cap_b.size():
		cap_a[i] = cap_c[i]
		cap_c[i] = cap_f[i].lerp(cap_b[i], u)

var _vel := Vector3.ZERO                         # of the neck in one substep, m
var _mid := Vector3.ZERO

# 1/60 s. The neck goes from pin_a to pin_c.
func _step(frame: Transform3D) -> void:
	steps += 1
	var fall := Vector3.DOWN * float(cfg.gravity) * H * H
	var hold := 1.0 - exp(-float(cfg.damping) * H)
	var air := 1.0 - exp(-float(cfg.air) * H)
	var firm := float(cfg.stiffness)
	var most := MOST * H
	var kink := link * 1.55
	_sort()
	for s in SUB:
		var u := float(s + 1) / SUB
		var mid := Vector3.ZERO
		for i in 7:
			pin[i] = pin_a[i].lerp(pin_c[i], u)
			mid += pin[i]
			x[PIN_AT[i]] = pin[i]
		mid /= 7.0
		_vel = mid - _mid
		_mid = mid
		for i in range(TOP + 1, N - TOP):
			var now := x[i]
			var go := now - old[i]
			go += (_vel - go) * hold - go * air
			go = _vel + (go - _vel).limit_length(most)
			old[i] = now
			x[i] = now + go + fall
		# No kink: the next but one keeps its distance.
		for i in range(TOP, N - TOP - 1):
			var way := x[i + 2 if i + 2 < N else i + 2 - N] - x[i]
			var l := way.length()
			if l < kink and l > .0001:
				var fix := way * ((l - kink) / l * .25 * firm)
				if inv[i] > 0.0: x[i] += fix
				if inv[i + 2] > 0.0: x[i + 2] -= fix
		# The string, down from the neck and up again. The hide pushes in between, the length has the last word.
		for k in ROUNDS:
			if k == 1 or k == 3: _push(u, k == 1)
			if k == 0 or k == 3: _reach()
			for i in range(TOP, 10):
				_tie(i, i + 1, firm)
				_tie(N - i, N - i - 1, firm)
			for i in range(9, TOP - 1, -1):
				_tie(i, i + 1, firm)
				_tie(N - i, N - i - 1, firm)
	var back := frame.affine_inverse()
	for i in N:
		loc_old[i] = loc[i]
		loc[i] = back * x[i]

# No point is further from the neck than its string.
func _reach() -> void:
	for i in range(TOP + 1, N - TOP):
		var left := i <= 10
		var from := x[TOP] if left else x[N - TOP]
		var far := link * ((i - TOP) if left else (N - TOP - i))
		var way := x[i] - from
		if way.length_squared() > far * far: x[i] = from + way.normalized() * far

func _tie(i: int, j: int, firm: float) -> void:
	var way := x[j] - x[i]
	var l := way.length()
	if l < .0001: return
	var fix := way * ((l - link) / l / (inv[i] + inv[j]) * firm)
	x[i] += fix * inv[i]
	x[j] -= fix * inv[j]

# The three nearest capsules of each free point.
func _sort() -> void:
	for c in SOLID:
		cap_d[c] = cap_c[c * 2 + 1] - cap_c[c * 2]
		cap_i[c] = 1.0 / maxf(cap_d[c].length_squared(), .0001)
	for i in range(TOP + 1, N - TOP):
		var d0 := INF
		var d1 := INF
		var d2 := INF
		var k := i * 3
		for c in SOLID:
			var rel := x[i] - cap_c[c * 2]
			var d := (rel - cap_d[c] * clampf(rel.dot(cap_d[c]) * cap_i[c], 0.0, 1.0)).length() - cap_r[c]
			if d < d0:
				d2 = d1
				d1 = d0
				d0 = d
				near[k + 2] = near[k + 1]
				near[k + 1] = near[k]
				near[k] = c
			elif d < d1:
				d2 = d1
				d1 = d
				near[k + 2] = near[k + 1]
				near[k + 1] = c
			elif d < d2:
				d2 = d
				near[k + 2] = c

# Out of the body.
func _push(u: float, move: bool) -> void:
	if move: for c in CAPS.size():
		var a := cap_a[c * 2].lerp(cap_c[c * 2], u)
		cap[c] = a
		cap_d[c] = cap_a[c * 2 + 1].lerp(cap_c[c * 2 + 1], u) - a
		cap_i[c] = 1.0 / maxf(cap_d[c].length_squared(), .0001)
	var ahead := -cap_d[TRUNK].normalized()
	var wall := cap[TRUNK]
	var under := cap_d[THROAT].normalized()
	var axis := cap[THROAT]
	var side := -cap_d[CHEST].normalized()
	for i in range(TOP + 1, N - TOP):
		var p := x[i]
		# It never goes behind the shoulders.
		var off := (p - wall).dot(ahead) - .10 * size
		if off < 0.0: p -= ahead * off
		# The lower part stays on the throat side: the loop cannot slip over the head.
		if i > 6 and i < 14:
			off = (p - axis).dot(under) - (.13 if i > 7 and i < 13 else .0) * size
			if off < 0.0: p -= under * off
		# Each strand stays on its own side of the neck.
		if i < 9 or i > 11:
			var own := side if i < 9 else -side
			off = (p - axis).dot(own) - (.12 if i < 7 or i > 13 else .06) * size
			if off < 0.0: p -= own * off
		for n in 3:
			var c := near[i * 3 + n]
			var rel := p - cap[c]
			rel -= cap_d[c] * clampf(rel.dot(cap_d[c]) * cap_i[c], 0.0, 1.0)
			var r := cap_r[c]
			var l := rel.length_squared()
			if l >= r * r or l < .000001: continue
			# A strand leaves the head and the neck on its own side.
			if (c == HEAD or c == JAW or c == CREST) and (i < 9 or i > 11):
				var own := _head_side if i < 9 else -_head_side
				var o := rel.dot(own)
				if o < 0.0:
					p += own * (r - o)
					continue
			p += rel * (r / sqrt(l) - 1.0)
		old[i] += (p - x[i]) * .85               # it slides on the hide, it does not bounce
		x[i] = p

func _draw_all() -> void:
	var a := clampf(rest_time / STEP, 0.0, 1.0)
	var home := frame_b.origin
	global_transform = Transform3D(Basis.IDENTITY, home)
	var turn := frame_b.basis
	var c := Vector3.ZERO
	for i in N:
		show_at[i] = turn * loc_old[i].lerp(loc[i], a)
		c += show_at[i]
	# The neck is drawn as it is now. The free part follows this small difference, less and less downward.
	var el := pin_b[3] - home - show_at[TOP]
	var er := pin_b[4] - home - show_at[N - TOP]
	for i in range(TOP + 1, N - TOP):
		var k := float(i - TOP) / (N - 2 * TOP)
		show_at[i] += el * (1.0 - k) + er * k
	for i in 7: show_at[PIN_AT[i]] = pin_b[i] - home
	for k in 8:
		_off = 0.0
		for i in range(TOP, 10):
			_even(i, i + 1)
			_even(N - i, N - i - 1)
		if _off < .02 * link: break
		for i in range(9, TOP - 1, -1):
			_even(i, i + 1)
			_even(N - i, N - i - 1)
	c /= N
	var kinds := _flowers.size()
	var long := 1.91 / flowers * 1.2 * size
	var rope := ROPE_R * size
	for i in flowers + BELLS:
		var s := _seg[i]
		var p0 := show_at[(s + N - 1) % N]
		var p1 := show_at[s]
		var p2 := show_at[(s + 1) % N]
		var p3 := show_at[(s + 2) % N]
		var k := i * 4
		var at := p0 * _w[k] + p1 * _w[k + 1] + p2 * _w[k + 2] + p3 * _w[k + 3]
		var along := (p0 * _d[k] + p1 * _d[k + 1] + p2 * _d[k + 2] + p3 * _d[k + 3]).normalized()
		var out := at - c
		out = (out - along * out.dot(along)).normalized()
		var up := out.cross(along)
		if i >= flowers:
			# A bell hangs from the string and leans away from the hide.
			var down := (Vector3.DOWN + out * .3 + _away(at + home)).normalized()
			var wide := (along - down * along.dot(down)).normalized()
			_bells[i - flowers].transform = Transform3D(Basis(wide * size, -down * size, wide.cross(-down) * size), at + down * .038 * size)
			continue
		_rope.set_instance_transform(i, Transform3D(Basis(up * rope, along * long, out * rope), at))
		var r := _r[i] * size
		var q := _turn[i * 2]
		var w := _turn[i * 2 + 1]
		var bx := along * (r * .95)
		var by := up * r
		_flowers[i % kinds].set_instance_transform(i / kinds, Transform3D(Basis(bx * q - by * w, bx * w + by * q, out * (r * .88)), at))

# The drawn string keeps its length too.
var _off := 0.0                                  # the largest fault of this pass
func _even(i: int, j: int) -> void:
	var way := show_at[j] - show_at[i]
	var l := way.length()
	if l < .0001: return
	_off = maxf(_off, absf(l - link))
	var fix := way * ((l - link) / l / (inv[i] + inv[j]))
	show_at[i] += fix * inv[i]
	show_at[j] -= fix * inv[j]

# Away from the nearest part of the body: 1.6 long at the hide, nothing from 12 cm on.
func _away(p: Vector3) -> Vector3:
	var most := .12
	var o := Vector3.ZERO
	for c in SOLID:
		var a := cap_b[c * 2]
		var d := cap_b[c * 2 + 1] - a
		var rel := p - a
		rel -= d * clampf(rel.dot(d) / maxf(d.length_squared(), .0001), 0.0, 1.0)
		var l := rel.length()
		if l - cap_r[c] < most and l > .0001:
			most = l - cap_r[c]
			o = rel / l
	return o * 1.6 * (1.0 - maxf(most, 0.0) / .12)

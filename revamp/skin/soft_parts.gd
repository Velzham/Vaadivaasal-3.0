class_name SoftParts
extends SkeletonModifier3D
## The tail and the dewlap, the loose skin under the neck, swing by themselves (Verlet, world space).
## The animated pose is where they want to be. Inertia, gravity and the air decide where they are.
## It runs after every other modifier. Fixed step of 1/60 s with 2 substeps, smoothed for the picture.
## Tuning: data/soft_parts.json.

const STEP := 1.0 / 60.0
const SUB := 2
const H := STEP / SUB
const MOST := 9.0                       # m/s against the root
const JUMP := 1.0                       # m in one frame beyond 20 m/s: he was put somewhere else
# Bones from the root down, and the place of the free end in rest space.
const CHAINS := {
	"tail": [["tail1", "tail2", "tail3", "tail4", "tail5", "tail6"], Vector3(.014, .25, -.86)],
	"dewlap": [["dew1", "dew2", "dew3"], Vector3(.014, .37, .38)]}

class Chain:
	var ids := PackedInt32Array()
	var tip := Vector3.ZERO             # the free end, in the frame of the last bone
	var x := PackedVector3Array()       # points now, world. 0 is the root
	var old := PackedVector3Array()
	var loc := PackedVector3Array()     # after the last step and the one before, against the root
	var loc_old := PackedVector3Array()
	var want_a := PackedVector3Array()  # the animated points: last frame, now
	var want := PackedVector3Array()
	var len := PackedFloat32Array()
	var pull := PackedFloat32Array()
	var least := PackedFloat32Array()   # cos of the largest turn
	var most := PackedFloat32Array()    # sin of it
	var hold := 0.0
	var air := 0.0
	var fall := Vector3.ZERO
	var root := Vector3.ZERO            # at the end of the last substep

static var cfg := {}

var chains: Array[Chain] = []
var pending := 0.0
var rest_time := 0.0
var live := false
var cost_us := 0
var back := Vector3.ZERO                # away from the rump, world
var _pelvis := -1

static func tune() -> Dictionary:
	if cfg.is_empty(): cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/soft_parts.json"))
	return cfg

func setup(sk: Skeleton3D) -> void:
	_pelvis = sk.find_bone("pelvis")
	for id in CHAINS:
		var t: Dictionary = tune()[id]
		var c := Chain.new()
		for b in CHAINS[id][0]: c.ids.append(sk.find_bone(b))
		var n := c.ids.size()
		c.tip = sk.get_bone_global_rest(c.ids[n - 1]).affine_inverse() * (CHAINS[id][1] as Vector3)
		for list in [c.x, c.old, c.loc, c.loc_old, c.want_a, c.want]: list.resize(n + 1)
		for k in n + 1:
			var f := maxf(k - 1.0, 0.0) / (n - 1.0)
			c.len.append(0.0)
			c.pull.append(pow(TAU * lerpf(t.hold[0], t.hold[1], f) * H, 2.0))
			var deg := deg_to_rad(lerpf(t.most[0], t.most[1], f))
			c.least.append(cos(deg))
			c.most.append(sin(deg))
		c.hold = 1.0 - exp(-float(t.damping) * H)
		c.air = 1.0 - exp(-float(t.air) * H)
		c.fall = Vector3.DOWN * float(t.gravity) * H * H
		chains.append(c)

func _process(delta: float) -> void:
	pending = minf(pending + delta, STEP * 4.0)
	if get_index() < get_parent().get_child_count() - 1: get_parent().move_child(self, -1)

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or chains.is_empty(): return
	var t0 := Time.get_ticks_usec()
	var at := sk.global_transform
	back = -(at.basis * sk.get_bone_global_pose(_pelvis).basis * sk.get_bone_global_rest(_pelvis).basis.inverse()).z.normalized()
	var fresh := not live
	for c in chains:
		var n := c.ids.size()
		for k in n: c.want[k] = at * sk.get_bone_global_pose(c.ids[k]).origin
		c.want[n] = at * (sk.get_bone_global_pose(c.ids[n - 1]) * c.tip)
		for k in n: c.len[k + 1] = c.want[k].distance_to(c.want[k + 1])
		if c.want[0].distance_to(c.want_a[0]) > JUMP + 20.0 * pending: fresh = true
	if fresh: _reset()
	elif pending > 0.0: _advance(pending)
	pending = 0.0
	var a := clampf(rest_time / STEP, 0.0, 1.0)
	var inv := at.affine_inverse()
	for c in chains: _bend(sk, inv, c, a)
	cost_us = Time.get_ticks_usec() - t0

func _reset() -> void:
	live = true
	rest_time = 0.0
	for c in chains:
		for k in c.x.size():
			c.x[k] = c.want[k]
			c.old[k] = c.want[k]
			c.want_a[k] = c.want[k]
			c.loc[k] = c.want[k] - c.want[0]
			c.loc_old[k] = c.loc[k]
		c.root = c.want[0]

func _advance(dt: float) -> void:
	var due := STEP - rest_time
	rest_time += dt
	while rest_time >= STEP:
		rest_time -= STEP
		for c in chains: _step(c, clampf(due / dt, 0.0, 1.0), c == chains[0])
		due += STEP
	for c in chains:
		for k in c.x.size(): c.want_a[k] = c.want[k]

# 1/60 s, to share u of this frame.
func _step(c: Chain, u: float, tail: bool) -> void:
	var from := c.root
	var to := c.want_a[0].lerp(c.want[0], u)
	var vel := (to - from) / SUB
	for s in SUB:
		c.root = from.lerp(to, float(s + 1) / SUB)
		c.x[0] = c.root
		for k in range(1, c.x.size()):
			var now := c.x[k]
			var go := now - c.old[k]
			go += (vel - go) * c.hold - go * c.air
			go = vel + (go - vel).limit_length(MOST * H)
			c.old[k] = now
			var p := now + go + c.fall
			var way := c.want_a[k].lerp(c.want[k], u) - c.want_a[k - 1].lerp(c.want[k - 1], u)
			var base := c.x[k - 1]
			p += (base + way - p) * c.pull[k]
			# The length, and no further from the animated direction than allowed.
			var dir := (p - base).normalized()
			var home := way.normalized()
			var cosine := dir.dot(home)
			if cosine < c.least[k]:
				var side := dir - home * cosine
				if side.length_squared() > .000001: dir = home * c.least[k] + side.normalized() * c.most[k]
				else: dir = home
			# The tail stays behind the rump.
			if tail:
				var deep := dir.dot(back) - minf(home.dot(back), 0.0)
				if deep < 0.0: dir = (dir - back * deep).normalized()
			c.x[k] = base + dir * c.len[k]
	for k in c.x.size():
		c.loc_old[k] = c.loc[k]
		c.loc[k] = c.x[k] - c.x[0]

# Turn each bone so that it points along its part of the chain.
func _bend(sk: Skeleton3D, inv: Transform3D, c: Chain, a: float) -> void:
	var n := c.ids.size()
	for k in n:
		var pose := sk.get_bone_global_pose(c.ids[k])
		var end := sk.get_bone_global_pose(c.ids[k + 1]).origin if k + 1 < n else pose * c.tip
		var cur := (end - pose.origin).normalized()
		var go := (inv.basis * (c.loc_old[k + 1].lerp(c.loc[k + 1], a) - c.loc_old[k].lerp(c.loc[k], a))).normalized()
		if cur.dot(go) > .999999 or go == Vector3.ZERO: continue
		pose.basis = Basis(Quaternion(cur, go)) * pose.basis
		sk.set_bone_global_pose(c.ids[k], pose)

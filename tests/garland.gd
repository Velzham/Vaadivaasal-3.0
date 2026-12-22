extends SceneTree
# The bull's garland: eight motions on the real rig and hide.
#   ONLY=idle,buck   FAST=1 (no clipping check)   COST=1 (enforce 0.3 ms, run it alone)   --fixed-fps 240 is the picture at 0.25x
const CLIPS := ["res://bull/clips_trellis.glb", "res://bull/clips_codex.glb", "res://bull/kangayam_bull_fresh.glb"]
# name: clips with their start, seconds, scripted neck
const PLAN := {
	"idle": [["idle_alert", 0.0]], "walk": [["walk", 0.0]], "charge": [["gallop", 0.0]],
	"stop": [["gallop", 0.0], ["stop", 1.6], ["idle_alert", 3.2]],
	"whip": [["idle_alert", 0.0]], "toss": [["head_toss", .3], ["idle_alert", 1.9]],
	"rear": [["rear", .3], ["idle_alert", 2.3]], "buck": [["buck", .3], ["buck", 1.5], ["idle_alert", 2.7]]}
const LONG := {"idle": 4.0, "walk": 4.0, "charge": 2.6, "stop": 6.0, "whip": 4.5, "toss": 4.5, "rear": 5.0, "buck": 5.5}
var stage: Node3D
var bull: Node3D
var sk: Skeleton3D
var ap: AnimationPlayer
var g: Garland
var names := []
var at := -1
var t := 0.0
var next := 0
var scripted := false
var frame := 0
var fails := 0
var rest_low := Vector3.ZERO
var row := {}
var trace := []
var cost := []
var hide_v := PackedVector3Array()
var hide_n := PackedVector3Array()
var hide_b := PackedInt32Array()
var hide_w := PackedFloat32Array()
var skin_bone := PackedInt32Array()
var skin_pose: Array[Transform3D] = []
var speed := 0.0
var heading := 0.0

func ok(c: bool, what: String):
	print(("PASS " if c else "FAIL ") + what)
	if not c: fails += 1

func _initialize():
	stage = Node3D.new()
	root.add_child(stage)
	var only := OS.get_environment("ONLY")
	for k in PLAN:
		if only == "" or k in only.split(","): names.append(k)
	_new_bull()

func _new_bull():
	bull = load("res://rigs/bull_rig.glb").instantiate()
	bull.scale = Vector3.ONE * 1.49
	stage.add_child(bull)
	CharacterSkin.apply_bull(bull)
	sk = bull.find_child("Skeleton3D", true, false)
	ap = bull.get_node("AnimationPlayer")
	var lib := ap.get_animation_library("")
	for path in CLIPS:
		var from: Node = load(path).instantiate()
		var p: AnimationPlayer = from.get_node("AnimationPlayer")
		for c in p.get_animation_list():
			if not lib.has_animation(c): lib.add_animation(c, p.get_animation(c).duplicate())
		from.free()
	for c in ["idle_alert", "walk", "gallop"]: lib.get_animation(c).loop_mode = Animation.LOOP_LINEAR
	g = bull.find_child("Garland", true, false)
	_take_hide()

func _take_hide():
	var m: MeshInstance3D
	for n in bull.find_children("*", "MeshInstance3D", true, false):
		if n.skin and (m == null or n.mesh.surface_get_array_len(0) > m.mesh.surface_get_array_len(0)): m = n
	var a := m.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in v.size():
		if v[i].z < .12 or v[i].y < .2 or v[i].y > 1.5: continue
		hide_v.append(v[i])
		hide_n.append(n[i])
		for k in 4:
			hide_b.append(a[Mesh.ARRAY_BONES][i * 4 + k])
			hide_w.append(a[Mesh.ARRAY_WEIGHTS][i * 4 + k])
	for i in m.skin.get_bind_count():
		var b := m.skin.get_bind_bone(i)
		if b < 0: b = sk.find_bone(m.skin.get_bind_name(i))
		skin_bone.append(b)
		skin_pose.append(m.skin.get_bind_pose(i))

# How far the flower that lies deepest is above the hide, in cm of the drawn bull, and its number. Then the same for
# the bells. Below 0 the centre is inside.
func depth() -> Array:
	var move: Array[Transform3D] = []
	for i in skin_bone.size(): move.append(sk.global_transform * sk.get_bone_global_pose(skin_bone[i]) * skin_pose[i])
	var pts := []
	for k in g.flowers: pts.append(flower(k))
	for b in g._bells: pts.append(b.global_position)      # the numbers after the flowers
	# The five nearest skin points of each. It is inside when they all say so: one point in a fold can lie.
	var near := []
	var far := []
	for k in pts.size():
		near.append([])
		far.append(INF)
	for i in hide_v.size():
		var p := Vector3.ZERO
		var nn := Vector3.ZERO
		for k in 4:
			var w := hide_w[i * 4 + k]
			if w > 0.0:
				var x: Transform3D = move[hide_b[i * 4 + k]]
				p += x * hide_v[i] * w
				nn += x.basis * hide_n[i] * w
		for k in pts.size():
			var d: float = p.distance_squared_to(pts[k])
			if d < far[k]:
				var l: Array = near[k]
				l.append([d, (pts[k] - p).dot(nn.normalized()), i])
				l.sort_custom(func(a, b): return a[0] < b[0])
				if l.size() > 5: l.pop_back()
				if l.size() == 5: far[k] = l[4][0]
	var o := [INF, -1, INF, -1, 0]
	for k in pts.size():
		var in_all: bool = near[k].all(func(q): return q[1] < 0.0)
		var v: float = near[k][0][1] if in_all else absf(near[k][0][1])
		var at_ := 0 if k < g.flowers else 2
		if v * 100.0 < o[at_]:
			o[at_] = v * 100.0
			o[at_ + 1] = k
			if at_ == 0: o[4] = near[k][0][2]
	return o

# From the curve: without a window the drawn list cannot be read back.
func flower(k: int) -> Vector3:
	var s := g._seg[k]
	var o := g.global_position
	for i in 4: o += g.show_at[(s + i - 1 + Garland.N) % Garland.N] * g._w[k * 4 + i]
	return o

func _process(dt: float) -> bool:
	frame += 1
	if frame == 1: return false
	if at < 0 or t >= LONG[names[at]]:
		if at >= 0: _report()
		at += 1
		if at >= names.size(): return _end()
		_begin()
	else: _measure(dt)
	t += dt
	_drive(dt)
	return false

func _begin():
	t = 0.0
	next = 0
	speed = 0.0
	heading = 0.0
	scripted = false
	bull.position = Vector3(40.0 * (at + 1), 0, 0)          # a teleport each time
	bull.rotation.y = 0
	ap.play("idle_alert")
	ap.seek(0, true)
	row = {"stretch": 0.0, "low": INF, "who": -1, "drift": 0.0, "fast": 0.0}
	trace = []

func _drive(dt: float):
	var id: String = names[at]
	var plan: Array = PLAN[id]
	while next < plan.size() and t >= plan[next][1]:
		var c: String = plan[next][0]
		if ap.has_animation(c): ap.play(c, .15)
		else: scripted = true
		next += 1
	match id:
		"walk": speed = move_toward(speed, 1.2, dt * 2)
		"charge": speed = move_toward(speed, 9.3, dt * 9)
		"stop": speed = move_toward(speed, 9.3 if t < 1.6 else 0.0, dt * (9 if t < 1.6 else 14))
		"whip": heading = PI * smoothstep(0, 1, clampf((t - 1.0) / .4, 0, 1))
	bull.rotation.y = heading
	bull.position += bull.basis.z.normalized() * speed * dt
	if scripted and id == "toss":
		var i := sk.find_bone("neck2")
		var k := sin(clampf((t - .3) / 1.2, 0, 1) * TAU * 1.5) * .5
		sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, k))

# The state of the last frame, after all the modifiers.
func _measure(dt: float):
	cost.append(g.cost_us)
	for i in Garland.N:
		var j := (i + 1) % Garland.N
		var pinned := g.inv[i] == 0.0 and g.inv[j] == 0.0
		if not pinned: row.stretch = maxf(row.stretch, absf(g.show_at[i].distance_to(g.show_at[j]) / g.link - 1.0))
	var low := bull.global_basis.orthonormalized().inverse() * (g.show_at[10] + g.global_position - g.pin_b[0])
	trace.append([t, low])
	if frame % (6 if dt < .01 else 3) == 0 and OS.get_environment("FAST") == "":
		var d := depth()
		if d[0] < row.low:
			row.low = d[0]
			row.who = d[1]
			row.when = t
		row.bell = minf(row.get("bell", INF), d[2])

func span(from: float, to: float, axis: int) -> Vector2:
	var o := Vector2(INF, -INF)
	for r in trace:
		if r[0] >= from and r[0] <= to: o = Vector2(minf(o.x, r[1][axis]), maxf(o.y, r[1][axis]))
	return o * 100.0

func _report():
	var id: String = names[at]
	rest_low = trace[0][1]
	print("%-7s stretch %.1f %%  lowest flower %.1f cm (no. %d, %.2f s), bell %.1f cm%s  hang fwd %.0f..%.0f side %.0f..%.0f down %.0f..%.0f cm" % [id, row.stretch * 100, row.low, row.who, row.get("when", 0), row.get("bell", 0), "  neck by script" if scripted else "", span(0, 99, 2).x, span(0, 99, 2).y, span(0, 99, 0).x, span(0, 99, 0).y, span(0, 99, 1).x, span(0, 99, 1).y])
	ok(row.stretch < .05, id + ": stretch under 5 %")
	ok(row.low > -5.5, id + ": no flower centre deeper than 5.5 cm, deepest %.1f" % minf(row.low, 0.0))
	match id:
		"idle":
			var wide := g.show_at[4].distance_to(g.show_at[16])
			var deep := (g.show_at[4].y + g.show_at[16].y) * .5 - g.show_at[10].y
			ok(deep > wide * .9, "idle: a U, %.0f cm deep and %.0f cm wide" % [deep * 100, wide * 100])
		"charge": ok(span(.3, 1.2, 2).x < rest_low.z * 100 - 5, "charge: it trails, %.0f cm" % (span(.3, 1.2, 2).x - rest_low.z * 100))
		"stop":
			ok(span(1.6, 2.6, 2).y > rest_low.z * 100 + 5, "stop: it swings forward, %.0f cm" % (span(1.6, 2.6, 2).y - rest_low.z * 100))
			_settle(2.27)
		"whip":
			var s := span(1.0, 1.7, 0)
			ok(maxf(-s.x, s.y) > 5, "whip: it swings out, side %.0f..%.0f cm" % [s.x, s.y])
			_settle(1.4)

# Seconds after `from` until the lowest point moves slower than 0.16 m/s against the neck, for good. In the idle it sways at 0.08.
func _settle(from: float):
	var end := from
	var far := 0.0
	for i in range(6, trace.size()):
		if trace[i][0] > from and trace[i][1].distance_to(trace[i - 6][1]) / (trace[i][0] - trace[i - 6][0]) > .16: end = trace[i][0]
	for r in trace:
		if r[0] > from + 2.0: far = maxf(far, r[1].distance_to(trace[-1][1]))
	ok(end - from <= 2.4, "%s: settles in %.1f s, then within %.0f cm" % [names[at], end - from, far * 100])

func _end() -> bool:
	cost.sort()
	var sum := 0.0
	for c in cost: sum += c
	print("cost of the garland: mean %.3f ms, 95 %% %.3f ms, most %.3f ms, %d frames" % [sum / cost.size() / 1000, cost[int(cost.size() * .95)] / 1000.0, cost[-1] / 1000.0, cost.size()])
	if OS.get_environment("COST") != "": ok(cost[cost.size() / 2] < 300, "under 0.3 ms per frame (median %.3f)" % (cost[cost.size() / 2] / 1000.0))
	# The same work many times: no memory may stay behind.
	g.pending = 1.0 / 60.0
	g._posed()
	var m0 := OS.get_static_memory_usage()
	var peak0 := OS.get_static_memory_peak_usage()
	var t0 := Time.get_ticks_usec()
	for i in 600:
		g.pending = 1.0 / 60.0
		g._posed()
	ok(OS.get_static_memory_usage() == m0 and OS.get_static_memory_peak_usage() == peak0, "no memory growth in 600 frames (%d bytes), %.3f ms each" % [OS.get_static_memory_usage() - m0, (Time.get_ticks_usec() - t0) / 600000.0])
	t0 = Time.get_ticks_usec()
	g.reset()
	ok(Time.get_ticks_usec() - t0 < 5000, "a reset takes %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	bull.visible = false
	g._posed()
	bull.visible = true
	bull.position.x += 5
	g.skel.force_update_all_bone_transforms()
	g._posed()
	var off := 0.0
	for i in Garland.N: off = maxf(off, g.x[i].distance_to(g.old[i]))
	ok(off < .01 and g.x[10].distance_to(g.pin_b[0]) < 1.5, "hidden, moved and shown: it hangs still at the new place")
	print("GARLAND PASS" if fails == 0 else "GARLAND FAIL %d" % fails)
	quit(fails)
	return true

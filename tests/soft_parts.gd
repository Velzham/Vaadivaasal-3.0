extends "res://tests/garland.gd"
# The bull's tail and dewlap in the same eight motions, read from the final pose. FAST is always on.
var soft: SoftParts
var rows := []
var len0 := {}
var grew := 0.0
var spent := []
var turned := {"tail": 0.0, "dewlap": 0.0}

func _initialize():
	OS.set_environment("FAST", "1")
	super()
	soft = sk.get_node("SoftParts")
	sk.skeleton_updated.connect(_seen)

func _begin():
	super()
	rows = []

func _measure(_dt: float): pass

# Ends of the chains in the frame of the bull, m.
func _seen():
	if at < 0 or at >= names.size() or not soft.live: return
	spent.append(soft.cost_us)
	var turn := bull.global_basis.orthonormalized().inverse()
	var o := [t]
	for c in soft.chains:
		var n := c.ids.size()
		var root_at := sk.global_transform * sk.get_bone_global_pose(c.ids[0]).origin
		var tip := sk.global_transform * (sk.get_bone_global_pose(c.ids[n - 1]) * c.tip)
		o.append(turn * (tip - root_at))
		o.append(turn * (c.want[n] - c.want[0]))
		var id := "tail" if c == soft.chains[0] else "dewlap"
		turned[id] = maxf(turned[id], rad_to_deg((tip - root_at).angle_to(c.want[n] - c.want[0])))
		var l := 0.0
		for k in n - 1: l += sk.get_bone_global_pose(c.ids[k]).origin.distance_to(sk.get_bone_global_pose(c.ids[k + 1]).origin)
		if len0.has(id): grew = maxf(grew, absf(l / len0[id] - 1.0))
		else: len0[id] = l
	rows.append(o)

func reach(part: int, axis: int, from: float, to: float) -> Vector2:
	var o := Vector2(INF, -INF)
	for r in rows:
		if r[0] >= from and r[0] <= to:
			var v: float = (r[part][axis] - r[part + 1][axis]) * 100.0
			o = Vector2(minf(o.x, v), maxf(o.y, v))
	return o

func _report():
	var id: String = names[at]
	var out := id + ":"
	for p in [[1, "tail"], [3, "dewlap"]]:
		out += "  %s end against the animation, cm: fwd %.0f..%.0f side %.0f..%.0f" % [p[1], reach(p[0], 2, 0, 99).x, reach(p[0], 2, 0, 99).y, reach(p[0], 0, 0, 99).x, reach(p[0], 0, 0, 99).y]
	print(out)
	match id:
		"charge":
			ok(reach(1, 2, .2, 1.4).x < -8, "charge: the tail streams back")
			ok(reach(3, 2, .1, 1.2).x < -2, "charge: the dewlap lags")
		"stop":
			ok(reach(3, 2, 1.6, 2.6).y > 2, "stop: the dewlap swings forward")
			_calm(2.27)
		"whip":
			ok(maxf(-reach(1, 0, 1.0, 1.7).x, reach(1, 0, 1.0, 1.7).y) > 15, "whip: the tail swings wide")
			ok(maxf(-reach(3, 0, 1.0, 1.7).x, reach(3, 0, 1.0, 1.7).y) > 3, "whip: the dewlap swings wide")
			_calm(1.4)

# Seconds until both stay within 15 cm and 8 cm of the animated pose. In the idle they reach 14 and 7.
func _calm(from: float):
	var end := from
	for r in rows:
		if r[0] > from and (r[1].distance_to(r[2]) > .15 or r[3].distance_to(r[4]) > .08): end = r[0]
	ok(end - from < 2.5, "%s: calm in %.1f s" % [names[at], end - from])

func _end() -> bool:
	spent.sort()
	print("largest turn from the animation, deg: ", turned)
	ok(grew < .005, "no stretch (%.2f %%)" % (grew * 100))
	print("cost: median %.3f ms, 95 %% %.3f ms" % [spent[spent.size() / 2] / 1000.0, spent[int(spent.size() * .95)] / 1000.0])
	print("SOFT PASS" if fails == 0 else "SOFT FAIL %d" % fails)
	quit(fails)
	return true

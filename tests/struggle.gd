extends SceneTree
# The hold, played in the real arena through the player's own inputs (stick and Space).
# Bull: always on the move, all six moves. Man: idle falls in about 2 s, decent play lasts much longer. Hands stay on the hump.
const N := 16
var a
var bad := []

func check(what: String, ok: bool, info := "") -> void:
	print("  ", "ok   " if ok else "FAIL ", what, "  ", info)
	if not ok: bad.append(what)

func _initialize() -> void:
	seed(7)
	root.get_node("ArenaPractice").hold_only = true
	a = load("res://arena.tscn").instantiate()
	root.add_child(a)
	run()

func run() -> void:
	await process_frame
	await process_frame
	var off := [0, 0, 0.0]
	var sk: Skeleton3D = a.hand_ik.get_skeleton()
	sk.skeleton_updated.connect(func():
		if not a.caught or a.held_for < .25: return
		for arm in a.hand_ik.arms:
			var e: float = arm.t.global_position.distance_to(sk.global_transform * (sk.get_bone_global_pose(arm.c) * arm.palm))
			off[0] += 1
			off[1] += int(e > .12)
			off[2] = maxf(off[2], e))
	var seen := {}
	var still := 0.0
	var falls := 0
	var median := {}
	var thrown_speed := []
	for who in ["idle", "decent"]:
		var held := []
		for n in N:
			a.start_on_hump()
			var quiet := 0.0
			var last: Vector2 = a.brain.b
			var last_h: float = a.brain.h
			while a.caught and a.held_for < 25.0:
				var i: Dictionary = a.struggle.bot(.22, a.brain.h) if who == "decent" else {"move": Vector2.ZERO, "grip": false}
				a.touch.move = BroadcastCam.world_to_screen(i.move)
				a.touch.grip = i.grip
				await physics_frame
				var go: float = a.brain.b.distance_to(last) * .02 * 120.0 + absf(angle_difference(last_h, a.brain.h)) * 120.0
				last = a.brain.b
				last_h = a.brain.h
				quiet = 0.0 if go > .3 or a.struggle.lift > .02 else quiet + 1.0 / 120.0
				still = maxf(still, quiet)
				seen[a.struggle.move] = true
			held.append(a.held_for)
			thrown_speed.append(a.struggle.mass_v.length())
			falls += int(a.struggle.free)
		held.sort()
		median[who] = held[N / 2]
	thrown_speed.sort()
	check("the bull never stands still for 0.5 s", still < .5, "longest %.2f s" % still)
	check("all six moves", ["burst", "whip", "spin", "buck", "hook", "scoop"].all(func(m): return seen.has(m)), str(seen.keys()))
	check("doing nothing: about 2 s", median.idle > 1.4 and median.idle < 3.0, "median %.1f s" % median.idle)
	check("decent play: 5 to 11 s", median.decent > 5.0 and median.decent < 11.0, "median %.1f s" % median.decent)
	check("every hold ends in a throw", falls == 2 * N, "%d of %d" % [falls, 2 * N])
	check("he leaves with speed", thrown_speed[0] > 2.5, "slowest %.1f, median %.1f m/s" % [thrown_speed[0], thrown_speed[N]])
	check("hands on the hump", off[1] < off[0] * .002, "%d of %d samples over 12 cm, worst %.2f m" % [off[1], off[0], off[2]])
	# After the throw he gets up before the bull may hurt him, and R puts him back at once.
	a.touch.move = Vector2.ZERO
	a.touch.grip = false
	var hurt := false
	var up := 0.0
	while (a.struggle.free or a.getup_t > 0) and up < 8.0:
		await physics_frame
		up += 1.0 / 120.0
		hurt = hurt or a.launch_t > 0
	check("time to get up", up < 5.0 and not hurt and a.brain.st == "loom", "%.1f s, bull: %s" % [up, a.brain.st])
	var key := InputEventKey.new()
	key.keycode = KEY_R
	key.pressed = true
	a._input(key)
	check("R: on the hump at once", a.caught and a.struggle.grip > .99 and a.held_for == 0.0)
	print("RESULT struggle ", "PASS" if bad.is_empty() else "FAIL")
	quit(0 if bad.is_empty() else 1)

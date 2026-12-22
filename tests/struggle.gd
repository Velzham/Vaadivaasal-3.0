extends SceneTree
# The hold, played in the real arena through the player's own inputs (stick and Space).
# Bull: always on the move, all six moves. Man: idle falls in about 2 s, decent play lasts much longer. Hands stay on the hump.
const N := 14
var a
var bad := []

func check(what: String, ok: bool, info := "") -> void:
	print("  ", "ok   " if ok else "FAIL ", what, "  ", info)
	if not ok: bad.append(what)

func _initialize() -> void:
	seed(7)
	root.get_node("ArenaPractice").hold_only = true
	load("res://fight.gd").session.holds = 3      # past the lessons
	a = load("res://arena.tscn").instantiate();a.use_duel=false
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
	var part := {"tell": [], "move": [], "calm": []}
	var worn := 0.0
	for who in ["idle", "new", "practised"]:
		var held := []
		var runs := N * 2 if who == "new" else N      # he misses at random, so his median needs more holds
		for n in runs:
			a.start_on_hump()
			var quiet := 0.0
			var last: Vector2 = a.brain.b
			var last_h: float = a.brain.h
			var now := ""
			var since := 0.0
			while a.caught and a.held_for < 25.0:
				var i: Dictionary = {"move": Vector2.ZERO, "grip": false} if who == "idle" else a.struggle.bot(.5, 0.0, .4) if who == "new" else a.struggle.bot(.3, 0.0, .07)
				a.touch.move = BroadcastCam.world_to_screen(i.move)
				a.touch.grip = i.grip
				await physics_frame
				var go: float = a.brain.b.distance_to(last) * .02 * 120.0 + absf(angle_difference(last_h, a.brain.h)) * 120.0
				last = a.brain.b
				last_h = a.brain.h
				quiet = 0.0 if go > .3 or a.struggle.lift > .02 else quiet + 1.0 / 120.0
				still = maxf(still, quiet)
				seen[a.struggle.move] = true
				if a.struggle.phase != now:
					if now != "" and since > .02 and a.struggle.moves < 4: part[now].append(since)
					now = a.struggle.phase
					since = 0.0
				since += 1.0 / 120.0
			held.append(a.held_for)
			if who == "practised": worn += a.struggle.tired / N
			thrown_speed.append(a.struggle.mass_v.length())
			falls += int(a.struggle.free)
		held.sort()
		median[who] = held[runs / 2]
	thrown_speed.sort()
	check("the bull never stands still for 0.5 s", still < .5, "longest %.2f s" % still)
	check("all six moves", ["burst", "whip", "spin", "buck", "hook", "scoop"].all(func(m): return seen.has(m)), str(seen.keys()))
	check("doing nothing: about 3 s", median.idle > 1.9 and median.idle < 3.6, "median %.1f s" % median.idle)
	check("a new player: about 5 s", median.new > 4.0 and median.new < 9.0, "median %.1f s" % median.new)
	check("practised: 10 s or more", median.practised > 9.5, "median %.1f s" % median.practised)
	check("he wears the bull down", worn > .2, "tired %.2f" % worn)
	for k in part: part[k].sort()
	var mid := func(l): return l[l.size() / 2]
	check("rhythm: tell .5, move 1, calm 1", absf(mid.call(part.tell) - .5) < .1 and absf(mid.call(part.move) - 1.0) < .3 and absf(mid.call(part.calm) - 1.0) < .2, "%.2f %.2f %.2f s" % [mid.call(part.tell), mid.call(part.move), mid.call(part.calm)])
	answer()
	sound()
	check("every hold ends in a throw", falls == 4 * N, "%d of %d" % [falls, 4 * N])
	check("he leaves with speed", thrown_speed[0] > 2.5, "slowest %.1f, median %.1f m/s" % [thrown_speed[0], thrown_speed[N]])
	check("hands on the hump", off[1] < off[0] * .001, "%d of %d samples over 12 cm, worst %.2f m" % [off[1], off[0], off[2]])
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
	lessons()
	print("RESULT struggle ", "PASS" if bad.is_empty() else "FAIL")
	quit(0 if bad.is_empty() else 1)

class Bull:
	var b := Vector2(420, 245)
	var h := 0.0
	var spd := 0.0
	var omega := 0.0
	var _faced := false
	var acc_now := 0.0
	var ev_kind := ""
	var ev_t := 0.0
	var threat := 0
	var survived := 0
	var previous_move := ""
	func note(_x): pass

# Every push moves his trunk within 0.1 s: eight directions, every part of the rhythm, good and bad balance.
func answer() -> void:
	var least := INF
	var where := ""
	for start in [.2, .7, 1.1, 1.4, 2.0, 2.6, 3.1]:
		for i in 1:
			var at := []
			for push in [false, true]:
				var k := Struggle.new()
				var br := Bull.new()
				k.begin(1.0, Vector2.ZERO, 11)
				var t := 0.0
				while t < start + .1:
					k.bull_tick(br, 1.0 / 120.0)
					k.grip = 1.0
					k.man_tick(1.0 / 120.0, br.b, br.h, push and t >= start)
					t += 1.0 / 120.0
				at.append([k.shoulders(), k.shoulders() - k.at[2]])
			var moved: float = maxf(at[0][0].distance_to(at[1][0]), at[0][1].angle_to(at[1][1]) * .52)
			if moved < least:
				least = moved
				where = "start %.1f" % start
	check("Space shows on his body in 0.1 s", least > .025, "least %.1f cm, %s" % [least * 100, where])

func lessons() -> void:
	var f = a.fight
	f.session.holds = 0
	f.session.quick = 0
	var got := []
	for i in 6:
		a.start_on_hump()
		got.append([a.struggle.lesson, f.coach()])
		f.hold_over([8.0, 8.0, 8.0, 2.0, 2.0, 6.0][i])
	a.start_on_hump()
	got.append([a.struggle.lesson, f.coach()])
	check("three slower holds with help, then alone. Help returns after two quick falls", got == [[1, true], [2, true], [3, true], [0, false], [0, false], [0, true], [0, false]], str(got))

# The permanent sound rule.
func sound() -> void:
	var au = root.get_node("Audio")
	var limit = AudioServer.get_bus_effect(0, 0)
	var ok: bool = limit is AudioEffectHardLimiter and limit.ceiling_db <= -12.0 and au.THUD_DB <= -12.0 and au.HOOF_DB < au.THUD_DB
	var step := 0.0
	for clip in [au._thud, au._hoof]:
		var last := 0.0
		for i in clip.data.size() / 2:
			var s: float = clip.data.decode_s16(i * 2) / 32768.0
			step = maxf(step, absf(s - last))
			last = s
	check("sound: limiter at -12 dB, soft and round only", ok and step < .06, "largest step %.3f" % step)
	var key := InputEventKey.new()
	key.keycode = KEY_M
	key.pressed = true
	au._unhandled_key_input(key)
	var off: bool = au.muted()
	au._unhandled_key_input(key)
	check("M mutes and brings the sound back", off and not au.muted())

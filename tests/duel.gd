extends SceneTree
# The duel before the catch, played by bots with real key events (arrows, Shift, Space) in the real arena.
#   BOT=stand|walk|run|spam|bait|all   RUNS=n   LATE=.2 (s that the bait bot needs to react)   VERBOSE=1
var a
var f := 0
var fails := 0
var bots := []
var bot := ""
var run_i := 0
var runs := 0
var t0 := 0
var n := 0
var keys := {}
var past := []
var press := -1
var log_n := 0
var stat := {}
var idle := 0.0
var idle_max := 0.0
var last_b := Vector2.ZERO
var last_h := 0.0
var tell_min := {}
var speed_t := []
var launch_at := -1.0
var worst_gap := 0.0
var ring_bad := 0
var catch_t := []
var steps_out := 0
var r := RandomNumberGenerator.new()
const LEN := {"stand": 480, "walk": 1500, "run": 900, "spam": 2400, "bait": 2400}
const N := {"stand": 6, "walk": 8, "run": 4, "spam": 10, "bait": 10}

func ok(c: bool, what: String):
	print(("PASS " if c else "FAIL ") + what)
	if not c: fails += 1

func key(k: int, down: bool):
	if keys.get(k, false) == down: return
	keys[k] = down
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)

# A direction in arena px to the arrow keys: screen up = -x, screen right = -y.
func steer(d: Vector2):
	var on := d.length() > .1
	d = d.normalized()
	key(KEY_UP, on and d.x < -.38)
	key(KEY_DOWN, on and d.x > .38)
	key(KEY_RIGHT, on and d.y < -.38)
	key(KEY_LEFT, on and d.y > .38)

func tap(k: int):
	key(k, true)
	press = n + int(ceil(rate / 15.0))

func _initialize():
	OS.set_environment("VV_NO_SAVE", "1")
	root.get_node("ArenaPractice").duel_only = true
	var want := OS.get_environment("BOT")
	bots = ["stand", "walk", "run", "spam", "bait"] if want in ["", "all"] else [want]
	a = load("res://arena.tscn").instantiate()
	root.add_child(a)

func begin():
	for k in keys.keys(): key(k, false)
	seed(100 + run_i)
	r.seed = 7 + run_i
	a.duel.rng.seed = 50 + run_i
	a.fight.lesson = ""
	a.fight.falls.clear()
	a.start_duel()
	if bot == "stand": a.p = Vector2([590, 480, 700, 400, 760, 330][run_i % 6], [245, 420, 100, 60, 300, 380][run_i % 6])
	n = 0
	log_n = 0
	past.clear()
	press = -1

func finish(caught: bool, first: float):
	var s: Dictionary = stat.get_or_add(bot, {"runs": 0, "caught": 0, "first": [], "falls": 0, "leaps": 0})
	s.runs += 1
	s.caught += int(caught)
	if caught: catch_t.append(snappedf(n / rate, .1))
	s.falls += a.fight.falls.size()
	for x in a.fight.falls: worst_gap = maxf(worst_gap, float(x.gap))
	if first >= 0: s.first.append(first)
	run_i += 1
	if run_i >= runs: bot = ""

func _physics_process(_d): return false

var rate := 60.0      # frames in a second: the bots count in frames
func _process(d_t):
	f += 1
	if d_t > 0: rate = 1.0 / d_t
	if f < 4: return false
	if bot == "":
		if bots.is_empty(): return report()
		bot = bots.pop_front()
		run_i = 0
		runs = int(OS.get_environment("RUNS")) if OS.get_environment("RUNS") != "" else N.get(bot, 3)
		begin()
		return false
	n += 1
	var d = a.duel
	var br = a.brain
	watch_bull()
	if press >= 0 and n >= press:
		key(KEY_SPACE, false)
		key(KEY_SHIFT, false)
		press = -1
	past.append([br.b, br.h, d.act, d.t, d.is_open(), a.leap_ready(), d.man_side])
	var late := int((float(OS.get_environment("LATE")) if OS.get_environment("LATE") != "" else .2) * rate)
	while past.size() > late + 1: past.pop_front()
	call(bot, past[0])
	if OS.get_environment("TRACE") != "" and (d.act in ["launch", "charge", "brake", "hook"] or a.leap.active()) and n % 4 == 0:
		var rel: Vector2 = a.p - br.b
		print("%.2f %s f%.0f l%.0f v%.1f open %.2f gap %.0f ready %s dash %.2f leap %s %s" % [d.time, d.act, rel.dot(br.hv()), rel.cross(br.hv()), d.run, d.open, a.beside_gap(), a.leap_ready(), a.dash, a.leap.phase if a.leap.active() else "-", a.leap.kind])
	var first := -1.0
	if bot == "stand":
		for e in d.log:
			if e[1] in ["launch", "hook", "kick"]: first = e[0] - d.log[0][0]; break
	if a.caught or n > LEN.get(bot, 1200) * rate / 60.0 or bot == "stand" and first >= 0:
		if OS.get_environment("VERBOSE") != "": print(bot, " ", run_i, " caught ", a.caught, " at %.1f s falls " % (n / rate), a.fight.falls.map(func(x): return x.cause))
		finish(a.caught, first)
		if bot != "": begin()
	return false

func stand(_s): pass

func walk(_s):
	steer(a.b - a.p)
	if a.p.distance_to(a.b) < 120 and press < 0 and n % 20 == 0: tap(KEY_SPACE)

func run(s): steer((a.p - s[0]) if a.p.x > 60 and a.p.x < 800 and a.p.y > 40 and a.p.y < 450 else Vector2(420, 245) - a.p)

func spam(_s):
	if n % 30 == 1: steer(Vector2.from_angle(r.randf() * TAU) + (a.b - a.p).normalized() * .8)
	if press < 0 and r.randf() < .05: tap(KEY_SPACE)
	if press < 0 and r.randf() < .012: tap(KEY_SHIFT)

# The plan of a good player: stand off, sidestep late, run to the hump, Space on the ring.
func bait(s):
	var hv := Vector2.from_angle(s[1])
	var rel: Vector2 = a.p - s[0]
	var side := signf(rel.cross(hv)) * -1.0
	if side == 0: side = 1.0
	var out := Vector2(-hv.y, hv.x) * side
	if a.fall_t > 0 or a.getup_t > 0:
		steer(Vector2.ZERO)
		return
	if s[5] and press < 0:
		tap(KEY_SPACE)
		return
	if s[4]:
		steer(a.b + a.duel.ahead(.4) + out * 40 - a.p)
		return
	match s[2]:
		"launch", "charge":
			if rel.length() < trig() and a.cooldown <= 0 and press < 0 and rel.dot(hv) > 0:
				# away from the rail when it is close
				if not Rect2(60, 30, 740, 430).has_point(a.p + out * 110): out = -out
				steer(out)
				tap(KEY_SHIFT)
			elif rel.dot(hv) < 0: steer(s[0] + out * 60 - a.p)
			else: steer(Vector2.ZERO)
		"hook", "kick", "whip", "swing":
			if rel.length() < 190:
				steer(rel if Rect2(60, 30, 740, 430).has_point(a.p + rel.normalized() * 80) else Vector2(420, 245) - a.p)
				if s[2] != "whip" and press < 0 and a.cooldown <= 0: tap(KEY_SHIFT)
			else: steer(Vector2.ZERO)
		_:
			var to: Vector2 = Vector2(420, 245) - a.p
			if rel.length() < 230: steer(rel.normalized() + to.normalized() * .8)
			elif to.length() > 150: steer(to)
			else: steer(Vector2.ZERO)

func trig() -> float:
	return float(OS.get_environment("TRIG")) if OS.get_environment("TRIG") != "" else 250.0

func watch_bull():
	var d = a.duel
	var br = a.brain
	if a.caught: return
	if a.leap_ready() and not d.is_open() or d.is_open() and not d.on(br): ring_bad += 1
	# Idle: no travel, no turn, no clip and no show for longer than this
	var busy: bool = br.b.distance_to(last_b) > .15 or absf(angle_difference(br.h, last_h)) > .002 or d.act != "watch"
	idle = 0.0 if busy else idle + 1 / rate
	idle_max = maxf(idle_max, idle)
	last_b = br.b
	last_h = br.h
	while log_n < d.log.size():
		var e: Array = d.log[log_n]
		if log_n > 0 and d.log[log_n - 1][1] == "tell" and e[1] == "launch":
			# A display that he breaks off is part of the warning.
			var from := log_n - 1
			if from > 0 and d.log[from - 1][1] == "show": from -= 1
			tell_min.charge = minf(tell_min.get("charge", 9.0), e[0] - d.log[from][0])
			launch_at = e[0]
		if e[1] in ["hook", "kick"]: tell_min["at_" + e[1]] = e[0]
		log_n += 1
	if d.live and d.act in ["hook", "kick"] and tell_min.has("at_" + d.act):
		tell_min[d.act] = minf(tell_min.get(d.act, 9.0), d.time - tell_min["at_" + d.act])
		tell_min.erase("at_" + d.act)
	if launch_at >= 0 and d.run > d._top(br) * .93:
		speed_t.append(d.time - launch_at)
		launch_at = -1.0
	if launch_at >= 0 and not d.act in ["launch", "charge"]: launch_at = -1.0

func report() -> bool:
	for b in stat:
		var s: Dictionary = stat[b]
		print("%s: %d runs, caught %d, falls %d, first attack %s s" % [b, s.runs, s.caught, s.falls, s.first.map(func(x): return snappedf(x, .01))])
	if stat.has("stand"): ok(stat.stand.first.size() == stat.stand.runs and stat.stand.first.max() < 3.0, "standing still: attacked within 3 s")
	if stat.has("walk"): ok(stat.walk.caught == 0, "walking straight in never catches")
	if stat.has("run"): ok(stat.run.falls > 0 or stat.run.runs < 3, "a man who runs is hunted")
	if stat.has("spam"): ok(stat.spam.caught <= stat.spam.runs * .2, "random leaping rarely catches")
	if stat.has("bait"): ok(stat.bait.caught >= stat.bait.runs * .6, "bait and dodge catches often")
	ok(worst_gap <= .13, "every fall shows a real touch (widest gap %.2f m)" % worst_gap)
	ok(ring_bad == 0, "the ring shows only in an opening")
	ok(idle_max < 1.2, "the bull is never idle (longest %.2f s)" % idle_max)
	print("catches after s: ", catch_t, "  shortest tells: ", tell_min, "   full speed after: ", speed_t.slice(0, 8).map(func(x): return snappedf(x, .01)))
	if tell_min.has("charge"): ok(tell_min.charge >= .43, "charge tell")
	if tell_min.has("hook"): ok(tell_min.hook >= .43, "hook tell")
	if tell_min.has("kick"): ok(tell_min.kick >= .43, "kick tell")
	if not speed_t.is_empty(): ok(speed_t.max() < .85, "full charge in two strides")
	print("DUEL %s" % ("PASS" if fails == 0 else "FAIL"))
	quit(fails)
	return true

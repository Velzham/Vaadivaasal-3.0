class_name Duel
extends RefCounted
## The bull before the catch. It guards its space: it keeps its horns on the man, warns, charges, brakes, turns and
## comes again. The hump is open only for a moment after a charge or a hook that he made it miss.
## bull_brain.gd hands over the bull in every state except the gate, the hold and the run for the exit.
## His legs move him: _travel() keeps to what they can do (grip, braking, turning). BullRig places every hoof, and
## bull_body.gd lays the clips over the trunk and the leg that acts. Numbers: data/duel.json.

signal hoof(leg: int, force: float)          # 0..3 = fN fF hN hF
signal stomp(power: float)
signal dirt(kind: String)                    # paw, root

const PX := 50.0
const ROOM := Rect2(85, 48, 755, 394)
## The state names that the rest of the game reads from the brain.
const TAG := {"watch": "stalk", "show": "display", "tell": "windup", "launch": "charge", "charge": "charge", "brake": "recover",
	"whip": "pivot", "hook": "hook", "kick": "kick", "swing": "evade", "prowl": "stalk", "circle": "stalk", "rear": "display", "buck": "display", "spent": "stalk"}
const LEAVE := ["emerge", "brake", "carry", "escape", "calm", "loom"]      # states that the brain keeps
## What he does while he waits, by rage. FULL is a power move.
const SHOWS := [["sway", "stomp"], ["paw", "toss", "stomp"], ["root", "paw"], ["root", "paw"]]
const TELLS := [["low", "stomp"], ["paw", "toss", "stomp"], ["root", "paw"], ["root", "paw"]]

static var _clips := {}
static func clips() -> Dictionary:
	if _clips.is_empty():
		var fresh: Node = load("res://bull/kangayam_bull_fresh.glb").instantiate()
		var ap: AnimationPlayer = fresh.get_node("AnimationPlayer")
		for id in ["horn_hook_left", "horn_hook_right", "hind_kick_left", "hind_kick_right", "stomp"]: _clips[id] = ap.get_animation(id).duplicate()
		fresh.free()
		var old: AnimationLibrary = load("res://bull/duel_clips.res")
		for id in old.get_animation_list(): _clips[String(id)] = old.get_animation(id)
		_clips.lr = Struggle.clips().lr
		_clips.lrm = Struggle.clips().lrm
		_clips.rear = Struggle.clips().rear
		_clips.buck = Struggle.clips().buck
	return _clips

var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/duel.json"))
var rng := RandomNumberGenerator.new()
var act := ""
var t := 0.0                     # s in this act
var length := 0.0
var time := 0.0
var fuse := 1.0
var open := 0.0                  # s that the hump stays open
var again := 0                   # charges left in this run
var attacks := 0
var easy := false                # the first bout: longer tells, slower charge
var log := []                    # [time, act] for tests
var live := false                # horns or hoof can hurt now
var baited := false
var dodged := 9.0                # s since he last dodged (the arena sets it)
var struck := false
var rage := Rage.new()           # hidden, shared with the hold
var show_id := ""
var show_side := 1.0
var show_k := 1.0                # strength
var show_n := 1                  # strokes of a paw
var paced := false               # the pause has shown its walk, a display comes next
var boost := false               # the explosive charge after a rear
var bucks := []                  # [s, turn, strength] for each buck of the chain
var buck_i := 0
var buck_t := 0.0
var away_side := 0.0
var up_t := 0.0                  # s that the man is on his feet again
var owed := false                # he threw the man and bucks as soon as he is clear of him
var man_side := 1.0
var flank_t := 0.0
var hook_wait := 0.0
var kick_wait := 0.0
var chain := 0                   # attacks in a row after misses
var calm := 0.0                  # s left of the pause between attacks
var round_side := 1.0
var hips := 0.0                  # heading of the hips
var turn_whole := 1.0            # rad of the turn that he began
var aim_at := Vector2.ZERO

# What the arena draws
var clip: Animation
var clip_t := 0.0
var clip_w := 0.0                # share of the clip in the trunk
var clip_legs := false           # the clip moves its acting leg too
var shift := 0.0                 # m of body mass: + forward, - over the haunches
var sink := Vector2.ZERO         # m lower: fore, hind
var rise := 0.0                  # m, forehooves above the clip
var hop := 0.0                   # m, all hooves off the sand
var sway := 0.0                  # m, mass to his left
var leg_k := 1.0
var beat := 0.0
var neck := Vector3.ZERO
var bend := 0.0
var pitch := 0.0
var threat := 0.0
var vel := Vector2.ZERO          # m/s over the ground
var turn := 0.0                  # rad/s, + = rising heading
var acc := Vector2.ZERO

var run := 0.0                   # m/s forward
var run_was := 0.0
var slip := 0.0                  # m/s toward a rising heading
var seen := []                   # [time, place] of the man
var man := Vector2.ZERO          # where he saw him 'see' seconds ago
var man_v := Vector2.ZERO
var last_p := Vector2.INF

func on(br) -> bool:
	return act != "" and br.st == TAG[act]

var leaping := false             # he is in the air to the hump: the opening waits for him

func late() -> float: return 1.0 if easy else float(cfg.open.late)

## px that the bull still travels in the next s seconds. A leap aims at the place where the hump will be.
func ahead(s: float) -> Vector2:
	if act != "brake": return vel * PX * s
	var brake: float = cfg.body.brake
	var u := minf(s, absf(run) / brake)
	return vel.normalized() * (absf(run) * u - .5 * brake * u * u) * PX

func reset() -> void:
	act = ""
	open = 0.0
	attacks = 0
	again = 0
	live = false
	clip = null
	log.clear()
	boost = false
	owed = false
	paced = false
	rage.begin(rng)
	seen.clear()
	last_p = Vector2.INF

func is_open() -> bool:
	return open > 0.0 and act in ["brake", "hook"]

## + = the hips stand turned to his left against the shoulders.
func hip_yaw(h: float) -> float:
	return angle_difference(hips, h)

func _go(br, id: String, seconds := 0.0) -> void:
	act = id
	t = 0.0
	length = seconds
	live = false
	clip = null
	clip_legs = false
	br.st = TAG[id]
	br.t = seconds
	br.note("duel_" + id)
	log.append([time, id])

func _span(key: Array) -> float:
	return rng.randf_range(key[0], key[1])

# ---------------------------------------------------------------- one tick

func tick(br, dt: float, p: Vector2, down: bool) -> void:
	time += dt
	if not on(br):
		# Taken over from the gate or from a throw.
		run = br.spd / PX
		slip = 0.0
		turn = clampf(br.omega, -2.0, 2.0)
		open = 0.0
		again = 0
		chain = 0
		calm = 0.0
		boost = false
		hips = br.h
		_watch(br)
	t += dt
	br.t = length - t
	open = maxf(0.0, open - dt)
	dodged += dt
	hook_wait = maxf(0.0, hook_wait - dt)
	kick_wait = maxf(0.0, kick_wait - dt)
	BullMoves.timers(br, dt)
	if last_p == Vector2.INF: last_p = p
	man_v = man_v.lerp((p - last_p) / dt, 1.0 - exp(-dt / .08))
	last_p = p
	seen.append([time, p])
	while seen.size() > 1 and seen[1][0] <= time - float(cfg.charge.see): seen.pop_front()
	man = seen[0][1]
	br.known = p
	br.alert = 1.0
	br.sensed = true
	var before := vel
	run_was = run
	rage.now += dt
	if act != "spent":
		rage.gain("time", dt)
		if not down and br.b.distance_to(p) < float(rage.cfg.gain.near_px): rage.gain("near", dt)
	if act in ["hook", "kick", "whip", "swing", "prowl"]: calm = 0.0      # the pause is over
	call("_" + act + "_tick", br, dt, p, down)
	_travel(br, dt)
	acc = acc.lerp((vel - before) / dt, 1.0 - exp(-dt * 30.0))
	br.acc_now = acc.dot(br.hv()) * PX
	br.gore_open = live
	_shape(br, dt, p)

# The motor. Speed, turn and side step change only as fast as his legs allow.
func _travel(br, dt: float) -> void:
	# He sees the rail coming and brakes for it.
	if run > 0.0:
		var room := _rail(br.b, br.hv())
		if room < run * run / (2.0 * float(cfg.body.brake)) + run * dt + .06: run = move_toward(run, 0.0, float(cfg.body.brake) * 1.1 * dt)
		run = maxf(run, run_was - float(cfg.body.brake) * 1.1 * dt)
	turn = clampf(turn, -_grip(), _grip())
	br.h = BullBrain.wrap_a(br.h + turn * dt)
	hips = lerp_angle(hips, br.h, 1.0 - exp(-dt * float(cfg.body.hips)))
	var late := angle_difference(hips, br.h)
	var most: float = cfg.body.hip_most
	if absf(late) > most: hips = br.h - signf(late) * most
	var fwd: Vector2 = br.hv()
	vel = fwd * run + Vector2(-fwd.y, fwd.x) * slip
	br.b += vel * PX * dt
	br.b = br.b.clamp(ROOM.position, ROOM.end)
	br.spd = run * PX
	br.omega = turn
	br._faced = true

# rad/s that the ground gives him at this speed.
func _grip() -> float:
	return minf(float(cfg.body.turn), float(cfg.body.grip) * 9.81 / maxf(absf(run), .5))

# The turn builds up and dies down. BullRig steps the hooves round from it.
func _face(br, to: float, rate: float, dt: float) -> float:
	var d: float = angle_difference(br.h, to)
	var most := minf(rate, _grip())
	var spin: float = cfg.body.spin
	# Fast enough to arrive, slow enough to stop there.
	var want := signf(d) * minf(most, sqrt(2.0 * spin * .7 * absf(d)))
	if absf(d) < .05: want = d * 5.0
	turn = move_toward(turn, want, spin * dt)
	return absf(d)

func _ease_turn(dt: float) -> void:
	turn = move_toward(turn, 0.0, float(cfg.body.spin) * dt)

func _speed(to: float, dt: float, up := 0.0) -> void:
	if up == 0.0: up = cfg.body.walk_up
	run = move_toward(run, to, (up if to > run else float(cfg.body.brake)) * dt)
	slip = move_toward(slip, 0.0, float(cfg.body.side) * dt)

# Where the man will be when the bull gets there. He reads the man a moment late, so a late dodge still wins.
func _meet(br, most: float) -> Vector2:
	var pace := maxf(run, float(cfg.charge.speed) * .8) * PX
	var s := minf(most, br.b.distance_to(man) / pace)
	for k in 2: s = minf(most, br.b.distance_to(man + _known_v() * s) / pace)
	return (man + _known_v() * s).clamp(Vector2(30, 0), Vector2(830, 490))

func _known_v() -> Vector2:
	return man_v.limit_length(330.0)

func _off(br, p: Vector2) -> float:
	return absf(angle_difference(br.h, (p - br.b).angle()))

func _side(br, p: Vector2) -> float:
	var hv: Vector2 = br.hv()
	return 1.0 if (p - br.b).dot(Vector2(-hv.y, hv.x)) >= 0.0 else -1.0

# m to the rail straight ahead
func _rail(at: Vector2, dir: Vector2) -> float:
	var best := INF
	if dir.x > .01: best = minf(best, (ROOM.end.x - at.x) / dir.x)
	elif dir.x < -.01: best = minf(best, (ROOM.position.x - at.x) / dir.x)
	if dir.y > .01: best = minf(best, (ROOM.end.y - at.y) / dir.y)
	elif dir.y < -.01: best = minf(best, (ROOM.position.y - at.y) / dir.y)
	return maxf(0.0, best) / PX

# ---------------------------------------------------------------- guard

func _watch(br, seconds := -1.0) -> void:
	_go(br, "watch")
	fuse = seconds if seconds >= 0.0 else _span(cfg.watch.fuse) * lerpf(1.25, .75, br.ai.aggression())

# Is the man coming in?
func _comes(br, p: Vector2) -> bool:
	return man_v.dot((br.b - p).normalized()) > 70.0

# Nobody stands beside or behind him, or walks up to his face. True when he acts on it.
func _guard(br, dt: float, p: Vector2) -> bool:
	var d: float = br.b.distance_to(p)
	var off := _off(br, p)
	if d < float(cfg.space.guard) and off > .95:
		flank_t += dt
		if flank_t < float(cfg.space.notice): return false
		flank_t = 0.0
		var lat: float = absf((p - br.b).cross(br.hv()))
		if off > 2.2 and lat < 48.0 and kick_wait <= 0.0 and run < 1.0 and rage.last != "kick": _kick(br, p)
		else: _whip(br, p)
		return true
	flank_t = 0.0
	if d < float(cfg.space.hook) and off <= .95 and hook_wait <= 0.0 and act != "tell":
		if rage.last == "hook": _tell(br, false)      # never the same twice: this time he drives through him
		else: _hook(br, p)
		return true
	return false

# True when the man leaves him no more time: he is close, or he comes in.
func _pressed(br, p: Vector2) -> bool:
	var d: float = br.b.distance_to(p)
	return d < float(cfg.space.close) or d < float(cfg.space.approach) and _comes(br, p)

func _busy(br, down: bool) -> bool:
	if down or BullMoves.busy(br):
		_go(br, "prowl")
		return true
	return false

func _watch_tick(br, dt: float, p: Vector2, down: bool) -> void:
	if _busy(br, down): return
	if br.let_be != "":
		var what: String = br.let_be
		br.let_be = ""
		if what == "escape": br.begin_escape()
		else: BullMoves.rider_down(br, 2.4)      # he makes his point, walks off and gives him room
		return
	if _guard(br, dt, p): return
	var d: float = br.b.distance_to(p)
	var fleeing: bool = man_v.dot((p - br.b).normalized()) > 120.0
	if _pressed(br, p):
		calm = 0.0
		fuse = 0.0
	if calm > 0.0 and not fleeing:
		_rest(br, d)
		return
	calm = 0.0
	if rage.full() and off_ok(br, p):
		# He roots and paws first, if this bout has not seen it. Then the power move.
		if rage.warned(): _power(br, p)
		elif _pressed(br, p): _tell(br, true)
		else: _show(br)
		return
	if rage.overdue() != "" and t > .15 and off_ok(br, p) and br.b.distance_to(p) > float(cfg.watch.show) and not _pressed(br, p):
		_show(br)
		return
	fuse -= dt * (1.0 + (float(cfg.watch.provoke) if man_v.length() < 25.0 or fleeing else 0.0))
	# He faces the place where the man is going, and walks or trots to cut him off.
	var off := _face(br, (_meet(br, .7) - br.b).angle(), float(cfg.body.turn), dt)
	var pace := 0.0
	if d > float(cfg.watch.stalk): pace = float(cfg.watch.chase_speed) if fleeing else float(cfg.watch.stalk_speed)
	elif _comes(br, p): pace = 1.3
	_speed(pace if off < .8 else minf(run, .8), dt)
	if fuse <= 0.0 and off < .55: _tell(br, true)
	elif d > float(cfg.watch.show) and off < .3 and fuse > .45 and run < .3 and absf(turn) < .6 and not _comes(br, p) and man_v.length() > 25.0: _show(br)

func off_ok(br, p: Vector2) -> bool: return _off(br, p) < .9

# The pause between attacks: he walks round, then a display that shows his rage, and so on.
func _rest(br, d: float) -> void:
	if d > float(cfg.watch.show) and paced and run < .4: _show(br)
	else:
		paced = true
		_go(br, "circle", rng.randf_range(1.1, 1.9))
		var hv: Vector2 = br.hv()
		round_side = 1.0 if (ROOM.get_center() - br.b).dot(Vector2(-hv.y, hv.x)) >= 0.0 else -1.0

func _show(br) -> void:
	paced = false
	show_id = rage.pick(rage.choice(SHOWS), rng)
	show_side = rage.other_side(rng)
	show_k = lerpf(.75, 1.1, rage.value) * rng.randf_range(.9, 1.1)
	rage.did(show_id)
	var s := 1.0
	match show_id:
		"sway": s = rng.randf_range(1.0, 1.5)
		"stomp": s = .75
		"toss": s = rng.randf_range(.75, 1.05)
		"root": s = rng.randf_range(1.2, 2.1)
		"paw":
			show_n = rng.randi_range(1, 2) + int(rage.level() >= Rage.HIGH)
			s = (.71 + .29 * (show_n - 1)) / _paw_rate()
	_go(br, "show", s)

func _paw_rate() -> float: return lerpf(.8, 1.15, rage.value)

func _circle_tick(br, dt: float, p: Vector2, down: bool) -> void:
	calm -= dt
	if _busy(br, down): return
	if _guard(br, dt, p): return
	if _pressed(br, p) or man_v.dot((p - br.b).normalized()) > 160.0:
		calm = 0.0
		_watch(br, 0.0)
		return
	# Round the man, side on, with his eye on him.
	var out: Vector2 = br.b - p
	var way := out.normalized().rotated(PI / 2.0 * round_side)
	way += out.normalized() * clampf((float(cfg.watch.circle) - out.length()) / 90.0, -.9, .9)
	if _rail(br.b, way.normalized()) < 1.0:
		round_side = -round_side
		length = minf(length, t + .1)
	_face(br, way.angle(), 1.7, dt)
	_speed(float(cfg.watch.circle_speed) if t < length - .25 else 0.0, dt)      # he stops, then he shows his rage
	if rage.full(): calm = 0.0
	if t >= length or rage.full():
		_watch(br)

func _show_tick(br, dt: float, p: Vector2, down: bool) -> void:
	calm -= dt
	_speed(0.0, dt)
	_ease_turn(dt)
	_display(show_id, t, length, dt)
	var waits: bool = down or BullMoves.busy(br)
	if waits:
		calm = 0.0
		if br.b.distance_to(p) < 175.0 or t >= length: _go(br, "prowl")
	elif _pressed(br, p): _strike_now(br, p)
	elif _off(br, p) > 1.6: _watch(br, .1)
	elif t >= length: _watch(br, .3 if calm <= 0.0 else -1.0)

# Paw, root, stomp, toss, shift of weight: s seconds into it, whole seconds long.
func _display(id: String, s: float, whole: float, dt: float) -> void:
	var left := show_side > 0.0
	clip_w = 1.0
	clip_legs = id in ["paw", "stomp"]
	leg_k = show_k
	match id:
		"paw":
			# One stroke in, the middle part as often as he wants, one stroke out.
			clip = clips().pawing_m if left else clips().pawing
			var x := s * _paw_rate()
			var loops := .29 * (show_n - 1)
			var was := clip_t
			clip_t = x if x < .21 else .21 + fmod(x - .21, .29) if x < .21 + loops else x - loops
			clip_t = minf(clip_t, clip.length)
			for beat in [.36, .63]:
				if clip_t >= beat and was < beat: dirt.emit("paw_m" if left else "paw")
		"root":
			clip = clips().rooting
			clip_t = .175 * smoothstep(0.0, .25, s) * (1.0 - smoothstep(whole - .2, whole, s))
			if fmod(s, .16) < dt and s > .22 and s < whole - .1: dirt.emit("root")
		"stomp":
			clip = clips().stomp if left else clips().stomp_right
			clip_t = minf(.15 + s * 1.12, clip.length)
			if s >= .33 and s - dt < .33: stomp.emit(.6 * show_k)

# The man comes in while he paws or roots: he goes at him at once, out of that pose.
func _strike_now(br, p: Vector2) -> void:
	calm = 0.0
	var d: float = br.b.distance_to(p)
	if _off(br, p) > .95: _whip(br, p)
	elif d < float(cfg.space.hook) + 20.0 and rage.last != "hook": _hook(br, p)
	elif t > .45 and _off(br, p) < .5: _charge_now(br)      # the display was the warning
	else:
		tell_id = "on"
		tell_from = show_id
		_go(br, "tell", maxf(.2, .45 - t) if t > .1 else .45)

# While the man lies on the sand: he goes clear, turns, and threatens. He never attacks a fallen man.
# The man does not lie where the hooves will come down.
func _clear(br, p: Vector2) -> bool:
	var rel: Vector2 = p - br.b
	return rel.length() > 200.0 or rel.length() > 180.0 and rel.dot(br.hv()) < -60.0

func _prowl_tick(br, dt: float, p: Vector2, down: bool) -> void:
	if t <= dt * 1.5:
		away_side = 0.0
		up_t = 0.0
	if owed and _clear(br, p) and (down or BullMoves.busy(br)):
		_buck(br, true)
		return
	var d: float = br.b.distance_to(p)
	var off := _off(br, p)
	if d < 200.0:
		# Past him, never over him. The hooves sweep 65 px round his middle when he turns.
		var rel: Vector2 = p - br.b
		var fwd: float = rel.dot(br.hv())
		var beside: float = rel.cross(br.hv())
		var ahead: bool = fwd > -20.0 and absf(beside) < 52.0
		if ahead and fwd < 125.0:
			_ease_turn(dt)
			_speed(-1.4 if _rail(br.b, -br.hv()) > 1.0 else 0.0, dt, 5.0)
		elif not ahead and d < 105.0 and _rail(br.b, br.hv()) < 1.3:
			# The rail in front and the man at his feet: no turn here. Back along him, or wait for him to get up.
			_ease_turn(dt)
			_speed(-1.2 if absf(beside) >= 52.0 and _rail(br.b, -br.hv()) > 1.0 else 0.0, dt, 5.0)
		elif ahead or _rail(br.b, br.hv()) < 1.3:
			# Round, away from him, on the spot.
			if away_side == 0.0:
				away_side = signf(beside) if beside != 0.0 else 1.0
				if not ahead: away_side = signf(angle_difference(br.h, (ROOM.get_center() - br.b).angle()))
			_face(br, br.h + away_side * 1.2, 2.4, dt)
			_speed(0.0, dt)
		else:
			_ease_turn(dt)
			_speed(2.6, dt)
	else:
		_face(br, (p - br.b).angle(), 2.6, dt)
		_speed(0.0 if off < 1.2 else 1.0, dt)
		if off < .5 and run < .2 and d > 190.0 and t > .3 and (down or BullMoves.busy(br)):
			_show(br)      # he waits, and he shows what he thinks
			return
	# He gives a man who gets up room and time before he comes again.
	up_t = up_t + dt if not down and not BullMoves.busy(br) else 0.0
	if up_t > 0.0 and (d > 190.0 or up_t > .8): _watch(br, .6)

# ---------------------------------------------------------------- the charge

func _tell(br, fresh: bool) -> void:
	if fresh: again = rng.randi_range(int(cfg.charge.again[0]), int(cfg.charge.again[1])) if attacks > 1 else 0
	var s: float = cfg.charge.tell if fresh else cfg.charge.next
	if attacks < 2: s *= float(cfg.charge.first)
	if easy: s *= float(cfg.lesson.tell)
	# He loads in another way each time: a scrape, a stamp, a toss, horns in the soil.
	tell_from = rage.last
	var ids: Array = rage.choice(TELLS)
	if rage.last in ["charge", "low"]: ids = ids.filter(func(x): return x != "low")
	if absf(angle_difference(br.h, (man - br.b).angle())) > (.8 if rage.overdue() != "" else .4): ids = ids.filter(func(x): return x in ["low", "toss"]) + (["toss"] if rage.last != "toss" else ["low"])      # he still turns: all four hooves are busy
	tell_id = rage.pick(ids, rng)
	rage.did(tell_id)
	show_side = rage.other_side(rng)
	show_k = lerpf(.8, 1.1, rage.value)
	show_n = 1
	_go(br, "tell", s)

var tell_id := "low"
var tell_from := ""

func _tell_tick(br, dt: float, p: Vector2, down: bool) -> void:
	if down:
		_go(br, "prowl")
		return
	# Low and loaded. When the man comes in, he walks at him with the horns down.
	_speed(1.3 if _comes(br, p) and br.b.distance_to(p) > float(cfg.space.hook) else 0.0, dt)
	_face(br, (_meet(br, .5) - br.b).angle(), 2.8 if t < length * .75 else 1.0, dt)
	if t < length * .7:
		if _guard(br, dt, p): return
		if rage.last != "hook" and tell_from != "hook" and br.b.distance_to(p) < float(cfg.space.hook) and _off(br, p) <= .95 and hook_wait <= 0.0:
			_hook(br, p)
			return
	if tell_id in ["paw", "root", "stomp"]: _display(tell_id, t * (.40 / length if tell_id == "paw" else 1.0), length, dt)
	if t >= length:
		if _off(br, p) > .9: _whip(br, p)
		else: _charge_now(br)

func _charge_now(br) -> void:
	attacks += 1
	br.charges += 1
	struck = false
	baited = false
	rage.did("charge")
	_go(br, "launch", 1.2)
	clip_t = .30
	br.events.append("dust_burst")

func _top(br) -> float:
	return (float(cfg.power.speed) if boost else minf(8.6, float(cfg.charge.speed) * br.speed_mult)) * (float(cfg.lesson.speed) if easy else 1.0)

func _aim(br, dt: float) -> void:
	aim_at = _meet(br, float(cfg.charge.lead))
	_face(br, (aim_at - br.b).angle(), float(cfg.body.turn), dt)

# Standing to full speed on the hind legs, stride by stride.
func _launch_tick(br, dt: float, p: Vector2, _down: bool) -> void:
	clip = clips().lr
	clip_w = .55 * (1.0 - smoothstep(.35, .6, t))
	clip_t = minf(1.0, .30 + t * 1.1)
	# The push grows in the first tenth of a second and fades as he nears full speed.
	var push: float = float(cfg.power.start if boost else cfg.body.start) * smoothstep(-.05, .10, t) * lerpf(1.0, .7, run / _top(br))
	_speed(_top(br), dt, maxf(push, .1))
	_aim(br, dt)
	live = t > .12 and not struck
	if not _passed(br, p) and (run > _top(br) * .97 or t >= length): _go(br, "charge", 1.6)

func _charge_tick(br, dt: float, p: Vector2, _down: bool) -> void:
	_speed(_top(br), dt, 8.0)
	_aim(br, dt)
	live = not struck
	if not _passed(br, p) and t >= length: _brake(br, false)

# He is past the man, or the rail comes too near.
func _passed(br, p: Vector2) -> bool:
	if struck:
		_brake(br, false)      # he hit him: straight on and stop
		return true
	var rel: Vector2 = p - br.b
	var hv: Vector2 = br.hv()
	if rel.dot(hv) < 12.0:
		_brake(br, absf(rel.cross(hv)) < float(cfg.open.near))
		return true
	var stop := run * run / (2.0 * float(cfg.body.brake))
	if _rail(br.b, hv) < stop + .05 and rel.dot(hv) > 95.0 or _rail(br.b, hv) < .12:
		_brake(br, rel.length() < float(cfg.open.near) and rel.dot(hv) < 40.0)
		return true
	return false

func _brake(br, was_baited: bool) -> void:
	# The hump opens only when he made the bull miss: a dodge from the line of the charge.
	baited = was_baited and not struck and dodged < late()
	boost = false
	if baited: rage.gain("miss")
	var stop := run / float(cfg.body.brake)
	if baited: _open_for(stop)
	_go(br, "brake", stop + float(cfg.open.after))
	br.events.append("skid")

func _open_for(stop: float) -> void:
	open = minf(float(cfg.open.charge), stop + float(cfg.open.after)) * (float(cfg.lesson.open) if easy else 1.0)

func _brake_tick(br, dt: float, p: Vector2, down: bool) -> void:
	# Forelegs reach and prop, haunches sink under him, the weight goes back.
	clip = clips().lr
	clip_w = .7 * clampf(run / 4.0, 0.0, 1.0)
	clip_t = 3.50 + .45 * smoothstep(0.0, .55, t)
	_speed(0.0, dt)
	# He brakes for the rail: the horns still hurt while he runs at the man, and the hump opens when they miss.
	live = not struck and not baited and run > 2.0
	var rel: Vector2 = p - br.b
	if live and dodged < late() + .3 and rel.dot(br.hv()) < 60.0 and rel.length() < float(cfg.open.near) and absf(rel.cross(br.hv())) > 40.0:
		baited = true
		live = false
		_open_for(run / float(cfg.body.brake))
		length = t + open
	if down and run < 2.6:
		# He threw him. He trots on and clear of him and bucks.
		owed = struck
		if struck and _clear(br, p): _buck(br, true)
		else: _go(br, "prowl")
		return
	# Once the speed is off he begins to come round, unless the hump is open.
	if run < 3.0 and open <= 0.0 and not leaping and not down: _face(br, (p - br.b).angle(), float(cfg.body.turn), dt)
	else: _ease_turn(dt)
	if t >= length and open <= 0.0 and not leaping: _next(br, p)

func _next(br, p: Vector2) -> void:
	# He made him miss and did not take the hump: the bull comes again at once.
	if baited and chain < 2:
		again = maxi(again, 1)
		chain += 1
	elif baited: again = 0
	baited = false
	open = 0.0
	if BullMoves.busy(br): _go(br, "prowl")
	elif _off(br, p) > .5: _whip(br, p)
	else: _come_again(br, p)

func _come_again(br, p: Vector2) -> void:
	if br.b.distance_to(p) < float(cfg.space.hook) + 15.0 and _off(br, p) < 1.0 and rage.last != "hook": _hook(br, p)
	elif rage.full() and off_ok(br, p): _burst(br, p)
	elif again > 0:
		again -= 1
		_tell(br, false)
	else:
		if attacks > 1 and (chain > 1 or rng.randf() < float(cfg.watch.calm_chance)):
			calm = _span(cfg.watch.calm)
			paced = false
		chain = 0
		_watch(br, .05 if _pressed(br, p) else -1.0)

# ---------------------------------------------------------------- the turn

# He throws himself round: head, shoulders, spine, then the hips step after them.
func _whip(br, p: Vector2) -> void:
	open = 0.0
	turn_whole = maxf(.3, absf(angle_difference(br.h, (p - br.b).angle())))
	man_side = _side(br, p)
	_go(br, "whip", 2.0)

func _whip_tick(br, dt: float, p: Vector2, down: bool) -> void:
	var off := _off(br, p)
	clip = clips().lr if man_side > 0.0 else clips().lrm
	clip_w = .45 * smoothstep(.5, 1.3, turn_whole)
	clip_t = 1.36 + .9 * clampf(1.0 - off / turn_whole, 0.0, 1.0)
	_speed(.8 if off > .8 else 0.0, dt)
	_face(br, (_meet(br, .5) - br.b).angle(), float(cfg.body.turn), dt)
	if off < .45 or t >= length:
		if down or BullMoves.busy(br): _go(br, "prowl")
		elif rage.full(): _burst(br, p)
		else: _come_again(br, p)

# ---------------------------------------------------------------- full rage

# Full rage with the man close: no more turning and guarding.
func _burst(br, p: Vector2) -> void:
	if rage.warned(): _power(br, p)
	else: _tell(br, true)

func _power(br, _p: Vector2) -> void:
	calm = 0.0
	if rage.next_power() == "rear": _rear(br)
	else: _buck(br, false)

# Up on the hind legs over the man, a crash on both forehooves, and out of that the hardest charge he has.
func _rear(br) -> void:
	show_k = rng.randf_range(.8, 1.2)
	show_side = rage.other_side(rng)
	struck = false
	rage.did("rear")
	rage.spend("rear")
	_go(br, "rear", UP + .26 + .16 * show_k + FALL + .12)

const UP := .52
const FALL := .24
func _rear_tick(br, dt: float, p: Vector2, down: bool) -> void:
	var top := length - FALL - .12          # he starts to fall
	clip = clips().rear
	clip_w = 1.0
	clip_legs = true
	leg_k = 1.0
	if t < UP: clip_t = lerpf(.22, .92, smoothstep(0.0, 1.0, t / UP))
	elif t < top: clip_t = lerpf(.92, 1.03, (t - UP) / (top - UP))
	else: clip_t = lerpf(1.03, 1.48, pow(minf(1.0, (t - top) / FALL), 1.6))
	_speed(1.6 if t > top - .05 and t < top + FALL else 0.0, dt, 12.0)
	_face(br, (p - br.b).angle(), 1.1 if t < top else 0.0, dt)
	live = not struck and t > top + .08 and t < top + FALL + .04
	var land := top + FALL * .9
	if t >= land and t - dt < land:
		stomp.emit(1.0)
		hoof.emit(0, 1.0)
		hoof.emit(1, 1.0)
	if t >= length:
		if down or BullMoves.busy(br): _go(br, "prowl")
		elif _off(br, p) > .9: _whip(br, p)
		else:
			boost = true
			_charge_now(br)

# A chain of bucks. Each one has its own strength, twist and pace.
func _buck(br, won: bool) -> void:
	var n := rng.randi_range(2, 4)
	bucks.clear()
	for i in n:
		var k := rng.randf_range(.75, 1.05) + .12 * i
		bucks.append([rng.randf_range(.54, .66), rng.randf_range(.5, 1.7) * (1.0 if i % 2 == 0 else -1.0) * rage.side, k])
	owed = false
	buck_i = 0
	buck_t = 0.0
	struck = false
	if rage.last != "buck": rage.did("buck")      # else the chain of the hold goes on
	rage.spend("thrown" if won else "buck")
	var s := .1
	for q in bucks: s += q[0]
	_go(br, "buck", s)

const RISE := .34                # share of a buck in which the forehand goes up
func _buck_tick(br, dt: float, p: Vector2, down: bool) -> void:
	buck_t += dt
	if buck_i < bucks.size() and buck_t >= bucks[buck_i][0]:
		buck_t -= bucks[buck_i][0]
		buck_i += 1
	clip_w = 1.0
	clip_legs = true
	live = false
	if down and not _clear(br, p) and buck_i < bucks.size() and buck_t <= dt:
		_go(br, "prowl")
		return
	if buck_i >= bucks.size():
		clip = null
		clip_legs = false
		_ease_turn(dt)
		_speed(0.0, dt)
	else:
		var q: Array = bucks[buck_i]
		var u: float = buck_t / q[0]
		var was: float = u - dt / q[0]
		leg_k = q[2]
		if u < RISE:
			clip = clips().rear
			clip_t = lerpf(.38, .72, u / RISE)
		else:
			var x := (u - RISE) / (1.0 - RISE)
			clip = clips().buck
			clip_t = lerpf(.30, .80, x)
			live = not struck and x > .2 and x < .6
			if was < RISE + .1 and u >= RISE + .1:
				stomp.emit(.7 * q[2])
				hoof.emit(0, .9)
				hoof.emit(1, .9)
			if was < .96 and u >= .96:
				hoof.emit(2, .9)
				hoof.emit(3, .9)
		# He travels and turns in the leap. He lands on still hooves.
		var air := u > .10 and u < RISE - .02
		turn = move_toward(turn, q[1] * 1.7 if air else 0.0, float(cfg.body.spin) * dt)
		_speed(2.4 if air else 0.0, dt, 14.0)
	if t >= length:
		if down or BullMoves.busy(br): _go(br, "prowl")
		elif _off(br, p) > .5: _whip(br, p)
		else: _come_again(br, p)

## He threw the man off his back: the bucking goes straight on.
func threw(br) -> void:
	run = clampf(br.spd / PX, 0.0, 3.0)
	slip = 0.0
	turn = clampf(br.omega, -2.0, 2.0)
	hips = br.h
	open = 0.0
	again = 0
	chain = 0
	calm = 0.0
	last_p = Vector2.INF
	seen.clear()
	owed = true
	_go(br, "prowl")

## The man held him to the end. He is beaten: head low, heavy breath, he walks off.
func beaten(br) -> void:
	threw(br)
	rage.value = .6
	_go(br, "spent", 60.0)

func _spent_tick(br, dt: float, p: Vector2, _down: bool) -> void:
	var to: Vector2 = ROOM.get_center() + Vector2(150, 0).rotated(time * .35) - br.b
	var away: Vector2 = br.b - p
	var want: float = to.angle() if away.length() > 130.0 else br.h
	_face(br, want, .8, dt)
	_speed(1.1, dt)

# ---------------------------------------------------------------- horns and hooves at close range

func _hook(br, p: Vector2) -> void:
	man_side = _side(br, p)
	struck = false
	attacks += 1
	rage.did("hook")
	var c: Dictionary = cfg.hook
	_go(br, "hook", float(c.tell) * (float(cfg.lesson.tell) if easy else 1.0) + float(c.strike) + float(c.rest))

func _hook_tick(br, dt: float, p: Vector2, _down: bool) -> void:
	var c: Dictionary = cfg.hook
	var a: float = float(c.tell) * (float(cfg.lesson.tell) if easy else 1.0)
	var b: float = a + float(c.strike)
	clip = clips().horn_hook_right if man_side > 0.0 else clips().horn_hook_left
	clip_w = 1.0
	if t < a:
		# Coil: head down and away from him. He keeps his feet under him and squares up.
		clip_t = .32 * smoothstep(0.0, .8, t / a)
		_face(br, (p - br.b).angle(), 2.8, dt)
		_speed(.9 if br.b.distance_to(p) > 95.0 else 0.0, dt)
	elif t < b:
		clip_t = lerpf(.32, .62, (t - a) / float(c.strike))
		_face(br, (p - br.b).angle(), 1.4, dt)
		_speed(float(c.lunge), dt, float(cfg.body.start))
		live = not struck and clip_t > .37
	else:
		if live or t - dt < b:
			live = false
			hook_wait = float(c.wait)
			if not struck and dodged < 1.0 and br.b.distance_to(p) < 175.0:
				baited = true
				open = float(cfg.open.hook) * (float(cfg.lesson.open) if easy else 1.0)
		clip_t = lerpf(.62, 1.2, minf(1.0, (t - b) / float(c.rest)))
		# While the hump is open he runs the lunge out.
		run = move_toward(run, 0.0, (float(cfg.body.brake) * .55 if open > 0.0 else float(cfg.body.brake)) * dt)
		if open > 0.0: _ease_turn(dt)
		else: _face(br, (p - br.b).angle(), 2.4, dt)
	if t >= length - .2 and open <= 0.0 and not leaping: _next(br, p)

func _kick(br, p: Vector2) -> void:
	man_side = _side(br, p)
	struck = false
	attacks += 1
	kick_wait = float(cfg.kick.wait)
	rage.did("kick")
	_go(br, "kick", 1.0)

func _kick_tick(br, dt: float, p: Vector2, _down: bool) -> void:
	clip = clips().hind_kick_right if man_side > 0.0 else clips().hind_kick_left
	clip_w = 1.0
	clip_legs = true
	clip_t = t * .42 / float(cfg.kick.tell) if t < float(cfg.kick.tell) else .42 + t - float(cfg.kick.tell)
	_speed(0.0, dt)
	_ease_turn(dt)
	live = not struck and clip_t > .43 and clip_t < .60
	if t >= length: _next(br, p)

## He leapt while the hump was guarded. The bull steps away from him and brings the horns round.
func refuse(br, p: Vector2) -> void:
	if br.b.distance_to(p) > 200.0:
		fuse = minf(fuse, .15)
		return
	if act in ["launch", "charge", "hook", "kick", "prowl", "rear", "buck"] or run > 2.0 or act == "tell" and rage.full(): return
	man_side = _side(br, p)
	_go(br, "swing", float(cfg.swing.len))

func _swing_tick(br, dt: float, p: Vector2, down: bool) -> void:
	run = move_toward(run, 0.0, float(cfg.body.brake) * dt)
	slip = move_toward(slip, -man_side * float(cfg.swing.speed) if t < length * .6 and run > -.2 else 0.0, float(cfg.body.side) * dt)
	_face(br, (p - br.b).angle(), float(cfg.body.turn), dt)
	if t >= length:
		if down: _go(br, "prowl")
		elif rage.full() and off_ok(br, p): _burst(br, p)
		elif br.b.distance_to(p) < float(cfg.space.hook) + 30.0 and _off(br, p) < 1.0 and rage.last != "hook": _hook(br, p)
		else: _whip(br, p)

## Do the horns or the hoof reach him in this tick? The arena also asks for a visible touch.
func hits(br, p: Vector2) -> bool:
	if not live: return false
	var hv: Vector2 = br.hv()
	var f: float = (p - br.b).dot(hv)
	var l: float = (p - br.b).dot(Vector2(-hv.y, hv.x))
	match act:
		"launch", "charge", "brake": return f > 5.0 and f < 98.0 and absf(l) < 40.0
		"hook": return f > 15.0 and f < 108.0 and absf(l) < 62.0
		"rear": return f > 15.0 and f < 112.0 and absf(l) < 46.0
		"buck": return f < -35.0 and f > -118.0 and absf(l) < 40.0
		"kick": return f < -35.0 and f > -128.0 and l * man_side > -16.0 and absf(l) < 50.0
	return false

func hit() -> void:
	struck = true
	live = false
	open = 0.0

# ---------------------------------------------------------------- the body

# On top of clip or steps: he looks at the man first, then the shoulder and the hooves follow.
func _shape(br, dt: float, p: Vector2) -> void:
	var to := Vector3.ZERO
	var to_bend := 0.0
	var tip := 0.0
	var to_shift := 0.0
	var to_sink := Vector2.ZERO
	var to_rise := 0.0
	var to_hop := 0.0
	var to_sway := 0.0
	var firm := 9.0
	var low := .2
	var fast := 11.0
	var look := clampf(-angle_difference(br.h, (p - br.b).angle()), -1.0, 1.0)      # model space: + is his left
	var u := t / maxf(length, .01)
	match act:
		"watch", "prowl", "circle":
			to = Vector3(look * .55, .08, 0)
			to_bend = look * .12
		"show":
			firm = 12.0
			match show_id:
				"root":
					# Down on his forehand, horns in the soil. He ploughs to both sides and rips up.
					var in_it := smoothstep(.05, .32, t) * (1.0 - smoothstep(length - .22, length, t))
					var way := sin(t * 9.0 * lerpf(.85, 1.15, show_k - .4)) * show_side
					to = Vector3(.50 * way, .62 - .22 * absf(way), .34 * way) * in_it
					to_sink = Vector2(.02, .0) * in_it
					to_bend = .10 * way * in_it
					low = 1.0
					fast = 14.0
				"toss":
					var s := sin(u * TAU * 1.5)
					to = Vector3(.45 * sin(u * TAU) * show_side, .75 * maxf(0.0, s) - .65 * maxf(0.0, -s), .3 * sin(u * TAU) * show_side) * show_k
					fast = 18.0
				"sway":
					# From one foreleg to the other, his eye on the man.
					var s := sin(u * TAU) * show_side
					to = Vector3(look * .5 - .22 * s, .16 + .12 * absf(s), .12 * s)
					to_sway = .075 * s
					to_bend = -.10 * s
					firm = 6.0
				_: to = Vector3(look * .3, .25, 0)
		"tell":
			# Head down, weight back on the haunches. Low and still: the clearest sign he gives.
			to = Vector3(look * .3, .85, 0) * smoothstep(0.0, .5, u)
			tip = -.05 * smoothstep(.1, .8, u)
			to_shift = -.07 * smoothstep(.1, .8, u)
			to_sink = Vector2(.02, .07) * smoothstep(.1, .8, u)
			low = 1.0
			fast = 14.0
			var early := 1.0 - smoothstep(.45, .75, u)
			match tell_id:
				"root":
					var way := sin(t * 15.0) * show_side
					to = to + Vector3(.45 * way, .1, .3 * way) * early
					to_sink.x += .09 * smoothstep(0.0, .3, u) * early
				"toss": to = Vector3(.4 * show_side * sin(u * PI * 1.6), lerpf(.85, -.55, early * sin(minf(1.0, u * 2.0) * PI)), .3 * show_side * early)
		"spent": to = Vector3(.08 * sin(t * 1.7), .55 + .08 * sin(t * 4.2), 0)
		"rear":
			var top := length - FALL - .12
			var h := smoothstep(.05, UP, t) * (1.0 - smoothstep(top, top + FALL * .9, t))
			tip = -(.16 + .16 * show_k) * h
			to_rise = (.18 + .22 * show_k) * h
			to_shift = -.10 * h
			# He gathers low first, then the head goes up and back, and comes down with the horns.
			to = Vector3(look * .3, .55 * (1.0 - smoothstep(.1, .3, t)) - .35 * h + .7 * smoothstep(top, top + FALL, t), .12 * show_side * sin(t * 9.0) * h)
			to_sink.y = .10 * (1.0 - smoothstep(.0, .25, t)) + .14 * smoothstep(top + FALL * .8, length, t)
			to_sink.x = .16 * smoothstep(top + FALL * .8, top + FALL, t)
			low = .9
			fast = 15.0
			firm = 22.0
		"buck":
			if buck_i < bucks.size():
				var q: Array = bucks[buck_i]
				var w: float = buck_t / q[0]
				var k: float = q[2]
				var way := signf(q[1])
				if w < RISE:
					tip = -.20 * k
					to_rise = .10 * k
					to = Vector3(.3 * way, -.25, .1 * way)
				else:
					var x := (w - RISE) / (1.0 - RISE)
					tip = .30 * k * sin(PI * clampf(x * 1.35, 0.0, 1.0))
					to = Vector3(-.5 * way, .85 * sin(PI * clampf(x * 1.2, 0.0, 1.0)), -.3 * way) * k
					to_bend = .16 * way * k
				to_hop = .13 * k * maxf(0.0, sin(PI * clampf((w - .2) / .36, 0.0, 1.0)))
			fast = 18.0
			firm = 24.0
			low = .7
		"launch", "charge":
			to.y = .42 if br.b.distance_to(p) > 110.0 else .62
			low = .8
			if act == "launch":
				# The hind legs drive: low behind, chest up and forward.
				var drive := 1.0 - smoothstep(.15, .55, t)
				tip = -.06 * drive
				to_sink = Vector2(0, .06) * drive
				to_shift = .05 * drive
		"brake":
			to = Vector3(0, .35 * (1.0 - u), 0)
			var stop := clampf(run / 4.0, 0.0, 1.0)
			to_shift = -.15 * stop
			to_sink = Vector2(.0, .17) * stop
			tip = -.04 * stop
		"whip":
			to = Vector3(look * 1.1, .3, -look * .2)
			to_bend = look * .24
			fast = 16.0
		"hook":
			to.y = .45 * (1.0 - smoothstep(.25, .5, u)) - .2 * smoothstep(.3, .5, u) * (1.0 - smoothstep(.6, .9, u))
			fast = 16.0
		"kick": to = Vector3(look * .5, .2, 0)
		"swing":
			to = Vector3(look * 1.0, .45, 0)
			to_bend = look * .2
	if act in ["watch", "tell", "prowl"] and run < .5:
		# He is never a statue: his weight goes from leg to leg, faster with his rage.
		beat += dt * lerpf(4.2, 7.0, rage.value)
		to_sway += .055 * sin(beat)
		to.z += .05 * sin(beat)
		to.x += .07 * sin(beat * .5)
	neck = neck.lerp(to, 1.0 - exp(-dt * fast))
	bend = lerpf(bend, to_bend, 1.0 - exp(-dt * 9.0))
	pitch = lerpf(pitch, tip, 1.0 - exp(-dt * 16.0))
	threat = move_toward(threat, low, dt * 4.0)
	shift = lerpf(shift, to_shift, 1.0 - exp(-dt * firm))
	sink = sink.lerp(to_sink, 1.0 - exp(-dt * firm))
	sway = lerpf(sway, to_sway, 1.0 - exp(-dt * firm))
	rise = lerpf(rise, to_rise, 1.0 - exp(-dt * firm))
	hop = lerpf(hop, to_hop, 1.0 - exp(-dt * 40.0))

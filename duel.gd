class_name Duel
extends RefCounted
## The bull before the catch. It guards its space: it keeps its horns on the man, warns, charges, brakes, turns and
## comes again. The hump is open only for a moment after a charge or a hook that he made it miss.
## bull_brain.gd hands over the bull in every state except the gate, the hold and the run for the exit.
## Clips and paths are played by HoldPose, travel on the ground by BullRig (arena.gd drive_duel). Numbers: data/duel.json.

signal hoof(leg: int, force: float)          # 0..3 = fN fF hN hF
signal stomp(power: float)
signal dirt(kind: String)                    # paw, root

const PX := 50.0
const ROOM := Rect2(85, 48, 755, 394)
## The state names that the rest of the game reads from the brain.
const TAG := {"watch": "stalk", "show": "display", "tell": "windup", "launch": "charge", "charge": "charge", "brake": "recover",
	"whip": "pivot", "hook": "hook", "kick": "kick", "swing": "evade", "prowl": "stalk"}
const LEAVE := ["emerge", "brake", "carry", "escape", "calm", "loom"]      # states that the brain keeps
const SHOWS := {"paw": 1.0, "paw_m": 1.0, "root": 1.25, "stomp": .75, "stomp_r": .75, "toss": .85}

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
var show_id := ""
var last_show := ""
var man_side := 1.0
var flank_t := 0.0
var hook_wait := 0.0
var kick_wait := 0.0
var ct_end := 0.0                # whip: clip time where the turn is complete

# What the arena draws
var clip: Animation
var clip_t := 0.0
var cut := false
var neck := Vector3.ZERO
var bend := 0.0
var pitch := 0.0
var threat := 0.0
var vel := Vector2.ZERO          # m/s over the ground
var turn := 0.0                  # rad/s, + = rising heading
var acc := Vector2.ZERO

var run := 0.0                   # m/s forward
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
	var brake: float = cfg.charge.brake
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
	seen.clear()
	last_p = Vector2.INF

func is_open() -> bool:
	return open > 0.0 and act in ["brake", "hook"]

func _go(br, id: String, seconds := 0.0) -> void:
	act = id
	t = 0.0
	length = seconds
	live = false
	clip = null
	cut = true
	br.st = TAG[id]
	br.t = seconds
	br.note("duel_" + id)
	log.append([time, id])

func _span(key: Array) -> float:
	return rng.randf_range(key[0], key[1])

# ---------------------------------------------------------------- one tick

func tick(br, dt: float, p: Vector2, down: bool) -> void:
	time += dt
	cut = false
	if not on(br):
		# Taken over from the gate or from a throw.
		run = br.spd / PX
		slip = 0.0
		turn = 0.0
		open = 0.0
		again = 0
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
	call("_" + act + "_tick", br, dt, p, down)
	_travel(br, dt)
	acc = acc.lerp((vel - before) / dt, 1.0 - exp(-dt * 30.0))
	br.acc_now = acc.dot(br.hv()) * PX
	br.gore_open = live
	_shape(br, dt, p)

func _travel(br, dt: float) -> void:
	br.h = BullBrain.wrap_a(br.h + turn * dt)
	var fwd: Vector2 = br.hv()
	vel = fwd * run + Vector2(-fwd.y, fwd.x) * slip
	br.b += vel * PX * dt
	var inside: Vector2 = br.b.clamp(ROOM.position, ROOM.end)
	if inside != br.b:
		run *= .8
		slip = 0.0
		br.b = inside
	br.spd = run * PX
	br.omega = turn
	br._faced = true

# Real steps: the turn builds up and dies down, BullRig places the hooves from it.
func _face(br, to: float, rate: float, dt: float, snap := 28.0) -> float:
	var d: float = angle_difference(br.h, to)
	turn = move_toward(turn, clampf(d * 7.0, -rate, rate), snap * dt)
	return absf(d)

func _speed(to: float, up: float, brake: float, dt: float) -> void:
	run = move_toward(run, to, (up if to > run else brake) * dt)
	slip = move_toward(slip, 0.0, 12.0 * dt)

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
	last_show = show_id
	show_id = ""
	fuse = seconds if seconds >= 0.0 else _span(cfg.watch.fuse) * lerpf(1.25, .75, br.ai.aggression())

# Nobody stands beside or behind him, or walks up to his face. True when he acts on it.
func _guard(br, dt: float, p: Vector2) -> bool:
	var d: float = br.b.distance_to(p)
	var off := _off(br, p)
	if d < float(cfg.space.guard) and off > .95:
		flank_t += dt
		if flank_t < float(cfg.space.notice): return false
		flank_t = 0.0
		var lat: float = absf((p - br.b).cross(br.hv()))
		if off > 2.2 and lat < 48.0 and kick_wait <= 0.0 and run < 1.5: _kick(br, p)
		else: _whip(br, p)
		return true
	flank_t = 0.0
	if d < float(cfg.space.hook) and off <= .95 and hook_wait <= 0.0:
		_hook(br, p)
		return true
	return false

func _watch_tick(br, dt: float, p: Vector2, down: bool) -> void:
	if down or BullMoves.busy(br):
		_go(br, "prowl")
		return
	if br.let_be != "":
		var what: String = br.let_be
		br.let_be = ""
		if what == "escape": br.begin_escape()
		else: BullMoves.rider_down(br, 2.4)      # he makes his point, walks off and gives him room
		return
	if _guard(br, dt, p): return
	var d: float = br.b.distance_to(p)
	var way: Vector2 = (p - br.b).normalized()
	var fleeing: bool = man_v.dot(way) > 120.0
	fuse -= dt * (1.0 + (float(cfg.watch.provoke) if man_v.length() < 25.0 or fleeing else 0.0))
	if d < float(cfg.space.close): fuse = minf(fuse, .12)
	var off := _face(br, (p + man_v * .12 - br.b).angle(), float(cfg.watch.turn), dt)
	_speed(float(cfg.watch.stalk_speed) if d > float(cfg.watch.stalk) and off < .8 else 0.0, 4.0, 9.0, dt)
	if fuse <= 0.0 and off < .5:
		_tell(br, true)
	elif show_id == "" and d > float(cfg.watch.show) and off < .3 and absf(turn) < .8 and run < .3 and t > .12:
		var ids := SHOWS.keys().filter(func(k): return k != last_show)
		show_id = ids[rng.randi_range(0, ids.size() - 1)]
		_go(br, "show", SHOWS[show_id])

func _show_tick(br, dt: float, p: Vector2, down: bool) -> void:
	_speed(0.0, 4.0, 9.0, dt)
	turn = move_toward(turn, 0.0, 20.0 * dt)
	var ids := {"paw": "pawing", "paw_m": "pawing_m", "root": "rooting", "stomp": "stomp", "stomp_r": "stomp_right"}
	if ids.has(show_id):
		clip = clips()[ids[show_id]]
		match show_id:
			"root":
				# The clip folds the head too far under him, so he stays in its first part and the neck ploughs.
				clip_t = .175 * smoothstep(0.0, .25, t) * (1.0 - smoothstep(length - .25, length, t))
				if fmod(t, .2) < dt and t > .2 and t < length - .2: dirt.emit("root")
			"paw", "paw_m":
				clip_t = minf(t, clip.length)
				for beat in [.36, .63]:
					if t >= beat and t - dt < beat: dirt.emit(show_id)
			_:
				clip_t = minf(.15 + t * 1.12, clip.length)
				if t >= .33 and t - dt < .33: stomp.emit(.7)
	if down or br.b.distance_to(p) < float(cfg.space.close) or _off(br, p) > .8:
		_watch(br, .1)
		show_id = "off"
	elif t >= length:
		var id := show_id
		_watch(br, 0.0)
		show_id = id

# While the man lies on the sand: he goes clear, turns, and threatens. He never attacks a fallen man.
func _prowl_tick(br, dt: float, p: Vector2, down: bool) -> void:
	var d: float = br.b.distance_to(p)
	var off := _off(br, p)
	if d < 200.0:
		var out: Vector2 = br.b + (br.b - p).normalized() * 120.0
		if not ROOM.grow(-20).has_point(out): out = br.b + (ROOM.get_center() - br.b).normalized() * 120.0
		if (out - p).length() < d: out = br.b + (out - br.b).rotated(.9)
		_face(br, (out - br.b).angle(), 3.2, dt)
		_speed(2.4, 6.0, 9.0, dt)
	else:
		_face(br, (p - br.b).angle(), 3.2, dt)
		_speed(0.0 if off < 1.2 else 1.0, 5.0, 8.0, dt)
	# He gives a man who gets up room and time before he comes again.
	if not down and not BullMoves.busy(br) and (d > 190.0 or t > 5.0): _watch(br, .8)

# ---------------------------------------------------------------- the charge

func _tell(br, fresh: bool) -> void:
	if fresh: again = rng.randi_range(int(cfg.charge.again[0]), int(cfg.charge.again[1])) if attacks > 1 else 0
	var s: float = cfg.charge.tell if fresh else cfg.charge.next
	if attacks < 2: s *= float(cfg.charge.first)
	if easy: s *= float(cfg.lesson.tell)
	_go(br, "tell", s)

func _tell_tick(br, dt: float, p: Vector2, down: bool) -> void:
	if down:
		_go(br, "prowl")
		return
	_speed(0.0, 4.0, 12.0, dt)
	_face(br, (p - br.b).angle(), 3.4 if t < length * .75 else 1.2, dt)
	if t < length * .5 and _guard(br, dt, p): return
	if t >= length:
		if _off(br, p) > .9: _whip(br, p)
		else:
			attacks += 1
			br.charges += 1
			struck = false
			baited = false
			_go(br, "launch", .66)
			clip_t = .30
			br.events.append("dust_burst")

func _pace(br) -> float:
	return float(cfg.charge.speed) / 5.75 * br.speed_mult * (float(cfg.lesson.speed) if easy else 1.0)

func _aim(br, dt: float, _p: Vector2) -> void:
	var d: float = br.b.distance_to(man)
	var rate: float = cfg.charge.steer if d > float(cfg.charge.commit) else cfg.charge.late_steer
	_face(br, (man - br.b).angle(), rate, dt, 14.0)

# Standing to full speed on the hind legs. Clip and path belong together, so the hooves hold the sand.
func _launch_tick(br, dt: float, p: Vector2, _down: bool) -> void:
	var k := _pace(br)
	clip = clips().lr
	# The clip starts slower and winds up, so standing to full speed takes half a second and the hooves still match the ground.
	var rate := lerpf(.42, k, smoothstep(0.0, .46, t))
	_plants(clip_t, clip_t + dt * rate)
	clip_t += dt * rate
	run = maxf(run, _path(clip_t, dt * rate).x * rate)
	slip = 0.0
	_aim(br, dt, p)
	live = t > .12 and not struck
	if not _passed(br, p) and t >= length: _go(br, "charge", 1.6)

func _charge_tick(br, dt: float, p: Vector2, _down: bool) -> void:
	var top: float = float(cfg.charge.speed) * br.speed_mult * (float(cfg.lesson.speed) if easy else 1.0)
	_speed(top, 16.0, 10.0, dt)
	_aim(br, dt, p)
	live = not struck
	if not _passed(br, p) and t >= length: _brake(br, false)

# He is past the man, or the rail comes too near.
func _passed(br, p: Vector2) -> bool:
	var rel: Vector2 = p - br.b
	var hv: Vector2 = br.hv()
	if rel.dot(hv) < 12.0:
		_brake(br, absf(rel.cross(hv)) < float(cfg.open.near))
		return true
	var stop := run * run / (2.0 * float(cfg.charge.brake))
	if _rail(br.b, hv) < stop + .05 and rel.dot(hv) > 95.0 or _rail(br.b, hv) < .12:
		_brake(br, rel.length() < float(cfg.open.near) and rel.dot(hv) < 40.0)
		return true
	return false

func _brake(br, was_baited: bool) -> void:
	# The hump opens only when he made the bull miss: a dodge from the line of the charge.
	baited = was_baited and not struck and dodged < late()
	if baited: open = float(cfg.open.charge) * (float(cfg.lesson.open) if easy else 1.0)
	_go(br, "brake", maxf(open, run / float(cfg.charge.brake) + .12))
	br.events.append("skid")

func _brake_tick(br, dt: float, p: Vector2, _down: bool) -> void:
	# Every hoof out in front, haunches down. He slides, sinks and gathers himself.
	clip = clips().lr
	clip_t = 3.50 + .45 * smoothstep(0.0, .55, t) + .5 * smoothstep(.6, 1.1, t)
	_speed(0.0, 1.0, float(cfg.charge.brake), dt)
	# He brakes for the rail: the horns still hurt while he slides at the man, and the hump opens when they miss.
	live = not struck and not baited and run > 2.0
	var rel: Vector2 = p - br.b
	if live and dodged < late() + .3 and rel.dot(br.hv()) < 60.0 and rel.length() < float(cfg.open.near) and absf(rel.cross(br.hv())) > 40.0:
		baited = true
		live = false
		open = float(cfg.open.charge) * (float(cfg.lesson.open) if easy else 1.0)
		length = t + open
	turn = move_toward(turn, 0.0, 20.0 * dt)
	for beat in [.05, .2, .36]:
		if t >= beat and t - dt < beat and run > 1.5:
			hoof.emit(0, 1.0)
			hoof.emit(1, 1.0)
			if beat < .1: stomp.emit(.45)
	if t >= length and not leaping: _next(br, p)

func _next(br, p: Vector2) -> void:
	open = 0.0
	if BullMoves.busy(br): _go(br, "prowl")
	elif _off(br, p) > .5: _whip(br, p)
	elif again > 0:
		again -= 1
		_tell(br, false)
	else: _watch(br)

# ---------------------------------------------------------------- the turn

# He throws himself round. A wide turn uses the reversal from the footage when there is room for its path.
func _whip(br, p: Vector2) -> void:
	open = 0.0
	var want: float = angle_difference(br.h, (p - br.b).angle())
	_go(br, "whip", .9)
	ct_end = 0.0
	if absf(want) > 1.3 and br.b.distance_to(p) > 150.0:
		var root: PackedVector3Array = Struggle.clips().root
		var at: Vector2 = br.b
		var h: float = br.h
		var c := 1.36
		while c < 2.3 and absf(root[int(c * 60)].z - root[82].z) < absf(want) - .15:
			var s := _path(c, 1.0 / 60.0)
			var m := signf(want)
			h += s.z * m / 60.0
			at += (Vector2(cos(h), sin(h)) * s.x + Vector2(sin(h), -cos(h)) * s.y * m) * PX / 60.0
			c += 1.0 / 60.0
		if ROOM.grow(-8).has_point(at) and at.distance_to(p) > 130.0:
			ct_end = c
			man_side = signf(want)
			length = c - 1.36

func _whip_tick(br, dt: float, p: Vector2, down: bool) -> void:
	var off := _off(br, p)
	if ct_end > 0.0:
		clip = clips().lr if man_side > 0.0 else clips().lrm
		clip_t = 1.36 + t
		_plants(clip_t - dt, clip_t)
		var s := _path(clip_t, dt)
		run = lerpf(run, s.x, minf(1.0, dt * 25.0))
		slip = lerpf(slip, -s.y * man_side, minf(1.0, dt * 25.0))
		turn = lerpf(turn, s.z * man_side, minf(1.0, dt * 30.0))
	else:
		_speed(.7 if off > 1.0 else 0.0, 6.0, 12.0, dt)
		_face(br, (p - br.b).angle(), 5.6, dt, 46.0)
	if (ct_end > 0.0 and t >= length) or (ct_end <= 0.0 and (off < .4 or t > 1.1)):
		if down or BullMoves.busy(br): _go(br, "prowl")
		elif br.b.distance_to(p) < float(cfg.space.hook) + 15.0 and off < 1.0: _hook(br, p)
		elif again > 0:
			again -= 1
			_tell(br, false)
		else: _watch(br, -1.0 if br.b.distance_to(p) > float(cfg.space.close) else .1)

# ---------------------------------------------------------------- horns and hooves at close range

func _hook(br, p: Vector2) -> void:
	man_side = _side(br, p)
	struck = false
	attacks += 1
	var c: Dictionary = cfg.hook
	_go(br, "hook", float(c.tell) * (float(cfg.lesson.tell) if easy else 1.0) + float(c.strike) + float(c.rest))

func _hook_tick(br, dt: float, p: Vector2, _down: bool) -> void:
	var c: Dictionary = cfg.hook
	var a: float = float(c.tell) * (float(cfg.lesson.tell) if easy else 1.0)
	var b: float = a + float(c.strike)
	clip = clips().horn_hook_right if man_side > 0.0 else clips().horn_hook_left
	if t < a:
		# Coil: head down and away from him.
		clip_t = .32 * smoothstep(0.0, .8, t / a)
		_face(br, (p - br.b).angle(), 3.0, dt)
		_speed(0.0, 4.0, 10.0, dt)
	elif t < b:
		clip_t = lerpf(.32, .62, (t - a) / float(c.strike))
		_face(br, (p - br.b).angle(), 1.2, dt)
		_speed(float(c.lunge), 26.0, 10.0, dt)
		live = not struck and clip_t > .37
	else:
		if live or t - dt < b:
			live = false
			hook_wait = float(c.wait) + float(c.rest)
			if not struck and dodged < 1.0 and br.b.distance_to(p) < 175.0: open = float(cfg.open.hook) * (float(cfg.lesson.open) if easy else 1.0)
		clip_t = lerpf(.62, 1.2, minf(1.0, (t - b) / float(c.rest)))
		_speed(0.0, 4.0, 12.0, dt)
		turn = move_toward(turn, 0.0, 24.0 * dt)
	if t >= length and open <= 0.0 and not leaping: _next(br, p)

func _kick(br, p: Vector2) -> void:
	man_side = _side(br, p)
	struck = false
	attacks += 1
	kick_wait = float(cfg.kick.wait)
	_go(br, "kick", .8)

func _kick_tick(br, dt: float, p: Vector2, _down: bool) -> void:
	clip = clips().hind_kick_right if man_side > 0.0 else clips().hind_kick_left
	clip_t = t * .42 / float(cfg.kick.tell) if t < float(cfg.kick.tell) else .42 + t - float(cfg.kick.tell)
	_speed(0.0, 4.0, 10.0, dt)
	turn = move_toward(turn, 0.0, 24.0 * dt)
	live = not struck and clip_t > .43 and clip_t < .60
	if t >= length: _next(br, p)

## He leapt while the hump was guarded. The bull steps away from him and brings the horns round.
func refuse(br, p: Vector2) -> void:
	if br.b.distance_to(p) > 200.0:
		fuse = minf(fuse, .15)
		return
	if act in ["launch", "charge", "hook", "kick", "prowl"]: return
	man_side = _side(br, p)
	_go(br, "swing", float(cfg.swing.len))

func _swing_tick(br, dt: float, p: Vector2, down: bool) -> void:
	var u := t / length
	run = move_toward(run, 0.0, 12.0 * dt)
	slip = -man_side * float(cfg.swing.speed) * sin(PI * clampf(u * 1.05, 0.0, 1.0))
	_face(br, (p - br.b).angle(), 4.6, dt, 40.0)
	if t >= length:
		slip = 0.0
		if down: _go(br, "prowl")
		elif br.b.distance_to(p) < float(cfg.space.hook) + 30.0 and _off(br, p) < 1.0: _hook(br, p)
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
		"kick": return f < -35.0 and f > -128.0 and l * man_side > -16.0 and absf(l) < 50.0
	return false

func hit() -> void:
	struck = true
	live = false
	open = 0.0

# ---------------------------------------------------------------- the body

func _path(at: float, step: float) -> Vector3:
	var root: PackedVector3Array = Struggle.clips().root
	var a := Struggle._root(root, at)
	var b := Struggle._root(root, at + step)
	var d := Vector2(b.x - a.x, b.y - a.y) * Struggle.SIZE / step
	return Vector3(d.x * sin(a.z) + d.y * cos(a.z), d.x * cos(a.z) - d.y * sin(a.z), -(b.z - a.z) / step)

func _plants(from: float, to: float) -> void:
	for i in 4:
		for span in Struggle.clips().plants[Struggle.LEGS[i]]:
			if span[0] > from and span[0] <= to: hoof.emit(i, 1.0 if i > 1 else .6)

# On top of clip or steps: he looks at the man first, then the shoulder and the hooves follow.
func _shape(br, dt: float, p: Vector2) -> void:
	var to := Vector3.ZERO
	var to_bend := 0.0
	var tip := 0.0
	var low := .2
	var fast := 11.0
	var look := clampf(-angle_difference(br.h, (p - br.b).angle()), -1.0, 1.0)      # model space: + is his left
	var u := t / maxf(length, .01)
	match act:
		"watch", "prowl":
			to = Vector3(look * .55, .08, 0)
			to_bend = look * .12
		"show":
			match show_id:
				"root": to = Vector3(.55 * sin(t * 13.0), -.10, .2 * sin(t * 13.0)) * smoothstep(.15, .3, t) * (1.0 - smoothstep(length - .3, length, t))
				"toss":
					var s := sin(u * TAU * 1.5)
					to = Vector3(.45 * sin(u * TAU), .75 * maxf(0.0, s) - .65 * maxf(0.0, -s), .3 * sin(u * TAU))
					fast = 18.0
				_: to = Vector3(look * .3, .1, 0)
		"tell":
			# Head down, weight back on the haunches. Low and still: the clearest sign he gives.
			to = Vector3(look * .3, .85, 0) * smoothstep(0.0, .5, u)
			tip = -.075 * smoothstep(.1, .8, u)
			low = 1.0
			fast = 14.0
		"launch", "charge":
			to.y = .42 if br.b.distance_to(p) > 110.0 else .62
			low = .8
		"brake":
			to = Vector3(0, .35 * (1.0 - u), 0)
			tip = .07 * sin(PI * minf(1.0, t / .6))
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
	neck = neck.lerp(to, 1.0 - exp(-dt * fast))
	bend = lerpf(bend, to_bend, 1.0 - exp(-dt * 9.0))
	pitch = lerpf(pitch, tip, 1.0 - exp(-dt * 16.0))
	threat = move_toward(threat, low, dt * 4.0)

class_name Struggle
extends RefCounted
## The hold as a physical fight. Three parts, one clock (the arena's 120 Hz tick):
##   1 the bull   tell, violent move, calm. Moves really travel. Clip moves follow the authored root path, so the hooves stay planted.
##   2 the man    five masses (two shoulders, hips, two feet). His own muscles hold them chest to hump. The better his
##                balance, the harder he pulls. The bull's motion, gravity, the sand and the flank work against him.
##   3 the grip   one rule: the bull explodes, hold Space. It eases, release. The clamp keeps his balance and his grip in the
##                violent part and burns his arms. He leans with the bull by himself.
## Ground positions of the bull are arena px (50 px = 1 m), everything else is metres. All numbers: data/struggle.json.

signal hoof(leg: int, force: float)          # 0..3 = fN fF hN hF. force 0..1
signal slam(speed: float)                    # his body hits the flank or the end of his arms, m/s
signal stomp(power: float)                   # the bull lands or stops hard

const PX := 50.0
const SIZE := 1.49                           # rig metres to arena metres
const HIND := .85                            # m from his middle back to the hind hooves
const LEGS := ["fN", "fF", "hN", "hF"]
var ROOM := Rect2(100, 62, 700, 366)         # px the bull keeps to while held
var open_side := false:                      # in a bout he may drag the man out over the line
	set(on):
		open_side = on
		ROOM.size.x = 850.0 if on else 700.0
const NAMES := {"burst": "stop", "whip": "twist", "spin": "spin", "buck": "buck", "hook": "hook", "scoop": "scoop", "rear": "rear", "trot": ""}

static var _clips := {}
static func clips() -> Dictionary:
	if _clips.is_empty():
		var fresh: Node = load("res://bull/kangayam_bull_fresh.glb").instantiate()
		var ap: AnimationPlayer = fresh.get_node("AnimationPlayer")
		_clips = {"lr": load("res://bull/launch_reversal.res"), "lrm": load("res://bull/launch_reversal_m.res"),
			"buck": ap.get_animation("buck").duplicate(), "rear": ap.get_animation("rear").duplicate()}
		fresh.free()
		_clips.root = _clips.lr.get_meta("root")
		_clips.plants = _clips.lr.get_meta("plants")
	return _clips

var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/struggle.json"))
var rng := RandomNumberGenerator.new()
var side := 1.0                  # +1: he hangs on the side of a rising heading
var time := 0.0
var log := []                    # moves of this hold, for tests

# --- 1. the bull ------------------------------------------------------------------------

var rage := Rage.new()           # hidden, shared with the duel. Full: a rear or a chain of bucks
var powers := 0                  # power moves in this hold: each one is stronger
var move := ""                   # burst, whip, spin, hook, scoop, trot; at full rage buck, rear
var queue := []                  # segments of the present move
var seg := {}
var seg_t := 0.0
var left := 0                    # moves left in this chain
var vel := Vector2.ZERO          # m/s, ground
var turn := 0.0                  # rad/s, + = rising heading
var acc := Vector2.ZERO          # m/s2, smoothed, for BullRig
var from_v := Vector2.ZERO
var from_w := 0.0
var ease := 1.0
var lift := 0.0                  # m, all hooves off the sand
var pitch := 0.0                 # rad, + nose down
var neck := Vector3.ZERO
var bend := 0.0
var cut := false                 # the source of the pose changed in this tick
var horns := false               # they can hurt now
var jumps := 0                   # buck chains finished

# --- the rhythm and the one rule
var phase := "calm"              # tell, move, calm
var way := Vector2.ZERO          # world direction he leans to. Fixed from the tell to the end of the move
var tell_t := 0.0                # s left of the tell
var aim_h := 0.0                 # the heading he lines up on: screen left, right, up or down
var tired := 0.0                 # 0 fresh, 1 worn down. Each move the man rides well adds to it
var ridden := 0                  # moves ridden well
var moves := 0
var lesson := 0                  # 0 none, 1 to 3: the first holds, against a slower bull
var well := 0.0                  # s of the present move with good balance

func pace() -> float:
	return (1.0 - float(cfg.bull.tire_speed) * tired) * (float(cfg.bull.lesson_speed) if lesson > 0 else 1.0)

func begin(heading_side: float, speed: Vector2, seed_v := -1) -> void:
	side = heading_side
	if seed_v >= 0: rng.seed = seed_v
	else: rng.randomize()
	time = 0.0
	log.clear()
	queue.clear()
	seg = {}
	move = ""
	vel = speed
	turn = 0.0
	left = 0
	jumps = 0
	phase = "calm"
	way = Vector2.ZERO
	tired = 0.0
	ridden = 0
	moves = 0
	balance = float(cfg.balance.start)
	lazy = 0.0
	aim_h = INF
	last_move = ""
	powers = 0
	rage.value = clampf(rage.value, rage.cfg.hold_start[0], rage.cfg.hold_start[1])      # one ordinary move, then the first power move
	grip = 1.0
	arms = 1.0
	spent = false
	clamp_w = 0.0
	load_g = 1.0
	free = false
	settled = false
	fresh_body = true
	slack = 0.0
	last_t = 0.0
	shift = Vector3.ZERO
	lean = Vector3.ZERO
	need = Vector3.UP * 9.8
	_bot.clear()

# A segment: clip ("" = BullRig walks it), a..b clip time, k rate, or len seconds. Gait segments steer by speed and turn.
func _clip(id: String, a: float, b: float, k: float, more := {}) -> Dictionary:
	var s := {"clip": id, "a": a, "k": k, "len": (b - a) / k}
	s.merge(more)
	return s

func _build(id: String, dir: float) -> Array:
	var k := pace() * (1.0 + rng.randf_range(-.05, .07))
	match id:
		"burst":
			# Hind drive, bounding strides, then every hoof out in front.
			var far: float = [.80, .98, 1.22][rng.randi_range(0, 2)]
			return [_clip("lr", .30 if vel.length() < 1.6 else .50, far, k * 1.12), _clip("lr", 3.50, 3.95, k * 1.15, {"stop": true})]
		"whip":
			# The hindquarters swing round the planted forehand: 95 to 170 degrees.
			var big := rng.randf() < .6
			var id2 := "lr" if dir > 0.0 else "lrm"
			var out := [_clip(id2, 1.36, 1.98 if big else 1.76, k * .92, {"whip": true})]
			if big: out.append(_clip(id2, 1.98, 2.32, k))
			return out
		"spin":
			return [{"clip": "", "len": rng.randf_range(.9, 1.1) / k, "spin": dir, "k": k, "ph": rng.randf() * TAU}]
		"hook":
			return [{"clip": "", "len": .74 / k, "hook": dir, "k": k}]
		"scoop":
			return [{"clip": "", "len": .34 / k, "back": dir, "k": k}, _clip("rear", .36, .74, k * 1.05, {"heave": dir}), {"clip": "", "len": .2, "trot": 2.6}]
		"buck":
			var out := []
			var f := force()
			var n := 2 if f < 1.05 else rng.randi_range(2, 3)
			for i in n:
				var kk := k * rng.randf_range(.92, 1.12)
				var p := f * rng.randf_range(.85, 1.1)
				out.append(_clip("rear", .38, .66, kk * 1.45, {"rise": p, "yaw": rng.randf_range(-.9, .9)}))
				out.append(_clip("buck", .34, .92, kk * 1.45, {"kick": p, "yaw": rng.randf_range(-1.5, 1.5)}))
			return out
		"rear":
			# Up on the hind legs with the man on him, and down with all his weight.
			var p := force() * rng.randf_range(.9, 1.1)
			var yaw := rng.randf_range(-.7, .7)
			return [_clip("rear", .30, .98, k * 1.35, {"tower": p, "yaw": yaw}), _clip("rear", .98, 1.44, k * 1.75, {"crash": p, "yaw": yaw}), {"clip": "", "len": .2, "trot": 2.2}]
	return [{"clip": "", "len": .4, "trot": 2.4}]

# Strength of a power move, about 0.8 to 1.4.
func force() -> float:
	var c: Dictionary = rage.cfg.hold_power
	return minf(float(c.most), float(c.first) + float(c.more) * powers) * (.85 if lesson > 0 else 1.0)

# Speed over the ground (forward, left) and turn that a segment asks for at time t of it.
func _drive(s: Dictionary, t: float, dt: float, at: Vector2, h: float) -> Vector3:
	var u := clampf(t / s.len, 0.0, 1.0)
	if s.clip in ["lr", "lrm"]:
		var root: PackedVector3Array = clips().root
		var a := _root(root, s.a + t * s.k)
		var b := _root(root, s.a + (t + dt) * s.k)
		var d := Vector2(b.x - a.x, b.y - a.y) * SIZE / dt
		var fwd := d.x * sin(a.z) + d.y * cos(a.z)
		var lat := d.x * cos(a.z) - d.y * sin(a.z)
		var w := -(b.z - a.z) / dt
		return Vector3(fwd, lat, w) if s.clip == "lr" else Vector3(fwd, -lat, -w)
	if s.has("rise"): return Vector3(1.5 + 1.3 * u, 0, s.yaw)
	if s.has("kick"): return Vector3(2.8 * (1.0 - smoothstep(.12, .42, u)) + .5, 0, s.yaw * (1.0 - u))
	if s.has("tower"): return Vector3(0, -HIND * s.yaw * u, s.yaw * u)      # he turns about the hind hooves
	if s.has("crash"): return Vector3(2.0 * sin(PI * minf(1.0, u * 1.2)), 0, s.yaw * (1.0 - u))
	if s.has("heave"): return Vector3(2.4 * sin(PI * u), 0, s.heave * 1.2)
	if s.has("spin"):
		# It surges and stalls. It steps round a small circle, it does not turn on the spot.
		var w: float = s.spin * (3.9 + 1.8 * sin(t * 6.3 + s.ph)) * s.k * smoothstep(0.0, .16, t)
		return Vector3(2.1 + .7 * sin(t * 5.0), 0, w)
	if s.has("hook"): return Vector3(1.9 - .9 * u, 0, s.hook * 2.3 * sin(PI * clampf((u - .15) / .7, 0, 1)))
	if s.has("back"): return Vector3(-2.1 * sin(PI * minf(1.0, u * 1.25)), 0, s.back * .9)
	# Trot: between moves he pulls for the open part of the ring.
	# He lines up on a screen direction, so that the next push is a clear left, right, up or down.
	# Close to the rail he comes round faster, so that he never stalls against it.
	var tight := 3.6 if not ROOM.has_point(at + Vector2(cos(h), sin(h)) * 70.0) else 2.0
	var walk: float = s.trot if not s.has("tell") or Rect2(90, BullBrain.Y_MIN, 755, BullBrain.Y_MAX - BullBrain.Y_MIN).grow(-3).has_point(at + Vector2(cos(h), sin(h)) * 6.0) else -1.1      # at the rail he gathers backwards
	return Vector3(walk, 0, clampf(wrapf(aim_h - h, -PI, PI) * 4.0, -tight, tight))

# The next line: one of the four screen directions, with room ahead, not far from where he looks now.
func _aim(b: Vector2, h: float) -> float:
	var best := 0.0
	var top := -INF
	for i in 4:
		var d := Vector2.RIGHT.rotated(i * PI / 2)
		var room := maxf(0.0, ((d * 260.0 + b).clamp(ROOM.position, ROOM.end) - b).dot(d)) / 260.0
		var score := room * 2.5 + .8 * cos(i * PI / 2 - h) + rng.randf() * .4
		if score > top:
			top = score
			best = i * PI / 2
	return best

# The way the bull goes in this move, as the player sees it.
func _way(id: String, dir: float, h: float) -> Vector2:
	var ahead := Vector2(cos(h), sin(h))
	var beside := Vector2(-sin(h), cos(h)) * dir
	if id in ["whip", "spin"]: return beside
	if id in ["hook", "scoop"]: return (beside + ahead * .35).normalized()
	return ahead

static func _root(root: PackedVector3Array, t: float) -> Vector3:
	var x := clampf(t * 60.0, 0.0, root.size() - 1.001)
	return root[int(x)].lerp(root[int(x) + 1], x - int(x))

# Would this move leave the ring? Returns the worst overshoot in px.
func _overshoot(segs: Array, b: Vector2, h: float) -> float:
	var worst := 0.0
	var v := vel
	for s in segs:
		var t := 0.0
		while t < s.len:
			var d := _drive(s, t, 1.0 / 30.0, b, h)
			var want := Vector2(cos(h), sin(h)) * d.x + Vector2(sin(h), -cos(h)) * d.y
			v = v.lerp(want, .45)
			h += d.z / 30.0
			b += v * PX / 30.0
			t += 1.0 / 30.0
			var nose := b + Vector2(cos(h), sin(h)) * 30.0
			for q in [b, nose]:
				worst = maxf(worst, maxf(maxf(ROOM.position.x - q.x, q.x - ROOM.end.x), maxf(ROOM.position.y - q.y, q.y - ROOM.end.y)))
	return worst

func _choose(b: Vector2, h: float) -> void:
	if left <= 0 and time > .05:
		# The calm part, on the move. He recovers here and the bull lines up again. A tired bull needs longer.
		left = 1
		if moves >= int(cfg.bull.chain_from) and lesson == 0 and rng.randf() < float(cfg.bull.chain) * (1.0 - .5 * tired): left = 2
		aim_h = _aim(b, h)
		phase = "calm"
		var c: Array = cfg.bull.calm
		_take("trot", [{"clip": "", "len": rng.randf_range(c[0], c[1]) * (1.0 + .5 * tired) / (pace() if lesson > 0 else 1.0), "trot": rng.randf_range(1.6, 2.2) * pace()}])
		return
	if aim_h == INF or move != "trot": aim_h = snappedf(h, PI / 2)
	left = maxi(left, 1)
	# Where he hangs decides what hurts him most.
	var where := "braced" if balance > .7 else ("back" if offset.x < -.12 else "beside")
	var w: Dictionary = cfg.bull.weights[where].duplicate()
	if only == "trot":
		_take("trot", [{"clip": "", "len": .5, "trot": 2.4}])
		return
	var power := rage.full() and only == ""
	if power: w = {rage.next_power(): 1.0}
	if only != "": w = {only: 1.0}
	var tries := []
	for id in w:
		if id == last_move and only == "": continue      # never twice in a row
		var dirs := [side] if id in ["spin", "hook", "scoop"] else [1.0, -1.0]
		for d in dirs:
			var segs := _build(id, d)
			var over := _overshoot(segs, b, aim_h)
			var to := _way(id, d, aim_h)
			var fit := 1.0
			tries.append([id, segs, float(w[id]) * fit / dirs.size() * (1.0 if over <= 0.0 else .0002 / (1.0 + over)), to])
	var sum := 0.0
	for t in tries: sum += t[2]
	var r := rng.randf() * sum
	for t in tries:
		r -= t[2]
		if r <= 0.0:
			# The tell: head or shoulders go first, along the way of the move.
			var turning: float = signf(angle_difference(aim_h, t[3].angle())) if absf(angle_difference(aim_h, t[3].angle())) > .5 else 0.0
			var wait: float = cfg.bull.tell_linked if move != "trot" and moves > 0 else cfg.bull.tell
			if lesson > 0: wait *= 1.4
			way = t[3]
			phase = "tell"
			well = 0.0
			_take(t[0], [{"clip": "", "len": wait, "trot": 1.3, "tell": turning}] + t[1])
			break
	left -= 1
	last_move = move
	log.append(move)
	rage.did(move)
	if move in ["buck", "rear"]:
		powers += 1
		rage.spend(move)

var last_move := ""
var only := ""                   # tests ask for one move

func _take(id: String, segs: Array) -> void:
	move = id
	queue = segs
	_next_seg()

func _next_seg() -> void:
	var old: String = seg.get("clip", "-")
	var joined: bool = old != "-" and seg.get("a", -1.0) + seg.get("len", 0.0) * seg.get("k", 0.0) - queue[0].get("a", -9.0) > -.001 and old == queue[0].clip and old != "" and absf(seg.a + seg.len * seg.k - queue[0].a) < .01
	seg = queue.pop_front()
	seg_t = 0.0
	if move != "trot" and not seg.has("tell"): phase = "move"
	if joined: return
	cut = cut or old != seg.clip or seg.clip != ""
	from_v = vel
	from_w = turn
	ease = 0.0

## One tick of the bull. Moves brain.b and brain.h and names the move for the rest of the game.
func bull_tick(br, dt: float) -> void:
	time += dt
	rage.now += dt
	rage.gain("hold", dt * (float(rage.cfg.gain.lesson) if lesson > 0 else 1.0))
	cut = false
	if seg.is_empty(): _choose(br.b, br.h)
	var d := _drive(seg, seg_t, dt, br.b, br.h)
	var fwd := Vector2(cos(br.h), sin(br.h))
	var want := fwd * d.x + Vector2(sin(br.h), -cos(br.h)) * d.y
	var before := vel
	ease = minf(1.0, ease + dt / (.09 if seg.clip != "" else .16))
	var e := smoothstep(0.0, 1.0, ease)
	vel = from_v.lerp(want, e)
	turn = lerpf(from_w, d.z, e)
	acc = acc.lerp((vel - before) / dt, 1.0 - exp(-dt * 30.0))
	br.h = BullBrain.wrap_a(br.h + turn * dt)
	br.b += vel * PX * dt
	# The rail stops a shoulder. It never mirrors him.
	var inside: Vector2 = br.b.clamp(Vector2(90, BullBrain.Y_MIN), Vector2(900 if open_side else 845, BullBrain.Y_MAX))
	if inside != br.b:
		if inside.x != br.b.x: vel.x *= .5
		if inside.y != br.b.y: vel.y *= .5
		br.b = inside
	br.spd = vel.dot(fwd) * PX
	br.omega = turn
	br._faced = true
	br.acc_now = acc.dot(fwd) * PX
	_shape(dt)
	_steps(dt)
	var tag: String = NAMES[move]
	if br.ev_kind != tag:
		br.ev_kind = tag
		br.ev_t = 0.0
		if tag != "": br.note("fight_" + tag)
	else: br.ev_t += dt
	br.threat = 2 if tag != "" else 0
	seg_t += dt
	if seg_t >= seg.len:
		if not queue.is_empty(): _next_seg()
		else:
			if move == "buck": jumps += 1
			if move != "trot":
				br.survived += 1
				moves += 1
				# He rode it well: that costs the bull.
				if balance > .5:
					ridden += 1
					tired = minf(1.0, tired + float(cfg.bull.tire))
			if move != "trot": br.previous_move = tag
			_choose(br.b, br.h)

# What the body does on top of the path: the neck, the leap, the horns.
func _shape(dt: float) -> void:
	var u := clampf(seg_t / seg.len, 0.0, 1.0)
	var to := Vector3.ZERO
	var to_bend := 0.0
	var up := 0.0
	var tip := 0.0
	var fast := 9.0
	horns = false
	var puff := sin(time * lerpf(5.0, 8.5, maxf(tired, rage.value * .8)))     # his breath, heavier with each move the man rides
	to.y = .30 * tired + .16 * tired * puff
	to_bend = 0.0
	var s := -side                      # model space: + turns to the bull's left, he hangs on the right for side +1
	if seg.has("tell"):
		var u2 := smoothstep(0.0, .55, u)
		if seg.tell != 0.0:
			# He looks where he will turn, and the shoulder follows.
			to = Vector3(-seg.tell * 1.25, .12, -seg.tell * .25) * u2
			to_bend = -seg.tell * .26 * u2
		else:
			# He drops the head and gathers.
			to = Vector3(0, 1.0, 0) * u2
			tip = .10 * u2
			up = -.05 * u2
		fast = 15.0
	elif seg.has("hook"):
		# Coil away and down, then rip across and up.
		if u < .3: to = Vector3(-.35 * s, .75, 0)
		elif u < .72:
			to = Vector3(1.75 * s, .35, -.5 * s)
			to_bend = .3 * s
		else: to = Vector3(1.1 * s, -.45, -.3 * s)
		fast = 17.0
		horns = u > .34 and u < .95
	elif seg.has("spin"):
		to = Vector3(1.15 * s, .62, -.2 * s)
		to_bend = .26 * s
		horns = u > .2
	elif seg.has("back"):
		to = Vector3(.95 * s, 1.0, 0)
		horns = u > .5
		fast = 13.0
	elif seg.has("heave"):
		to = Vector3(.75 * s, -.45, -.35 * s)
		horns = u < .8
		fast = 15.0
		tip = -.10 * sin(PI * u)
	elif seg.has("whip"):
		to = Vector3(-signf(turn) * .45, .25, 0)
		to_bend = -signf(turn) * .16
	elif seg.has("rise"):
		up = .20 * seg.rise * smoothstep(.35, 1.0, u)
		tip = -.18 * seg.rise * sin(PI * .5 * u)
		to.y = -.1
	elif seg.has("kick"):
		var kick := sin(PI * clampf((u - .1) / .7, 0, 1))
		up = .20 * seg.kick * (1.0 - smoothstep(0.0, .34, u)) + .06 * seg.kick * kick
		tip = lerpf(-.18 * seg.kick, .0, smoothstep(0, .25, u)) + .24 * seg.kick * kick
		to.y = .6 * seg.kick * sin(PI * u)
	elif seg.has("tower"):
		# The hind hooves stay on the sand: the body turns about them.
		var h := smoothstep(.12, .85, u)
		tip = .06 * sin(PI * minf(1.0, u * 5.0)) - (.14 + .16 * seg.tower) * h
		to = Vector3(.25 * sin(seg_t * 11.0), -.45, .15 * sin(seg_t * 11.0)) * h
		fast = 15.0
		up = .85 * sin(maxf(0.0, -pitch))
	elif seg.has("crash"):
		var fall := pow(u, 1.5)
		tip = lerpf(-(.14 + .16 * seg.crash), .10 * seg.crash, smoothstep(0.0, .75, fall))
		to.y = lerpf(-.3, .8 * seg.crash, u)
		fast = 18.0
		up = .85 * sin(maxf(0.0, -pitch))
	elif seg.has("stop"):
		to.y = .55 * (1.0 - u)
		tip = .09 * sin(PI * u)
	neck = neck.lerp(to, 1.0 - exp(-dt * fast))
	bend = lerpf(bend, to_bend, 1.0 - exp(-dt * 10.0))
	lift = up
	pitch = lerpf(pitch, tip, 1.0 - exp(-dt * 26.0))

func _steps(dt: float) -> void:
	var t0 := seg_t
	var t1 := seg_t + dt
	if seg.clip in ["lr", "lrm"]:
		for i in 4:
			for span in clips().plants[LEGS[i]]:
				if span[0] > seg.a + t0 * seg.k and span[0] <= seg.a + t1 * seg.k:
					hoof.emit(i if seg.clip == "lr" else [1, 0, 3, 2][i], clampf(vel.length() / 5.0 + absf(turn) * .08, .3, 1.0))
	if seg.has("stop") and t0 < .05 and t1 >= .05:
		stomp.emit(.8)
		hoof.emit(0, 1.0)
		hoof.emit(1, 1.0)
	elif seg.has("kick"):
		var land: float = seg.len * .34
		if t0 < land and t1 >= land:
			stomp.emit(1.0)
			hoof.emit(0, 1.0)
			hoof.emit(1, 1.0)
		if t0 < seg.len * .9 and t1 >= seg.len * .9:
			hoof.emit(2, .8)
			hoof.emit(3, .8)
	elif seg.has("crash"):
		var land: float = seg.len * .82
		if t0 < land and t1 >= land:
			stomp.emit(1.0)
			hoof.emit(0, 1.0)
			hoof.emit(1, 1.0)
	elif (seg.has("rise") or seg.has("tower")) and t0 <= 0.0:
		hoof.emit(2, .9)
		hoof.emit(3, .9)

## Where the bull's body is drawn: ground point, heading, leap and tilt.
func root(b: Vector2, h: float) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(pitch, PI / 2 - h, 0)), Vector3((b.x - 420) * .02, lift, (b.y - 245) * .02))

# --- 2. the man --------------------------------------------------------------------------

const SHOULDER := .19            # half width
const TRUNK := .52
const LEG := .80
const ARM := .60
const MASS := [.27, .27, .36, .05, .05]
var at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]   # left, right shoulder, hips, left, right foot
var v: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var home: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var home_v: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var fresh_body := true
var balance := .75                           # 0 he swings out, 1 chest pressed to the hump
var lean := Vector3.ZERO                     # m, his trunk goes where the player pushes, at once
var lazy := 0.0                              # s of violent move without Space
var hump_seen := Vector3(0, 1.52, .16)       # the crest in the bull's own frame, from the drawn pose
var hump_at := Vector3.ZERO
var offset := Vector3.ZERO                   # m off his best place: x forward, y up, z out from the flank
var shift := Vector3.ZERO                    # the stick, as fast as a body can follow it
var good := false                            # the player pushes the right way now
var held := .75                              # the balance as his body shows it
var feet_off := 0.0                          # 0 he runs, 1 his feet are in the air
var mass_v := Vector3.ZERO
var need := Vector3.UP * 9.8                 # m/s2 his body needs from his hands, smoothed over 40 ms
var load_g := 1.0                            # g that his hands carry
var peak_g := 0.0
var clamp_w := 0.0
var free := false                            # he has let go
var settled := false
var down_t := 0.0
var _slam_cd := 0.0

# --- 3. the grip
var grip := 1.0
var arms := 1.0
var spent := false
var slack := 0.0
var last_t := 0.0                # s since the grip was gone

func shoulders() -> Vector3:
	return (at[0] + at[1]) * .5

func centre(list: Array[Vector3]) -> Vector3:
	var c := Vector3.ZERO
	for i in 5: c += list[i] * MASS[i]
	return c

## The leap brings him in: the masses start where the flight ended, with its speed.
func arrive(hips: Vector3, speed: Vector3) -> void:
	var gap := (hips - at[2]).limit_length(1.0)
	for i in 5:
		at[i] += gap
		v[i] = speed.limit_length(9.0)
	mass_v = centre(v)

## One tick of the man. squeeze: Space.
func man_tick(dt: float, b: Vector2, h: float, squeeze: bool) -> void:
	var body: Dictionary = cfg.body
	var fwd := Vector3(cos(h), 0, sin(h))
	var out := Vector3(-sin(h), 0, cos(h)) * side
	var frame := root(b, h)
	hump_at = frame * hump_seen
	# --- his arms
	if arms <= 0.0: spent = true
	elif spent and arms >= float(cfg.arms.again): spent = false
	var on := squeeze and not spent
	# --- the one rule: clamped while the bull explodes, he keeps his balance. Loose, he swings out.
	var bal: Dictionary = cfg.balance
	good = on
	match phase:
		"move": balance += float(bal.right) * dt if on else -float(bal.none) * pace() * dt
		"tell": balance += float(bal.right) * .4 * dt if on else 0.0
		"calm": balance += float(bal.calm) * dt * (1.0 if slack < .5 else 0.0)
	balance = clampf(balance, 0.0, 1.0)
	arms = clampf(arms - dt / float(cfg.arms.last) if on else arms + dt / float(cfg.arms.rest), 0.0, 1.0)
	clamp_w = move_toward(clamp_w, 1.0 if on else 0.0, dt / (.07 if on else .16))
	# To rest while the bull eases is right. To let it throw him about is not.
	if squeeze: lazy = 0.0
	elif phase == "move": lazy += dt
	slack = move_toward(slack, 1.0 if lazy > float(cfg.grip.lazy_after) else 0.0, dt / .3)
	# --- his best place: chest pressed to the hump, elbows bent, hips low, legs under him
	held = lerpf(held, smoothstep(0.0, .75, balance) * (1.0 - .35 * slack), 1.0 - exp(-dt * 9.0))
	var face_l := Vector3.UP.cross(-out)          # his left, when he faces the bull
	# He leans with the bull by himself. Clamped he does it with his whole body.
	var wish := Vector3(way.x, 0, way.y) * (0.0 if phase == "calm" else .35 + .65 * clamp_w)
	lean = lean.lerp(wish * float(body.lean), 1.0 - exp(-dt / .025))
	# Pushing into the flank he cannot move in: he climbs up on it instead.
	var into := maxf(0.0, -lean.dot(out))
	var out_by := lerpf(.62, .40, held) - .07 * clamp_w
	var s0 := hump_at + out * out_by - Vector3.UP * (lerpf(.36, .15, held) + .05 * clamp_w) + fwd * lerpf(-.22, .03, held)
	var p0 := s0 + out * lerpf(.34, .10, held) - Vector3.UP * lerpf(.36, .49, held) - fwd * lerpf(.22, .08, held)
	var best := (s0 + p0) * .5
	s0 += lean + out * into * .6 + Vector3.UP * into * .9
	p0 += lean * .25 - Vector3.UP * into * .3 + out * into * .5
	var h0: Array[Vector3] = [s0 + face_l * SHOULDER, s0 - face_l * SHOULDER, p0, p0 + face_l * .16 - Vector3.UP * .72 - fwd * .1, p0 - face_l * .16 - Vector3.UP * .72 - fwd * .1]
	if fresh_body:
		fresh_body = false
		at = h0.duplicate()
		home = h0.duplicate()
		for i in 5: v[i] = Vector3(vel.x, 0, vel.y)
		mass_v = centre(v)
	for i in 5: home_v[i] = home_v[i].lerp((h0[i] - home[i]) / dt, 1.0 - exp(-dt * 60.0))
	home = h0
	var ground_speed := Vector2(home_v[0].x, home_v[0].z).length()
	# He runs and pushes off. His feet leave the sand for the leap of the bull, or when he has lost his balance at speed.
	var flying := maxf(smoothstep(.10, .20, lift) * .7, smoothstep(body.feet_off[0], body.feet_off[1], ground_speed) * (1.0 - .8 * held))
	feet_off = move_toward(feet_off, flying, dt * 7.0)
	var pull := lerpf(body.pull_loose, body.pull_tight, held) * (1.0 + .5 * clamp_w)
	var damp := lerpf(body.damp_loose, body.damp_tight, held)
	var most := lerpf(body.most_loose, body.most_tight, held)
	var legs := (1.0 - feet_off) * 9.0
	for i in 5:
		var a := Vector3.DOWN * 9.8
		if i < 3:
			# His arms and back carry his weight and pull him home. They never go slack while he holds on.
			a += Vector3.UP * lerpf(7.5, 9.8, held)
			a += ((home[i] - at[i]) * pull + (home_v[i] - v[i]) * damp).limit_length(most)
			a += wish * float(body.push) * (1.0 if i < 2 else .3)
		else:
			# Feet: under him while he runs, trailing when he is carried.
			a += (home[i] - at[i]) * lerpf(90.0, 30.0, feet_off) + (home_v[i] - v[i]) * lerpf(14.0, 4.0, feet_off)
		v[i] += a * dt
	var old := at.duplicate()
	for i in 5: at[i] += v[i] * dt
	var hands := [hump_at + Vector3.UP * .08 + face_l * .28, hump_at + Vector3.UP * .08 - face_l * .28]
	var outside := Vector3.ZERO                    # what the sand and the flank gave him
	var hit := 0.0
	for k in 8:
		_joints()
		for i in 2:
			var arm: Vector3 = at[i] - hands[i]
			if arm.length() > ARM: at[i] = hands[i] + arm.normalized() * ARM
		var push_out := _flank(b, h, side)
		outside += push_out[0]
		hit = maxf(hit, push_out[1])
		outside += _sand()
	for i in 5: v[i] = (at[i] - old[i]) / dt
	# --- the force in his hands: everything that moved him, less the sand, the flank and his weight
	var now := centre(v)
	var hold := (now - mass_v) / dt + Vector3.UP * 9.8 - outside / dt / dt - Vector3.UP * legs * .9
	need = need.lerp(hold.limit_length(70.0), 1.0 - exp(-dt / .04))
	mass_v = now
	load_g = need.length() / 9.8
	peak_g = maxf(peak_g, load_g)
	_slam_cd = maxf(0.0, _slam_cd - dt)
	if hit / dt > 2.4 and _slam_cd <= 0.0:
		_slam_cd = .45
		slam.emit(hit / dt)
	var off := shoulders() * .5 + at[2] * .5 - best
	offset = Vector3(off.dot(fwd), off.y, off.dot(out))
	_hold_on(dt)

# The grip. Violent part: the worse his balance, the faster it goes. The clamp saves most of it while his arms last.
func _hold_on(dt: float) -> void:
	var g: Dictionary = cfg.grip
	var loss := float(g.slack) * slack
	if phase == "move":
		var hard := (1.0 - float(cfg.bull.tire_force) * tired) * (float(g.lesson) if lesson > 0 else 1.0)
		var firm := clamp_w * lerpf(float(g.burnt), 1.0, smoothstep(0.0, .3, arms))
		# The real force on his hands gives the ups and downs inside the move.
		if move in ["buck", "rear"]: hard *= lerpf(.8 + .75 * force(), .65, firm)      # his strongest moves find a loose man
		loss += lerpf(g.bad, g.good, held) * lerpf(1.0, g.clamped, firm) * hard * lerpf(.75, 1.25, clampf((load_g - 1.0) / 3.0, 0.0, 1.0))
	elif slack <= 0.0 and balance > .5:
		grip = minf(1.0, grip + float(g.regrip) * dt * (1.0 if phase == "calm" else .4))
	grip = maxf(0.0, grip - loss * dt)

# The horn found him. A clamped man may survive one. A loose one is hooked off.
func horn_hit() -> void:
	grip = maxf(0.0, grip - float(cfg.grip.horn_hit) * (1.0 if clamp_w > .5 else 1.5))

func _span(i: int, j: int, least: float, most: float, wi: float) -> void:
	var d := at[j] - at[i]
	var l := maxf(d.length(), .0001)
	var want := clampf(l, least, most)
	if want == l: return
	var fix := d * ((l - want) / l)
	at[i] += fix * wi
	at[j] -= fix * (1.0 - wi)

func _joints() -> void:
	_span(0, 1, SHOULDER * 2, SHOULDER * 2, .5)
	var side_len := sqrt(TRUNK * TRUNK + SHOULDER * SHOULDER)
	_span(0, 2, side_len, side_len, .55)
	_span(1, 2, side_len, side_len, .55)
	for f in [3, 4]:
		_span(2, f, .50, LEG, .10)
		_span(0, f, .74, 1.6, .10)        # he does not fold in half
		_span(1, f, .74, 1.6, .10)
	_span(3, 4, .12, .9, .5)

# The bull's trunk is a wall. Returns [push on his mass, deepest hit in this pass].
func _flank(b: Vector2, h: float, keep: float) -> Array:
	var fwd := Vector3(cos(h), 0, sin(h))
	var outw := Vector3(-sin(h), 0, cos(h))
	var mid := Vector3((b.x - 420) * .02, lift, (b.y - 245) * .02)
	var got := Vector3.ZERO
	var deep := 0.0
	for i in 5:
		var r := at[i] - mid
		var along := r.dot(fwd)
		var o := r.dot(outw)
		if along < -1.35 or along > .75 or r.y > 1.62: continue
		var s := keep if keep != 0.0 else (signf(o) if o != 0.0 else 1.0)
		var need: float = [.42, .42, .50, .40, .40][i] * (1.0 - .35 * smoothstep(.3, .75, along))
		if o * s < need:
			var fix := outw * s * (need - o * s)
			at[i] += fix
			got += fix * MASS[i]
			if i < 3: deep = maxf(deep, fix.length())
	return [got, deep]

func _sand() -> Vector3:
	var got := Vector3.ZERO
	for i in 5:
		var low: float = [.17, .17, .15, .09, .09][i]
		if at[i].y < low:
			got.y += (low - at[i].y) * MASS[i]
			at[i].y = low
	return got

## He is off. He keeps the speed that the bull gave him.
func let_go(h: float) -> Vector3:
	free = true
	settled = false
	down_t = 0.0
	clamp_w = 0.0
	var out := Vector3(-sin(h), 0, cos(h)) * side
	var away := mass_v
	# Clear of the trunk, and never straight down: the last heave of the bull goes through him.
	var extra := out * maxf(0.0, 2.6 - away.dot(out)) + Vector3.UP * maxf(0.0, 3.1 - away.y)
	last_t = 0.0
	# One whole body flies off: at most 6.5 m/s along the ground and 4 m/s up.
	away += extra
	away = Vector3(away.x, 0, away.z).limit_length(6.5) + Vector3.UP * minf(away.y, 4.0)
	for i in 5: v[i] = away + (v[i] - mass_v).limit_length(3.0)
	mass_v = centre(v)
	return mass_v

## No grip left. The fingers go in the next violent moment, or by themselves after half a second.
func lost(dt: float) -> bool:
	if grip > 0.0 and last_t <= 0.0: return false
	last_t += dt
	grip = 0.0
	return load_g > 1.9 or last_t > .5

## Flight, impact, tumble, slide. True once he lies still.
func fall_tick(dt: float, b: Vector2, h: float) -> bool:
	down_t += dt
	for i in 5: v[i] = (v[i] + Vector3.DOWN * 9.8 * dt) * (1.0 - .12 * dt)
	var old := at.duplicate()
	var fell := v.duplicate()
	for i in 5: at[i] += v[i] * dt
	for k in 8:
		_joints()
		if down_t > .12: _flank(b, h, 0.0)
		_sand()
	for i in 5:
		# No correction may throw him: a body never leaves faster than 9 m/s.
		v[i] = ((at[i] - old[i]) / dt).limit_length(9.0)
		at[i] = old[i] + v[i] * dt
		# The rail stops him. If the bull threw him over it, he slides back in at 3 m/s.
		for k in [[0, -7.7, 8.1], [2, -4.8, 4.8]]:
			var over: float = at[i][k[0]] - clampf(at[i][k[0]], k[1], k[2])
			if over == 0.0: continue
			at[i][k[0]] -= signf(over) * minf(absf(over), 3.0 * dt + maxf(0.0, v[i][k[0]] * signf(over)) * dt)
			if v[i][k[0]] * over > 0.0: v[i][k[0]] *= -.15
		var low: float = [.17, .17, .15, .09, .09][i]
		if at[i].y <= low + .012:
			if fell[i].y < -2.2:
				v[i].y = -fell[i].y * .22
				if i < 3 and _slam_cd <= 0.0:
					_slam_cd = .3
					slam.emit(-fell[i].y)
			var flat := Vector3(v[i].x, 0, v[i].z)
			v[i] -= flat.limit_length(8.5 * dt)
	_slam_cd = maxf(0.0, _slam_cd - dt)
	mass_v = centre(v)
	if (mass_v.length() < .45 and at[2].y < .4 and down_t > .5) or down_t > 2.6: settled = true
	return settled

# --- a stand-in for the player: tests, the owner's rival, the trailer ------------------------

var _bot := []
var _bot_move := -1
var _bot_miss := 0.0
## Reads the bull 'late' seconds ago and clamps in the violent part. miss: share of moves it misses.
func bot(late: float, _h := 0.0, miss := 0.0) -> Dictionary:
	_bot.append([time, phase, way, log.size()])
	while _bot.size() > 1 and _bot[1][0] <= time - late: _bot.pop_front()
	var seen: Array = _bot[0]
	if time - seen[0] < late * .9 or seen[1] == "calm": return {"move": Vector2.ZERO, "grip": false}
	if seen[3] != _bot_move:
		_bot_move = seen[3]
		_bot_miss = rng.randf()
	return {"move": Vector2.ZERO, "grip": seen[1] == "move" and arms > .06 and _bot_miss > miss}

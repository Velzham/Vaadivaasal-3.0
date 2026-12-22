class_name Struggle
extends RefCounted
## The hold as a physical fight. Three parts, one clock (the arena's 120 Hz tick):
##   1 the bull   a chain of moves that really travel. Clip moves follow the authored root path, so the hooves stay planted.
##   2 the man    five masses (two shoulders, hips, two feet) that hang from the hump by his arms. The bull's motion is
##                the only thing that drives them, with gravity, the sand, the bull's flank and the player's own effort.
##   3 the grip   falls with the force his hands really carry.
## Ground positions of the bull are arena px (50 px = 1 m), everything else is metres. All numbers: data/struggle.json.

signal hoof(leg: int, force: float)          # 0..3 = fN fF hN hF. force 0..1
signal slam(speed: float)                    # his body hits the flank or the end of his arms, m/s
signal stomp(power: float)                   # the bull lands or stops hard

const PX := 50.0
const SIZE := 1.49                           # rig metres to arena metres
const LEGS := ["fN", "fF", "hN", "hF"]
var ROOM := Rect2(100, 62, 700, 366)         # px the bull keeps to while held
var open_side := false:                      # in a bout he may drag the man out over the line
	set(on):
		open_side = on
		ROOM.size.x = 850.0 if on else 700.0
const NAMES := {"burst": "stop", "whip": "twist", "spin": "spin", "buck": "buck", "hook": "hook", "scoop": "scoop", "trot": ""}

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

var move := ""                   # burst, whip, spin, buck, hook, scoop, trot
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

func rage() -> float:
	return clampf(time / float(cfg.bull.rage_s), 0.0, 1.0)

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
	need = Vector3.UP * 9.8
	_bot.clear()

# A segment: clip ("" = BullRig walks it), a..b clip time, k rate, or len seconds. Gait segments steer by speed and turn.
func _clip(id: String, a: float, b: float, k: float, more := {}) -> Dictionary:
	var s := {"clip": id, "a": a, "k": k, "len": (b - a) / k}
	s.merge(more)
	return s

func _build(id: String, dir: float) -> Array:
	var k := 1.0 + float(cfg.bull.rage_speed) * rage() + rng.randf_range(-.06, .08)
	match id:
		"burst":
			# Hind drive, bounding strides, then every hoof out in front.
			var far: float = [.80, .98, 1.22][rng.randi_range(0, 2)]
			return [_clip("lr", .30 if vel.length() < 1.6 else .50, far, k * 1.12), _clip("lr", 3.50, 3.95, k * 1.15, {"stop": true})]
		"whip":
			# The hindquarters swing round the planted forehand: 95 to 170 degrees.
			var big := rng.randf() < .45 + .3 * rage()
			var id2 := "lr" if dir > 0.0 else "lrm"
			var out := [_clip(id2, 1.36, 1.98 if big else 1.76, k * .92, {"whip": true})]
			if big: out.append(_clip(id2, 1.98, 2.32, k))
			return out
		"spin":
			return [{"clip": "", "len": rng.randf_range(.95, 1.55), "spin": dir, "k": k, "ph": rng.randf() * TAU}]
		"hook":
			return [{"clip": "", "len": .74 / k, "hook": dir, "k": k}]
		"scoop":
			return [{"clip": "", "len": .34 / k, "back": dir, "k": k}, _clip("rear", .36, .74, k * 1.05, {"heave": dir}), {"clip": "", "len": .2, "trot": 2.6}]
		"buck":
			var out := []
			for i in 2 + int(rng.randf() < .25 + .6 * rage()):
				var kk := k * rng.randf_range(.92, 1.12)
				out.append(_clip("rear", .38, .66, kk * 1.45, {"rise": true, "yaw": rng.randf_range(-.9, .9)}))
				out.append(_clip("buck", .34, .92, kk * 1.45, {"kick": true, "yaw": rng.randf_range(-1.5, 1.5)}))
			return out
	return [{"clip": "", "len": .4, "trot": 2.4}]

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
	if s.has("heave"): return Vector3(2.4 * sin(PI * u), 0, s.heave * 1.2)
	if s.has("spin"):
		# It surges and stalls. It steps round a small circle, it does not turn on the spot.
		var w: float = s.spin * (3.9 + 1.8 * sin(t * 6.3 + s.ph)) * s.k * smoothstep(0.0, .16, t)
		return Vector3(2.1 + .7 * sin(t * 5.0), 0, w)
	if s.has("hook"): return Vector3(1.9 - .9 * u, 0, s.hook * 2.3 * sin(PI * clampf((u - .15) / .7, 0, 1)))
	if s.has("back"): return Vector3(-2.1 * sin(PI * minf(1.0, u * 1.25)), 0, s.back * .9)
	# Trot: between moves he pulls for the open part of the ring.
	var home := (ROOM.get_center() - at)
	var off := wrapf(home.angle() - h, -PI, PI) if home.length() > 110.0 else sin(time * 1.9) * .5
	return Vector3(s.trot, 0, clampf(off * 2.6, -2.4, 2.4))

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
	if left <= 0:
		# A short breath on the move, then the next chain. The longer he hangs on, the shorter the breath.
		left = 2 + int(rng.randf() < .3 + .6 * rage())
		var br: Array = cfg.bull.breath
		if time > .2:
			_take("trot", [{"clip": "", "len": lerpf(br[0], br[1], rng.randf()) * (1.0 - .6 * rage()), "trot": rng.randf_range(2.0, 3.0)}])
			return
	elif move != "trot" and move != "":
		var gap: float = cfg.bull.link[rng.randi_range(0, 2)] * (1.0 - .5 * rage())
		if gap > .03:
			_take("trot", [{"clip": "", "len": gap, "trot": 2.4}])
			return
	if only != "":
		_take(only, [{"clip": "", "len": .5, "trot": 2.4}] if only == "trot" else _build(only, side))
		return
	# Where he hangs decides what hurts him most.
	var where := "braced" if clamp_w > .5 and offset.length() < .2 else ("back" if offset.x < -.12 else "beside")
	var w: Dictionary = cfg.bull.weights[where].duplicate()
	if log.is_empty():
		# The first answer to a man on the hump is to run or buck out from under him.
		for id in ["hook", "spin", "scoop"]: w[id] = .01
	var tries := []
	for id in w:
		if id == last_move: w[id] *= .12
		var dirs := [side] if id in ["spin", "hook", "scoop"] else [1.0, -1.0]
		for d in dirs:
			var segs := _build(id, d)
			var over := _overshoot(segs, b, h)
			tries.append([id, segs, float(w[id]) / dirs.size() * (1.0 if over <= 0.0 else .02 / (1.0 + over))])
	var sum := 0.0
	for t in tries: sum += t[2]
	var r := rng.randf() * sum
	for t in tries:
		r -= t[2]
		if r <= 0.0:
			_take(t[0], t[1])
			break
	left -= 1
	last_move = move
	log.append(move)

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
	if joined: return
	cut = cut or old != seg.clip or seg.clip != ""
	from_v = vel
	from_w = turn
	ease = 0.0

## One tick of the bull. Moves brain.b and brain.h and names the move for the rest of the game.
func bull_tick(br, dt: float) -> void:
	time += dt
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
			if move != "trot": br.survived += 1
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
	var s := -side                      # model space: + turns to the bull's left, he hangs on the right for side +1
	if seg.has("hook"):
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
		up = .20 * smoothstep(.35, 1.0, u)
		tip = -.16 * sin(PI * .5 * u)
		to.y = -.1
	elif seg.has("kick"):
		up = .20 * (1.0 - smoothstep(0.0, .34, u))
		tip = lerpf(-.16, .0, smoothstep(0, .25, u)) + .20 * sin(PI * clampf((u - .1) / .7, 0, 1))
		to.y = .5 * sin(PI * u)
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
	elif seg.has("rise") and t0 <= 0.0:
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
var hump_seen := Vector3(0, 1.52, .16)       # the crest in the bull's own frame, from the drawn pose
var hump_at := Vector3.ZERO
var offset := Vector3.ZERO                   # m off his best place: x forward, y up, z out from the flank
var shift := Vector3.ZERO                    # the stick, as fast as a body can follow it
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

## One tick of the man. stick: world direction, 0..1 long. squeeze: the clamp key.
## The leap brings him in: the masses start where the flight ended, with its speed.
func arrive(hips: Vector3, speed: Vector3) -> void:
	var gap := (hips - at[2]).limit_length(1.0)
	for i in 5:
		at[i] += gap
		v[i] = speed.limit_length(9.0)
	mass_v = centre(v)

func man_tick(dt: float, b: Vector2, h: float, stick: Vector2, squeeze: bool) -> void:
	var body: Dictionary = cfg.body
	var fwd := Vector3(cos(h), 0, sin(h))
	var out := Vector3(-sin(h), 0, cos(h)) * side
	var frame := root(b, h)
	hump_at = frame * hump_seen
	# --- his arms
	if arms <= 0.0: spent = true
	elif spent and arms >= float(cfg.arms.again): spent = false
	var on := squeeze and not spent
	arms = clampf(arms - dt / float(cfg.arms.last) * (.75 + .2 * load_g) if on else arms + dt / float(cfg.arms.rest), 0.0, 1.0)
	clamp_w = move_toward(clamp_w, 1.0 if on else 0.0, dt / (.07 if on else .16))
	# --- his best place: chest on the shoulder of the bull, hips low and out
	var face_l := Vector3.UP.cross(-out)          # his left, when he faces the bull
	var s0 := hump_at + out * .42 - Vector3.UP * .30 + fwd * .02
	var p0 := s0 + out * .17 - Vector3.UP * .47 - fwd * .10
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
	feet_off = move_toward(feet_off, smoothstep(body.feet_off[0], body.feet_off[1], maxf(ground_speed, lift * 20.0)), dt * 7.0)
	var pull := lerpf(body.pull_loose, body.pull_clamped, clamp_w)
	var damp := lerpf(body.damp_loose, body.damp_clamped, clamp_w)
	var most := lerpf(body.most_loose, body.most_clamped, clamp_w)
	shift = shift.lerp(Vector3(stick.x, 0, stick.y), 1.0 - exp(-dt / .06))
	var push := shift * float(body.shift)
	var legs := (1.0 - feet_off) * 9.0
	for i in 5:
		var a := Vector3.DOWN * 9.8
		if i < 3:
			a += ((home[i] - at[i]) * pull * (1.0 if i < 2 else .55) + (home_v[i] - v[i]) * damp).limit_length(most)
			a += push + Vector3.UP * legs
		else:
			# Feet: under him while he runs, trailing when he is carried.
			a += (home[i] - at[i]) * lerpf(90.0, 7.0, feet_off) + (home_v[i] - v[i]) * lerpf(14.0, .9, feet_off)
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
	# His own shift of weight works with his legs and back. The right way it takes load off the hands, the wrong way it adds.
	var help := push.dot(need.normalized())
	var hands_a := maxf(0.0, need.length() - maxf(0.0, help)) + .3 * maxf(0.0, -help)
	mass_v = now
	load_g = hands_a / 9.8
	peak_g = maxf(peak_g, load_g)
	_slam_cd = maxf(0.0, _slam_cd - dt)
	if hit / dt > 2.4 and _slam_cd <= 0.0:
		_slam_cd = .22
		slam.emit(hit / dt)
	var off := (shoulders() * .5 + at[2] * .5) - (s0 * .5 + p0 * .5)
	offset = Vector3(off.dot(fwd), off.y, off.dot(out))
	var g: Dictionary = cfg.grip
	var place := lerpf(g.near, g.far, clampf((offset.length() - .08) / .32, 0.0, 1.0))
	# Burnt arms carry less, clamped or not. That is the price of squeezing all the time.
	var fresh := lerpf(float(g.burnt), 1.0, smoothstep(0.0, .55, arms))
	var over := clampf(load_g - lerpf(g.free_loose, g.free_clamped, clamp_w) * fresh, 0.0, float(g.most))
	# A man who neither shifts nor squeezes hangs like a sack: his fingers open on their own.
	slack = move_toward(slack, 0.0 if on or shift.length() > .25 else 1.0, dt / (.12 if on or shift.length() > .25 else .8))
	grip = maxf(0.0, grip - ((float(g.base) + float(g.per_g) * over) * place + float(g.slack) * slack) * dt)
	# A calm moment, close to the hump, with arms that are not clenched: he takes a better hold.
	if over <= 0.0 and offset.length() < .2 and slack <= 0.0 and clamp_w < .5:
		grip = minf(1.0, grip + float(g.regrip) * dt)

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
	for i in 5: v[i] += extra * (1.0 if i < 3 else 1.35)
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
		at[i].x = clampf(at[i].x, -7.7, 8.1)
		at[i].z = clampf(at[i].z, -4.8, 4.8)
		v[i] = (at[i] - old[i]) / dt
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
## Sees everything 'late' seconds ago, pushes to stay by the hump and clamps when it gets violent. Eight stick directions.
func bot(late: float, h: float) -> Dictionary:
	var fwd := Vector2(cos(h), sin(h))
	var out := Vector2(-sin(h), cos(h)) * side
	var o := fwd * offset.x + out * offset.z
	var ov: Vector2 = (o - _bot.back()[3]) / maxf(.001, time - _bot.back()[0]) if not _bot.is_empty() and time > _bot.back()[0] else Vector2.ZERO
	_bot.append([time, o + ov.limit_length(4.0) * .16, load_g, o])
	while _bot.size() > 1 and _bot[1][0] <= time - late: _bot.pop_front()
	var seen: Vector2 = _bot[0][1]
	var dir := Vector2.ZERO
	if seen.length() > .13: dir = Vector2.from_angle(snappedf((-seen).angle(), PI / 4))
	var squeeze: bool = _bot[0][2] > (1.3 if clamp_w > .5 else 1.9) and arms > (.12 if clamp_w > .5 else .3)
	return {"move": dir, "grip": squeeze}

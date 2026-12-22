class_name BoutModes
extends Control
## Everything the arena does besides the normal catch: owner bouts with an AI catcher,
## and the four drills. arena.gd asks for the input of the tick and calls after_tick().
## It never moves the rig itself. It only steers the same brain and the same player the bout uses.

var a: Node3D                   # the arena
var mode := "catcher"           # catcher | owner
var drill := ""                 # Career.DRILLS id
var amount := 0.0
var time := 0.0
var rng := RandomNumberGenerator.new()
# owner bout
var skill := 0.4
var tried := false
var shakes := 0
var break_cd := 5.0
var side := 1.0
var _react := 0.0
var _press := false
# drills
var lap := 0.0
var lead_speed := 60.0
var tries := 0
var attack := ""
var knocked_seen := 0
var stage := 0
var stage_t := 0.0
var note_text := ""

const WINDOW := Vector2(0.40, 0.64)      # owner shake timing inside a resistance move
const ATTACKS := ["charge", "hook", "horn_lift", "shoulder_check", "short_rush", "kick"]
const SPRINT_LIMIT := 32.0
const CARE := [["Feed", "Hold SPACE at the head to feed"], ["Groom", "Hold SPACE beside the flank to groom"], ["Settle", "Hold SPACE at the hump to settle"]]

func setup(arena: Node3D, m: String, d: String) -> void:
	a = arena
	mode = m
	drill = d
	name = "BoutModes"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := Career.run()
	rng.seed = int(r.get("seed", 1)) * 31 + int(r.get("bout", 1))
	skill = Career.rival_skill() if not r.is_empty() else 0.4
	side = 1.0 if rng.randf() < 0.5 else -1.0

func owner_mode() -> bool:
	return mode == "owner"

func special() -> bool:
	return mode == "owner" or drill != ""

# --- input for this tick -------------------------------------------------------------

## Player input goes through unchanged except in an owner bout, where the AI plays Veeran.
func pilot(dt: float) -> Dictionary:
	var out := {"move": Vector2.ZERO, "grip": false, "sprint": false, "dodge": false, "sneak": false}
	var br: BullBrain = a.brain
	if br == null:
		return out
	_react = maxf(0.0, _react - dt)
	if a.caught:
		var i: Dictionary = a.struggle.bot(lerpf(0.40, 0.16, skill), br.h)
		out.move = i.move
		out.grip = i.grip
		return out
	var p: Vector2 = a.p
	var hv := br.hv()
	var n := Vector2(-hv.y, hv.x)
	var rel: Vector2 = p - br.b
	var d := rel.length()
	var lat := rel.dot(n)
	var fwd := rel.dot(hv)
	if absf(lat) > 14.0:
		side = signf(lat)
	var goal := p
	if br.duel != null and br.duel.on(br):
		return _duel_pilot(out, br, p, hv, n, rel)
	match br.st:
		"charge", "short_rush", "hook", "horn_lift", "shoulder_check", "windup":
			# Leave the line. A skilled catcher rolls late, a poor one often does not roll at all.
			goal = p + n * side * 120.0 - hv * 20.0
			if br.st != "windup" and fwd > 0.0 and fwd < 175.0 and absf(lat) < 62.0 and _react <= 0.0:
				_react = 0.9
				if rng.randf() < 0.35 + 0.6 * skill:
					out.dodge = true
					out.move = n * side
					return out
		"escape", "brake", "recover":
			goal = br.b + n * side * 46.0 + hv * (br.spd * 0.30 - 10.0)
			out.sprint = true
		"kick_setup", "kick":
			goal = p + n * side * 140.0 + hv * 40.0
		"emerge", "calm":
			goal = Vector2(520, 245 + side * 90.0)
		_:
			# Work round to the shoulder. The better he is, the closer he dares to stand.
			var ring := lerpf(205.0, 120.0, skill)
			var bearing: float = br.h + side * 1.9
			goal = br.b + Vector2(cos(bearing), sin(bearing)) * ring
			if br.front_diff(p) > 1.25 and d < 210.0:
				goal = br.b + n * side * 44.0 - hv * 14.0
				out.sprint = true
	goal = goal.clamp(Vector2(60, 60), Vector2(815, 430))
	var to := goal - p
	out.move = to.normalized() if to.length() > 12.0 else Vector2.ZERO
	out.grip = br.catchable(p) and _react <= 0.0
	if out.grip and rng.randf() > 0.02 + 0.10 * skill:
		out.grip = false   # reaction time: skill sets how soon he takes the chance
	return out

## The AI catcher in the duel: he stands off, dodges a charge late, and leaps on the open hump. Skill sets how well he times it.
func _duel_pilot(out: Dictionary, br: BullBrain, p: Vector2, hv: Vector2, n: Vector2, rel: Vector2) -> Dictionary:
	var du: Duel = br.duel
	var d := rel.length()
	var middle := Vector2(420, 245) - p
	if a.leap_ready():
		out.grip = rng.randf() < .06 + .2 * skill
	if du.is_open():
		out.move = (br.b + du.ahead(.4) + n * side * 40.0 - p).normalized()
	elif du.act in ["launch", "charge", "hook", "kick"] and d < 215.0:
		if not Rect2(60, 30, 740, 430).has_point(p + n * side * 110.0): side = -side
		out.move = n * side
		if _react <= 0.0:
			_react = .9
			out.dodge = rng.randf() < .4 + .55 * skill
	elif d < 230.0:
		out.move = (rel.normalized() + middle.normalized() * .8).normalized()
	elif middle.length() > 150.0:
		out.move = middle.normalized()
	return out

## Owner keys. SPACE: the bull shakes. E: it breaks for the open side.
func owner_key(key: int) -> void:
	var br: BullBrain = a.brain
	if br == null or a.round_done():
		return
	if key == KEY_SPACE and a.caught and br.ev_kind != "" and not tried:
		tried = true
		if br.ev_t >= WINDOW.x and br.ev_t <= WINDOW.y:
			shakes += 1
			var worth := 0.26 + 0.16 * float(GameState.assigned_bull().get("strength", 50)) / 100.0
			a.struggle.grip = maxf(0.0, a.struggle.grip - worth)
			a.imbalance = minf(1.0, a.imbalance + 0.5)
			a.announce("GOOD SHAKE!", "Grip slipping")
			Audio.play("confirm")
		else:
			a.struggle.grip = minf(1.0, a.struggle.grip + 0.06)
			Audio.play("error")
	elif key == KEY_E and can_break():
		break_cd = 9.0
		br.leaving = false
		br.root_mode = false
		br.begin_escape()
		a.announce("BREAK!", "For the open side")

func can_break() -> bool:
	var br: BullBrain = a.brain
	return br != null and not a.caught and break_cd <= 0.0 and br.st in ["stalk", "assess", "search", "display", "rest", "circle", "intimidate", "recover", "pivot"]

# --- after the brain has ticked --------------------------------------------------------

func after_tick(dt: float) -> void:
	time += dt
	var br: BullBrain = a.brain
	if owner_mode():
		break_cd = maxf(0.0, break_cd - dt)
		if not a.caught or br.ev_kind == "":
			tried = false
		return
	match drill:
		"sprint": _sprint(dt)
		"hump": _hump(br)
		"dodge": _dodge(br)
		"care": _care(dt, br)

## True while the drill moves the bull itself (no hunting).
func leads() -> bool:
	return drill in ["sprint", "care"] and a.brain != null and a.brain.st not in ["emerge", "brake"]

func lead_bull(dt: float, p: Vector2) -> void:
	var br: BullBrain = a.brain
	br.events.clear()
	br.alert = 0.1
	br.gore_open = false
	br.known = p
	if br.st != "stalk":
		br.go("stalk")
		br.root_mode = false
	br._faced = false
	br.gait_t += dt
	if drill == "care":
		br.drive(0.0, dt)
		br.b += br.hv() * br.spd * dt
		br.set_clip("breathe", 1.0, 0.35)
		br.fatigue = maxf(0.0, br.fatigue - dt * 0.1)
	else:
		# One lap line around the ring centre. The bull waits a little when the player falls behind.
		var c := Vector2(430, 245)
		var ang: Vector2 = (br.b - c) / Vector2(265, 122)
		var th := atan2(ang.y, ang.x) + 0.42
		var aim := c + Vector2(cos(th) * 265.0, sin(th) * 122.0)
		var near := br.b.distance_to(p) < 150.0
		var top := 150.0 + 70.0 * float(GameState.assigned_bull().get("speed", 45)) / 100.0
		lead_speed = move_toward(lead_speed, top if near else top * 0.55, dt * 60.0)
		br.face((aim - br.b).angle(), 2.4, dt)
		br.drive(lead_speed, dt)
		br.b += br.hv() * br.spd * dt
		br.clamp_inside()
		br.move_clip()
		br.fatigue = minf(0.5, br.fatigue + dt * 0.01)
	if br._faced == false:
		br.omega = move_toward(br.omega, 0.0, br.tune.ang_accel * dt)

func at_shoulder() -> bool:
	var br: BullBrain = a.brain
	var rel: Vector2 = a.p - br.b
	return absf(rel.dot(br.hv())) < 78.0 and absf(rel.cross(br.hv())) < 100.0

func _sprint(dt: float) -> void:
	if not leads():
		return
	if at_shoulder() and a.vel.length() > 60.0:
		amount += dt
	stage_t += dt
	if amount >= float(Career.drill("sprint").goal) or stage_t >= SPRINT_LIMIT:
		finish()

func _hump(br: BullBrain) -> void:
	br.hunt_t = minf(br.hunt_t, 4.0)
	br.charges = 0
	amount = maxf(amount, float(a.best_events))
	if a.thrown_count + a.knockdowns > tries:
		tries = a.thrown_count + a.knockdowns
	if amount >= 3.0 or (tries >= 3 and a.fall_t <= 0.0 and a.getup_t <= 0.0) or time > 75.0 or br.escaped:
		finish()

func _dodge(br: BullBrain) -> void:
	br.hunt_t = minf(br.hunt_t, 4.0)
	br.charges = 0
	br.idle_t += 0.02   # it presses on: this drill is about reading attacks
	if attack == "" and br.st in ATTACKS:
		attack = br.st
		knocked_seen = a.knockdowns
	elif attack != "" and not br.st in ATTACKS:
		attack = ""
		tries += 1
		if a.knockdowns == knocked_seen:
			amount += 1.0
			a.announce("CLEAR!", "%d / 3" % int(amount))
			Audio.play("confirm")
	if amount >= 3.0 or (tries >= 5 and a.fall_t <= 0.0 and a.getup_t <= 0.0) or time > 75.0 or br.escaped:
		finish()

func care_spot() -> Vector2:
	var br: BullBrain = a.brain
	var hv := br.hv()
	var n := Vector2(-hv.y, hv.x)
	if absf((a.p - br.b).dot(n)) > 12.0:
		side = signf((a.p - br.b).dot(n))
	return br.b + [hv * 78.0, n * side * 52.0 - hv * 26.0, n * side * 50.0 + hv * 16.0][mini(stage, 2)]

func _care(dt: float, _br: BullBrain) -> void:
	if not leads() or stage >= 3:
		return
	var close: bool = a.p.distance_to(care_spot()) < 40.0
	if a.vel.length() > 330.0 and a.p.distance_to(a.b) < 210.0:
		# Running at the bull unsettles it.
		stage_t = 0.0
		note_text = "Easy. Walk, do not sprint"
	elif close and a.vel.length() < 40.0 and (Input.is_key_pressed(KEY_SPACE) or a.touch.grip or a.has_meta("test_grip")):
		stage_t += dt
		note_text = ""
	else:
		stage_t = maxf(0.0, stage_t - dt * 0.5)
	if stage_t >= 1.8:
		stage += 1
		stage_t = 0.0
		amount = float(stage)
		Audio.play("care")
		a.announce(["FED", "GROOMED", "SETTLED"][stage - 1], str(GameState.assigned_bull().name))
	if stage >= 3 or time > 70.0:
		finish()

func finish() -> void:
	if a.outcome == "":
		a.outcome = "drill"

# --- HUD ----------------------------------------------------------------------------------

func hint() -> String:
	var br: BullBrain = a.brain
	if a.outcome == "drill":
		return "Drill complete"
	if br == null or br.st in ["emerge", "brake"]:
		return "The gate opens"
	if owner_mode():
		if a.round_done():
			return "ESCAPED! No one held your bull" if a.outcome == "escaped" else "Held through every move"
		if a.caught:
			return "SPACE in the gold ring to shake him off     GRIP %d%%" % int(maxf(a.stamina, 0.0) * 100.0)
		if br.st == "escape":
			return "Running for the open side!"
		return "E   Break for the exit" if can_break() else ("Your bull is hunting" if break_cd <= 0.0 else "Break ready in %d" % ceili(break_cd))
	match drill:
		"sprint":
			return "WASD to run beside the shoulder     %.0f / 15 s     Time left %d" % [amount, ceili(SPRINT_LIMIT - stage_t)]
		"hump":
			return ""
		"dodge":
			return "Read the attack. Step or press E to get clear     %d / 3     Attack %d of 5" % [int(amount), mini(tries + 1, 5)]
		"care":
			return note_text if note_text != "" else "%s     %d / 3" % [CARE[mini(stage, 2)][1], stage]
	return ""

func _process(_dt: float) -> void:
	visible = special() and a != null and a.brain != null and not a.round_done()
	if visible:
		queue_redraw()

func _at(world_pos: Vector3) -> Vector2:
	var view := a.get_viewport().get_visible_rect().size
	return a.camera.unproject_position(world_pos) * size / view

func _draw() -> void:
	var br: BullBrain = a.brain
	var gold := RevampTheme.color("gold")
	var ink := Color(RevampTheme.color("ink"), 0.6)
	var red := RevampTheme.color("accent")
	if owner_mode() and a.caught:
		var at := _at(a.bull.position + Vector3(0, 2.45, 0))
		draw_circle(at, 46.0, ink)
		draw_arc(at, 40.0, 0, TAU, 48, Color(RevampTheme.color("base"), 0.35), 5.0, true)
		var span := 1.05
		draw_arc(at, 40.0, -PI / 2 + TAU * WINDOW.x / span, -PI / 2 + TAU * WINDOW.y / span, 24, gold, 11.0, true)
		if br.ev_kind != "":
			var open := br.ev_t >= WINDOW.x and br.ev_t <= WINDOW.y
			var th := -PI / 2 + TAU * clampf(br.ev_t / span, 0, 1)
			draw_line(at, at + Vector2(cos(th), sin(th)) * 44.0, gold if open else RevampTheme.color("base"), 5.0, true)
			if tried:
				draw_circle(at, 9.0, red)
	elif drill == "care" and leads() and stage < 3:
		var at := _at(a.world(care_spot()) + Vector3(0, 0.05, 0))
		draw_set_transform(at, 0.0, Vector2(1, 0.45))
		draw_arc(Vector2.ZERO, 40.0, 0, TAU, 40, Color(gold, 0.9), 5.0, true)
		draw_arc(Vector2.ZERO, 40.0, -PI / 2, -PI / 2 + TAU * clampf(stage_t / 1.8, 0, 1), 40, red, 10.0, true)
		draw_set_transform(Vector2.ZERO)
	elif drill == "sprint" and leads():
		var share := clampf(amount / 15.0, 0, 1)
		var at := _at(a.bull.position + Vector3(0, 2.7, 0))
		draw_circle(at, 30.0, ink)
		draw_arc(at, 25.0, -PI / 2, -PI / 2 + TAU * share, 40, gold if at_shoulder() else red, 8.0, true)

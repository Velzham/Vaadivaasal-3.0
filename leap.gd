extends RefCounted
# The running jump and clench: crouch, flight, contact. The grip itself starts only at contact.
# Ground positions are arena px (50 px = 1 m). arena.gd applies the results, this file never touches the rules.
const CROUCH := .08                        # s. Short, so the button feels instant.
const REACH := Vector2(78.0, 140.0)        # px he can cover: standing, at full sprint
const EARLY := .35                         # s a press is remembered while the hump comes into range
const SHORT := 1.5                         # up to this many reaches he still jumps, and falls short
var assist := 38.0                       # px the flight may bend after launch to follow the hump
const CONTACT := 24.0                      # px. Further off than this at arrival is a miss.
const SIDE_OUT := 32.0                     # px from the bull's spine to his place in the hold
const FLY_OUT := 50.0                      # px: the flight ends here, so his chest does not pass into the flank

var phase := ""                            # "", crouch, air
var t := 0.0
var dur := .3
var side := 1.0
var from := Vector2.ZERO
var v0 := Vector2.ZERO
var guess := Vector2.ZERO                  # where the hump should be at arrival, seen at launch
var at := Vector2.ZERO
var vel := Vector2.ZERO                    # px/s along the flight
var height := 0.0                          # m above the sand
var arc := .3
var kind := ""                             # clean, weak, horn: judged at launch. miss: judged at arrival.
var age := -1.0                            # s since a remembered press
var u := 0.0
var pace := 0.0                            # px/s, average over the flight

## A leap with no opening: he goes where he runs and lands on the sand. Shown at once, never a catch.
func hop(p: Vector2, man_v: Vector2, way: Vector2) -> void:
	phase = "crouch"
	kind = "hop"
	t = 0.0
	u = 0.0
	age = -1.0
	v0 = man_v
	from = p
	at = p
	vel = man_v
	fixed = p + way * reach(man_v.length()) * .9

var fixed := Vector2.ZERO

## The leap in a real opening. The arena checked that he can reach the hump.
func commit(p: Vector2, man_v: Vector2, b: Vector2, hv: Vector2) -> void:
	phase = "crouch"
	kind = "clean"
	t = 0.0
	u = 0.0
	age = -1.0
	side = signf((p - b).dot(left_of(hv)))
	if side == 0.0: side = 1.0
	v0 = man_v
	from = p
	at = p
	vel = man_v

func active() -> bool:
	return phase != ""

func reset():
	phase = ""
	age = -1.0
	height = 0.0

static func reach(speed: float) -> float:
	return lerpf(REACH.x, REACH.y, clampf(speed / 420.0, 0.0, 1.0))

static func left_of(hv: Vector2) -> Vector2:
	return Vector2(-hv.y, hv.x)

func press():
	if phase == "":
		age = 0.0

## In front of the bull, inside the sweep of the horns.
static func horn_side(p: Vector2, b: Vector2, hv: Vector2) -> bool:
	var f := (p - b).dot(hv)
	var l := absf((p - b).dot(left_of(hv)))
	return f > 40.0 and f < 150.0 and l < f * .95

## Decides whether this tick starts the move. held = the button is down, zone = beside the flank.
func try_start(dt: float, p: Vector2, man_v: Vector2, b: Vector2, hv: Vector2, bull_v: Vector2, held: bool, zone: bool) -> bool:
	if phase != "":
		return false
	if age >= 0.0:
		age += dt
	var s := signf((p - b).dot(left_of(hv)))
	if s == 0.0:
		s = 1.0
	var dist := p.distance_to(b + left_of(hv) * s * SIDE_OUT)
	var can := reach(man_v.length())
	var pressed := age >= 0.0
	var go := ""
	if horn_side(p, b, hv):
		if pressed and p.distance_to(b) < 55.0 + can * .7:
			go = "horn"
	elif (held or pressed) and zone and dist <= can:
		go = judge(p, man_v, b, hv, bull_v)
	elif pressed and age >= EARLY:
		if dist <= can * SHORT and not (zone and held):
			go = "clean"                       # committed from too far: the flight falls short
		age = -1.0
	if go == "":
		return false
	phase = "crouch"
	t = 0.0
	u = 0.0
	age = -1.0
	side = s
	kind = go
	v0 = man_v
	from = p
	at = p
	vel = man_v
	return true

## Weak: he comes from a poor place, or he is being left behind.
static func judge(p: Vector2, man_v: Vector2, b: Vector2, hv: Vector2, bull_v: Vector2) -> String:
	var f := (p - b).dot(hv)
	var away := man_v.dot((p - b).normalized())
	if f < -82.0 or f > 24.0 or away > 110.0 or (bull_v - man_v).length() > 290.0:
		return "weak"
	return "clean"

## One tick. Returns "" while under way, then "clean", "weak", "miss" or "horn" once.
func step(dt: float, p: Vector2, b: Vector2, hv: Vector2, bull_v: Vector2) -> String:
	t += dt
	var goal := b + (hv * 88.0 if kind == "horn" else left_of(hv) * side * FLY_OUT)
	if kind == "hop":
		goal = fixed
		bull_v = Vector2.ZERO
	if phase == "crouch":
		# The last step: he plants and keeps most of his speed.
		at = p + v0 * dt * .7
		vel = v0
		if t >= CROUCH:
			phase = "air"
			t = 0.0
			from = at
			# Long enough that he never moves much faster than he ran, the bull's travel included.
			var fly := maxf(v0.length() + 40.0, 270.0)
			dur = .3
			for k in 3:
				dur = clampf(from.distance_to(goal + bull_v * dur) / fly, .22, .52)
			# His own effort is limited by his reach. The bull's travel comes on top.
			guess = from + (goal - from).limit_length(reach(v0.length())) + bull_v * dur
			pace = from.distance_to(guess) / dur
			arc = lerpf(.36, .66, clampf(v0.length() / 420.0, 0.0, 1.0))
		return ""
	u = clampf(t / dur, 0.0, 1.0)
	var want := goal + bull_v * (dur - t)
	var end := guess + (want - guess).limit_length(assist)
	# Curved path: it leaves along his run and arrives with the bull.
	var m0 := v0 * dur
	var m1 := bull_v * dur + (end - from) * .25
	var u2 := u * u
	var u3 := u2 * u
	var next := from * (2 * u3 - 3 * u2 + 1) + m0 * (u3 - 2 * u2 + u) + end * (-2 * u3 + 3 * u2) + m1 * (u3 - u2)
	vel = (next - at) / dt
	at = next
	height = arc * 4.0 * u * (1.0 - u)
	if kind == "horn" and u >= .7 and u < 1.0:
		return "horn"
	if u < 1.0:
		return ""
	phase = ""
	height = 0.0
	return "miss" if kind in ["horn", "hop"] or at.distance_to(goal) > CONTACT else kind

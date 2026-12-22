extends LessonScreen
## Guard the Hump: a catcher circles your bull, feints and comes in. Turn the horns to him before he arrives.

const TRIES := 6
const FAR := 4.2
const TOUCH := 1.5
const ARC := 0.80      # half of the angle in front that the horns protect, radians

var _good := 0
var _done := 0
var _ang := 0.0        # where the man stands around the bull
var _sway := 1.0
var _wait := 1.2
var _dist := FAR
var _coming := false
var _feint := false
var _note := ""
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	super()
	lesson = "guard"
	hint = "Turn your bull with A and D. Face the catcher before he reaches the hump. He may feint."

func open_lesson() -> void:
	_rng.randomize()
	stage.bull.position = Vector3.ZERO
	_yaw = PI / 2.0
	stage.veeran.visible = true
	stage.camera.position = Vector3(11.4, 8.6, 0)
	stage.camera.look_at(Vector3(-1.2, 0, 0))
	_next_try()
	_place()

func _next_try() -> void:
	_coming = false
	_feint = _rng.randf() < 0.45
	_dist = FAR
	_wait = _rng.randf_range(0.8, 1.5)
	_sway = 1.0 if _rng.randf() < 0.5 else -1.0
	_ang = _yaw + _sway * _rng.randf_range(1.3, 2.7)

func step(dt: float) -> void:
	turn(dt, steer())

func turn(dt: float, s: float) -> void:
	_time += dt
	_yaw -= s * (1.5 + 0.9 * int(gs().bull().agility) / 100.0) * dt
	if absf(s) > 0.05:
		play(stage._bull_anim, "pivot_right" if s > 0.0 else "pivot_left")
	else:
		play(stage._bull_anim, "idle_breathe")
	_wait -= dt
	if not _coming:
		_ang += _sway * 0.55 * dt
		if _wait <= 0.0:
			_coming = true
			RevampUI.sound("click")
	else:
		_dist -= 2.5 * dt
		if _feint and _dist < FAR - 1.0:   # he breaks off and swings to the other side
			_feint = false
			_coming = false
			_sway = -_sway
			_wait = 0.55
			_dist = FAR - 0.6
			_ang += _sway * 0.7
		elif _dist <= TOUCH:
			var safe := absf(wrapf(_ang - _yaw, -PI, PI)) < ARC
			_good += int(safe)
			_done += 1
			_note = "He turned away" if safe else "He touched the hump"
			RevampUI.sound("confirm" if safe else "error")
			if _done >= TRIES:
				finish_with(_good)
				return
			_next_try()
	_place()
	_hud.text = "%s     %s" % [RevampUI.t("Guarded %d / %d") % [_good, _done], RevampUI.t("He comes!" if _coming else _note)]

func _place() -> void:
	stage.bull.rotation.y = _yaw
	var out := Vector3(sin(_ang), 0, cos(_ang))
	var man: Node3D = stage.veeran
	man.position = man.position.lerp(out * _dist, 0.35) if _time > 0.1 else out * _dist
	man.rotation.y = atan2(-out.x, -out.z)
	play(stage._man_anim, "Sprint" if _coming else "Walk")

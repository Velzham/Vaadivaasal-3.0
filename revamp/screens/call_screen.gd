extends LessonScreen
## Call and Follow: walk from mark to mark and keep the bull with you. SPACE calls him when he looks away.

const MARKS := [Vector3(-3.2, 0, 1.9), Vector3(1.4, 0, 2.7), Vector3(3.6, 0, 0.2), Vector3(1.0, 0, -2.6), Vector3(-3.8, 0, -1.6)]
const LIMIT := 50.0
const WALK := 1.75
const NEAR := 2.7      # the bull must be this close when Veeran stands on a mark

var _mind := 0.45      # his attention, 0 to 1
var _cool := 0.0
var _done := 0
var _ring: MeshInstance3D

func _init() -> void:
	super()
	lesson = "call"
	hint = "Walk to the ring with W A S D. Press SPACE to call him when he looks away. Do not call too often."

func open_lesson() -> void:
	stage.bull.position = Vector3(-4.9, 0, -1.6)
	_yaw = 1.2
	stage.bull.rotation.y = _yaw
	stage.veeran.visible = true
	stage.veeran.position = Vector3(-2.8, 0, -0.4)
	stage.camera.position = Vector3(12.2, 8.8, 0)   # the whole walk stays below the header
	stage.camera.look_at(Vector3(-1.4, 0, 0))
	_ring = MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.72
	t.outer_radius = 0.84
	t.material = StandardMaterial3D.new()
	t.material.albedo_color = RevampTheme.color("accent")
	_ring.mesh = t
	_props.add_child(_ring)
	_ring.position = MARKS[0]

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and (e as InputEventKey).keycode == KEY_SPACE and _count <= 0.0:
		call_him()
		get_viewport().set_input_as_handled()

func call_him() -> void:
	if _over:
		return
	if _cool > 0.0:   # nagging makes him listen less
		_mind = maxf(0.0, _mind - 0.25)
		RevampUI.sound("error")
	else:
		_mind = minf(1.0, _mind + 0.55 + 0.25 * int(gs().bull().uravu) / 100.0)
		RevampUI.sound("confirm")
	_cool = 1.6

func step(dt: float) -> void:
	# The camera looks along -X: right on the screen is -Z, up is -X.
	walk(dt, Vector3(float(down(DOWN)) - float(down(UP)), 0, float(down(LEFT)) - float(down(RIGHT))))

## One step of the lesson. The test drives it with its own hand.
func walk(dt: float, dir: Vector3) -> void:
	_time += dt
	_cool = maxf(0.0, _cool - dt)
	var b: Dictionary = gs().bull()
	_mind = maxf(0.0, _mind - dt * (0.17 - 0.05 * int(b.uravu) / 100.0 - 0.04 * int(b.arivu) / 100.0))
	var man: Node3D = stage.veeran
	if dir.length() > 0.1:
		dir = dir.normalized()
		man.position += dir * WALK * dt
		man.position.x = clampf(man.position.x, -5.0, 4.6)
		man.position.z = clampf(man.position.z, -3.9, 3.9)
		man.rotation.y = lerp_angle(man.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-10.0 * dt))
		play(stage._man_anim, "Walk")
	else:
		play(stage._man_anim, "Idle")
	var bull: Node3D = stage.bull
	var to: Vector3 = man.position - bull.position
	var listens := _mind > 0.25
	if listens and to.length() > 1.9:
		var want := atan2(to.x, to.z)
		_yaw = rotate_toward(_yaw, want, 1.7 * dt)
		var pace := 1.75 * clampf(cos(wrapf(want - _yaw, -PI, PI)), 0.15, 1.0)
		bull.position += Vector3(sin(_yaw), 0, cos(_yaw)) * pace * dt
		play(stage._bull_anim, "walk_slow", 1.6 * pace / 1.75)
	else:
		play(stage._bull_anim, "idle_breathe" if listens else "sniff_ground")
	bull.rotation.y = _yaw
	if _ring.position.distance_to(man.position) < 0.85 and to.length() < NEAR:
		_done += 1
		RevampUI.sound("confirm")
		if _done < MARKS.size():
			_ring.position = MARKS[_done]
	_hud.text = "%s     %s     %s" % [RevampUI.t("Rings %d / %d") % [_done, MARKS.size()], RevampUI.t("He listens" if listens else "He looks away. Call him"), RevampUI.t("Time %d") % ceili(maxf(0.0, LIMIT - _time))]
	if _done >= MARKS.size() or _time >= LIMIT:
		finish_with(_done)

extends LessonScreen
## Pole Weave: steer your own animal through gates around the ring. A/D or arrows, or hold the left or right half.

const GATES := 16
const HALF := 0.95        # half of a gate's opening, metres
const RADII := Vector2(5.4, 2.75)
const LIMIT := 40.0
const TROT_STRIDE := 1.55 # metres a second at clip speed 1 on the calf-size rig, see GrazingStage

var _gates: Array = []    # {node, at, along, state}
var _next := 0
var _passed := 0
var _cam_yaw := 0.0

func _init() -> void:
	super()
	lesson = "weave"
	hint = "Steer him through every gate. A and D, or the arrow keys."

func open_lesson() -> void:
	stage.veeran.visible = false
	for i in GATES:
		var a := TAU * (i % 8 + 1) / 8.0 + (0.0 if i < 8 else TAU / 16.0)
		var side := 0.45 if i % 2 == 0 else -0.45
		var out := Vector3(cos(a), 0, sin(a))
		var at := Vector3(cos(a) * (RADII.x + side), 0, sin(a) * (RADII.y + side * 0.7))
		var along := Vector3(-sin(a) * RADII.x, 0, cos(a) * RADII.y).normalized()
		_gates.append({"node": _gate(at, along.cross(Vector3.UP)), "at": at, "along": along, "out": out})
	var start := Vector3(RADII.x, 0, 0)
	stage.bull.position = start
	_yaw = atan2(0.0, 1.0)
	_cam_yaw = _yaw
	_colour()
	_place(1.0)

func _gate(at: Vector3, across: Vector3) -> Node3D:
	var g := Node3D.new()
	g.position = at
	for s in [-1.0, 1.0]:
		var m := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.height = 1.5
		cyl.top_radius = 0.045
		cyl.bottom_radius = 0.06
		m.mesh = cyl
		m.material_override = StandardMaterial3D.new()
		m.position = across * s * (HALF + 0.15) + Vector3(0, 0.75, 0)
		g.add_child(m)
	_props.add_child(g)
	return g

func _colour() -> void:
	for i in _gates.size():
		var c := RevampTheme.color("bamboo")
		if i == _next:
			c = RevampTheme.color("accent")
		elif i == _next + 1:
			c = RevampTheme.color("gold")
		_gates[i].node.visible = i >= _next and i < _next + 4
		for m in _gates[i].node.get_children():
			m.material_override.albedo_color = c

func step(dt: float) -> void:
	run(dt, steer())

## One step of the lesson. The test drives it with its own steering.
func run(dt: float, s: float) -> void:
	var b: Dictionary = gs().bull()
	var v := 2.1 + 0.8 * int(b.speed) / 100.0
	_time += dt
	_yaw -= s * (1.9 + 0.9 * int(b.agility) / 100.0) * dt
	var fwd := Vector3(sin(_yaw), 0, cos(_yaw))
	var bull: Node3D = stage.bull
	bull.position += fwd * v * dt
	bull.position.x = clampf(bull.position.x, -7.4, 7.4)
	bull.position.z = clampf(bull.position.z, -4.3, 4.3)
	var g: Dictionary = _gates[_next]
	var rel: Vector3 = bull.position - g.at
	# Past the line of the gate: inside the poles counts, outside is a miss.
	if rel.dot(g.along) > 0.0 and rel.length() < 3.0:
		var hit := absf(rel.dot(g.along.cross(Vector3.UP))) <= HALF
		_passed += int(hit)
		_next += 1
		RevampUI.sound("confirm" if hit else "error")
		if _next < GATES:
			_colour()
	_hud.text = RevampUI.t("Gates %d / %d     Time %d") % [_passed, GATES, ceili(maxf(0.0, LIMIT - _time))]
	_place(dt)
	if _next >= GATES or _time >= LIMIT:
		finish_with(_passed)

func _place(dt: float) -> void:
	var bull: Node3D = stage.bull
	bull.rotation.y = _yaw
	if _count <= 0.0:
		play(stage._bull_anim, "trot", 2.4 / (TROT_STRIDE * bull.scale.y / 0.8))
	_cam_yaw = lerp_angle(_cam_yaw, _yaw, 1.0 - exp(-3.0 * dt))
	var back_dir := -Vector3(sin(_cam_yaw), 0, cos(_cam_yaw))
	stage.camera.position = bull.position + back_dir * 5.0 + Vector3(0, 5.6, 0)
	stage.camera.look_at(bull.position - back_dir * 2.6)

extends Node3D

const TAMARIND := Vector3(26.0, 0, 15.0)
var camera := Camera3D.new()
var eyelids := ColorRect.new()
var age := 0.0
var yaw := 0.0
var pitch := 0.0
var rise := 0.0
var finger := -1
var pointer_down := false
var speed := 0.0

func _ready() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("82b5ce")
	sky.sky_horizon_color = Color("ffe5bd")
	environment.sky.sky_material = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("fff1d7")
	environment.ambient_light_energy = 0.52
	camera.environment = environment
	camera.fov = 66
	add_child(camera)
	camera.current = true
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-27, -52, 0)
	sun.light_color = Color("ffda99")
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	add_child(sun)
	shape(self, Vector3(0, -0.1, 0), Vector3(170, 0.2, 170), "a6a965", true)
	tree_at(Vector3(-1.9, 0, 0.8), true)
	tree_at(TAMARIND, false)
	for i in 20:
		var a := i * TAU / 20
		shape(self, Vector3(sin(a), 0, cos(a)) * 62, Vector3(33, 6 + i % 5, 25), "829264")
	eyelids.color = Color.BLACK
	eyelids.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(eyelids)
	eyelids.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func shape(parent: Node, pos: Vector3, size: Vector3, color: String, box := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new() if box else SphereMesh.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color)
	part.material_override = material
	part.position = pos
	part.scale = size
	parent.add_child(part)
	return part

func tree_at(base: Vector3, banyan: bool) -> void:
	var width := 1.4 if banyan else 0.9
	shape(self, base + Vector3.UP * 2, Vector3(width, 4, width), "725036", true)
	for i in 7:
		var a := i * TAU / 7
		var rim := Vector3(sin(a), 0, cos(a)) * (2.6 if banyan else 1.65)
		shape(self, base + rim + Vector3.UP * (4.6 + 0.4 * sin(3*a)), Vector3(6, 3.9, 6), "567535" if banyan else "6f843c")
		if banyan and rim.x < 1.5:
			shape(self, base + rim + Vector3.UP * 2, Vector3(0.16, 4, 0.16), "826346", true)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pointer_down = event.pressed
	elif event is InputEventMouseMotion and (pointer_down or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
		look(event.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventScreenTouch:
		if event.pressed and finger == -1:
			finger = event.index
		elif not event.pressed and event.index == finger:
			finger = -1
	elif event is InputEventScreenDrag and finger == event.index:
		look(event.relative)

func look(motion: Vector2) -> void:
	yaw -= motion.x * 0.004
	pitch = clampf(pitch - motion.y * 0.004, -1.1, 1.25)

func _process(delta: float) -> void:
	age += delta
	var sit := smoothstep(0.9, 3.0, age)
	eyelids.color.a = 1.0 - smoothstep(0.18, 1.15, age)
	look(Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down") * delta * 380)
	var axes := Vector2(int(Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_A)),
		int(Input.is_key_pressed(KEY_S)) - int(Input.is_key_pressed(KEY_W))).normalized()
	speed = axes.length() * 1.4 if age >= 3.0 else 0.0
	if speed > 0:
		rise = minf(1.0, rise + delta * 1.5)
	var next := camera.position.slide(Vector3.UP) + Vector3(axes.x, 0, axes.y).rotated(Vector3.UP, yaw) * speed * delta
	if next.distance_to(TAMARIND) > 0.85 and next.distance_to(Vector3(-1.9, 0, 0.8)) > 1.2:
		camera.position = next.limit_length(43)
	camera.position.y = 0.32 + sit * 0.72 + rise * 0.54
	camera.rotation = Vector3(lerpf(0.27, -0.26, sit) + pitch, yaw, (1.0 - sit) * -0.32)

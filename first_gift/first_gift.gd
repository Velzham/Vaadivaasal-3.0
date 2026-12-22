extends Node3D

signal first_gift_chosen(animal_id: String, name: String, is_adult: bool)

const TAMARIND := Vector3(26.0, 0, 15.0)
var camera := Camera3D.new()
var eyelids := ColorRect.new()
var age := 0.0
var yaw := 0.0
var pitch := 0.0
var rise := 0.0
var finger := -1
var pointer_down := false
var animals: Array[Node3D] = []
var heads: Array[Node3D] = []
var reaching := -1
var holding := false
var stroke := 0.0
var chosen := -1
var hand := Node3D.new()
var meter := ProgressBar.new()
var name_entry: LineEdit
var confirm: Button
var confirmed := false
var adult := Node3D.new()
var rig := BullRig.new()
var retreat := 0.0
var snort := AudioStreamPlayer3D.new()
var next_clue := 4.2
var ring := false
var idle := 0.0
var prompt := Label.new()
var walk_finger := -1
var walk_origin := Vector2.ZERO
var drag_walk := Vector2.ZERO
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
	calf("kangayam", Vector3(-0.22, 0, -1.42), "e5d9bb")
	calf("pulikulam", Vector3(2.5, 0, -4.8), "433936")
	add_grazer()
	camera.add_child(hand)
	hand.visible = false
	shape(hand, Vector3.ZERO, Vector3(0.105, 0.066, 0.17), "965634")
	shape(hand, Vector3(0.075, -0.09, 0.19), Vector3(0.089, 0.09, 0.54), "884727").rotation = Vector3(0.38, 0.32, 0)
	var dot := ColorRect.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dot)
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.size = Vector2(4, 4)
	dot.position -= dot.size / 2
	add_child(meter)
	meter.set_anchors_preset(Control.PRESET_CENTER)
	meter.position += Vector2(-50, 36)
	meter.size = Vector2(100, 8)
	meter.show_percentage = false
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter.visible = false
	prompt.text = "அருகில் சென்று அழுத்திப் பிடிக்கவும்"
	var tamil := SystemFont.new()
	tamil.font_names = PackedStringArray(["Tamil Sangam MN", "Noto Sans Tamil"])
	prompt.add_theme_font_override("font", tamil)
	prompt.add_theme_font_size_override("font_size", 23)
	prompt.add_theme_constant_override("outline_size", 5)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(prompt)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	prompt.position.y -= 92
	prompt.hide()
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
	idle = 0
	prompt.hide()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and (name_entry != null and name_entry.has_focus()):
			name_entry.release_focus()
		pointer_down = event.pressed
		reach(pointer_down)
	elif event is InputEventKey and event.keycode in [KEY_E, KEY_SPACE] and not event.echo:
		reach(event.pressed)
	elif event is InputEventMouseMotion and (pointer_down or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
		look(event.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventScreenTouch:
		if event.pressed and event.position.x < get_viewport().get_visible_rect().size.x * 0.28 and walk_finger == -1:
			walk_finger = event.index
			walk_origin = event.position
		elif not event.pressed and event.index == walk_finger:
			walk_finger = -1
			drag_walk = Vector2.ZERO
		elif event.pressed and finger == -1:
			finger = event.index
			reach(true)
		elif not event.pressed and event.index == finger:
			finger = -1
			reach(false)
	elif event is InputEventScreenDrag and walk_finger == event.index:
		drag_walk = ((event.position - walk_origin) / 90).limit_length()
	elif event is InputEventScreenDrag and finger == event.index:
		look(event.relative)

func look(motion: Vector2) -> void:
	yaw -= motion.x * 0.004
	pitch = clampf(pitch - motion.y * 0.004, -1.1, 1.25)

func _process(delta: float) -> void:
	age += delta
	var sit := smoothstep(0.9, 3.0, age)
	eyelids.color.a = 1.0 - smoothstep(0.18, 1.15, age)
	var typing := name_entry != null and name_entry.has_focus()
	var turning := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if not typing:
		look(turning * delta * 380)
	var axes := Vector2(int(Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_A)),
		int(Input.is_key_pressed(KEY_S)) - int(Input.is_key_pressed(KEY_W))).normalized()
	axes = (axes + drag_walk).limit_length()
	if typing:
		axes = Vector2.ZERO
	speed = axes.length() * (3.8 if Input.is_key_pressed(KEY_SHIFT) else 1.4) if age >= 3.0 else 0.0
	idle = 0.0 if speed > 0 or holding or turning != Vector2.ZERO or pointer_down or finger >= 0 else idle + delta
	prompt.visible = chosen < 0 and idle >= 8
	if speed > 0:
		rise = minf(1.0, rise + delta * 1.5)
	var next := camera.position.slide(Vector3.UP) + Vector3(axes.x, 0, axes.y).rotated(Vector3.UP, yaw) * speed * delta
	if next.distance_to(TAMARIND) > 0.85 and next.distance_to(Vector3(-1.9, 0, 0.8)) > 1.2:
		camera.position = next.limit_length(43)
	camera.position.y = 0.32 + sit * 0.72 + rise * 0.54
	camera.rotation = Vector3(lerpf(0.27, -0.26, sit) + pitch, yaw, (1.0 - sit) * -0.32)
	for i in 2:
		move_calf(i, delta)
	move_grazer(delta)
	update_touch(delta)

func calf(id: String, pos: Vector3, coat: String) -> void:
	var body := Node3D.new()
	body.name = id
	body.position = pos
	add_child(body)
	animals.append(body)
	shape(body, Vector3(0, 0.59, 0), Vector3(0.48, 0.5, 1.0), coat)
	shape(body, Vector3(0, 0.79, 0.21), Vector3(0.33, 0.23, 0.34), coat)
	shape(body, Vector3(0, 0.7, 0.36), Vector3(0.32, 0.4, 0.42), coat)
	var head := Node3D.new()
	body.add_child(head)
	heads.append(head)
	head.position = Vector3(0, 0.79, 0.54)
	shape(head, Vector3.ZERO, Vector3(0.34, 0.39, 0.39), coat)
	shape(head, Vector3(0, -0.1, 0.16), Vector3(0.28, 0.16, 0.17), "6d5449")
	for side in [-1, 1]:
		for end in [-1, 1]:
			var foot := Vector3(side * 0.135, 0, end * 0.28)
			shape(body, foot + Vector3.UP * 0.26, Vector3(0.088, 0.47, 0.1), coat, true)
			shape(body, foot + Vector3.UP * 0.04, Vector3(0.1, 0.08, 0.13), "38312a", true)
		shape(head, Vector3(side * 0.21, 0.08, 0), Vector3(0.23, 0.09, 0.12), coat).rotation.z = -side * 0.32
		shape(head, Vector3(side * 0.106, 0.04, 0.138), Vector3.ONE * 0.061, "171310")
		shape(head, Vector3(side * 0.065, -0.09, 0.234), Vector3.ONE * 0.033, "271e19")

func move_calf(i: int, delta: float) -> void:
	var body := animals[i]
	var head := heads[i]
	if i == 0 and age < 3:
		var nudge := pow(sin(age * 4.0), 2.0) * (1 - smoothstep(1.6, 2.9, age))
		head.position.y = 0.79 - 0.31 * (1 - smoothstep(1.4, 2.9, age))
		head.position.z = 0.54 + 0.21 * nudge
		body.rotation.y = 0.16
		return
	var offset := camera.position.slide(Vector3.UP) - body.position
	if chosen >= 0:
		if chosen == i:
			follow(body, offset, delta)
			head.rotation.z = 0
		else:
			head.position.y = move_toward(head.position.y, 0.22 + sin(age * 2) * 0.025, delta * 0.52)
			head.rotation.x = move_toward(head.rotation.x, 0.58, delta)
		return
	if offset.length() > 0.1:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(offset.x, offset.z), delta * 3)
	head.position.y = 0.79 + sin(age * (2 if i == 0 else 4)) * 0.025
	if i == 0 and offset.length() > 1.55 and offset.length() < 2.8:
		body.position += offset.normalized() * delta * 0.28
	elif i == 1:
		head.rotation.z = sin(age * 2) * 0.19
		if offset.length() > 3:
			body.position.x = move_toward(body.position.x, 2.5 + 0.32 * sin(age * 1.8), delta * 0.55)
		elif offset.length() < 1.35:
			body.position -= offset.normalized() * delta * 0.7

func in_reach(i: int) -> bool:
	if i == 2 and (speed > 1.5 or retreat > 0):
		return false
	var offset := heads[i].global_position - camera.global_position
	return offset.length() < 1.52 and -camera.global_basis.z.dot(offset.normalized()) > 0.932

func reach(pressed: bool) -> void:
	if not pressed:
		holding = false
		reaching = -1
		stroke = 0
		hand.hide()
		meter.hide()
	elif not holding and chosen < 0 and age >= 3:
		for i in animals.size():
			if in_reach(i):
				holding = true
				reaching = i
				break

func update_touch(delta: float) -> void:
	if reaching < 0:
		return
	if not in_reach(reaching):
		reach(false)
		return
	stroke += delta
	meter.show()
	meter.value = stroke / 3.0 * 100
	hand.show()
	var target := camera.to_local(heads[reaching].global_position)
	target += Vector3(0.05, 0.12, 0.19 + 0.06 * sin(7 * stroke))
	hand.position = Vector3(0.25, -0.35, -0.45).lerp(target, smoothstep(0, 0.44, stroke))
	if stroke >= 3:
		chosen = reaching
		reach(false)
		show_naming()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		pointer_down = false
		walk_finger = -1
		drag_walk = Vector2.ZERO
		finger = -1
		reach(false)

func follow(body: Node3D, offset: Vector3, delta: float) -> void:
	body.rotation.y = lerp_angle(body.rotation.y, atan2(offset.x, offset.z), delta * 4)
	var distance := 1.7 if chosen < 2 else 2.85
	body.position += offset.normalized() * minf(maxf(offset.length() - distance, 0), delta * 2.5)

func show_naming() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	name_entry = LineEdit.new()
	confirm = Button.new()
	var row := HBoxContainer.new()
	add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.position.y -= 88
	row.add_child(name_entry)
	name_entry.placeholder_text = "Name"
	name_entry.max_length = 32
	name_entry.custom_minimum_size = Vector2(245, 46)
	row.add_child(confirm)
	confirm.text = "Confirm"
	confirm.disabled = true
	name_entry.text_changed.connect(func(value: String): confirm.disabled = value.strip_edges().is_empty())
	name_entry.text_submitted.connect(func(_value: String): submit())
	confirm.pressed.connect(submit)

func submit() -> void:
	if confirmed:
		get_tree().change_scene_to_file("res://revamp/main.tscn")
		return
	var value := name_entry.text.strip_edges()
	if value.is_empty():
		return
	confirmed = true
	name_entry.text = value
	name_entry.editable = false
	name_entry.release_focus()
	confirm.text = "Continue"
	first_gift_chosen.emit(str(animals[chosen].name), value, chosen == 2)

func add_grazer() -> void:
	adult.name = "kangayam_adult"
	add_child(adult)
	animals.append(adult)
	adult.position = TAMARIND.normalized() * 28.0
	adult.rotation.y = deg_to_rad(-120)
	var model: Node3D = preload("res://rigs/bull_rig.glb").instantiate()
	adult.add_child(model)
	CharacterSkin.apply_bull(model)
	model.scale = Vector3.ONE * 1.49
	var skeleton: Skeleton3D = model.find_child("Skeleton3D", true, false)
	rig.P = preload("res://data/bull_m1.tres").duplicate()
	rig.P.threat_head_low = 1.0
	skeleton.add_child(rig)
	var muzzle := Marker3D.new()
	adult.add_child(muzzle)
	muzzle.position = Vector3(0, 0.94, 1.32)
	heads.append(muzzle)
	adult.add_child(snort)
	snort.bus = "SFX"
	snort.unit_size = 15
	snort.stream = breath_sound()

func move_grazer(delta: float) -> void:
	var offset := camera.position.slide(Vector3.UP) - adult.position
	var before := adult.position
	if chosen == 2:
		follow(adult, offset, delta)
	elif chosen < 0:
		if age >= next_clue:
			if ring:
				Audio.arena_sound(adult, true)
			else:
				snort.play()
			next_clue = age + (7.0 if ring else 2.4)
			ring = not ring
		if speed > 1.5 and offset.length() < 6:
			retreat = 1.3
		elif offset.length() < 7 and retreat <= 0:
			adult.rotation.y = lerp_angle(adult.rotation.y, atan2(offset.x, offset.z), delta * 1.6)
		if retreat > 0:
			var away := -offset.normalized()
			if adult.position.distance_to(TAMARIND) < 1.65 or adult.position.length() > 38:
				away = away.rotated(Vector3.UP, PI * 0.58)
			adult.position += away * delta * 1.55
			retreat = maxf(0, retreat - delta)
	rig.velocity = (adult.position - before) / maxf(delta, 0.0001)
	var grazing := chosen != 2 and (chosen >= 0 or offset.length() > 5)
	rig.threat = move_toward(rig.threat, 0.95 + 0.05 * sin(age * 2) if grazing else 0.16, delta)
	heads[2].position.y = 1.2 - 0.68 * rig.threat

# Short filtered noise burst for the greybox spatial cue.
func breath_sound() -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(24000)
	var breath := 0.0
	var rng := RandomNumberGenerator.new()
	for i in 12000:
		var t := i / 12000.0
		breath = lerpf(breath, rng.randf_range(-1, 1), 0.23)
		var pulse := 0.76 + 0.24 * sin(105 * t - 28 * t * t)
		var envelope := smoothstep(0, 0.09, t) * (1 - smoothstep(0.18, 1, t))
		data.encode_s16(2 * i, int(32000 * breath * pulse * envelope))
	clip.data = data
	return clip

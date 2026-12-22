class_name BullPreview3D
extends PanelContainer
## Single reusable live 3D Stride03 preview inside a SubViewportContainer.
## Supports drag-to-rotate, optional mouse-wheel zoom, and reaction clips for care/training.

@export var zoom_enabled: bool = true
@export var auto_rotate_speed: float = 0.25

var holder: SubViewportContainer
var vp: SubViewport
var pivot: Node3D
var cam: Camera3D
var bull_node: Node3D
var anim: AnimationPlayer
var hint_lbl: Label

var yaw: float = deg_to_rad(-55.0)
var zoom_dist: float = 4.6
var dragging: bool = false
var _reaction_left: float = 0.0
var _master_anim: String = ""
var _clips_loaded: bool = false

func _ready():
	theme_type_variation = "CardPanel"
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_viewport()

func _exit_tree():
	if vp:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _build_viewport():
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(box)

	holder = SubViewportContainer.new()
	holder.stretch = true
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(holder)

	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	holder.add_child(vp)

	# Arena-matched warm sunlight and ambient lighting
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(VVTheme.HEX_LIGHT_AMBIENT)
	env.ambient_light_energy = 0.45
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-41, -128, 0)
	sun.light_color = Color(VVTheme.HEX_LIGHT_SUN)
	sun.light_energy = 0.78
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.72
	sun.shadow_bias = 0.018
	sun.shadow_normal_bias = 0.35
	vp.add_child(sun)

	cam = Camera3D.new()
	cam.fov = 34.0
	vp.add_child(cam)
	_update_camera()

	# Warm terracotta-sand ring pedestal with brass rim
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.65
	cyl.bottom_radius = 1.75
	cyl.height = 0.14
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(VVTheme.SAND).darkened(0.18)
	dmat.roughness = 0.92
	disc.mesh = cyl
	disc.material_override = dmat
	disc.position = Vector3(0, -0.07, 0)
	vp.add_child(disc)

	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.62
	torus.outer_radius = 1.69
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = VVTheme.GOLD
	rmat.roughness = 0.45
	rmat.metallic = 0.35
	rim.mesh = torus
	rim.material_override = rmat
	rim.position = Vector3(0, 0.01, 0)
	vp.add_child(rim)

	pivot = Node3D.new()
	pivot.name = "Pivot"
	pivot.rotation.y = yaw
	vp.add_child(pivot)

	if ResourceLoader.exists("res://rigs/bull_rig.glb"):
		bull_node = load("res://rigs/bull_rig.glb").instantiate()
		bull_node.scale = Vector3.ONE * 1.12
		pivot.add_child(bull_node)
		CharacterSkin.apply_bull(bull_node)
		anim = bull_node.get_node_or_null("AnimationPlayer")
		if anim:
			for a in anim.get_animation_list():
				if a.begins_with("Delhi"):
					_master_anim = a
					var clip := anim.get_animation(a)
					if clip:
						clip.loop_mode = Animation.LOOP_LINEAR
					anim.play(a)
					anim.seek(2.1, true)
					break

	hint_lbl = Label.new()
	hint_lbl.text = "Drag to rotate • Scroll to zoom" if zoom_enabled else "Drag to rotate"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.add_theme_font_size_override("font_size", VVTheme.px(15))
	hint_lbl.modulate = VVTheme.MUTED
	box.add_child(hint_lbl)

func _update_camera():
	if cam == null:
		return
	var h := lerpf(1.75, 2.75, (zoom_dist - 3.3) / 2.7)
	cam.look_at_from_position(Vector3(0, h, zoom_dist), Vector3(0, 0.92, 0))

func set_bull_stats(b: Dictionary):
	# Subtle scale nuance by Udal (0.98..1.16); materials via CharacterSkin
	if bull_node == null or b.is_empty():
		return
	var udal := float(b.get("udal", 50))
	var sc := lerpf(1.04, 1.18, clampf(udal / 100.0, 0.0, 1.0))
	bull_node.scale = Vector3.ONE * sc

func set_preview_active(active: bool):
	visible = active
	if vp:
		vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if active else SubViewport.UPDATE_DISABLED
	set_process(active)

func zoom_by(delta: float):
	if not zoom_enabled:
		return
	zoom_dist = clampf(zoom_dist + delta, 3.3, 6.0)
	_update_camera()

func reset_view():
	yaw = deg_to_rad(-55.0)
	zoom_dist = 4.6
	_update_camera()
	if pivot:
		pivot.rotation.y = yaw

func play_reaction(clip_name: String, duration: float = 1.6):
	if anim == null or bull_node == null:
		return
	_ensure_extra_clips()
	if anim.has_animation(clip_name):
		_reaction_left = duration
		anim.play(clip_name, 0.2)
	elif _master_anim != "":
		anim.play(_master_anim, 0.2)

func _ensure_extra_clips():
	if _clips_loaded or anim == null:
		return
	_clips_loaded = true
	var lib := anim.get_animation_library("")
	if lib == null:
		return
	if ResourceLoader.exists("res://bull/clips_trellis.glb"):
		var n: Node = load("res://bull/clips_trellis.glb").instantiate()
		var src: AnimationPlayer = n.get_node_or_null("AnimationPlayer")
		if src:
			for wanted in ["weight_shift", "head_lower_raise", "snort", "head_toss", "paw_ground", "alert_scan", "trot", "idle_breathe"]:
				if src.has_animation(wanted) and not lib.has_animation(wanted):
					var c := src.get_animation(wanted).duplicate()
					c.loop_mode = Animation.LOOP_LINEAR
					lib.add_animation(wanted, c)
		n.queue_free()

func _process(dt: float):
	if not visible:
		return
	if anim:
		if _reaction_left > 0.0:
			_reaction_left -= dt
			if _reaction_left <= 0.0 and _master_anim != "":
				anim.play(_master_anim, 0.3)
				anim.seek(61.0 / 30.0, true)
		elif _master_anim != "" and anim.current_animation == _master_anim:
			if anim.current_animation_position > 138.0 / 30.0 or anim.current_animation_position < 61.0 / 30.0:
				anim.seek(61.0 / 30.0, true)
	if not dragging:
		yaw += dt * auto_rotate_speed
	if pivot:
		pivot.rotation.y = yaw

func _gui_input(ev: InputEvent):
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			dragging = ev.pressed
			if ev.pressed:
				accept_event()
		elif zoom_enabled and ev.pressed:
			if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
				zoom_by(-0.28)
				accept_event()
			elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				zoom_by(0.28)
				accept_event()
	elif ev is InputEventMouseMotion and dragging:
		yaw += ev.relative.x * 0.012
		accept_event()
	elif ev is InputEventScreenTouch:
		dragging = ev.pressed
	elif ev is InputEventScreenDrag and dragging:
		yaw += ev.relative.x * 0.012

func _input(ev: InputEvent):
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
		dragging = false

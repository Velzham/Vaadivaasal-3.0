extends Node3D
## Bull Motion Lab: Anatomically constrained 3D pose editor, biomechanical motion
## synthesizer, timeline previewer, and Godot Animation exporter on the Stride03 Kangayam rig.

const SCALE := 1.49
const CAM_PRESETS := {
	"side": {"yaw": PI * 0.5, "pitch": 0.10, "dist": 4.8, "focus": Vector3(0.0, 0.92, 0.0), "ortho": false},
	"front": {"yaw": 0.0, "pitch": 0.08, "dist": 4.4, "focus": Vector3(0.0, 0.92, 0.1), "ortho": false},
	"rear": {"yaw": PI, "pitch": 0.10, "dist": 4.4, "focus": Vector3(0.0, 0.92, -0.1), "ortho": false},
	"top": {"yaw": 0.0, "pitch": 1.54, "dist": 5.2, "focus": Vector3(0.0, 0.80, 0.0), "ortho": false},
	"persp": {"yaw": 0.72, "pitch": 0.24, "dist": 4.9, "focus": Vector3(0.0, 0.92, 0.05), "ortho": false},
	"opposite": {"yaw": -PI * 0.5, "pitch": 0.10, "dist": 4.8, "focus": Vector3(0.0, 0.92, 0.0), "ortho": false},
}

var bull_root: Node3D
var sk: Skeleton3D
var mesh_inst: MeshInstance3D
var anim_player: AnimationPlayer
var gizmos: LabGizmos

var profile: BullAnatomyProfile
var solver := BullConstraintSolver.new()
var synth: BullMotionSynthesizer
var exporter := BullMotionExporter.new()
var adapter := BullLabClipAdapter.new()

var current_pose: BullPose
var start_pose: BullPose
var end_pose: BullPose
var intermediate_poses: Array[Dictionary] = []
var last_validation: Dictionary = {}

var undo_stack: Array[BullPose] = []
var redo_stack: Array[BullPose] = []

var spec := BullMotionSpec.new()
var active_synth: Dictionary = {}
var compare_a_synth: Dictionary = {}
var showing_compare_a := false

# Playback state
var mode_playback := false
var playing := false
var play_time := 0.0
var play_speed := 1.0
var adapter_replay_active := false

# Viewport interaction state
var camera := Camera3D.new()
var cam_yaw := 0.72
var cam_pitch := 0.24
var cam_dist := 4.9
var cam_focus := Vector3(0.0, 0.92, 0.05)
var orbiting := false
var panning := false
var dragging_ik := false
var selected_bone := "neck1"
var selected_handle := ""
var drag_plane_y := 0.0
var drag_last_world := Vector3.ZERO
var show_skeleton := true
var show_contacts := true
var ui_visible := true

# UI references
var ui := CanvasLayer.new()
var left_panel: PanelContainer
var right_panel: PanelContainer
var bottom_bar: PanelContainer
var top_bar: PanelContainer
var status_label: Label
var violation_label: Label
var bone_select: OptionButton
var posture_select: OptionButton
var hoist_pitch: HSlider
var hoist_yaw: HSlider
var hoist_twist: HSlider
var lbl_pitch: Label
var lbl_yaw: Label
var lbl_twist: Label
var hoof_checks: Array[CheckBox] = []
var weight_bars: Array[ProgressBar] = []
var pose_name_edit: LineEdit
var pose_list: ItemList
var inter_phase_spin: SpinBox
var inter_list: ItemList
var template_select: OptionButton
var template_desc: Label
var director_sliders: Dictionary = {}
var synth_info_label: Label
var timeline_slider: HSlider
var time_readout: Label
var clip_id_edit: LineEdit
var compare_label: Label
var btn_compare_toggle: Button
var _updating_ui := false

func _ready() -> void:
	_build_world()
	_spawn_bull()
	_init_lab_engine()
	_build_ui()
	_apply_cam_preset("persp")
	_refresh_all()
	_handle_scripted_env()

func ground_y(_x: float, _z: float) -> float:
	return 0.0

func _build_world() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("467f98")
	sm.sky_horizon_color = Color("e8c494")
	sm.ground_horizon_color = Color("c58c55")
	sm.ground_bottom_color = Color("8b5a2f")
	sky.sky_material = sm
	env.environment.sky = sky
	env.environment.background_mode = Environment.BG_SKY
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.environment.ambient_light_energy = 0.6
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-44, -125, 0)
	sun.light_color = Color("fff2dc")
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 24.0
	sun.shadow_bias = 0.02
	add_child(sun)

	var plane := PlaneMesh.new()
	plane.size = Vector2(28.0, 28.0)
	var floor_mi := MeshInstance3D.new()
	floor_mi.mesh = plane
	var sh := Shader.new()
	sh.code = """shader_type spatial;
varying vec3 wp;
float hash(vec2 v){return fract(sin(dot(v,vec2(34.72,81.63)))*4375.54);}
float noise(vec2 v){vec2 a=floor(v),b=smoothstep(vec2(0.),vec2(1.),fract(v));
 return mix(mix(hash(a),hash(a+vec2(1,0)),b.x),mix(hash(a+vec2(0,1)),hash(a+1.),b.x),b.y);}
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 float grit=noise(wp.xz*52.);
 float n=noise(wp.xz*1.6)*.28+grit*.30+.14;
 vec3 clay=mix(vec3(.44,.25,.12),vec3(.76,.49,.26),n);
 vec2 g=abs(fract(wp.xz)-.5);
 float line=1.-smoothstep(.486,.496,max(g.x,g.y));
 vec2 g5=abs(fract(wp.xz*0.2)-.5);
 float major=1.-smoothstep(.492,.498,max(g5.x,g5.y));
 ALBEDO=mix(clay*.72,clay,line)*mix(0.84,1.0,major);
 ROUGHNESS=1.;}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	floor_mi.material_override = mat
	add_child(floor_mi)

	add_child(camera)
	camera.fov = 40.0
	camera.near = 0.05
	camera.far = 120.0
	camera.current = true

	gizmos = LabGizmos.new()
	add_child(gizmos)

func _spawn_bull() -> void:
	bull_root = load("res://rigs/bull_rig.glb").instantiate()
	add_child(bull_root)
	bull_root.scale = Vector3.ONE * SCALE
	sk = bull_root.find_child("Skeleton3D", true, false) as Skeleton3D
	mesh_inst = sk.find_child("Bull", true, false) as MeshInstance3D
	anim_player = bull_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim_player != null:
		anim_player.stop()

func _init_lab_engine() -> void:
	profile = BullMotionExporter.load_or_create_profile()
	solver.ground_fn = ground_y
	solver.setup_from_skeleton(sk, profile)
	solver.enforce_mandatory = true # Mandatory in normal authoring mode
	synth = BullMotionSynthesizer.new(solver)
	BullMotionExporter.seed_default_poses(solver)

	current_pose = solver.create_neutral_pose()
	start_pose = current_pose.duplicate_pose()
	end_pose = BullMotionExporter.load_pose("alert_ready")
	if end_pose == null:
		end_pose = current_pose.duplicate_pose()

	spec.action_type = "paw"
	spec.duration = 2.2
	spec.fps = 30
	spec.start_pose = start_pose.duplicate_pose()
	spec.end_pose = end_pose.duplicate_pose()

	adapter.attach(bull_root, anim_player, null, null, null)
	_apply_and_validate_pose(current_pose, false)

# ------------------------------------------------------------------ Pose & Synthesis Core

func _push_undo() -> void:
	if current_pose == null:
		return
	undo_stack.append(current_pose.duplicate_pose())
	if undo_stack.size() > 60:
		undo_stack.pop_front()
	redo_stack.clear()

func _undo() -> void:
	if undo_stack.is_empty():
		return
	redo_stack.append(current_pose.duplicate_pose())
	current_pose = undo_stack.pop_back()
	mode_playback = false
	playing = false
	_apply_and_validate_pose(current_pose, false)
	_refresh_all()

func _redo() -> void:
	if redo_stack.is_empty():
		return
	undo_stack.append(current_pose.duplicate_pose())
	current_pose = redo_stack.pop_back()
	mode_playback = false
	playing = false
	_apply_and_validate_pose(current_pose, false)
	_refresh_all()

func _apply_and_validate_pose(pose: BullPose, record_undo: bool = false) -> void:
	if record_undo:
		_push_undo()
	last_validation = solver.validate_and_project(pose, bull_root.global_transform, {
		"project_ground": true,
		"project_collisions": true,
		"enforce_balance": false,
	})
	current_pose = last_validation.projected_pose
	solver.apply_pose_to_skeleton(sk, current_pose)
	_apply_blend_shapes(current_pose)

func _apply_blend_shapes(pose: BullPose) -> void:
	if mesh_inst == null or mesh_inst.mesh == null:
		return
	for i in mesh_inst.mesh.get_blend_shape_count():
		var nm := str(mesh_inst.mesh.get_blend_shape_name(i))
		if pose.blend_shapes.has(nm):
			mesh_inst.set_blend_shape_value(i, float(pose.blend_shapes[nm]))

func _get_ik_handles() -> Array[Dictionary]:
	var handles: Array[Dictionary] = []
	var soles: Array = last_validation.get("hoof_soles", [])
	for j in mini(4, soles.size()):
		handles.append({
			"id": "hoof_" + BullPose.LEG_NAMES[j],
			"leg": j,
			"world_pos": soles[j],
			"color": Color(0.25, 1.0, 0.35) if current_pose.hoof_contacts[j] else Color(1.0, 0.65, 0.15),
		})
	if last_validation.has("com_world"):
		handles.append({
			"id": "com_target",
			"leg": -1,
			"world_pos": last_validation.com_world,
			"color": Color(1.0, 0.35, 0.95),
		})
	var fk: Array = last_validation.get("fk", [])
	var head_id := solver.get_bone_id("head")
	if head_id >= 0 and head_id < fk.size():
		var muzzle: Vector3 = bull_root.global_transform * (fk[head_id] * Vector3(0.0, 0.20, 0.06))
		handles.append({
			"id": "head_target",
			"leg": -2,
			"world_pos": muzzle,
			"color": Color(0.25, 0.9, 1.0),
		})
	return handles

func _synthesize_motion() -> void:
	adapter_replay_active = false
	if anim_player != null:
		anim_player.stop()
	spec.start_pose = start_pose.duplicate_pose()
	spec.end_pose = end_pose.duplicate_pose()
	spec.intermediate_poses = intermediate_poses.duplicate(true)

	var res := synth.synthesize(spec, bull_root.global_transform)
	if not bool(res.get("feasible", false)):
		synth_info_label.text = "REJECTED: %s" % str(res.get("rejection_reason", ""))
		synth_info_label.modulate = Color(1.0, 0.45, 0.4)
		if res.get("suggested_spec") != null:
			var sug: BullMotionSpec = res.suggested_spec
			synth_info_label.text += "\nSuggested feasible duration: %.2f s" % sug.duration
		return

	active_synth = res
	showing_compare_a = false
	play_time = 0.0
	mode_playback = true
	playing = true
	_evaluate_playback_at(0.0)
	_refresh_synth_info()

func _evaluate_playback_at(t: float) -> void:
	var buf := compare_a_synth if (showing_compare_a and not compare_a_synth.is_empty()) else active_synth
	if buf.is_empty() or buf.frames.is_empty():
		return
	var dur: float = float(buf.duration)
	var frames: Array = buf.frames
	var n := frames.size()
	var u := clampf(t / maxf(dur, 1e-4), 0.0, 1.0)
	var idx_f := u * float(n - 1)
	var i0 := clampi(int(floor(idx_f)), 0, n - 1)
	var i1 := mini(i0 + 1, n - 1)
	var frac := idx_f - float(i0)

	var p0: BullPose = frames[i0]
	var p1: BullPose = frames[i1]
	var blended := p0.duplicate_pose()
	if frac > 0.001 and i0 != i1:
		blended.com_offset = p0.com_offset.lerp(p1.com_offset, frac)
		blended.root_yaw = lerpf(p0.root_yaw, p1.root_yaw, frac)
		for bnm in solver.get_anatomical_bones():
			var q0 := p0.get_bone_rot(bnm)
			var q1 := p1.get_bone_rot(bnm)
			if q0.dot(q1) < 0.0:
				q1 = -q1
			blended.bone_rotations[bnm] = q0.slerp(q1, frac).normalized()
		for bs in p0.blend_shapes:
			blended.blend_shapes[bs] = lerpf(float(p0.blend_shapes[bs]), float(p1.blend_shapes.get(bs, 0.0)), frac)

	_apply_and_validate_pose(blended, false)
	if timeline_slider != null:
		_updating_ui = true
		timeline_slider.max_value = dur
		timeline_slider.value = clampf(t, 0.0, dur)
		_updating_ui = false
	if time_readout != null:
		time_readout.text = "%.2f / %.2f s (f%02d/%02d)" % [t, dur, i0, n - 1]

# ------------------------------------------------------------------ Camera & 3D Input

func _apply_cam_preset(preset_name: String) -> void:
	if not CAM_PRESETS.has(preset_name):
		return
	var c: Dictionary = CAM_PRESETS[preset_name]
	cam_yaw = float(c.yaw)
	cam_pitch = float(c.pitch)
	cam_dist = float(c.dist)
	cam_focus = Vector3(c.focus)
	_update_camera()

func _update_camera() -> void:
	var dir := Vector3(
		sin(cam_yaw) * cos(cam_pitch),
		sin(cam_pitch),
		cos(cam_yaw) * cos(cam_pitch)
	)
	camera.global_position = cam_focus + dir * cam_dist
	camera.look_at(cam_focus, Vector3.UP)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode
		if kc == KEY_Z and (event.ctrl_pressed or event.meta_pressed):
			if event.shift_pressed:
				_redo()
			else:
				_undo()
			return
		match kc:
			KEY_1: _apply_cam_preset("side")
			KEY_2: _apply_cam_preset("front")
			KEY_3: _apply_cam_preset("rear")
			KEY_4: _apply_cam_preset("top")
			KEY_5: _apply_cam_preset("persp")
			KEY_6: _apply_cam_preset("opposite")
			KEY_B:
				show_skeleton = not show_skeleton
			KEY_U:
				ui_visible = not ui_visible
				left_panel.visible = ui_visible
				right_panel.visible = ui_visible
				bottom_bar.visible = ui_visible
			KEY_SPACE:
				if not active_synth.is_empty():
					mode_playback = true
					playing = not playing
			KEY_MINUS, KEY_EQUAL:
				cam_dist = clampf(cam_dist * (1.12 if kc == KEY_MINUS else 0.89), 1.6, 16.0)
				_update_camera()

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.shift_pressed:
				panning = mb.pressed
			else:
				orbiting = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			panning = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			cam_dist = maxf(1.5, cam_dist * 0.91)
			_update_camera()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			cam_dist = minf(16.0, cam_dist * 1.10)
			_update_camera()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if mb.alt_pressed:
					orbiting = true
				else:
					_try_pick_3d(mb.position)
			else:
				orbiting = false
				if dragging_ik:
					dragging_ik = false
					_refresh_all()

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if orbiting:
			cam_yaw -= mm.relative.x * 0.007
			cam_pitch = clampf(cam_pitch + mm.relative.y * 0.005, -0.25, 1.54)
			_update_camera()
		elif panning:
			var right := camera.global_basis.x
			var up := camera.global_basis.y
			cam_focus -= right * mm.relative.x * 0.003 * cam_dist * 0.35
			cam_focus += up * mm.relative.y * 0.003 * cam_dist * 0.35
			_update_camera()
		elif dragging_ik:
			_drag_selected_handle(mm.position, mm.shift_pressed)

func _try_pick_3d(screen_pos: Vector2) -> void:
	var ro := camera.project_ray_origin(screen_pos)
	var rd := camera.project_ray_normal(screen_pos)

	# 1. Check IK handles first (priority)
	var best_h := ""
	var best_hd := 0.14
	var best_hp := Vector3.ZERO
	for h in _get_ik_handles():
		var hp: Vector3 = h.world_pos
		var d := _ray_point_distance(ro, rd, hp)
		if d < best_hd:
			best_hd = d
			best_h = str(h.id)
			best_hp = hp
	if best_h != "":
		selected_handle = best_h
		dragging_ik = true
		drag_plane_y = best_hp.y
		drag_last_world = best_hp
		_push_undo()
		mode_playback = false
		playing = false
		_refresh_all()
		return

	# 2. Otherwise pick nearest anatomical bone joint
	selected_handle = ""
	var fk: Array = last_validation.get("fk", [])
	if fk.is_empty():
		return
	var best_b := ""
	var best_bd := 0.14
	var X := bull_root.global_transform
	for bnm in solver.get_anatomical_bones():
		var bid := solver.get_bone_id(bnm)
		var wp: Vector3 = X * fk[bid].origin
		var d := _ray_point_distance(ro, rd, wp)
		if d < best_bd:
			best_bd = d
			best_b = bnm
	if best_b != "":
		selected_bone = best_b
		_refresh_inspector_only()

func _drag_selected_handle(screen_pos: Vector2, vertical_mode: bool) -> void:
	var ro := camera.project_ray_origin(screen_pos)
	var rd := camera.project_ray_normal(screen_pos)
	var new_world := drag_last_world
	if vertical_mode:
		# Intersect vertical plane facing camera through drag_last_world
		var cam_fwd := -camera.global_basis.z
		var n := Vector3(cam_fwd.x, 0.0, cam_fwd.z).normalized()
		if n.length_squared() < 0.01:
			n = Vector3.FORWARD
		var denom := rd.dot(n)
		if absf(denom) > 0.01:
			var t := (drag_last_world - ro).dot(n) / denom
			if t > 0.0:
				new_world = ro + rd * t
				new_world.x = drag_last_world.x
				new_world.z = drag_last_world.z
	else:
		# Intersect horizontal plane at drag_plane_y
		if absf(rd.y) > 0.01:
			var t := (drag_plane_y - ro.y) / rd.y
			if t > 0.0:
				new_world = ro + rd * t

	var delta := new_world - drag_last_world
	drag_last_world = new_world

	var pose := current_pose.duplicate_pose()
	if selected_handle.begins_with("hoof_"):
		var leg_nm := selected_handle.trim_prefix("hoof_")
		var leg_idx := BullPose.LEG_NAMES.find(leg_nm)
		if leg_idx >= 0:
			new_world.y = maxf(new_world.y, ground_y(new_world.x, new_world.z))
			if not vertical_mode and pose.hoof_contacts[leg_idx]:
				new_world.y = ground_y(new_world.x, new_world.z)
			elif vertical_mode and new_world.y > 0.03:
				pose.hoof_contacts[leg_idx] = false
				if pose.posture_mode == BullPose.POSTURE_GROUNDED:
					pose.posture_mode = BullPose.POSTURE_DYNAMIC
			var fold := clampf(new_world.y * 2.2, 0.0, 0.95)
			solver.solve_constrained_limb_ik(pose, leg_idx, new_world, bull_root.global_transform, fold)
	elif selected_handle == "com_target":
		pose.com_offset += delta / SCALE
		# Keep planted hooves anchored when shifting COM!
		for j in 4:
			if pose.hoof_contacts[j]:
				solver.solve_constrained_limb_ik(pose, j, pose.hoof_targets[j], bull_root.global_transform, 0.0)
	elif selected_handle == "head_target":
		var nk1 := solver.get_joint_angles_deg(pose, "neck1")
		var nk2 := solver.get_joint_angles_deg(pose, "neck2")
		nk1.z = clampf(nk1.z - delta.x * 45.0, -36.0, 36.0)
		nk1.x = clampf(nk1.x - delta.y * 45.0, -38.0, 48.0)
		nk2.z = clampf(nk2.z - delta.x * 35.0, -34.0, 34.0)
		nk2.x = clampf(nk2.x - delta.y * 35.0, -36.0, 44.0)
		solver.set_joint_angles_deg(pose, "neck1", nk1)
		solver.set_joint_angles_deg(pose, "neck2", nk2)

	_apply_and_validate_pose(pose, false)
	_refresh_inspector_only()

static func _ray_point_distance(ro: Vector3, rd: Vector3, pt: Vector3) -> float:
	var v := pt - ro
	var proj := v.dot(rd)
	if proj < 0.0:
		return INF
	return (ro + rd * proj).distance_to(pt)

# ------------------------------------------------------------------ Process

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if adapter_replay_active:
		var st := adapter.step(dt * play_speed)
		if bool(st.get("finished", false)):
			if spec.loop:
				adapter.play_clip(clip_id_edit.text.strip_edges())
			else:
				adapter_replay_active = false
		if time_readout != null and st.has("elapsed"):
			time_readout.text = "Adapter Replay: %.2f s" % float(st.elapsed)
	elif mode_playback and playing and not active_synth.is_empty():
		var buf := compare_a_synth if (showing_compare_a and not compare_a_synth.is_empty()) else active_synth
		var dur: float = float(buf.duration)
		play_time += dt * play_speed
		if play_time >= dur:
			if spec.loop:
				play_time = fmod(play_time, maxf(dur, 0.01))
			else:
				play_time = dur
				playing = false
		_evaluate_playback_at(play_time)

	gizmos.draw_overlays(
		sk,
		solver,
		current_pose,
		last_validation,
		_get_ik_handles() if not mode_playback else [],
		selected_bone,
		selected_handle,
		show_skeleton,
		show_contacts,
		ground_y
	)

# ------------------------------------------------------------------ UI Construction & Refresh

func _build_ui() -> void:
	add_child(ui)

	# Top Camera & Status Strip
	top_bar = _panel(Vector2(324, 6), Vector2(632, 40))
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 4)
	top_bar.add_child(top_row)
	for vname in ["persp", "side", "front", "rear", "top", "opposite"]:
		var b := Button.new()
		b.text = vname.capitalize()
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func(): _apply_cam_preset(vname))
		top_row.add_child(b)
	var cb_skel := CheckBox.new()
	cb_skel.text = "Skeleton"
	cb_skel.button_pressed = show_skeleton
	cb_skel.focus_mode = Control.FOCUS_NONE
	cb_skel.toggled.connect(func(v: bool): show_skeleton = v)
	top_row.add_child(cb_skel)
	status_label = Label.new()
	status_label.text = "Constraints: MANDATORY"
	status_label.modulate = Color("8af0a0")
	status_label.add_theme_font_size_override("font_size", 11)
	top_row.add_child(status_label)

	# Left Panel: Pose Editor & Pose Library
	left_panel = _panel(Vector2(6, 6), Vector2(312, 708))
	var lscroll := ScrollContainer.new()
	lscroll.custom_minimum_size = Vector2(296, 692)
	left_panel.add_child(lscroll)
	var lbox := VBoxContainer.new()
	lbox.custom_minimum_size.x = 286
	lbox.add_theme_constant_override("separation", 5)
	lscroll.add_child(lbox)

	_heading(lbox, "BULL MOTION LAB • POSE EDITOR")
	var badge := Label.new()
	badge.text = "Anatomical Constraints: MANDATORY (Kangayam)"
	badge.modulate = Color("f2c48a")
	badge.add_theme_font_size_override("font_size", 11)
	lbox.add_child(badge)

	var p_row := HBoxContainer.new()
	lbox.add_child(p_row)
	var plbl := Label.new()
	plbl.text = "Posture"
	plbl.custom_minimum_size.x = 64
	p_row.add_child(plbl)
	posture_select = OptionButton.new()
	posture_select.focus_mode = Control.FOCUS_NONE
	for mode_nm in [BullPose.POSTURE_GROUNDED, BullPose.POSTURE_DYNAMIC, BullPose.POSTURE_REARING, BullPose.POSTURE_AIRBORNE]:
		posture_select.add_item(mode_nm)
	posture_select.item_selected.connect(_on_posture_selected)
	p_row.add_child(posture_select)

	var hoof_row := HBoxContainer.new()
	lbox.add_child(hoof_row)
	for j in 4:
		var cb := CheckBox.new()
		cb.text = BullPose.LEG_NAMES[j]
		cb.focus_mode = Control.FOCUS_NONE
		cb.add_theme_font_size_override("font_size", 11)
		cb.toggled.connect(func(v: bool): _on_hoof_toggled(j, v))
		hoof_row.add_child(cb)
		hoof_checks.append(cb)

	# Weight distribution bars
	var w_row := HBoxContainer.new()
	lbox.add_child(w_row)
	for j in 4:
		var pb := ProgressBar.new()
		pb.min_value = 0.0
		pb.max_value = 100.0
		pb.custom_minimum_size = Vector2(66, 14)
		pb.show_percentage = true
		w_row.add_child(pb)
		weight_bars.append(pb)

	_heading(lbox, "SELECTED JOINT (CONSTRAINED)")
	bone_select = OptionButton.new()
	bone_select.focus_mode = Control.FOCUS_NONE
	for bnm in solver.get_anatomical_bones():
		bone_select.add_item(bnm)
	bone_select.item_selected.connect(func(idx: int):
		selected_bone = bone_select.get_item_text(idx)
		_refresh_inspector_only()
	)
	lbox.add_child(bone_select)

	var r_p := _angle_slider(lbox, "Pitch (X)")
	hoist_pitch = r_p.slider
	lbl_pitch = r_p.label
	hoist_pitch.value_changed.connect(func(_v: float): _on_joint_sliders_changed())

	var r_y := _angle_slider(lbox, "Yaw (Z)")
	hoist_yaw = r_y.slider
	lbl_yaw = r_y.label
	hoist_yaw.value_changed.connect(func(_v: float): _on_joint_sliders_changed())

	var r_t := _angle_slider(lbox, "Twist (Y)")
	hoist_twist = r_t.slider
	lbl_twist = r_t.label
	hoist_twist.value_changed.connect(func(_v: float): _on_joint_sliders_changed())

	violation_label = Label.new()
	violation_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	violation_label.add_theme_font_size_override("font_size", 11)
	lbox.add_child(violation_label)

	var edit_row := HBoxContainer.new()
	lbox.add_child(edit_row)
	for pair in [["Undo", _undo], ["Redo", _redo], ["Reset", _on_reset_pose], ["Mirror L/R", _on_mirror_pose]]:
		var b := Button.new()
		b.text = pair[0]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(pair[1])
		edit_row.add_child(b)

	_heading(lbox, "KEYFRAME POSES (START / MID / END)")
	var cap_row := HBoxContainer.new()
	lbox.add_child(cap_row)
	for pair in [["Capture Start", _capture_start], ["Capture End", _capture_end]]:
		var b := Button.new()
		b.text = pair[0]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(pair[1])
		cap_row.add_child(b)

	var mid_row := HBoxContainer.new()
	lbox.add_child(mid_row)
	inter_phase_spin = SpinBox.new()
	inter_phase_spin.min_value = 0.05
	inter_phase_spin.max_value = 0.95
	inter_phase_spin.step = 0.05
	inter_phase_spin.value = 0.50
	inter_phase_spin.custom_minimum_size.x = 76
	mid_row.add_child(inter_phase_spin)
	var b_add_mid := Button.new()
	b_add_mid.text = "+ Add Mid"
	b_add_mid.focus_mode = Control.FOCUS_NONE
	b_add_mid.add_theme_font_size_override("font_size", 11)
	b_add_mid.pressed.connect(_add_intermediate)
	mid_row.add_child(b_add_mid)
	var b_del_mid := Button.new()
	b_del_mid.text = "Remove"
	b_del_mid.focus_mode = Control.FOCUS_NONE
	b_del_mid.add_theme_font_size_override("font_size", 11)
	b_del_mid.pressed.connect(_remove_intermediate)
	mid_row.add_child(b_del_mid)

	inter_list = ItemList.new()
	inter_list.custom_minimum_size = Vector2(280, 48)
	lbox.add_child(inter_list)

	_heading(lbox, "NAMED POSE LIBRARY")
	var save_row := HBoxContainer.new()
	lbox.add_child(save_row)
	pose_name_edit = LineEdit.new()
	pose_name_edit.placeholder_text = "pose_name"
	pose_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_row.add_child(pose_name_edit)
	var b_save_pose := Button.new()
	b_save_pose.text = "Save"
	b_save_pose.focus_mode = Control.FOCUS_NONE
	b_save_pose.pressed.connect(_on_save_pose)
	save_row.add_child(b_save_pose)

	pose_list = ItemList.new()
	pose_list.custom_minimum_size = Vector2(280, 108)
	lbox.add_child(pose_list)

	var lib_row := HBoxContainer.new()
	lbox.add_child(lib_row)
	for pair in [["Load Edit", _load_lib_to_editor], ["Set Start", _load_lib_to_start], ["Set End", _load_lib_to_end], ["Del", _delete_lib_pose]]:
		var b := Button.new()
		b.text = pair[0]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(pair[1])
		lib_row.add_child(b)

	# Right Panel: Director, Synthesis & Export
	right_panel = _panel(Vector2(962, 6), Vector2(312, 708))
	var rscroll := ScrollContainer.new()
	rscroll.custom_minimum_size = Vector2(296, 692)
	right_panel.add_child(rscroll)
	var rbox := VBoxContainer.new()
	rbox.custom_minimum_size.x = 286
	rbox.add_theme_constant_override("separation", 5)
	rscroll.add_child(rbox)

	_heading(rbox, "MOTION TEMPLATE & DIRECTOR")
	template_select = OptionButton.new()
	template_select.focus_mode = Control.FOCUS_NONE
	var tmpls := BullMotionTemplates.get_all_templates()
	for tid in tmpls:
		var t: Dictionary = tmpls[tid]
		var tag := "[M1] " if bool(t.m1_complete) else "[Cat] "
		template_select.add_item(tag + str(t.label))
		template_select.set_item_metadata(template_select.item_count - 1, tid)
	template_select.item_selected.connect(_on_template_selected)
	rbox.add_child(template_select)

	template_desc = Label.new()
	template_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	template_desc.add_theme_font_size_override("font_size", 11)
	template_desc.modulate = Color(0.86, 0.90, 0.94)
	rbox.add_child(template_desc)

	_add_director_slider(rbox, "duration", "Duration (s)", 0.4, 6.0, 0.05, spec.duration)
	_add_director_slider(rbox, "energy", "Energy", 0.0, 1.0, 0.05, spec.energy)
	_add_director_slider(rbox, "speed", "Speed Scale", 0.35, 1.8, 0.05, spec.speed)
	_add_director_slider(rbox, "anticipation", "Anticipation", 0.0, 1.0, 0.05, spec.anticipation)
	_add_director_slider(rbox, "follow_through", "Follow-Through", 0.0, 1.0, 0.05, spec.follow_through)
	_add_director_slider(rbox, "recovery", "Recovery", 0.0, 1.0, 0.05, spec.recovery)
	_add_director_slider(rbox, "body_compression", "Compression", 0.0, 1.0, 0.05, spec.body_compression)
	_add_director_slider(rbox, "weight_transfer", "Weight Transfer", 0.0, 1.0, 0.05, spec.weight_transfer)

	var opt_row := HBoxContainer.new()
	rbox.add_child(opt_row)
	var cb_loop := CheckBox.new()
	cb_loop.text = "Loop"
	cb_loop.button_pressed = spec.loop
	cb_loop.focus_mode = Control.FOCUS_NONE
	cb_loop.toggled.connect(func(v: bool): spec.loop = v)
	opt_row.add_child(cb_loop)

	var b_synth := Button.new()
	b_synth.text = "SYNTHESIZE MOTION"
	b_synth.focus_mode = Control.FOCUS_NONE
	b_synth.pressed.connect(_synthesize_motion)
	rbox.add_child(b_synth)

	synth_info_label = Label.new()
	synth_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	synth_info_label.add_theme_font_size_override("font_size", 11)
	rbox.add_child(synth_info_label)

	_heading(rbox, "COMPARE ADJUSTMENTS (A / B)")
	var cmp_row := HBoxContainer.new()
	rbox.add_child(cmp_row)
	var b_snap := Button.new()
	b_snap.text = "Snapshot A"
	b_snap.focus_mode = Control.FOCUS_NONE
	b_snap.add_theme_font_size_override("font_size", 11)
	b_snap.pressed.connect(_snapshot_compare_a)
	cmp_row.add_child(b_snap)
	btn_compare_toggle = Button.new()
	btn_compare_toggle.text = "View: B (Live)"
	btn_compare_toggle.focus_mode = Control.FOCUS_NONE
	btn_compare_toggle.add_theme_font_size_override("font_size", 11)
	btn_compare_toggle.pressed.connect(_toggle_compare_ab)
	cmp_row.add_child(btn_compare_toggle)
	compare_label = Label.new()
	compare_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	compare_label.add_theme_font_size_override("font_size", 11)
	rbox.add_child(compare_label)

	_heading(rbox, "EXPORT & M2 ADAPTER")
	clip_id_edit = LineEdit.new()
	clip_id_edit.text = "kangayam_paw_01"
	rbox.add_child(clip_id_edit)

	var exp_row := HBoxContainer.new()
	rbox.add_child(exp_row)
	var b_export := Button.new()
	b_export.text = "Export .res + Meta"
	b_export.focus_mode = Control.FOCUS_NONE
	b_export.add_theme_font_size_override("font_size", 11)
	b_export.pressed.connect(_on_export_clip)
	exp_row.add_child(b_export)

	var b_test_adapt := Button.new()
	b_test_adapt.text = "Replay Adapter"
	b_test_adapt.focus_mode = Control.FOCUS_NONE
	b_test_adapt.add_theme_font_size_override("font_size", 11)
	b_test_adapt.pressed.connect(_on_test_adapter_replay)
	exp_row.add_child(b_test_adapt)

	# Bottom Timeline Bar
	bottom_bar = _panel(Vector2(324, 636), Vector2(632, 78))
	var bcol := VBoxContainer.new()
	bottom_bar.add_child(bcol)
	var brow := HBoxContainer.new()
	bcol.add_child(brow)
	for pair in [["Play/Pause", _toggle_play], ["Edit Pose Mode", _return_to_pose_mode]]:
		var b := Button.new()
		b.text = pair[0]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(pair[1])
		brow.add_child(b)
	for sp in [0.1, 0.25, 0.5, 1.0, 1.5]:
		var b := Button.new()
		b.text = "%sx" % str(sp)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func(): play_speed = sp)
		brow.add_child(b)
	time_readout = Label.new()
	time_readout.text = "0.00 / 0.00 s"
	time_readout.add_theme_font_size_override("font_size", 11)
	brow.add_child(time_readout)

	timeline_slider = HSlider.new()
	timeline_slider.min_value = 0.0
	timeline_slider.max_value = 1.0
	timeline_slider.step = 0.005
	timeline_slider.focus_mode = Control.FOCUS_NONE
	timeline_slider.value_changed.connect(_on_timeline_scrubbed)
	bcol.add_child(timeline_slider)

	# Select default template ("paw")
	for idx in template_select.item_count:
		if str(template_select.get_item_metadata(idx)) == spec.action_type:
			template_select.select(idx)
			_on_template_selected(idx)
			break

func _panel(pos: Vector2, sz: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.position = pos
	p.size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.06, 0.84)
	sb.set_content_margin_all(8)
	sb.set_corner_radius_all(5)
	p.add_theme_stylebox_override("panel", sb)
	ui.add_child(p)
	return p

func _heading(box: VBoxContainer, txt: String) -> void:
	var l := Label.new()
	l.text = txt
	l.modulate = Color("f2c48a")
	l.add_theme_font_size_override("font_size", 11)
	box.add_child(l)

func _angle_slider(box: VBoxContainer, title: String) -> Dictionary:
	var row := HBoxContainer.new()
	box.add_child(row)
	var l := Label.new()
	l.text = title
	l.custom_minimum_size.x = 68
	l.add_theme_font_size_override("font_size", 11)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = -120.0
	s.max_value = 125.0
	s.step = 0.5
	s.custom_minimum_size.x = 152
	s.focus_mode = Control.FOCUS_NONE
	row.add_child(s)
	var val := Label.new()
	val.text = "0.0"
	val.custom_minimum_size.x = 50
	val.add_theme_font_size_override("font_size", 11)
	row.add_child(val)
	return {"slider": s, "label": val}

func _add_director_slider(box: VBoxContainer, prop: String, title: String, lo: float, hi: float, st: float, val0: float) -> void:
	var row := HBoxContainer.new()
	box.add_child(row)
	var l := Label.new()
	l.text = title
	l.custom_minimum_size.x = 104
	l.add_theme_font_size_override("font_size", 11)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = st
	s.value = val0
	s.custom_minimum_size.x = 125
	s.focus_mode = Control.FOCUS_NONE
	row.add_child(s)
	var vl := Label.new()
	vl.text = "%.2f" % val0
	vl.custom_minimum_size.x = 42
	vl.add_theme_font_size_override("font_size", 11)
	row.add_child(vl)
	s.value_changed.connect(func(v: float):
		spec.set(prop, v)
		vl.text = "%.2f" % v
	)
	director_sliders[prop] = s

# ------------------------------------------------------------------ UI Callbacks & Refresh

func _refresh_all() -> void:
	_refresh_inspector_only()
	_refresh_pose_library_list()
	_refresh_intermediate_list()
	_refresh_synth_info()

func _refresh_inspector_only() -> void:
	if _updating_ui or current_pose == null:
		return
	_updating_ui = true

	for idx in posture_select.item_count:
		if posture_select.get_item_text(idx) == current_pose.posture_mode:
			posture_select.select(idx)
			break
	for j in 4:
		hoof_checks[j].button_pressed = current_pose.hoof_contacts[j]

	var weights: Array = last_validation.get("limb_weights", [0.25, 0.25, 0.25, 0.25])
	for j in 4:
		weight_bars[j].value = float(weights[j]) * 100.0

	for idx in bone_select.item_count:
		if bone_select.get_item_text(idx) == selected_bone:
			bone_select.select(idx)
			break

	var lim: Dictionary = profile.joint_limits.get(selected_bone, {
		"min_pitch_deg": -90.0, "max_pitch_deg": 90.0,
		"min_yaw_deg": -45.0, "max_yaw_deg": 45.0,
		"min_twist_deg": -45.0, "max_twist_deg": 45.0,
	})
	var ang := solver.get_joint_angles_deg(current_pose, selected_bone)
	hoist_pitch.min_value = float(lim.min_pitch_deg)
	hoist_pitch.max_value = float(lim.max_pitch_deg)
	hoist_pitch.value = ang.x
	lbl_pitch.text = "%.1f°" % ang.x

	hoist_yaw.min_value = float(lim.min_yaw_deg)
	hoist_yaw.max_value = float(lim.max_yaw_deg)
	hoist_yaw.value = ang.z
	lbl_yaw.text = "%.1f°" % ang.z

	hoist_twist.min_value = float(lim.min_twist_deg)
	hoist_twist.max_value = float(lim.max_twist_deg)
	hoist_twist.value = ang.y
	lbl_twist.text = "%.1f°" % ang.y

	var expl: String = str(last_validation.get("explanation", ""))
	var is_ok: bool = bool(last_validation.get("valid", true))
	violation_label.text = expl
	violation_label.modulate = Color("8af0a0") if is_ok and last_validation.get("violations", []).is_empty() else Color("ffb060")
	_updating_ui = false

func _on_joint_sliders_changed() -> void:
	if _updating_ui:
		return
	mode_playback = false
	playing = false
	var pose := current_pose.duplicate_pose()
	solver.set_joint_angles_deg(pose, selected_bone, Vector3(hoist_pitch.value, hoist_twist.value, hoist_yaw.value))
	_apply_and_validate_pose(pose, true)
	_refresh_inspector_only()

func _on_posture_selected(idx: int) -> void:
	if _updating_ui:
		return
	var pose := current_pose.duplicate_pose()
	pose.posture_mode = posture_select.get_item_text(idx)
	_apply_and_validate_pose(pose, true)
	_refresh_inspector_only()

func _on_hoof_toggled(leg: int, v: bool) -> void:
	if _updating_ui:
		return
	var pose := current_pose.duplicate_pose()
	pose.hoof_contacts[leg] = v
	_apply_and_validate_pose(pose, true)
	_refresh_inspector_only()

func _on_reset_pose() -> void:
	mode_playback = false
	playing = false
	_apply_and_validate_pose(solver.create_neutral_pose(), true)
	_refresh_all()

func _on_mirror_pose() -> void:
	mode_playback = false
	playing = false
	_apply_and_validate_pose(solver.mirror_pose(current_pose), true)
	_refresh_all()

func _capture_start() -> void:
	start_pose = current_pose.duplicate_pose()
	start_pose.pose_name = "captured_start"
	synth_info_label.text = "Captured START pose (%s)." % start_pose.posture_mode

func _capture_end() -> void:
	end_pose = current_pose.duplicate_pose()
	end_pose.pose_name = "captured_end"
	synth_info_label.text = "Captured END pose (%s)." % end_pose.posture_mode

func _add_intermediate() -> void:
	intermediate_poses.append({"phase": inter_phase_spin.value, "pose": current_pose.duplicate_pose()})
	_refresh_intermediate_list()

func _remove_intermediate() -> void:
	var sel := inter_list.get_selected_items()
	if sel.is_empty():
		return
	intermediate_poses.remove_at(sel[0])
	_refresh_intermediate_list()

func _refresh_intermediate_list() -> void:
	inter_list.clear()
	for i in intermediate_poses.size():
		var item := intermediate_poses[i]
		inter_list.add_item("t=%.2f | %s" % [float(item.phase), item.pose.pose_name])

func _on_save_pose() -> void:
	var nm := pose_name_edit.text.strip_edges()
	var res := BullMotionExporter.save_pose(current_pose, nm)
	if res.ok:
		pose_name_edit.text = res.name
		_refresh_pose_library_list()

func _refresh_pose_library_list() -> void:
	pose_list.clear()
	for nm in BullMotionExporter.list_poses():
		pose_list.add_item(nm)

func _selected_lib_pose() -> BullPose:
	var sel := pose_list.get_selected_items()
	if sel.is_empty():
		return null
	return BullMotionExporter.load_pose(pose_list.get_item_text(sel[0]))

func _load_lib_to_editor() -> void:
	var p := _selected_lib_pose()
	if p == null:
		return
	mode_playback = false
	playing = false
	_apply_and_validate_pose(p, true)
	_refresh_inspector_only()

func _load_lib_to_start() -> void:
	var p := _selected_lib_pose()
	if p != null:
		start_pose = p
		synth_info_label.text = "Start pose set: " + p.pose_name

func _load_lib_to_end() -> void:
	var p := _selected_lib_pose()
	if p != null:
		end_pose = p
		synth_info_label.text = "End pose set: " + p.pose_name

func _delete_lib_pose() -> void:
	var sel := pose_list.get_selected_items()
	if sel.is_empty():
		return
	BullMotionExporter.delete_pose(pose_list.get_item_text(sel[0]))
	_refresh_pose_library_list()

func _on_template_selected(idx: int) -> void:
	var tid := str(template_select.get_item_metadata(idx))
	var tmpl := BullMotionTemplates.get_template(tid)
	spec.action_type = tid
	template_desc.text = str(tmpl.description)
	if director_sliders.has("duration"):
		director_sliders["duration"].value = float(tmpl.default_duration)
	clip_id_edit.text = "kangayam_%s_01" % tid

func _refresh_synth_info() -> void:
	if active_synth.is_empty():
		synth_info_label.text = "Ready. Capture Start/End poses and press Synthesize."
		return
	var m: Dictionary = active_synth.get("metrics", {})
	synth_info_label.modulate = Color("9af0a8")
	synth_info_label.text = (
		"OK: %.2f s (%d frames)\n"
		+ "Planted hoof drift: %.4f m\n"
		+ "Max joint speed: %.1f deg/s\n"
		+ "Min COM margin: %.3f m\n"
		+ "Weight shift lead: %.2f s"
	) % [
		float(active_synth.duration),
		active_synth.frames.size(),
		float(m.get("max_planted_drift_m", 0.0)),
		float(m.get("max_joint_omega_deg_s", 0.0)),
		float(m.get("min_com_margin_m", 0.0)),
		float(m.get("weight_transfer_lead_s", 0.0)),
	]

func _snapshot_compare_a() -> void:
	if active_synth.is_empty():
		return
	compare_a_synth = active_synth.duplicate(true)
	compare_label.text = "Snapshot A saved (%.2f s, drift %.4f m)." % [
		float(compare_a_synth.duration),
		float(compare_a_synth.metrics.get("max_planted_drift_m", 0.0)),
	]

func _toggle_compare_ab() -> void:
	if compare_a_synth.is_empty():
		return
	showing_compare_a = not showing_compare_a
	btn_compare_toggle.text = "View: A (Saved)" if showing_compare_a else "View: B (Live)"
	if not active_synth.is_empty() and not compare_a_synth.is_empty():
		var ma: Dictionary = compare_a_synth.metrics
		var mb: Dictionary = active_synth.metrics
		compare_label.text = "A->B dur: %.2f->%.2f s | drift: %.4f->%.4f m | omega: %.0f->%.0f deg/s" % [
			float(compare_a_synth.duration), float(active_synth.duration),
			float(ma.get("max_planted_drift_m", 0.0)), float(mb.get("max_planted_drift_m", 0.0)),
			float(ma.get("max_joint_omega_deg_s", 0.0)), float(mb.get("max_joint_omega_deg_s", 0.0)),
		]
	_evaluate_playback_at(play_time)

func _on_export_clip() -> void:
	if active_synth.is_empty():
		_synthesize_motion()
	if active_synth.is_empty():
		return
	var res := BullMotionExporter.export_clip(clip_id_edit.text.strip_edges(), active_synth, spec, solver)
	if res.ok:
		synth_info_label.text += "\nExported: %s" % res.anim_path
	else:
		synth_info_label.text = "Export failed: " + str(res.get("error", ""))

func _on_test_adapter_replay() -> void:
	var cid := clip_id_edit.text.strip_edges()
	var res := BullMotionExporter.export_clip(cid, active_synth, spec, solver) if not active_synth.is_empty() else {}
	if res.is_empty() or not res.ok:
		return
	if adapter.register_clip(res.clip_id, res.anim_path, res.meta_path):
		var play_res := adapter.play_clip(res.clip_id)
		if play_res.ok:
			mode_playback = false
			playing = false
			adapter_replay_active = true
			synth_info_label.text += "\nAdapter replaying '%s' (root delta %s)" % [res.clip_id, str(play_res.root_motion_delta.snappedf(0.01))]

func _toggle_play() -> void:
	if active_synth.is_empty():
		return
	adapter_replay_active = false
	mode_playback = true
	playing = not playing

func _return_to_pose_mode() -> void:
	adapter_replay_active = false
	if anim_player != null:
		anim_player.stop()
	mode_playback = false
	playing = false
	_apply_and_validate_pose(current_pose, false)
	_refresh_inspector_only()

func _on_timeline_scrubbed(v: float) -> void:
	if _updating_ui or active_synth.is_empty():
		return
	adapter_replay_active = false
	mode_playback = true
	playing = false
	play_time = v
	_evaluate_playback_at(play_time)

# ------------------------------------------------------------------ Scripted Env Demo / Review Mode

func _handle_scripted_env() -> void:
	var act := OS.get_environment("LAB_ACTION")
	if act == "":
		return
	var cam := OS.get_environment("LAB_CAM")
	if cam != "":
		_apply_cam_preset(cam)
	if OS.get_environment("LAB_SLOW") != "":
		play_speed = float(OS.get_environment("LAB_SLOW"))
	if OS.get_environment("LAB_UI") == "0":
		ui_visible = false
		left_panel.visible = false
		right_panel.visible = false
		bottom_bar.visible = false
		top_bar.visible = false

	spec.action_type = act
	var tmpl := BullMotionTemplates.get_template(act)
	spec.duration = float(tmpl.default_duration)
	spec.loop = false
	start_pose = solver.create_neutral_pose()
	end_pose = start_pose.duplicate_pose()
	if act == "sidestep":
		var sp := BullMotionExporter.load_pose("sidestep_left")
		if sp != null:
			end_pose = sp
	elif act == "rear_up":
		var rp := BullMotionExporter.load_pose("rear_peak")
		if rp != null:
			intermediate_poses = [{"phase": 0.50, "pose": rp}]
	_synthesize_motion()
	var quit_after := OS.get_environment("LAB_QUIT_AFTER")
	if quit_after != "":
		get_tree().create_timer(float(quit_after)).timeout.connect(func(): get_tree().quit(0))

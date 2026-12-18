class_name Screen
extends Control
## Responsive base class for all non-arena menu screens.
## Provides backdrop, container shell, toast alerts, modal confirmations, Escape back navigation, and transitions.

var gs
var note: String = ""
var _bg_root: Control
var _ui_root: MarginContainer
var _modal_layer: Control
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0
var _preserved_nodes: Array[Node] = []

func _ready():
	gs = get_node("/root/GameState")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if scene_file_path != "":
		gs.current_scene_path = scene_file_path
	if not gs.toast_requested.is_connected(_on_toast_requested):
		gs.toast_requested.connect(_on_toast_requested)
	_setup_layers()
	on_init()
	rebuild()
	if gs.save_notice != "":
		var msg: String = gs.save_notice
		gs.save_notice = ""
		show_toast(msg, "info")
	_play_enter_transition()

func _exit_tree():
	if gs and gs.toast_requested.is_connected(_on_toast_requested):
		gs.toast_requested.disconnect(_on_toast_requested)
	for p in _preserved_nodes:
		if is_instance_valid(p) and not p.is_queued_for_deletion():
			p.queue_free()
	_preserved_nodes.clear()

func _setup_layers():
	_bg_root = Control.new()
	_bg_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_root)
	VVUI.make_backdrop(_bg_root)

	_ui_root = MarginContainer.new()
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.add_theme_constant_override("margin_left", 20)
	_ui_root.add_theme_constant_override("margin_right", 20)
	_ui_root.add_theme_constant_override("margin_top", 10)
	_ui_root.add_theme_constant_override("margin_bottom", 10)
	add_child(_ui_root)

	_toast_panel = VVUI.panel("CardPanel")
	_toast_panel.add_theme_stylebox_override("panel", VVTheme.style(Color(0.03, 0.11, 0.10, 0.98), VVTheme.GOLD, 12, 2, 16, 10))
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.anchor_top = 1.0
	_toast_panel.anchor_bottom = 1.0
	_toast_panel.offset_left = -320
	_toast_panel.offset_right = 320
	_toast_panel.offset_top = -78
	_toast_panel.offset_bottom = -20
	_toast_lbl = VVUI.label("", 20, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
	_toast_panel.add_child(_toast_lbl)
	add_child(_toast_panel)

	_modal_layer = Control.new()
	_modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_layer.visible = false
	add_child(_modal_layer)

func preserve_node(n: Node):
	if n != null and not (n in _preserved_nodes):
		_preserved_nodes.append(n)

func rebuild():
	for p in _preserved_nodes:
		if is_instance_valid(p) and p.get_parent() != null:
			p.get_parent().remove_child(p)
	for c in _ui_root.get_children():
		c.queue_free()
	build()
	if note != "":
		show_toast(note, "info")
		note = ""

func build():
	pass

func on_init():
	pass

func go(scene_name_or_path: String, push_history: bool = true):
	var path := scene_name_or_path if scene_name_or_path.begins_with("res://") else ("res://" + scene_name_or_path + ".tscn")
	gs.go_to(path, push_history)

func go_back():
	gs.go_back("res://home.tscn")

func on_escape():
	if _modal_layer and _modal_layer.visible:
		close_modal()
		return
	go_back()

func _input(ev: InputEvent):
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		on_escape()

func _process(dt: float):
	if _toast_timer > 0.0:
		_toast_timer -= dt
		if _toast_timer <= 0.0 and _toast_panel:
			_toast_panel.visible = false

func _on_toast_requested(msg: String, kind: String):
	show_toast(msg, kind)

func show_toast(msg: String, kind: String = "info"):
	if _toast_panel == null or _toast_lbl == null:
		return
	_toast_lbl.text = msg
	_toast_lbl.modulate = VVTheme.RED.lightened(0.25) if kind == "error" else (VVTheme.SUCCESS if kind == "success" else VVTheme.GOLD)
	_toast_panel.visible = true
	_toast_timer = 3.2

func close_modal():
	if _modal_layer == null:
		return
	for c in _modal_layer.get_children():
		c.queue_free()
	_modal_layer.visible = false

func show_confirm(title_txt: String, body_txt: String, on_confirm: Callable, confirm_label: String = "Confirm", danger: bool = false):
	close_modal()
	_modal_layer.visible = true
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.07, 0.06, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_layer.add_child(center)

	var card := VVUI.panel("CardPanel")
	card.custom_minimum_size = Vector2(540, 240)
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	card.add_child(v)

	v.add_child(VVUI.label(title_txt, 28, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER, true))
	var b_lbl := VVUI.label(body_txt, 21, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_CENTER, true)
	b_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(b_lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)

	var cancel_btn := VVUI.button(TranslationServer.translate("BTN_CANCEL"), func(): close_modal(), "SubtleButton", Vector2(180, 50))
	var ok_btn := VVUI.button(confirm_label, func():
		close_modal()
		on_confirm.call(), "DangerButton" if danger else "AccentButton", Vector2(200, 50))
	row.add_child(cancel_btn)
	row.add_child(ok_btn)
	ok_btn.call_deferred("grab_focus")

func show_info_dialog(title_txt: String, body_txt: String, close_label: String = "Close"):
	close_modal()
	_modal_layer.visible = true
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.07, 0.06, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_layer.add_child(center)

	var card := VVUI.panel("CardPanel")
	card.custom_minimum_size = Vector2(620, 320)
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)
	v.add_child(VVUI.label(title_txt, 28, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER, true))

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 180)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)

	var body := VVUI.label(body_txt, 20, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)

	var close_btn := VVUI.button(close_label, func(): close_modal(), "AccentButton", Vector2(180, 48))
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(close_btn)
	close_btn.call_deferred("grab_focus")

func _play_enter_transition():
	if DisplayServer.get_name() == "headless":
		return
	modulate.a = 0.0
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT)
	tw.set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "modulate:a", 1.0, 0.16)

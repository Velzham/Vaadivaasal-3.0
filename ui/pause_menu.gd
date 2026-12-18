class_name PauseMenuOverlay
extends Control
## Arena Pause Menu overlay (Screen L): Resume, Controls, Settings (inline), Restart (confirm), Return Home (confirm).

var on_resume: Callable
var on_restart: Callable
var on_home: Callable
var _subview: String = "main" # main | controls | settings | confirm_restart | confirm_home

func setup(resume_cb: Callable, restart_cb: Callable, home_cb: Callable):
	on_resume = resume_cb
	on_restart = restart_cb
	on_home = home_cb

func _ready():
	theme = VVTheme.shared()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rebuild()

func _input(ev: InputEvent):
	if not visible:
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode in [KEY_ESCAPE, KEY_P]:
			get_viewport().set_input_as_handled()
			if _subview != "main":
				_subview = "main"
				_rebuild()
			else:
				on_resume.call()

func _rebuild():
	for c in get_children():
		c.queue_free()

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.09, 0.08, 0.80)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := VVUI.panel("CardPanel")
	card.custom_minimum_size = Vector2(560 if _subview == "main" else 740, 420)
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	match _subview:
		"main": _build_main(v)
		"controls": _build_controls(v)
		"settings": _build_settings(v)
		"confirm_restart": _build_confirm(v, "Restart Match?", "Restart this bout from the Vaadivaasal gate? Current round progress is discarded.", "Restart", true, func(): on_restart.call())
		"confirm_home": _build_confirm(v, "Return Home?", "Leave the arena and return to Home? No rewards will be earned for this incomplete bout.", "Return Home", true, func(): on_home.call())

func _build_main(v: VBoxContainer):
	v.add_child(VVUI.label(TranslationServer.translate("PAUSE_TITLE"), 36, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var res_btn := VVUI.button(TranslationServer.translate("BTN_RESUME"), func(): on_resume.call(), "AccentButton", Vector2(0, 54))
	v.add_child(res_btn)
	v.add_child(VVUI.button(TranslationServer.translate("BTN_CONTROLS"), func():
		_subview = "controls"; _rebuild(), "", Vector2(0, 48)))
	v.add_child(VVUI.button(TranslationServer.translate("BTN_SETTINGS"), func():
		_subview = "settings"; _rebuild(), "", Vector2(0, 48)))
	v.add_child(VVUI.button(TranslationServer.translate("BTN_RESTART"), func():
		_subview = "confirm_restart"; _rebuild(), "", Vector2(0, 48)))
	v.add_child(VVUI.button(TranslationServer.translate("BTN_RETURN_HOME"), func():
		_subview = "confirm_home"; _rebuild(), "DangerButton", Vector2(0, 48)))
	res_btn.call_deferred("grab_focus")

func _build_controls(v: VBoxContainer):
	v.add_child(VVUI.label("ARENA CONTROLS & TIPS", 28, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	for row in [
		["WASD / Arrows", "Move Veeran & Lean into resistance cues"],
		["SHIFT", "Sprint (loud; alerts the bull quickly)"],
		["C / CTRL", "Sneak quietly behind the bull's sight cone"],
		["E", "Dodge roll away from charges  /  Press during HORN NOW"],
		["SPACE", "Hold to catch the hump  /  Tap 2× during resistance moves"],
		["P  /  ESC", "Pause / Resume match"],
		["R", "Quick restart round"],
		["Touch Controls", "Coming later (desktop keyboard & mouse active)"]
	]:
		grid.add_child(VVUI.label(row[0], 18, VVTheme.GOLD))
		grid.add_child(VVUI.label(row[1], 18, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))
	var back_btn := VVUI.button(TranslationServer.translate("BTN_BACK"), func(): _subview = "main"; _rebuild(), "AccentButton", Vector2(180, 48))
	back_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(back_btn)
	back_btn.call_deferred("grab_focus")

func _build_settings(v: VBoxContainer):
	var gs = get_node_or_null("/root/GameState")
	v.add_child(VVUI.label(TranslationServer.translate("SETTINGS_TITLE"), 28, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	if gs:
		v.add_child(_slider_row("Music Volume", float(gs.settings.get("music_volume", 0.65)), 0.0, 1.0, func(val: float): gs.update_setting("music_volume", val)))
		v.add_child(_slider_row("SFX Volume", float(gs.settings.get("sfx_volume", 0.85)), 0.0, 1.0, func(val: float): gs.update_setting("sfx_volume", val)))
		v.add_child(_slider_row("Camera Shake", float(gs.settings.get("camera_shake", 1.0)), 0.0, 1.5, func(val: float): gs.update_setting("camera_shake", val)))
		var rf_chk := CheckButton.new()
		rf_chk.text = "Reduced Arena Screen Flash"
		rf_chk.button_pressed = bool(gs.settings.get("reduced_flash", false))
		rf_chk.toggled.connect(func(on: bool): gs.update_setting("reduced_flash", on))
		v.add_child(rf_chk)
		var lang_btn := VVUI.button("Language: " + ("English" if str(gs.settings.get("language", "en")) == "en" else "தமிழ்"), func():
			var nl := "ta" if str(gs.settings.get("language", "en")) == "en" else "en"
			gs.update_setting("language", nl)
			_rebuild(), "", Vector2(0, 44))
		v.add_child(lang_btn)
	var back_btn := VVUI.button(TranslationServer.translate("BTN_BACK"), func(): _subview = "main"; _rebuild(), "AccentButton", Vector2(180, 48))
	back_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(back_btn)
	back_btn.call_deferred("grab_focus")

func _slider_row(title_txt: String, cur: float, min_v: float, max_v: float, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var l := VVUI.label(title_txt, 19, VVTheme.IVORY)
	l.custom_minimum_size = Vector2(200, 0)
	h.add_child(l)
	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = 0.05
	sl.value = cur
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pct := VVUI.label("%d%%" % int(round(cur * 100.0)), 18, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	pct.custom_minimum_size = Vector2(65, 0)
	sl.value_changed.connect(func(nv: float):
		pct.text = "%d%%" % int(round(nv * 100.0))
		cb.call(nv))
	h.add_child(sl)
	h.add_child(pct)
	return h

func _build_confirm(v: VBoxContainer, title_txt: String, body_txt: String, ok_txt: String, danger: bool, cb: Callable):
	v.add_child(VVUI.label(title_txt, 28, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var b := VVUI.label(body_txt, 20, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_CENTER, true)
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(b)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	row.add_child(VVUI.button(TranslationServer.translate("BTN_CANCEL"), func(): _subview = "main"; _rebuild(), "SubtleButton", Vector2(180, 48)))
	var ok_b := VVUI.button(ok_txt, cb, "DangerButton" if danger else "AccentButton", Vector2(180, 48))
	row.add_child(ok_b)
	ok_b.call_deferred("grab_focus")

extends Screen
## Screen A: Splash / Start screen.
## Displays Velzham Game Studio identity briefly, then Vaadi Vaasal title menu.

var _intro_done: bool = false
var _intro_timer: float = 0.0
var _intro_layer: Control
var _menu_layer: Control

func on_init():
	if DisplayServer.get_name() == "headless":
		_intro_done = true

func _process(dt: float):
	super._process(dt)
	if not _intro_done:
		_intro_timer += dt
		if _intro_layer:
			_intro_layer.modulate.a = clampf(1.0 - maxf(0.0, _intro_timer - 0.85) / 0.35, 0.0, 1.0)
		if _intro_timer >= 1.2:
			_finish_intro()

func _finish_intro():
	if _intro_done:
		return
	_intro_done = true
	if _intro_layer:
		_intro_layer.visible = false
	if _menu_layer:
		_menu_layer.visible = true

func _input(ev: InputEvent):
	if not _intro_done and ((ev is InputEventKey and ev.pressed) or (ev is InputEventMouseButton and ev.pressed)):
		get_viewport().set_input_as_handled()
		_finish_intro()
		return
	super._input(ev)

func on_escape():
	if _modal_layer and _modal_layer.visible:
		close_modal()
		return
	show_confirm(tr("BTN_QUIT"), "Leave Vaadi Vaasal?", func(): get_tree().quit(), tr("BTN_QUIT"), true)

func build():
	var root_box := VBoxContainer.new()
	root_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ui_root.add_child(root_box)

	# Intro overlay
	_intro_layer = CenterContainer.new()
	_intro_layer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_intro_layer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_intro_layer.visible = not _intro_done
	root_box.add_child(_intro_layer)

	var intro_v := VBoxContainer.new()
	intro_v.add_theme_constant_override("separation", 12)
	intro_v.alignment = BoxContainer.ALIGNMENT_CENTER
	_intro_layer.add_child(intro_v)
	intro_v.add_child(VVUI.label(tr("STUDIO_NAME"), 44, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	intro_v.add_child(VVUI.label(tr("STUDIO_PRESENTS"), 22, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_CENTER))
	intro_v.add_child(VVUI.label("Click or press any key to continue", 16, VVTheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	# Main Start menu
	_menu_layer = HBoxContainer.new()
	_menu_layer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_layer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_menu_layer.add_theme_constant_override("separation", 28)
	_menu_layer.visible = _intro_done
	root_box.add_child(_menu_layer)

	# Left Hero Identity
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 14)
	_menu_layer.add_child(left)

	left.add_child(VVUI.label("வாடிவாசல்", 48, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	left.add_child(VVUI.label(tr("APP_TITLE"), 62, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT))
	left.add_child(VVUI.label(tr("APP_SUBTITLE"), 26, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT))

	var info_card := VVUI.panel("CardPanel")
	left.add_child(info_card)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 6)
	info_card.add_child(iv)
	var has_career: bool = gs.has_save and bool(gs.profile.get("onboarding_done", false))
	if has_career:
		var b: Dictionary = gs.bull()
		iv.add_child(VVUI.label("Saved Career Active", 20, VVTheme.GOLD))
		iv.add_child(VVUI.label("%s of %s  •  Day %d  •  Level %d (%s)" % [
			gs.profile.get("player_name", "Veeran"),
			gs.profile.get("village", "Alanganallur"),
			gs.day, gs.level(), gs.tier_name()
		], 20, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))
		if not b.is_empty():
			iv.add_child(VVUI.label("Active Bull: %s (%s)  •  %d Coins" % [b.name, b.get("personality", "Kangayam"), gs.coins], 18, VVTheme.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))
	else:
		iv.add_child(VVUI.label("Begin Your Journey", 20, VVTheme.GOLD))
		iv.add_child(VVUI.label("Create your tamer profile, bond with a Kangayam bull, train through Uyir, and enter Tamil Nadu's Jallikattu rings.", 19, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))

	# Right Menu Column
	var right_panel := VVUI.panel("CardPanel")
	right_panel.custom_minimum_size = Vector2(390, 0)
	right_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_menu_layer.add_child(right_panel)

	var btns := VBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	right_panel.add_child(btns)

	var cont_btn := VVUI.button(tr("BTN_CONTINUE"), func():
		gs.reset_nav_to("res://home.tscn"), "AccentButton" if has_career else "", Vector2(0, 56))
	cont_btn.disabled = not has_career
	btns.add_child(cont_btn)

	var new_btn := VVUI.button(tr("BTN_NEW_GAME"), func():
		if has_career:
			show_confirm("Start New Career?", "Starting a new game will replace your current saved career (%s). Continue?" % gs.profile.get("player_name", "Veeran"), func():
				gs.go_to("res://screens/onboarding.tscn", false), tr("BTN_NEW_GAME"), true)
		else:
			gs.go_to("res://screens/onboarding.tscn", false), "" if has_career else "AccentButton", Vector2(0, 54))
	btns.add_child(new_btn)

	btns.add_child(VVUI.button(tr("BTN_SETTINGS"), func():
		gs.go_to("res://screens/settings.tscn"), "", Vector2(0, 48)))

	var lang_lbl := "Language: English  ->  தமிழ்" if str(gs.settings.get("language", "en")) == "en" else "மொழி: தமிழ்  ->  English"
	btns.add_child(VVUI.button(lang_lbl, func():
		var next_loc := "ta" if str(gs.settings.get("language", "en")) == "en" else "en"
		gs.update_setting("language", next_loc)
		rebuild(), "", Vector2(0, 48)))

	btns.add_child(VVUI.button(tr("BTN_CREDITS"), func():
		show_info_dialog(tr("BTN_CREDITS"),
			"VAADI VAASAL — Tamil Jallikattu Sports Game\n\n" +
			"Studio: Velzham Game Studio\n" +
			"Engine: Godot Engine 4.8 (Compatibility Renderer)\n" +
			"Character Base & Motion: Quaternius Universal Base & Animation Library (CC0)\n" +
			"Audio: Procedural native synthesized PCM audio\n" +
			"Design & Economy: Provisional values configurable in GameConfig\n\n" +
			"Built for macOS Desktop (Apple Silicon M3)."), "SubtleButton", Vector2(0, 46)))

	btns.add_child(VVUI.button(tr("BTN_QUIT"), func():
		get_tree().quit(), "SubtleButton", Vector2(0, 44)))

	if has_career:
		cont_btn.call_deferred("grab_focus")
	else:
		new_btn.call_deferred("grab_focus")

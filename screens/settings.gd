extends Screen
## Screen P: Settings.
## Exposes only working settings wired to AudioServer, Viewport/RenderingServer, Engine FPS,
## TranslationServer, VVTheme accessibility, Tutorial Replay, Credits, and double-confirmed Reset Progress.

func build():
	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 12)
	_ui_root.add_child(main)

	var has_career: bool = gs.has_save and bool(gs.profile.get("onboarding_done", false))
	main.add_child(VVUI.header_bar(tr("SETTINGS_TITLE"), gs, true, has_career))

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	main.add_child(cols)

	# LEFT: Audio, Display, Camera
	var left_card := VVUI.panel("CardPanel")
	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left_card)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 12)
	left_card.add_child(lv)

	lv.add_child(VVUI.label("Audio & Arena Display", 23, VVTheme.GOLD))
	lv.add_child(_slider_row("Music Volume", float(gs.settings.get("music_volume", 0.65)), 0.0, 1.0, 0.05, func(val: float):
		gs.update_setting("music_volume", val)))
	lv.add_child(_slider_row("SFX Volume", float(gs.settings.get("sfx_volume", 0.85)), 0.0, 1.0, 0.05, func(val: float):
		gs.update_setting("sfx_volume", val)
		var audio := get_node_or_null("/root/Audio")
		if audio and audio.has_method("play_confirm"):
			audio.play_confirm()))

	lv.add_child(_slider_row("Camera Shake Intensity", float(gs.settings.get("camera_shake", 1.0)), 0.0, 1.5, 0.1, func(val: float):
		gs.update_setting("camera_shake", val)))

	# Graphics Quality
	var g_row := HBoxContainer.new()
	g_row.add_theme_constant_override("separation", 10)
	lv.add_child(g_row)
	var g_lbl := VVUI.label("Graphics Quality", 19, VVTheme.IVORY)
	g_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g_row.add_child(g_lbl)
	var q_cur := int(gs.settings.get("graphics_quality", 1))
	for pair in [[0, "Standard"], [1, "Balanced"], [2, "High"]]:
		g_row.add_child(VVUI.button(pair[1], func():
			gs.update_setting("graphics_quality", pair[0])
			show_toast("Graphics set to %s" % pair[1], "success")
			rebuild(), "AccentButton" if q_cur == pair[0] else "SubtleButton", Vector2(115, 42)))

	# Frame Rate Preference
	var f_row := HBoxContainer.new()
	f_row.add_theme_constant_override("separation", 10)
	lv.add_child(f_row)
	var f_lbl := VVUI.label("Frame Rate Cap", 19, VVTheme.IVORY)
	f_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f_row.add_child(f_lbl)
	var fps_cur := int(gs.settings.get("fps_limit", 60))
	for pair in [[60, "60 FPS"], [120, "120 FPS"], [0, "Unlimited"]]:
		f_row.add_child(VVUI.button(pair[1], func():
			gs.update_setting("fps_limit", pair[0])
			show_toast("Frame cap set to %s" % pair[1], "success")
			rebuild(), "AccentButton" if fps_cur == pair[0] else "SubtleButton", Vector2(115, 42)))

	# VSync
	var vsync_chk := CheckButton.new()
	vsync_chk.text = "VSync (reduces screen tearing on macOS)"
	vsync_chk.button_pressed = bool(gs.settings.get("vsync", true))
	vsync_chk.toggled.connect(func(on: bool):
		gs.update_setting("vsync", on))
	lv.add_child(vsync_chk)

	# RIGHT: Language, Accessibility, Tutorial, Credits, Reset
	var right_card := VVUI.panel("CardPanel")
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right_card)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 12)
	right_card.add_child(rv)

	rv.add_child(VVUI.label("Language & Accessibility", 23, VVTheme.GOLD))

	var l_row := HBoxContainer.new()
	l_row.add_theme_constant_override("separation", 10)
	rv.add_child(l_row)
	var l_lbl := VVUI.label("Language / மொழி", 19, VVTheme.IVORY)
	l_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_row.add_child(l_lbl)
	var cur_lang := str(gs.settings.get("language", "en"))
	l_row.add_child(VVUI.button("English", func():
		gs.update_setting("language", "en")
		rebuild(), "AccentButton" if cur_lang == "en" else "SubtleButton", Vector2(130, 44)))
	l_row.add_child(VVUI.button("தமிழ்", func():
		gs.update_setting("language", "ta")
		rebuild(), "AccentButton" if cur_lang == "ta" else "SubtleButton", Vector2(130, 44)))

	var large_chk := CheckButton.new()
	large_chk.text = "Large UI Text (115% text scaling)"
	large_chk.button_pressed = bool(gs.settings.get("large_text", false))
	large_chk.toggled.connect(func(on: bool):
		gs.update_setting("large_text", on)
		rebuild())
	rv.add_child(large_chk)

	var hc_chk := CheckButton.new()
	hc_chk.text = "High Contrast Panels & Borders"
	hc_chk.button_pressed = bool(gs.settings.get("high_contrast", false))
	hc_chk.toggled.connect(func(on: bool):
		gs.update_setting("high_contrast", on)
		rebuild())
	rv.add_child(hc_chk)

	var rf_chk := CheckButton.new()
	rf_chk.text = "Reduced Arena Screen Flash"
	rf_chk.button_pressed = bool(gs.settings.get("reduced_flash", false))
	rf_chk.toggled.connect(func(on: bool):
		gs.update_setting("reduced_flash", on))
	rv.add_child(rf_chk)

	rv.add_child(HSeparator.new())
	rv.add_child(VVUI.label("Career & Information", 20, VVTheme.GOLD))

	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 10)
	rv.add_child(util_row)

	var tut_btn := VVUI.button("Replay Tutorial", func():
		gs.nav_context["onboarding_replay"] = true
		gs.go_to("res://screens/onboarding.tscn"), "", Vector2(0, 48))
	tut_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	util_row.add_child(tut_btn)

	var cred_btn := VVUI.button(tr("BTN_CREDITS"), func():
		show_info_dialog(tr("BTN_CREDITS"),
			"VAADI VAASAL — Tamil Jallikattu Sports Game\n\n" +
			"Studio: Velzham Game Studio\n" +
			"Engine: Godot Engine 4.8 (Compatibility Renderer)\n" +
			"Character Assets: Quaternius Universal Base & Animation Library (CC0)\n" +
			"Bull Rig: Kangayam Stride 03 Master\n" +
			"Audio: Procedural native synthesized PCM audio\n" +
			"Fonts: System Latin + Tamil Sangam MN / Noto Sans Tamil fallback"), "", Vector2(0, 48))
	cred_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	util_row.add_child(cred_btn)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(sp)

	var reset_btn := VVUI.button("Reset Saved Progress...", func():
		show_confirm("Reset All Progress?", "This will erase your player profile, all bulls, coins, career history, and achievements. Continue?", func():
			show_confirm("Final Confirmation", "Are you completely sure? All career progress will be permanently deleted.", func():
				gs.reset_progress_to_fresh()
				show_toast("Progress reset.", "info")
				gs.reset_nav_to("res://screens/splash.tscn"), "Erase Forever", true), "Reset Progress", true), "DangerButton", Vector2(0, 50))
	reset_btn.disabled = not gs.has_save
	rv.add_child(reset_btn)

func _slider_row(title_txt: String, cur: float, min_v: float, max_v: float, step_v: float, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var l := VVUI.label(title_txt, 19, VVTheme.IVORY)
	l.custom_minimum_size = Vector2(230, 0)
	h.add_child(l)
	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value = cur
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pct := VVUI.label("%d%%" % int(round(cur * 100.0)), 18, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	pct.custom_minimum_size = Vector2(68, 0)
	sl.value_changed.connect(func(nv: float):
		pct.text = "%d%%" % int(round(nv * 100.0))
		cb.call(nv))
	h.add_child(sl)
	h.add_child(pct)
	return h

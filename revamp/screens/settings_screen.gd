extends RevampScreen
## Every control here changes the game at once and is saved.

func _init() -> void:
	shot = "wide"

func build_screen() -> void:
	var s: Dictionary = gs().settings
	content.add_child(RevampUI.header("Settings", "Changes apply at once and are saved.", back))
	var card := RevampUI.glass_card(0.96)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(card)
	var col := scroll_column(card, 12)
	_slider(col, "Sound effects", "sfx_volume", 1.0, "sound")
	_slider(col, "Camera shake", "camera_shake", 1.5, "horns")
	_choice(col, "Graphics", [["Standard", 0], ["Balanced", 1], ["High", 2]], int(s.get("graphics_quality", 1)), "graphics_quality")
	_choice(col, "Frame rate", [["60", 60], ["120", 120], ["Unlimited", 0]], int(s.get("fps_limit", 60)), "fps_limit")
	_choice(col, "Arena flashes", [["Full", false], ["Reduced", true]], bool(s.get("reduced_flash", false)), "reduced_flash")
	_choice(col, "Language", [["English", "en"], ["தமிழ்", "ta"]], str(s.get("language", "en")), "language")
	var pal := RevampUI.row(16)
	pal.add_child(_name("Colours"))
	var opts: Array = []
	for n in RevampTheme.THEME_ORDER:
		opts.append([n, n])
	var seg := RevampUI.segments(opts, RevampTheme.tokens.theme_name, func(n: String) -> void: RevampTheme.set_theme_by_name.call_deferred(n))
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pal.add_child(seg)
	col.add_child(pal)
	var last := RevampUI.row(16)
	var how := RevampUI.button("How to Play", false, 54, "help")
	how.pressed.connect(func() -> void: nav("how_to_play"))
	last.add_child(how)
	if not Career.is_first_run():
		var sure: bool = params.get("sure", false)
		var reset := RevampUI.button("Yes, erase my career" if sure else "Start a New Career", sure, 54, "restart")
		reset.pressed.connect(func() -> void:
			if not sure:
				params["sure"] = true
				refresh()
				toast("This erases your bulls, coins and titles. Press again to confirm.", false)
				return
			params.erase("sure")
			gs().reset_progress_to_fresh()
			nav("splash", {"_replace": true}))
		last.add_child(reset)
	col.add_child(last)
	var quit := RevampUI.button("Quit Game", false, 54, "close")
	quit.pressed.connect(func() -> void:
		gs().save()
		get_tree().quit())
	last.add_child(quit)

func _name(text: String) -> Label:
	var l := RevampUI.line(text, 21, "text", true)
	l.custom_minimum_size.x = 210
	return l

func _slider(col: VBoxContainer, text: String, key: String, top: float, icon_id: String) -> void:
	var r := RevampUI.row(16)
	r.add_child(_name(text))
	var sl := HSlider.new()
	sl.max_value = top
	sl.step = 0.05
	sl.value = float(gs().settings.get(key, 1.0))
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.custom_minimum_size.y = 40
	var val := RevampUI.line("%d%%" % int(round(sl.value * 100)), 20, "text", true)
	val.custom_minimum_size.x = 70
	sl.value_changed.connect(func(x: float) -> void:
		val.text = "%d%%" % int(round(x * 100))
		gs().update_setting(key, x))
	sl.drag_ended.connect(func(_c: bool) -> void: RevampUI.sound("confirm"))
	r.add_child(RevampUI.icon(icon_id, 26, "warm"))
	r.add_child(sl)
	r.add_child(val)
	col.add_child(r)

func _choice(col: VBoxContainer, text: String, options: Array, current, key: String) -> void:
	var r := RevampUI.row(16)
	r.add_child(_name(text))
	var seg := RevampUI.segments(options, current, func(x) -> void:
		gs().update_setting(key, x)
		refresh())
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(seg)
	col.add_child(r)

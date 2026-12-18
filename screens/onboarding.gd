extends Screen
## Screen B: First-Time Player Onboarding.
## Steps: 1 Player Name -> 2 Village -> 3 Starter Bull -> 4 Bull Name -> 5 Uyir Intro -> 6 Interactive Gameplay Intro -> Home.

var step: int = 0
var replay_mode: bool = false
var player_name: String = ""
var village_name: String = "Alanganallur"
var preset_idx: int = 0
var bull_name: String = "Karuppan"
var bull_name_edited: bool = false
var preview: BullPreview3D
var _practice_tested: Dictionary = {"move": false, "sprint": false, "sneak": false, "dodge": false, "grab": false}
var _practice_labels: Dictionary = {}

func on_init():
	replay_mode = bool(gs.nav_context.get("onboarding_replay", false))
	if replay_mode:
		step = 4
	if gs.profile.get("player_name", "") != "" and gs.has_save:
		player_name = str(gs.profile.player_name)
		village_name = str(gs.profile.get("village", "Alanganallur"))
	preview = BullPreview3D.new()
	preview.zoom_enabled = false
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preserve_node(preview)

func on_escape():
	if _modal_layer and _modal_layer.visible:
		close_modal()
		return
	var min_step := 4 if replay_mode else 0
	if step > min_step:
		step -= 1
		rebuild()
	else:
		gs.nav_context["onboarding_replay"] = false
		gs.go_back("res://screens/splash.tscn")

func _input(ev: InputEvent):
	if step == 5 and ev is InputEventKey and ev.pressed and not ev.echo:
		var updated := false
		if ev.keycode in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			_practice_tested["move"] = true; updated = true
		elif ev.keycode == KEY_SHIFT:
			_practice_tested["sprint"] = true; updated = true
		elif ev.keycode in [KEY_C, KEY_CTRL]:
			_practice_tested["sneak"] = true; updated = true
		elif ev.keycode == KEY_E:
			_practice_tested["dodge"] = true; updated = true
		elif ev.keycode == KEY_SPACE:
			_practice_tested["grab"] = true; updated = true
		if updated:
			_refresh_practice_badges()
	super._input(ev)

func _refresh_practice_badges():
	for k in _practice_labels:
		var l: Label = _practice_labels[k]
		if is_instance_valid(l):
			var ok: bool = bool(_practice_tested.get(k, false))
			l.modulate = VVTheme.SUCCESS if ok else VVTheme.IVORY
			if ok and not l.text.begins_with("[OK] "):
				l.text = "[OK] " + l.text

func build():
	preview.set_preview_active(step == 2 or step == 3)
	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 16)
	_ui_root.add_child(main)

	# Top bar
	var top := VVUI.panel("HeaderPanel")
	main.add_child(top)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 12)
	top.add_child(th)
	th.add_child(VVUI.label(tr("ONBOARD_TITLE"), 28, VVTheme.GOLD))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(spacer)
	th.add_child(VVUI.label("Step %d of 6" % (step + 1), 20, VVTheme.IVORY))
	var skip_btn := VVUI.button(tr("BTN_SKIP_TUTORIAL"), func():
		_finish_onboarding(false), "SubtleButton", Vector2(160, 44))
	th.add_child(skip_btn)

	# Body container
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(center)

	var card := VVUI.panel("CardPanel")
	card.custom_minimum_size = Vector2(980, 470)
	center.add_child(card)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	card.add_child(body)

	match step:
		0: _build_step_player_name(body)
		1: _build_step_village(body)
		2: _build_step_starter_bull(body)
		3: _build_step_bull_name(body)
		4: _build_step_uyir_intro(body)
		5: _build_step_gameplay_intro(body)

func _build_step_player_name(body: VBoxContainer):
	body.add_child(VVUI.label("Who steps into the Vaadivaasal?", 32, VVTheme.GOLD))
	body.add_child(VVUI.label("Enter your tamer name. Your village and reputation will grow around this name.", 20, VVTheme.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))

	var le := LineEdit.new()
	le.placeholder_text = "e.g. Kavin, Selvam, Muthu..."
	le.text = player_name
	le.max_length = 22
	le.custom_minimum_size = Vector2(460, 54)
	le.text_changed.connect(func(t: String): player_name = t)
	body.add_child(le)

	var quick_row := HBoxContainer.new()
	quick_row.add_theme_constant_override("separation", 10)
	body.add_child(quick_row)
	quick_row.add_child(VVUI.label("Suggestions:", 18, VVTheme.MUTED))
	for nm in ["Kavin", "Veeran", "Selvam", "Marudhu"]:
		quick_row.add_child(VVUI.button(nm, func():
			player_name = nm
			le.text = nm, "SubtleButton", Vector2(110, 40)))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(spacer)

	_add_nav_row(body, false, tr("BTN_NEXT"), func():
		if player_name.strip_edges().length() < 2:
			show_toast("Please enter a player name (at least 2 characters).", "error")
			return
		step = 1
		rebuild())
	le.call_deferred("grab_focus")

func _build_step_village(body: VBoxContainer):
	body.add_child(VVUI.label("Choose Your Home Village", 32, VVTheme.GOLD))
	body.add_child(VVUI.label("Pick a renowned Jallikattu village or type your own hometown.", 20, VVTheme.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)

	var le := LineEdit.new()
	for v in GameState.VILLAGE_PRESETS:
		var chosen: bool = (village_name == str(v))
		grid.add_child(VVUI.button(v, func():
			village_name = v
			le.text = v
			rebuild(), "AccentButton" if chosen else "SubtleButton", Vector2(210, 46)))

	body.add_child(VVUI.label("Or type a village name:", 18, VVTheme.IVORY))
	le.text = village_name
	le.placeholder_text = "Enter your village..."
	le.max_length = 28
	le.custom_minimum_size = Vector2(460, 50)
	le.text_changed.connect(func(t: String): village_name = t)
	body.add_child(le)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(spacer)

	_add_nav_row(body, true, tr("BTN_NEXT"), func():
		if village_name.strip_edges().length() < 2:
			show_toast("Please pick or type a village name.", "error")
			return
		step = 2
		rebuild())

func _build_step_starter_bull(body: VBoxContainer):
	body.add_child(VVUI.label("Select Your Starter Bull", 32, VVTheme.GOLD))
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 18)
	body.add_child(split)

	var list := VBoxContainer.new()
	list.custom_minimum_size = Vector2(360, 0)
	list.add_theme_constant_override("separation", 10)
	split.add_child(list)

	for i in GameState.STARTER_PRESETS.size():
		var p: Dictionary = GameState.STARTER_PRESETS[i]
		var active := i == preset_idx
		var btn := VVUI.button("%s  (%s)" % [p.name, p.breed], func():
			preset_idx = i
			if not bull_name_edited:
				bull_name = str(p.name)
			rebuild(), "AccentButton" if active else "", Vector2(0, 52))
		list.add_child(btn)

	var chosen: Dictionary = GameState.STARTER_PRESETS[preset_idx]
	list.add_child(VVUI.label(str(chosen.tagline), 18, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))
	list.add_child(VVUI.uyir_meters(chosen.uyir, true))

	preview.set_bull_stats(chosen.uyir)
	split.add_child(preview)

	_add_nav_row(body, true, tr("BTN_NEXT"), func():
		if not bull_name_edited:
			bull_name = str(GameState.STARTER_PRESETS[preset_idx].name)
		step = 3
		rebuild())

func _build_step_bull_name(body: VBoxContainer):
	var chosen: Dictionary = GameState.STARTER_PRESETS[preset_idx]
	body.add_child(VVUI.label("Name Your Starter Bull", 32, VVTheme.GOLD))
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 18)
	body.add_child(split)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(420, 0)
	left.add_theme_constant_override("separation", 12)
	split.add_child(left)

	left.add_child(VVUI.label("Give your %s bull a proud name for the arena board and festival records." % chosen.breed, 19, VVTheme.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))
	var le := LineEdit.new()
	le.text = bull_name
	le.placeholder_text = str(chosen.name)
	le.max_length = 20
	le.custom_minimum_size = Vector2(0, 54)
	le.text_changed.connect(func(t: String):
		bull_name = t
		bull_name_edited = true)
	left.add_child(le)

	var p_card := VVUI.panel("SubtlePanel")
	p_card.add_child(VVUI.uyir_meters(chosen.uyir, true))
	left.add_child(p_card)

	preview.set_bull_stats(chosen.uyir)
	split.add_child(preview)

	_add_nav_row(body, true, tr("BTN_NEXT"), func():
		if bull_name.strip_edges().length() < 2:
			show_toast("Please give your bull a name (at least 2 characters).", "error")
			return
		step = 4
		rebuild())
	le.call_deferred("grab_focus")

func _build_step_uyir_intro(body: VBoxContainer):
	body.add_child(VVUI.label("Understanding Uyir (உயிர்) — The Spirit of the Bull", 30, VVTheme.GOLD))
	body.add_child(VVUI.label("Every bull is shaped by four Uyir qualities (0–100). Training and daily care change how your bull behaves inside the Vaadivaasal.", 19, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)

	var items := [
		["உடல்  Udal (Body)", "Drives charge speed, physical force and endurance during long bouts."],
		["இயல்பு  Iyalbu (Nature)", "Shapes aggression, rooting displays, intimidation and bucking pressure."],
		["அறிவு  Arivu (Mind)", "Controls arena awareness, vision range, circling and sudden feints."],
		["உறவு  Uravu (Bond)", "Deepened in Tholuvam care and bonding drills; calms stubbornness and lifts value."]
	]
	for it in items:
		var p := VVUI.panel("SubtlePanel")
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		p.add_child(v)
		v.add_child(VVUI.label(it[0], 22, VVTheme.GOLD))
		v.add_child(VVUI.label(it[1], 18, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))
		grid.add_child(p)

	_add_nav_row(body, true, tr("BTN_NEXT"), func():
		step = 5
		rebuild())

func _build_step_gameplay_intro(body: VBoxContainer):
	body.add_child(VVUI.label("Arena Technique — Quick Interactive Warm-Up", 30, VVTheme.GOLD))
	body.add_child(VVUI.label("Try pressing the arena keys below to test them, or jump straight to Home whenever ready:", 19, VVTheme.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))

	var flow := HBoxContainer.new()
	flow.add_theme_constant_override("separation", 10)
	body.add_child(flow)
	var stages := [
		["1. Stalk & Sneak", "Watch the bull's cone. Approach the flank quietly."],
		["2. Arm Raised", "Get beside or behind the shoulder. Hold SPACE to leap."],
		["3. Clench & Lean", "Keep SPACE held. Lean with WASD & tap SPACE 2× on cues."],
		["4. Horn Counter", "When HORN NOW flashes after leaning, press E to recover grip!"]
	]
	for st in stages:
		var p := VVUI.panel("SubtlePanel")
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := VBoxContainer.new()
		p.add_child(v)
		v.add_child(VVUI.label(st[0], 18, VVTheme.GOLD))
		v.add_child(VVUI.label(st[1], 16, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))
		flow.add_child(p)

	var test_panel := VVUI.panel("SubtlePanel")
	test_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(test_panel)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 8)
	test_panel.add_child(tv)
	tv.add_child(VVUI.label("Interactive Key Check (press keys on your keyboard):", 19, VVTheme.GOLD))

	var keys_grid := GridContainer.new()
	keys_grid.columns = 3
	keys_grid.add_theme_constant_override("h_separation", 16)
	keys_grid.add_theme_constant_override("v_separation", 8)
	tv.add_child(keys_grid)

	_practice_labels.clear()
	var key_defs := [
		["move", "WASD / Arrows — Move & Lean"],
		["sprint", "SHIFT — Sprint"],
		["sneak", "C / CTRL — Sneak Quietly"],
		["dodge", "E — Dodge Roll / Horn Counter"],
		["grab", "SPACE — Catch, Hold & Tap"]
	]
	for kd in key_defs:
		var lbl := VVUI.label(kd[1], 19, VVTheme.IVORY)
		keys_grid.add_child(lbl)
		_practice_labels[kd[0]] = lbl
	_refresh_practice_badges()

	_add_nav_row(body, true, tr("BTN_FINISH"), func():
		_finish_onboarding(true))

func _add_nav_row(body: VBoxContainer, show_prev: bool, next_txt: String, on_next: Callable):
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	body.add_child(row)
	var min_s := 4 if replay_mode else 0
	if show_prev and step > min_s:
		row.add_child(VVUI.button("< Previous", func():
			step -= 1
			rebuild(), "SubtleButton", Vector2(160, 50)))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	var next_btn := VVUI.button(next_txt, on_next, "AccentButton", Vector2(220, 52))
	row.add_child(next_btn)

func _finish_onboarding(tutorial_completed: bool):
	if replay_mode:
		gs.nav_context["onboarding_replay"] = false
		gs.profile["tutorial_done"] = true
		gs.save()
		gs.go_back("res://home.tscn")
		return
	var chosen: Dictionary = GameState.STARTER_PRESETS[preset_idx]
	var p_final := player_name.strip_edges() if player_name.strip_edges().length() >= 2 else "Veeran"
	var v_final := village_name.strip_edges() if village_name.strip_edges().length() >= 2 else "Alanganallur"
	var b_final := bull_name.strip_edges() if bull_name.strip_edges().length() >= 2 else str(chosen.name)
	gs.start_new_career_from_onboarding(p_final, v_final, str(chosen.id), b_final, tutorial_completed)
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_confirm"):
		audio.play_confirm()
	gs.reset_nav_to("res://home.tscn")

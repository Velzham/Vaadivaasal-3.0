extends Screen
## Screen F: Training Grounds.
## Hosts the four Uyir drills inside a reusable TrainingActivity framework, with condition preview and before/after feedback.

var preview: BullPreview3D
var bull_idx: int = 0
var active_activity: TrainingActivityPanel = null
var last_summary: String = ""

func on_init():
	for i in gs.bulls.size():
		if int(gs.bulls[i].id) == gs.selected:
			bull_idx = i
			break
	preview = BullPreview3D.new()
	preview.zoom_enabled = false
	preview.custom_minimum_size = Vector2(360, 0)
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preserve_node(preview)

func build():
	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 12)
	_ui_root.add_child(main)

	main.add_child(VVUI.header_bar(tr("TRAINING_TITLE"), gs, true, true))

	var b: Dictionary = gs.bull()
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	main.add_child(cols)

	# LEFT: Bull Preview + Condition & Uyir
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(390, 0)
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 10)
	cols.add_child(left)

	var switcher := HBoxContainer.new()
	switcher.add_theme_constant_override("separation", 8)
	left.add_child(switcher)
	var prev_b := VVUI.button("<", func(): _step_bull(-1), "SubtleButton", Vector2(54, 42))
	prev_b.disabled = gs.bulls.size() <= 1 or active_activity != null
	var next_b := VVUI.button(">", func(): _step_bull(1), "SubtleButton", Vector2(54, 42))
	next_b.disabled = gs.bulls.size() <= 1 or active_activity != null
	var b_lbl := VVUI.label(str(b.get("name", "Kaalai")), 22, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	b_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	switcher.add_child(prev_b)
	switcher.add_child(b_lbl)
	switcher.add_child(next_b)

	preview.set_bull_stats(b)
	preview.set_preview_active(true)
	left.add_child(preview)
	left.add_child(VVUI.label("Bull victories %d  •  Rep %d" % [b.get("bull_victories", 0), b.get("arena_rep", 0)], 16, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER))

	var stats_card := VVUI.panel("CardPanel")
	left.add_child(stats_card)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	stats_card.add_child(sv)
	sv.add_child(VVUI.uyir_meters(b, true))
	sv.add_child(HSeparator.new())
	sv.add_child(VVUI.condition_meters(b, true))

	# RIGHT: Drill List OR Active Reusable Drill Activity
	if active_activity != null:
		cols.add_child(active_activity)
		return

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	cols.add_child(right)

	var fit_pct := int(round(BullData.condition_factor(b) * 100.0))
	var exp_gain: int = gs.expected_training_gain(b)
	var header_card := VVUI.panel("CardPanel")
	right.add_child(header_card)
	var hv := HBoxContainer.new()
	hv.add_theme_constant_override("separation", 16)
	header_card.add_child(hv)
	hv.add_child(VVUI.label("Training Points Today: %d / %d" % [gs.train_points, gs.config.daily_train_points], 21, VVTheme.GOLD if gs.train_points > 0 else VVTheme.RED.lightened(0.25)))
	var cond_l := VVUI.label("Condition Effect: %d%%  (Expected Gain: +%d Uyir)" % [fit_pct, exp_gain], 19, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_RIGHT)
	cond_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(cond_l)

	if last_summary != "":
		var fb := VVUI.panel("SubtlePanel")
		fb.add_theme_stylebox_override("panel", VVTheme.style(Color(VVTheme.TEAL, 0.7), VVTheme.SUCCESS, 10, 2, 14, 8))
		fb.add_child(VVUI.label(last_summary, 18, VVTheme.SUCCESS, HORIZONTAL_ALIGNMENT_CENTER, true))
		right.add_child(fb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)

	for d in gs.config.training_drills:
		list.add_child(_make_drill_card(d, b, exp_gain))

func _make_drill_card(d: Dictionary, b: Dictionary, exp_gain: int) -> PanelContainer:
	var card := VVUI.panel("CardPanel")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	row.add_child(info)

	var attr_lbl := TranslationServer.translate(VVUI.UYIR_LABELS.get(d.key, "UYIR_UDAL"))
	var cur_val := int(b.get(d.key, 0))
	info.add_child(VVUI.label("%s  (%s: %d/100)" % [d.name, attr_lbl, cur_val], 22, VVTheme.GOLD))
	info.add_child(VVUI.label(str(d.desc), 17, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))
	info.add_child(VVUI.label("Cost: %d Coins • 1 Train Pt • -%d Fed   |   Expected: +%d Uyir, +%d XP" % [
		int(d.cost), int(d.hunger_cost), exp_gain, int(d.xp_reward)
	], 16, VVTheme.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))

	var at_cap := cur_val >= 100
	var can_start: bool = (gs.train_points >= int(d.train_points) and gs.coins >= int(d.cost) and not at_cap)
	var btn_txt := "MAXED" if at_cap else tr("BTN_START")
	var start_btn := VVUI.button(btn_txt, func(): _start_drill(d, b), "AccentButton" if can_start else "", Vector2(140, 54))
	start_btn.disabled = not can_start
	row.add_child(start_btn)
	return card

func _start_drill(d: Dictionary, b: Dictionary):
	preview.play_reaction(str(d.get("anim", "trot")), 2.6)
	var act: TrainingActivityPanel = load("res://screens/training_activity.tscn").instantiate()
	active_activity = act
	act.drill_cancelled.connect(func():
		active_activity = null
		rebuild())
	act.drill_finished.connect(func(res: Dictionary):
		active_activity = null
		if res.has("gain"):
			last_summary = "Trained %s: +%d (%d -> %d), +%d XP" % [res.drill.name, int(res.gain), int(res.before_val), int(res.after_val), int(res.xp_gain)]
		rebuild())
	rebuild()
	act.begin(d, b)

func _step_bull(delta: int):
	if gs.bulls.size() <= 1:
		return
	bull_idx = (bull_idx + delta + gs.bulls.size()) % gs.bulls.size()
	gs.select_bull(int(gs.bulls[bull_idx].id))
	rebuild()

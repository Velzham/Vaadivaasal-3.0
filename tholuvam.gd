extends Screen
## Screen D: Tholuvam — Cattle Shed.
## Live 3D bull preview, bull switcher, condition & Uyir meters, and 5 care actions with visual feedback.

var preview: BullPreview3D
var bull_idx: int = 0
var _last_action_msg: String = ""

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

func _sync_idx():
	if gs.bulls.is_empty():
		bull_idx = 0
		return
	bull_idx = clampi(bull_idx, 0, gs.bulls.size() - 1)
	if int(gs.bulls[bull_idx].id) != gs.selected:
		for i in gs.bulls.size():
			if int(gs.bulls[i].id) == gs.selected:
				bull_idx = i
				break

func build():
	_sync_idx()
	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 12)
	_ui_root.add_child(main)

	main.add_child(VVUI.header_bar(tr("THOLUVAM_TITLE"), gs, true, true))

	var b: Dictionary = gs.bull()
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	main.add_child(cols)

	# LEFT: 3D Preview + Bull Switcher + Uyir Summary
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(400, 0)
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 10)
	cols.add_child(left)

	var switcher := HBoxContainer.new()
	switcher.add_theme_constant_override("separation", 8)
	left.add_child(switcher)
	var prev_b := VVUI.button("<", func(): _step_bull(-1), "SubtleButton", Vector2(54, 44))
	prev_b.disabled = gs.bulls.size() <= 1
	var next_b := VVUI.button(">", func(): _step_bull(1), "SubtleButton", Vector2(54, 44))
	next_b.disabled = gs.bulls.size() <= 1
	var name_lbl := VVUI.label("%s  (%d/%d)" % [b.get("name", "Kaalai"), bull_idx + 1, gs.bulls.size()], 22, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	switcher.add_child(prev_b)
	switcher.add_child(name_lbl)
	switcher.add_child(next_b)

	preview.set_bull_stats(b)
	preview.set_preview_active(true)
	left.add_child(preview)
	left.add_child(VVUI.label("Bull victories %d  •  Rep %d" % [b.get("bull_victories", 0), b.get("arena_rep", 0)], 16, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER))

	var uyir_panel := VVUI.panel("CardPanel")
	left.add_child(uyir_panel)
	var uv := VBoxContainer.new()
	uv.add_theme_constant_override("separation", 6)
	uyir_panel.add_child(uv)
	uv.add_child(VVUI.label("Uyir Attributes  (Bond rises with care)", 17, VVTheme.GOLD))
	uv.add_child(VVUI.uyir_meters(b, true))

	# RIGHT: Condition Meters + Daily Care Points + 5 Care Actions
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 12)
	cols.add_child(right)

	var cond_card := VVUI.panel("CardPanel")
	right.add_child(cond_card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	cond_card.add_child(cv)

	var top_cond := HBoxContainer.new()
	var cond_title := VVUI.label("Condition in Shed", 24, VVTheme.GOLD)
	cond_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_cond.add_child(cond_title)
	top_cond.add_child(VVUI.label("Daily Care Points: %d / %d" % [gs.care_points, gs.config.daily_care_points], 20, VVTheme.GOLD if gs.care_points > 0 else VVTheme.RED.lightened(0.25)))
	cv.add_child(top_cond)
	cv.add_child(VVUI.condition_meters(b, false))

	if _last_action_msg != "":
		var fb := VVUI.panel("SubtlePanel")
		fb.add_theme_stylebox_override("panel", VVTheme.style(Color(VVTheme.TEAL, 0.7), VVTheme.SUCCESS, 10, 2, 14, 8))
		fb.add_child(VVUI.label(_last_action_msg, 19, VVTheme.SUCCESS, HORIZONTAL_ALIGNMENT_CENTER, true))
		right.add_child(fb)

	# Care Action Cards
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	for act in gs.config.care_actions:
		list.add_child(_make_care_row(act, b))

	if gs.care_points <= 0:
		var day_row := HBoxContainer.new()
		day_row.alignment = BoxContainer.ALIGNMENT_END
		right.add_child(day_row)
		day_row.add_child(VVUI.button("Out of Care Points — Start Next Day", func():
			gs.next_day()
			_last_action_msg = "Day %d started — care points refilled!" % gs.day
			rebuild(), "AccentButton", Vector2(360, 48)))

func _make_care_row(act: Dictionary, b: Dictionary) -> PanelContainer:
	var card := VVUI.panel("CardPanel")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 3)
	row.add_child(info)

	var cost_parts: Array[String] = []
	var c_coins := int(act.get("coins", 0))
	var c_pts := int(act.get("care_points", 0))
	if c_coins > 0:
		cost_parts.append("%d Coins" % c_coins)
	if c_pts > 0:
		cost_parts.append("%d Care Pt" % c_pts)
	var cost_txt := "Free" if cost_parts.is_empty() else " • ".join(cost_parts)

	var gain_parts: Array[String] = []
	if int(act.get("health", 0)) > 0: gain_parts.append("+%d Health" % int(act.health))
	if int(act.get("hunger", 0)) > 0: gain_parts.append("+%d Fed" % int(act.hunger))
	if int(act.get("mood", 0)) > 0: gain_parts.append("+%d Mood" % int(act.mood))
	if int(act.get("uravu", 0)) > 0:
		var ch := float(act.get("uravu_chance", 1.0))
		gain_parts.append("+%d Bond%s" % [int(act.uravu), " (chance)" if ch < 1.0 else ""])

	info.add_child(VVUI.label("%s   [%s]" % [act.title, cost_txt], 21, VVTheme.GOLD))
	info.add_child(VVUI.label("%s  ->  %s" % [act.desc, ", ".join(gain_parts)], 16, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))

	var can_afford: bool = (gs.coins >= c_coins and gs.care_points >= c_pts)
	var act_id := str(act.id)
	var btn := VVUI.button(str(act.title), func():
		var res: Dictionary = gs.perform_care(act_id, int(b.id))
		var audio := get_node_or_null("/root/Audio")
		if res.ok:
			if audio and audio.has_method("play_care"):
				audio.play_care()
			_last_action_msg = str(res.message)
			preview.play_reaction(str(res.get("anim", "weight_shift")), 1.6)
			show_toast(str(res.message), "success")
		else:
			if audio and audio.has_method("play_error"):
				audio.play_error()
			show_toast(str(res.message), "error")
		rebuild(), "AccentButton" if can_afford else "", Vector2(140, 52))
	btn.disabled = not can_afford
	row.add_child(btn)
	return card

func _step_bull(delta: int):
	if gs.bulls.size() <= 1:
		return
	bull_idx = (bull_idx + delta + gs.bulls.size()) % gs.bulls.size()
	gs.select_bull(int(gs.bulls[bull_idx].id))
	_last_action_msg = ""
	rebuild()

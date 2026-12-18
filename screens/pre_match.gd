extends Screen
## Screen J: Pre-Match Briefing.
## Shows event details, selected bull condition & Uyir, arena rules, controls, and rewards before entering arena.tscn.

var preview: BullPreview3D

func on_init():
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
	main.add_theme_constant_override("separation", 14)
	_ui_root.add_child(main)

	main.add_child(VVUI.header_bar(tr("PREMATCH_TITLE"), gs, true, true))

	var ev: EventDef = gs.get_active_event()
	var b: Dictionary = gs.bull()
	var elig: Dictionary = gs.check_event_eligibility(ev, b)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	main.add_child(cols)

	# Left Column: Selected Bull 3D Preview + Stats
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(400, 0)
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 10)
	cols.add_child(left)

	preview.set_bull_stats(b)
	left.add_child(preview)

	var bull_info := VVUI.panel("CardPanel")
	left.add_child(bull_info)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 6)
	bull_info.add_child(bv)
	bv.add_child(VVUI.label("%s  •  %s" % [b.get("name", "Kaalai"), b.get("personality", "Kangayam")], 24, VVTheme.GOLD))
	bv.add_child(VVUI.condition_meters(b, true))
	bv.add_child(VVUI.uyir_meters(b, true))

	var bull_btns := HBoxContainer.new()
	bull_btns.add_theme_constant_override("separation", 8)
	bv.add_child(bull_btns)
	bull_btns.add_child(VVUI.button("Switch Bull", func(): gs.go_to("res://select.tscn"), "SubtleButton", Vector2(160, 40)))
	bull_btns.add_child(VVUI.button("Tholuvam Care", func(): gs.go_to("res://tholuvam.tscn"), "SubtleButton", Vector2(160, 40)))

	# Right Column: Event Info, Rules, Controls, Rewards & Launch
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 12)
	cols.add_child(right)

	var ev_card := VVUI.panel("CardPanel")
	right.add_child(ev_card)
	var evv := VBoxContainer.new()
	evv.add_theme_constant_override("separation", 8)
	ev_card.add_child(evv)

	if ev != null:
		var top_ev := HBoxContainer.new()
		var ev_title := VVUI.label(ev.title, 30, VVTheme.GOLD)
		ev_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_ev.add_child(ev_title)
		top_ev.add_child(VVUI.label("Tier %d • %s" % [ev.tier, gs.tier_name(ev.tier - 1)], 18, VVTheme.IVORY))
		evv.add_child(top_ev)
		evv.add_child(VVUI.label("%s  •  Entry Fee: %s" % [ev.location, "Free" if ev.entry_fee == 0 else "%d Coins" % ev.entry_fee], 18, VVTheme.MUTED))
		evv.add_child(VVUI.label(ev.description, 19, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))

		var rw_panel := VVUI.panel("SubtlePanel")
		evv.add_child(rw_panel)
		var bonus_txt := ""
		if ev.bonus_coins > 0 or ev.bonus_xp > 0:
			bonus_txt = "  |  Win Bonus: +%d Coins, +%d XP, +%d Rep" % [ev.bonus_coins, ev.bonus_xp, ev.bonus_rep]
		rw_panel.add_child(VVUI.label("Base Rewards: +%d–%d Coins, +%d–%d XP%s" % [
			gs.config.round_base_coins,
			gs.config.round_base_coins + 3 * gs.config.round_hold_coins + gs.config.round_win_coins,
			gs.config.round_base_xp,
			gs.config.round_base_xp + 3 * gs.config.round_hold_xp + gs.config.round_win_xp,
			bonus_txt
		], 18, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true))

	# Rules & Controls
	var rules_card := VVUI.panel("CardPanel")
	rules_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(rules_card)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	rules_card.add_child(rv)
	rv.add_child(VVUI.label("Arena Rules & Controls", 22, VVTheme.GOLD))
	rv.add_child(VVUI.label(ev.rules_note if ev != null else "Catch the hump beside or behind the shoulder and survive 6 resistance moves.", 18, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))

	var ctrl_grid := GridContainer.new()
	ctrl_grid.columns = 2
	ctrl_grid.add_theme_constant_override("h_separation", 20)
	ctrl_grid.add_theme_constant_override("v_separation", 6)
	rv.add_child(ctrl_grid)
	for row in [
		["WASD / Arrows", "Move & Lean against throws"],
		["SHIFT  /  C", "Sprint  /  Sneak quietly"],
		["SPACE", "Hold to catch hump • Tap 2× on cues"],
		["E", "Dodge roll  /  HORN NOW counter"],
		["P  /  ESC", "Pause menu (R quick retry)"]
	]:
		ctrl_grid.add_child(VVUI.label(row[0], 17, VVTheme.GOLD))
		ctrl_grid.add_child(VVUI.label(row[1], 17, VVTheme.IVORY))

	if not elig.ok:
		right.add_child(VVUI.locked_badge(elig.reasons))

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 14)
	right.add_child(action_row)
	action_row.add_child(VVUI.button(tr("BTN_BACK"), func(): gs.go_back("res://home.tscn"), "SubtleButton", Vector2(160, 56)))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_row.add_child(sp)
	var start_btn := VVUI.button(tr("BTN_START_MATCH"), func():
		var res: Dictionary = gs.begin_match(ev.id if ev != null else "village_open")
		if not res.ok:
			show_toast(str(res.reason), "error")
			return
		var audio := get_node_or_null("/root/Audio")
		if audio and audio.has_method("play_confirm"):
			audio.play_confirm()
		gs.go_to("res://arena.tscn"), "AccentButton", Vector2(280, 58))
	start_btn.disabled = not elig.ok
	action_row.add_child(start_btn)
	start_btn.call_deferred("grab_focus")

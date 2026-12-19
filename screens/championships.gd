extends Screen
## Screen I: Championships / Career Progression.
## Visual 3-tier progression (Village Ring -> District Festival -> State Championship),
## requirements, tier events, career summary, and past results.

func build():
	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 12)
	_ui_root.add_child(main)

	main.add_child(VVUI.header_bar(tr("CHAMP_TITLE"), gs, true, true))

	var cur_tier_idx: int = gs.current_tier_index()

	# Tier Progression Ladder (3 columns)
	var ladder := HBoxContainer.new()
	ladder.add_theme_constant_override("separation", 12)
	main.add_child(ladder)

	for i in gs.config.tier_defs.size():
		var t: Dictionary = gs.config.tier_defs[i]
		var unlocked: bool = gs.tier_unlocked(i)
		var is_current: bool = (i == cur_tier_idx)
		var card := VVUI.panel("CardPanel")
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ladder.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		card.add_child(v)

		var status_txt := "CURRENT TIER" if is_current else ("UNLOCKED" if unlocked else "LOCKED")
		var status_col := VVTheme.GOLD if is_current else (VVTheme.SUCCESS if unlocked else VVTheme.RED.lightened(0.25))
		var top := HBoxContainer.new()
		var t_lbl := VVUI.label("%d. %s" % [i + 1, gs.tier_name(i)], 21, VVTheme.GOLD if unlocked else VVTheme.MUTED)
		t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(t_lbl)
		top.add_child(VVUI.label(status_txt, 15, status_col))
		v.add_child(top)

		v.add_child(VVUI.label(str(t.get("subtitle", "")), 16, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))
		v.add_child(VVUI.meter_row("Level", float(gs.level()), float(maxi(1, int(t.min_level))), VVTheme.SUCCESS if gs.level() >= int(t.min_level) else VVTheme.GOLD, "%d / %d" % [gs.level(), int(t.min_level)], true))
		v.add_child(VVUI.meter_row("Reputation", float(gs.reputation), float(maxi(1, int(t.min_rep))), VVTheme.SUCCESS if gs.reputation >= int(t.min_rep) else VVTheme.GOLD, "%d / %d" % [gs.reputation, int(t.min_rep)], true))
		v.add_child(VVUI.meter_row("Career Wins", float(gs.wins), float(maxi(1, int(t.min_wins))), VVTheme.SUCCESS if gs.wins >= int(t.min_wins) else VVTheme.GOLD, "%d / %d" % [gs.wins, int(t.min_wins)], true))

	# Bottom Split: Tier Championship Events & Past Results
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	main.add_child(split)

	# Left: Championship & Tier Events
	var left_panel := VVUI.panel("CardPanel")
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(left_panel)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left_panel.add_child(lv)
	lv.add_child(VVUI.label("Tier Championship & Major Events", 22, VVTheme.GOLD))

	var ev_scroll := ScrollContainer.new()
	ev_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(ev_scroll)
	var ev_list := VBoxContainer.new()
	ev_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ev_list.add_theme_constant_override("separation", 8)
	ev_scroll.add_child(ev_list)

	var b: Dictionary = gs.assigned_bull()
	for ev in gs.events:
		if ev.category == "championship" or ev.tier >= 2 or ev.id == "village_open":
			var erow := VVUI.panel("SubtlePanel")
			ev_list.add_child(erow)
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 10)
			erow.add_child(h)
			var info := VBoxContainer.new()
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.add_child(VVUI.label("%s (Tier %d)" % [ev.title, ev.tier], 18, VVTheme.GOLD))
			var elig: Dictionary = gs.check_event_eligibility(ev, b)
			info.add_child(VVUI.label("Ready to enter" if elig.ok else ", ".join(elig.reasons), 15, VVTheme.SUCCESS if elig.ok else VVTheme.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))
			h.add_child(info)
			var btn := VVUI.button("Enter", func():
				gs.active_event_id = ev.id
				gs.go_to("res://screens/pre_match.tscn"), "AccentButton" if elig.ok else "", Vector2(110, 44))
			btn.disabled = not elig.ok
			h.add_child(btn)

	# Right: Career Stats & Past Results
	var right_panel := VVUI.panel("CardPanel")
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right_panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	right_panel.add_child(rv)

	var win_pct := int(round(float(gs.wins) / float(maxi(1, gs.rounds)) * 100.0)) if gs.rounds > 0 else 0
	rv.add_child(VVUI.label("Career Record: %d Wins / %d Bouts (%d%%)" % [gs.wins, gs.rounds, win_pct], 21, VVTheme.GOLD))
	rv.add_child(VVUI.label("Best Hold: %d%% (%.1fs)   •   Horn Counters: %d" % [
		int(gs.stats.get("best_hold_pct", 0)),
		float(gs.stats.get("best_hold_secs", 0.0)),
		int(gs.stats.get("total_horn_counters", 0))
	], 16, VVTheme.IVORY))

	rv.add_child(HSeparator.new())
	rv.add_child(VVUI.label("Recent Match Results", 18, VVTheme.GOLD))

	var h_scroll := ScrollContainer.new()
	h_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(h_scroll)
	var h_list := VBoxContainer.new()
	h_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_list.add_theme_constant_override("separation", 6)
	h_scroll.add_child(h_list)

	if gs.career_history.is_empty():
		h_list.add_child(VVUI.empty_state("No Matches Recorded Yet", "Enter an arena bout to record your championship history."))
	else:
		for item in gs.career_history:
			var won := bool(item.get("won", false))
			var p := VVUI.panel("SubtlePanel")
			h_list.add_child(p)
			p.add_child(VVUI.label("Day %d • %s (%s) — %s (%d%% hold, +%d rep)" % [
				int(item.get("day", 1)),
				str(item.get("event_name", "Arena")),
				str(item.get("bull_name", "Kaalai")),
				"VAAGAI WIN" if won else "Escaped",
				int(item.get("best_hold_pct", 0)),
				int(item.get("rep", 0))
			], 16, VVTheme.SUCCESS if won else VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))

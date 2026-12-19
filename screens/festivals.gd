extends Screen
## Screen H: Festival Calendar.
## Displays current day, today's & upcoming events from EventDef Resources, eligibility,
## entry requirements, rewards, Next Day advancement, and launches Pre-Match.

var filter_mode: String = "all" # all | today | upcoming

func build():
	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 12)
	_ui_root.add_child(main)

	main.add_child(VVUI.header_bar(tr("FEST_TITLE"), gs, true, true))

	var top := VVUI.panel("SubtlePanel")
	main.add_child(top)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 10)
	top.add_child(th)

	th.add_child(VVUI.label("Current Day: %d  •  Assigned Bull: %s (HP %d%%)" % [gs.day, gs.assigned_bull().get("name", "Kaalai"), int(gs.assigned_bull().get("health", 100))], 20, VVTheme.GOLD))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(sp)
	th.add_child(VVUI.button("All (%d)" % gs.events.size(), func(): filter_mode = "all"; rebuild(), "AccentButton" if filter_mode == "all" else "SubtleButton", Vector2(115, 40)))
	th.add_child(VVUI.button("Open Today", func(): filter_mode = "today"; rebuild(), "AccentButton" if filter_mode == "today" else "SubtleButton", Vector2(135, 40)))
	th.add_child(VVUI.button("Upcoming", func(): filter_mode = "upcoming"; rebuild(), "AccentButton" if filter_mode == "upcoming" else "SubtleButton", Vector2(125, 40)))
	th.add_child(VVUI.button(tr("BTN_NEXT_DAY"), func():
		gs.next_day()
		show_toast("Day %d dawned — festival schedule updated!" % gs.day, "success")
		rebuild(), "", Vector2(140, 40)))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)

	var b: Dictionary = gs.assigned_bull()
	var shown := 0
	for ev in gs.events:
		var active_today: bool = ev.is_active_on_day(gs.day)
		if filter_mode == "today" and not active_today:
			continue
		if filter_mode == "upcoming" and active_today:
			continue
		shown += 1
		list.add_child(_make_event_card(ev, b, active_today))

	if shown == 0:
		list.add_child(VVUI.empty_state(
			"No Scheduled Upcoming Events in This Filter",
			"Switch to 'All' or advance to the Next Day to reach upcoming festivals.",
			"Show All Events",
			func(): filter_mode = "all"; rebuild()
		))

func _make_event_card(ev: EventDef, b: Dictionary, active_today: bool) -> PanelContainer:
	var card := VVUI.panel("CardPanel")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	card.add_child(row)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 5)
	row.add_child(left)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	left.add_child(head)
	head.add_child(VVUI.label(ev.title, 23, VVTheme.GOLD))
	var sched_txt := "OPEN TODAY" if active_today else ("Opens Day %d" % ev.next_active_day(gs.day))
	var sched_lbl := VVUI.label("[%s]" % sched_txt, 17, VVTheme.SUCCESS if active_today else VVTheme.MUTED)
	head.add_child(sched_lbl)

	left.add_child(VVUI.label("%s  •  Tier %d (%s)  •  %s" % [ev.location, ev.tier, gs.tier_name(ev.tier - 1), ev.category.capitalize()], 16, VVTheme.MUTED))
	left.add_child(VVUI.label(ev.description, 17, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))

	var req_parts: Array[String] = []
	req_parts.append("Fee: %s" % ("Free" if ev.entry_fee == 0 else "%d Coins" % ev.entry_fee))
	req_parts.append("Lv %d+" % ev.min_level)
	if ev.min_reputation > 0: req_parts.append("Rep %d+" % ev.min_reputation)
	if ev.min_wins > 0: req_parts.append("Wins %d+" % ev.min_wins)
	req_parts.append("Bull HP %d+" % ev.min_bull_health)
	if ev.min_bull_uyir_avg > 0: req_parts.append("Uyir Avg %d+" % ev.min_bull_uyir_avg)

	var rec: Dictionary = gs.event_records.get(ev.id, {})
	var rec_txt := ""
	if not rec.is_empty():
		rec_txt = "  |  Record: %dW / %d bouts (Best %d%%)" % [int(rec.get("wins", 0)), int(rec.get("entries", 0)), int(rec.get("best_hold_pct", 0))]

	var bonus_txt := ""
	if ev.bonus_coins > 0 or ev.bonus_xp > 0:
		bonus_txt = "Win Bonus: +%d Coins, +%d XP, +%d Rep" % [ev.bonus_coins, ev.bonus_xp, ev.bonus_rep]
	else:
		bonus_txt = "Standard Ring Rewards"

	left.add_child(VVUI.label("Reqs: %s%s" % [" • ".join(req_parts), rec_txt], 15, VVTheme.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))
	left.add_child(VVUI.label(bonus_txt, 16, VVTheme.GOLD))

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(220, 0)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 6)
	row.add_child(right)

	var elig: Dictionary = gs.check_event_eligibility(ev, b)
	if not elig.ok:
		right.add_child(VVUI.locked_badge(elig.reasons))

	var enter_btn := VVUI.button(tr("BTN_ENTER_EVENT"), func():
		gs.active_event_id = ev.id
		gs.go_to("res://screens/pre_match.tscn"), "AccentButton" if elig.ok else "", Vector2(0, 50))
	enter_btn.disabled = not elig.ok
	right.add_child(enter_btn)

	return card

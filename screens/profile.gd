extends Screen
## Screen N: Player Profile.
## Identity, level/XP, reputation, real career statistics, match history, owned bulls, and achievements summary.

func build():
	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 12)
	_ui_root.add_child(main)

	main.add_child(VVUI.header_bar(tr("PROFILE_TITLE"), gs, true, true))

	# Top Identity Banner
	var id_card := VVUI.panel("CardPanel")
	main.add_child(id_card)
	var id_row := HBoxContainer.new()
	id_row.add_theme_constant_override("separation", 20)
	id_card.add_child(id_row)

	var left_id := VBoxContainer.new()
	left_id.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_id.add_theme_constant_override("separation", 4)
	id_row.add_child(left_id)
	left_id.add_child(VVUI.label("%s  —  %s" % [gs.profile.get("player_name", "Veeran"), gs.profile.get("village", "Alanganallur")], 30, VVTheme.GOLD))
	left_id.add_child(VVUI.label("Current Tier: %s   •   Reputation: %d   •   Coins: %d" % [gs.tier_name(), gs.reputation, gs.coins], 19, VVTheme.IVORY))

	var xp_box := VBoxContainer.new()
	xp_box.custom_minimum_size = Vector2(360, 0)
	xp_box.alignment = BoxContainer.ALIGNMENT_CENTER
	id_row.add_child(xp_box)
	xp_box.add_child(VVUI.meter_row("Level %d (Total %d XP)" % [gs.level(), gs.xp], float(gs.xp_in_level()), float(gs.config.xp_per_level), VVTheme.GOLD, "%d / %d" % [gs.xp_in_level(), gs.config.xp_per_level]))

	# Main 2-column stats + history & roster
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	main.add_child(cols)

	# LEFT: Real Tracked Career Stats + Owned Bulls + Achievements Link
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 10)
	cols.add_child(left_col)

	var stats_card := VVUI.panel("CardPanel")
	left_col.add_child(stats_card)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	stats_card.add_child(sv)
	sv.add_child(VVUI.label("Career Performance", 22, VVTheme.GOLD))

	var losses: int = maxi(0, gs.rounds - gs.wins)
	var win_pct := int(round(float(gs.wins) / float(maxi(1, gs.rounds)) * 100.0)) if gs.rounds > 0 else 0
	var sgrid := GridContainer.new()
	sgrid.columns = 2
	sgrid.add_theme_constant_override("h_separation", 24)
	sgrid.add_theme_constant_override("v_separation", 6)
	sv.add_child(sgrid)
	for pair in [
		["Matches Played", str(gs.rounds)],
		["Wins / Losses", "%d W  /  %d L (%d%%)" % [gs.wins, losses, win_pct]],
		["Best Hold", "%d%% (%.1f s)" % [int(gs.stats.get("best_hold_pct", 0)), float(gs.stats.get("best_hold_secs", 0.0))]],
		["Total Grabs Landed", str(int(gs.stats.get("total_grabs", 0)))],
		["Horn Counters Hit", str(int(gs.stats.get("total_horn_counters", 0)))],
		["Perfect Holds", str(int(gs.stats.get("perfect_holds", 0)))],
		["Care / Training", "%d  /  %d" % [int(gs.stats.get("total_cares", 0)), int(gs.stats.get("total_trainings", 0))]],
		["Bulls Bought / Sold", "%d  /  %d" % [int(gs.stats.get("bulls_bought", 0)), int(gs.stats.get("bulls_sold", 0))]]
	]:
		sgrid.add_child(VVUI.label(pair[0], 17, VVTheme.MUTED))
		sgrid.add_child(VVUI.label(pair[1], 17, VVTheme.IVORY))

	var herd_card := VVUI.panel("CardPanel")
	herd_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(herd_card)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 8)
	herd_card.add_child(hv)

	var htop := HBoxContainer.new()
	var hl := VVUI.label("Owned Bulls (%d/%d)  &  Achievements (%d/%d)" % [gs.bulls.size(), gs.config.max_bulls, gs.achievements_unlocked.size(), gs.achievement_defs.size()], 19, VVTheme.GOLD)
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	htop.add_child(hl)
	hv.add_child(htop)

	var bulls_scroll := ScrollContainer.new()
	bulls_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hv.add_child(bulls_scroll)
	var bl := VBoxContainer.new()
	bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bl.add_theme_constant_override("separation", 6)
	bulls_scroll.add_child(bl)
	for b in gs.bulls:
		var star := " ★ ACTIVE" if int(b.id) == gs.selected else ""
		bl.add_child(VVUI.label("• %s%s — %s  (Wins: %d, Best: %d%%)" % [
			b.name, star, b.get("personality", "Kangayam"), int(b.get("wins", 0)), int(b.get("best_hold_pct", 0))
		], 16, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))

	var link_row := HBoxContainer.new()
	link_row.add_theme_constant_override("separation", 10)
	hv.add_child(link_row)
	link_row.add_child(VVUI.button(tr("NAV_MY_BULLS"), func(): gs.go_to("res://select.tscn"), "", Vector2(160, 44)))
	link_row.add_child(VVUI.button(tr("NAV_ACHIEVEMENTS"), func(): gs.go_to("res://screens/achievements.tscn"), "AccentButton", Vector2(200, 44)))

	# RIGHT: Career Match History
	var right_card := VVUI.panel("CardPanel")
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(right_card)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	right_card.add_child(rv)
	rv.add_child(VVUI.label("Match History", 22, VVTheme.GOLD))

	var m_scroll := ScrollContainer.new()
	m_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(m_scroll)
	var ml := VBoxContainer.new()
	ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ml.add_theme_constant_override("separation", 8)
	m_scroll.add_child(ml)

	if gs.career_history.is_empty():
		ml.add_child(VVUI.empty_state("No Matches Played Yet", "Enter an arena match to build your career log.", "Go to Pre-Match", func(): gs.go_to("res://screens/pre_match.tscn")))
	else:
		for item in gs.career_history:
			var won := bool(item.get("won", false))
			var p := VVUI.panel("SubtlePanel")
			ml.add_child(p)
			var pv := VBoxContainer.new()
			p.add_child(pv)
			pv.add_child(VVUI.label("Day %d • %s — %s" % [int(item.get("day", 1)), str(item.get("event_name", "Arena")), "VAAGAI WIN" if won else "Escaped"], 18, VVTheme.SUCCESS if won else VVTheme.GOLD))
			pv.add_child(VVUI.label("Bull: %s • %s • Hold %d%% (%.1fs) • +%d XP, +%d Coins, +%d Rep" % [
				str(item.get("bull_name", "Kaalai")),
				str(item.get("performance", "")),
				int(item.get("best_hold_pct", 0)),
				float(item.get("best_hold_secs", 0.0)),
				int(item.get("xp", 0)),
				int(item.get("coins", 0)),
				int(item.get("rep", 0))
			], 15, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))

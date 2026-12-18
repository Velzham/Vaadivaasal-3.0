extends Screen
## Screen C: Home — Main Hub.
## Live 3D hero preview of the selected bull, player & tier status, ENTER ARENA CTA,
## grouped secondary navigation, notifications, and Next Day progression.

var preview: BullPreview3D

func on_init():
	preview = BullPreview3D.new()
	preview.zoom_enabled = true
	preview.custom_minimum_size = Vector2(360, 0)
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preserve_node(preview)

func on_escape():
	if _modal_layer and _modal_layer.visible:
		close_modal()
		return
	show_confirm("Return to Title Screen?", "Return to the Vaadi Vaasal start menu? Your progress is saved.", func():
		gs.reset_nav_to("res://screens/splash.tscn"), "Title Screen", false)

func build():
	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 8)
	_ui_root.add_child(main)

	# Top Header Bar
	main.add_child(VVUI.header_bar(tr("APP_TITLE"), gs, false, false))

	# Player & Ring Strip
	var strip := VVUI.panel("SubtlePanel")
	strip.add_theme_stylebox_override("panel", VVTheme.style(Color(VVTheme.DEEP, 0.85), VVTheme.BORDER_SUBTLE, 10, 1, 14, 6))
	main.add_child(strip)
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 14)
	strip.add_child(sh)

	var p_name := str(gs.profile.get("player_name", "Veeran"))
	var p_village := str(gs.profile.get("village", "Alanganallur"))
	sh.add_child(VVUI.label("%s  •  %s" % [p_name, p_village], 19, VVTheme.GOLD))
	sh.add_child(VVUI.label("Ring: %s" % gs.tier_name(), 17, VVTheme.IVORY))

	var xp_box := HBoxContainer.new()
	xp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_box.add_theme_constant_override("separation", 8)
	sh.add_child(xp_box)
	var xp_cur: int = gs.xp_in_level()
	var xp_max: int = gs.config.xp_per_level
	xp_box.add_child(VVUI.label("Lv %d (%d/%d XP)" % [gs.level(), xp_cur, xp_max], 16, VVTheme.MUTED))
	var xp_bar := ProgressBar.new()
	xp_bar.max_value = xp_max
	xp_bar.value = xp_cur
	xp_bar.show_percentage = false
	xp_bar.custom_minimum_size = Vector2(120, 12)
	xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xp_box.add_child(xp_bar)

	var win_pct := int(round(float(gs.wins) / float(maxi(1, gs.rounds)) * 100.0)) if gs.rounds > 0 else 0
	sh.add_child(VVUI.label("Record: %dW / %dB (%d%%)" % [gs.wins, gs.rounds, win_pct], 16, VVTheme.IVORY))

	# Main 2-Column Hero + Navigation Area
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	main.add_child(cols)

	# LEFT HERO: Live 3D Selected Bull + Stats & Quick Shed Switch
	var hero_col := VBoxContainer.new()
	hero_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_col.size_flags_stretch_ratio = 1.05
	hero_col.add_theme_constant_override("separation", 8)
	cols.add_child(hero_col)

	var b: Dictionary = gs.bull()
	preview.set_bull_stats(b)
	preview.set_preview_active(true)
	hero_col.add_child(preview)

	var bull_bar := VVUI.panel("CardPanel")
	bull_bar.add_theme_stylebox_override("panel", VVTheme.style(VVTheme.PANEL_CARD, Color(VVTheme.GOLD, 0.8), 12, 2, 14, 10))
	hero_col.add_child(bull_bar)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	bull_bar.add_child(bv)

	var b_head := HBoxContainer.new()
	b_head.add_theme_constant_override("separation", 10)
	bv.add_child(b_head)
	var b_title := VVUI.label("%s  •  %s" % [b.get("name", "Kaalai"), b.get("personality", "Balanced")], 21, VVTheme.GOLD)
	b_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_head.add_child(b_title)
	b_head.add_child(VVUI.button("My Bulls (%d/%d)" % [gs.bulls.size(), gs.config.max_bulls], func(): gs.go_to("res://select.tscn"), "SubtleButton", Vector2(140, 34)))

	var stat_split := HBoxContainer.new()
	stat_split.add_theme_constant_override("separation", 16)
	bv.add_child(stat_split)

	var cond_col := VVUI.condition_meters(b, true)
	cond_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cond_col.add_theme_constant_override("separation", 4)
	stat_split.add_child(cond_col)

	var uyir_col := VVUI.uyir_meters(b, true)
	uyir_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	uyir_col.add_theme_constant_override("separation", 3)
	stat_split.add_child(uyir_col)

	# RIGHT COLUMN: Primary Arena CTA, Grouped Navigation, Activity Digest, Next Day
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.0
	right_col.add_theme_constant_override("separation", 8)
	cols.add_child(right_col)

	# Primary Arena CTA Card
	var arena_card := VVUI.panel("CardPanel")
	arena_card.add_theme_stylebox_override("panel", VVTheme.style(VVTheme.PANEL_CARD, Color(VVTheme.GOLD, 0.8), 12, 2, 14, 10))
	right_col.add_child(arena_card)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 5)
	arena_card.add_child(av)

	var eligible_evs: Array[EventDef] = gs.get_eligible_events_today()
	var featured: EventDef = gs.get_active_event()
	if featured == null or not gs.check_event_eligibility(featured, b).ok:
		featured = eligible_evs[0] if eligible_evs.size() > 0 else gs.get_event_by_id("village_open")

	var ev_label := featured.title if featured != null else "Village Open Ring"
	var ev_sub := "%s  •  %d events eligible today" % [featured.location if featured != null else "Arena", eligible_evs.size()]
	av.add_child(VVUI.label("Featured Bout: " + ev_label, 19, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true))
	av.add_child(VVUI.label(ev_sub, 15, VVTheme.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))

	var enter_btn := VVUI.button(tr("BTN_ENTER_ARENA"), func():
		if featured != null:
			gs.active_event_id = featured.id
		gs.go_to("res://screens/pre_match.tscn"), "AccentButton", Vector2(0, 50))
	av.add_child(enter_btn)

	# Grouped Secondary Navigation
	var nav_card := VVUI.panel("CardPanel")
	nav_card.add_theme_stylebox_override("panel", VVTheme.style(VVTheme.PANEL_CARD, Color(VVTheme.GOLD, 0.8), 12, 2, 14, 10))
	right_col.add_child(nav_card)
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 6)
	nav_card.add_child(nv)

	nv.add_child(VVUI.label("STABLE & BULL MANAGEMENT", 14, VVTheme.GOLD))
	var stable_grid := GridContainer.new()
	stable_grid.columns = 2
	stable_grid.add_theme_constant_override("h_separation", 8)
	stable_grid.add_theme_constant_override("v_separation", 6)
	nv.add_child(stable_grid)

	var care_lbl := "%s  (%d/%d)" % [tr("NAV_THOLUVAM"), gs.care_points, gs.config.daily_care_points]
	var train_lbl := "%s  (%d/%d)" % [tr("NAV_TRAINING"), gs.train_points, gs.config.daily_train_points]
	var bulls_lbl := "%s  (%d/%d)" % [tr("NAV_MY_BULLS"), gs.bulls.size(), gs.config.max_bulls]
	for item in [
		[care_lbl, "res://tholuvam.tscn"],
		[train_lbl, "res://training.tscn"],
		[bulls_lbl, "res://select.tscn"],
		[tr("NAV_SANDHAI"), "res://sandhai.tscn"]
	]:
		var btn := VVUI.button(item[0], func(): gs.go_to(item[1]), "", Vector2(0, 40))
		btn.add_theme_font_size_override("font_size", VVTheme.px(19))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stable_grid.add_child(btn)

	nv.add_child(VVUI.label("FESTIVALS & CAREER", 14, VVTheme.GOLD))
	var career_grid := GridContainer.new()
	career_grid.columns = 2
	career_grid.add_theme_constant_override("h_separation", 8)
	career_grid.add_theme_constant_override("v_separation", 6)
	nv.add_child(career_grid)

	var ach_lbl := "%s (%d/%d)" % [tr("NAV_ACHIEVEMENTS"), gs.achievements_unlocked.size(), gs.achievement_defs.size()]
	for item in [
		[tr("NAV_FESTIVALS"), "res://screens/festivals.tscn"],
		[tr("NAV_CHAMPIONSHIPS"), "res://screens/championships.tscn"],
		[tr("NAV_PROFILE"), "res://screens/profile.tscn"],
		[ach_lbl, "res://screens/achievements.tscn"]
	]:
		var btn := VVUI.button(item[0], func(): gs.go_to(item[1]), "", Vector2(0, 40))
		btn.add_theme_font_size_override("font_size", VVTheme.px(19))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		career_grid.add_child(btn)

	# Notifications / Available Activities + Next Day + How to Play
	var digest_card := VVUI.panel("SubtlePanel")
	digest_card.add_theme_stylebox_override("panel", VVTheme.style(Color(VVTheme.DEEP, 0.85), VVTheme.BORDER_SUBTLE, 10, 1, 12, 8))
	digest_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_child(digest_card)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 4)
	digest_card.add_child(dv)
	dv.add_child(VVUI.label("VILLAGE & SHED NOTICES", 13, VVTheme.GOLD))

	var notice_scroll := ScrollContainer.new()
	notice_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_child(notice_scroll)
	var nl := VBoxContainer.new()
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.add_theme_constant_override("separation", 2)
	notice_scroll.add_child(nl)

	if int(b.get("health", 100)) < 40 or int(b.get("hunger", 70)) < 35:
		nl.add_child(VVUI.label("• %s is low on condition — visit Tholuvam!" % b.name, 15, VVTheme.RED.lightened(0.25), HORIZONTAL_ALIGNMENT_LEFT, true))
	if gs.notifications.is_empty():
		nl.add_child(VVUI.label("• Care points: %d  •  Training points: %d available today." % [gs.care_points, gs.train_points], 15, VVTheme.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))
	else:
		for n_idx in mini(2, gs.notifications.size()):
			var entry: Dictionary = gs.notifications[n_idx]
			nl.add_child(VVUI.label("• [Day %d] %s" % [int(entry.get("day", gs.day)), str(entry.get("text", ""))], 15, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))

	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 10)
	right_col.add_child(bottom_row)
	bottom_row.add_child(VVUI.button(tr("NAV_HOW_TO_PLAY"), func(): gs.go_to("res://screens/how_to_play.tscn"), "SubtleButton", Vector2(165, 42)))
	var next_day_btn := VVUI.button(tr("BTN_NEXT_DAY"), func():
		gs.next_day()
		var audio := get_node_or_null("/root/Audio")
		if audio and audio.has_method("play_confirm"):
			audio.play_confirm()
		note = "Day %d begins — care & training points refreshed!" % gs.day
		rebuild(), "", Vector2(0, 42))
	next_day_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_row.add_child(next_day_btn)

	enter_btn.call_deferred("grab_focus")

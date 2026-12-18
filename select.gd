extends Screen
## Screen E: My Bulls — Roster, 3D Rotate & Zoom Detail, Compare, Rename, Care/Train Jump, Sell.

var inspected_idx: int = 0
var compare_bull_id: int = -1
var compare_mode: bool = false
var active_tab: String = "stats" # stats | history
var preview: BullPreview3D

func on_init():
	for i in gs.bulls.size():
		if int(gs.bulls[i].id) == gs.selected:
			inspected_idx = i
			break
	preview = BullPreview3D.new()
	preview.zoom_enabled = true
	preview.custom_minimum_size = Vector2(360, 0)
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preserve_node(preview)

func _clamp_idx():
	if gs.bulls.is_empty():
		inspected_idx = 0
	else:
		inspected_idx = clampi(inspected_idx, 0, gs.bulls.size() - 1)

func build():
	_clamp_idx()
	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 12)
	_ui_root.add_child(main)

	main.add_child(VVUI.header_bar(tr("BULLS_TITLE"), gs, true, true))

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	main.add_child(cols)

	var inspected: Dictionary = gs.bulls[inspected_idx] if gs.bulls.size() > 0 else {}
	var is_active: bool = not inspected.is_empty() and int(inspected.id) == gs.selected

	# LEFT: Owned Bulls Roster
	var left_panel := VVUI.panel("CardPanel")
	left_panel.custom_minimum_size = Vector2(280, 0)
	cols.add_child(left_panel)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left_panel.add_child(lv)
	lv.add_child(VVUI.label("Shed Roster (%d / %d)" % [gs.bulls.size(), gs.config.max_bulls], 20, VVTheme.GOLD))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	for i in gs.bulls.size():
		var b: Dictionary = gs.bulls[i]
		var active_marker := " ★" if int(b.id) == gs.selected else ""
		var sel: bool = (i == inspected_idx)
		var btn := VVUI.button("%s%s\nHP %d%% • Fed %d%%" % [b.name, active_marker, int(b.health), int(b.hunger)], func():
			inspected_idx = i
			rebuild(), "AccentButton" if sel else "", Vector2(0, 64))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(btn)

	if gs.bulls.size() > 1:
		var cmp_btn := VVUI.button("Compare: ON" if compare_mode else "Compare Bulls", func():
			compare_mode = not compare_mode
			if compare_mode:
				if compare_bull_id == -1 or compare_bull_id == int(inspected.id):
					for ob in gs.bulls:
						if int(ob.id) != int(inspected.id):
							compare_bull_id = int(ob.id)
							break
			rebuild(), "AccentButton" if compare_mode else "SubtleButton", Vector2(0, 44))
		lv.add_child(cmp_btn)

	# CENTER: Live 3D Bull Preview + Rotate/Zoom Controls
	var center_col := VBoxContainer.new()
	center_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_col.add_theme_constant_override("separation", 8)
	cols.add_child(center_col)

	var title_bar := VVUI.panel("SubtlePanel")
	center_col.add_child(title_bar)
	var th := HBoxContainer.new()
	title_bar.add_child(th)
	var title_lbl := VVUI.label("%s%s" % [inspected.get("name", "Kaalai"), "  [ACTIVE]" if is_active else ""], 26, VVTheme.GOLD)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(title_lbl)
	th.add_child(VVUI.label("%d of %d" % [inspected_idx + 1, gs.bulls.size()], 18, VVTheme.MUTED))

	preview.set_bull_stats(inspected)
	preview.set_preview_active(true)
	center_col.add_child(preview)

	var cam_bar := HBoxContainer.new()
	cam_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	cam_bar.add_theme_constant_override("separation", 10)
	center_col.add_child(cam_bar)
	cam_bar.add_child(VVUI.button("Zoom +", func(): preview.zoom_by(-0.45), "SubtleButton", Vector2(105, 38)))
	cam_bar.add_child(VVUI.button("Zoom -", func(): preview.zoom_by(0.45), "SubtleButton", Vector2(105, 38)))
	cam_bar.add_child(VVUI.button("Reset View", func(): preview.reset_view(), "SubtleButton", Vector2(125, 38)))

	# RIGHT: Detail Panel (Stats / Compare / History + Actions)
	var right_panel := VVUI.panel("CardPanel")
	right_panel.custom_minimum_size = Vector2(440, 0)
	cols.add_child(right_panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right_panel.add_child(rv)

	# Tabs
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	rv.add_child(tabs)
	tabs.add_child(VVUI.button("Uyir & Condition", func(): active_tab = "stats"; rebuild(), "AccentButton" if active_tab == "stats" else "SubtleButton", Vector2(180, 40)))
	tabs.add_child(VVUI.button("History (%d)" % inspected.get("history", []).size(), func(): active_tab = "history"; rebuild(), "AccentButton" if active_tab == "history" else "SubtleButton", Vector2(160, 40)))

	var detail_scroll := ScrollContainer.new()
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(detail_scroll)
	var dv := VBoxContainer.new()
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dv.add_theme_constant_override("separation", 10)
	detail_scroll.add_child(dv)

	if active_tab == "stats":
		var app: Dictionary = inspected.get("appearance", {})
		dv.add_child(VVUI.label("%s • %s • %d yrs\nCoat: %s • Horns: %s" % [
			inspected.get("breed", "Kangayam"),
			inspected.get("personality", "Balanced"),
			int(inspected.get("age_years", 4)),
			app.get("coat", "Silver Grey"),
			app.get("horns", "Inward Swept")
		], 17, VVTheme.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))

		var cmp_target := {}
		if compare_mode and gs.bulls.size() > 1:
			var cmp_row := HBoxContainer.new()
			cmp_row.add_theme_constant_override("separation", 8)
			dv.add_child(cmp_row)
			cmp_row.add_child(VVUI.label("Vs:", 17, VVTheme.GOLD))
			for ob in gs.bulls:
				if int(ob.id) == int(inspected.id):
					continue
				var picked := int(ob.id) == compare_bull_id
				cmp_row.add_child(VVUI.button(str(ob.name), func():
					compare_bull_id = int(ob.id)
					rebuild(), "AccentButton" if picked else "SubtleButton", Vector2(95, 34)))
			cmp_target = gs.bull(compare_bull_id)

		dv.add_child(VVUI.uyir_meters(inspected, false, cmp_target))
		dv.add_child(HSeparator.new())
		dv.add_child(VVUI.condition_meters(inspected, true))
		dv.add_child(VVUI.label("Matches: %d   •   Wins: %d   •   Best Hold: %d%%" % [
			int(inspected.get("matches", 0)),
			int(inspected.get("wins", 0)),
			int(inspected.get("best_hold_pct", 0))
		], 17, VVTheme.IVORY))
		dv.add_child(VVUI.label("Market Value: %d Coins  (Sell: +%d Coins)" % [gs.price(inspected), gs.sell_price(inspected)], 17, VVTheme.GOLD))
	else:
		var hist: Array = inspected.get("history", [])
		if hist.is_empty():
			dv.add_child(VVUI.empty_state("No History Yet", "Take %s into Tholuvam care, Training, or the Arena to log milestones." % inspected.name))
		else:
			for h in hist:
				dv.add_child(VVUI.label("• " + str(h), 17, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))

	# Action Buttons Grid
	var act_grid := GridContainer.new()
	act_grid.columns = 2
	act_grid.add_theme_constant_override("h_separation", 8)
	act_grid.add_theme_constant_override("v_separation", 8)
	rv.add_child(act_grid)

	var set_btn := VVUI.button("ACTIVE BULL" if is_active else "Set Active", func():
		gs.select_bull(int(inspected.id))
		show_toast("%s is now your active bull." % inspected.name, "success")
		rebuild(), "AccentButton" if not is_active else "SubtleButton", Vector2(0, 46))
	set_btn.disabled = is_active
	set_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_grid.add_child(set_btn)

	var rename_btn := VVUI.button(tr("BTN_RENAME"), func(): _open_rename_dialog(inspected), "", Vector2(0, 46))
	rename_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_grid.add_child(rename_btn)

	var care_btn := VVUI.button("Go to Tholuvam", func():
		gs.select_bull(int(inspected.id))
		gs.go_to("res://tholuvam.tscn"), "", Vector2(0, 46))
	care_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_grid.add_child(care_btn)

	var train_btn := VVUI.button("Go to Training", func():
		gs.select_bull(int(inspected.id))
		gs.go_to("res://training.tscn"), "", Vector2(0, 46))
	train_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_grid.add_child(train_btn)

	var worth: int = gs.sell_price(inspected)
	var sell_btn := VVUI.button("Sell Bull (+%d)" % worth, func():
		if gs.bulls.size() <= 1:
			show_toast("You cannot sell your last bull.", "error")
			return
		show_confirm("Sell %s?" % inspected.name, "Sell %s for +%d coins? This cannot be undone." % [inspected.name, worth], func():
			var res: Dictionary = gs.sell_bull(int(inspected.id))
			if res.ok:
				var audio := get_node_or_null("/root/Audio")
				if audio and audio.has_method("play_coin"):
					audio.play_coin()
				show_toast(str(res.message), "success")
				_clamp_idx()
			else:
				show_toast(str(res.message), "error")
			rebuild(), "Sell (+%d)" % worth, true), "DangerButton", Vector2(0, 46))
	sell_btn.disabled = gs.bulls.size() <= 1
	sell_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_grid.add_child(sell_btn)

	var arena_btn := VVUI.button("Pre-Match Arena", func():
		gs.select_bull(int(inspected.id))
		gs.go_to("res://screens/pre_match.tscn"), "AccentButton", Vector2(0, 46))
	arena_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_grid.add_child(arena_btn)

func _open_rename_dialog(b: Dictionary):
	close_modal()
	_modal_layer.visible = true
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.07, 0.06, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_layer.add_child(center)

	var card := VVUI.panel("CardPanel")
	card.custom_minimum_size = Vector2(500, 220)
	center.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)
	v.add_child(VVUI.label("Rename %s" % b.name, 26, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER))

	var le := LineEdit.new()
	le.text = str(b.name)
	le.max_length = 20
	le.custom_minimum_size = Vector2(0, 50)
	v.add_child(le)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	row.add_child(VVUI.button(tr("BTN_CANCEL"), func(): close_modal(), "SubtleButton", Vector2(160, 46)))
	row.add_child(VVUI.button(tr("BTN_CONFIRM"), func():
		var res: Dictionary = gs.rename_bull(int(b.id), le.text)
		close_modal()
		if res.ok:
			show_toast(str(res.message), "success")
			rebuild()
		else:
			show_toast(str(res.message), "error"), "AccentButton", Vector2(180, 46)))
	le.call_deferred("grab_focus")

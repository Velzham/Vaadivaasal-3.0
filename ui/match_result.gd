class_name MatchResultOverlay
extends Control
## Reusable match results overlay showing real match outcome, defeat reason,
## tracked arena telemetry, rewards earned once, level-up/achievements, and Retry / Home actions.

var reward_data: Dictionary = {}
var on_retry: Callable
var on_home: Callable

func setup(rw: Dictionary, retry_cb: Callable, home_cb: Callable):
	reward_data = rw
	on_retry = retry_cb
	on_home = home_cb

func _ready():
	theme = VVTheme.shared()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()

func _build():
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.09, 0.08, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := VVUI.panel("CardPanel")
	card.custom_minimum_size = Vector2(760, 500)
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var won := bool(reward_data.get("won", false))
	var headline := TranslationServer.translate("RES_WIN") if won else TranslationServer.translate("RES_LOSS")
	v.add_child(VVUI.label(headline, 40, VVTheme.GOLD if won else VVTheme.RED.lightened(0.25), HORIZONTAL_ALIGNMENT_CENTER))

	var sub_txt := "%s  •  %s  •  Performance: %s" % [
		reward_data.get("event_name", "Arena"),
		reward_data.get("bull_name", "Kaalai"),
		reward_data.get("performance", "Attempt")
	]
	v.add_child(VVUI.label(sub_txt, 19, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_CENTER, true))

	var reason := str(reward_data.get("reason", ""))
	if reason != "":
		v.add_child(VVUI.label(reason, 18, VVTheme.GOLD if won else VVTheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER, true))

	# Tracked Stats Grid (real gameplay values only)
	var stats_panel := VVUI.panel("SubtlePanel")
	v.add_child(stats_panel)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 8)
	stats_panel.add_child(grid)

	var target_ev := int(reward_data.get("hold_events_target", 6))
	var best_ev := int(reward_data.get("best_events", 0))
	var hold_pct := int(reward_data.get("best_hold_pct", 0))
	var hold_secs := float(reward_data.get("best_hold_secs", 0.0))

	for pair in [
		["Grabs Landed", str(int(reward_data.get("grips", 0)))],
		["Best Hold", "%d/%d moves (%d%%) • %.1fs" % [best_ev, target_ev, hold_pct, hold_secs]],
		["Moves Survived", str(int(reward_data.get("moves_survived_total", 0)))],
		["Horn Counters", str(int(reward_data.get("horn_counters_hit", 0)))],
		["Dodges / Falls", "%d  /  %d" % [int(reward_data.get("dodges_performed", 0)), int(reward_data.get("knockdowns", 0))]],
		["Bout Duration", "%.1f s" % float(reward_data.get("duration", 0.0))]
	]:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(VVUI.label(pair[0], 15, VVTheme.MUTED))
		cell.add_child(VVUI.label(pair[1], 19, VVTheme.IVORY))
		grid.add_child(cell)

	# Rewards Earned Panel
	var rw_panel := VVUI.panel("SubtlePanel")
	v.add_child(rw_panel)
	var rw_v := VBoxContainer.new()
	rw_v.add_theme_constant_override("separation", 6)
	rw_panel.add_child(rw_v)
	var xp_g := int(reward_data.get("xp", 0))
	var coin_g := int(reward_data.get("coins", 0))
	var rep_g := int(reward_data.get("rep", 0))
	var bonus_c := int(reward_data.get("bonus_coins", 0))
	var bonus_note := "  (includes +%d event win bonus)" % bonus_c if bonus_c > 0 else ""
	rw_v.add_child(VVUI.label("Rewards:  +%d XP   •   +%d Coins   •   +%d Reputation%s" % [xp_g, coin_g, rep_g, bonus_note], 21, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER, true))

	if bool(reward_data.get("level_up", false)):
		rw_v.add_child(VVUI.label("LEVEL UP! Reached Level %d" % int(reward_data.get("level", 1)), 22, VVTheme.SUCCESS, HORIZONTAL_ALIGNMENT_CENTER))
	if bool(reward_data.get("tier_up", false)):
		rw_v.add_child(VVUI.label("NEW TIER UNLOCKED: %s" % str(reward_data.get("tier_name", "")), 20, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var achs: Array = reward_data.get("achievements_unlocked", [])
	if not achs.is_empty():
		var names: Array[String] = []
		for a in achs:
			names.append(str(a.get("title", "")))
		rw_v.add_child(VVUI.label("Achievements Unlocked: " + ", ".join(names), 18, VVTheme.SUCCESS, HORIZONTAL_ALIGNMENT_CENTER, true))

	# Actions
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 18)
	v.add_child(btns)

	var gs = get_node_or_null("/root/GameState")
	var ev = gs.get_active_event() if gs else null
	var can_retry := true
	var retry_label := TranslationServer.translate("BTN_RETRY")
	if ev != null and ev.entry_fee > 0 and gs != null:
		if gs.coins < ev.entry_fee:
			can_retry = false
			retry_label = "Retry (%d coins needed)" % ev.entry_fee
		else:
			retry_label = "Retry (-%d coins)" % ev.entry_fee

	var retry_btn := VVUI.button(retry_label, func():
		if ev != null and ev.entry_fee > 0 and gs != null:
			var res: Dictionary = gs.begin_match(ev.id)
			if not res.ok:
				return
		on_retry.call(), "AccentButton", Vector2(230, 54))
	retry_btn.disabled = not can_retry
	btns.add_child(retry_btn)

	var home_btn := VVUI.button(TranslationServer.translate("BTN_RETURN_HOME"), func():
		on_home.call(), "", Vector2(230, 54))
	btns.add_child(home_btn)
	retry_btn.call_deferred("grab_focus")

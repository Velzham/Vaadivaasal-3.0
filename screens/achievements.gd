extends Screen
## Screen O: Achievements.
## Data-driven achievements from AchievementDef Resources triggered by real gameplay stats.

var filter_tab: String = "all" # all | unlocked | locked

func build():
	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 12)
	_ui_root.add_child(main)

	main.add_child(VVUI.header_bar(tr("ACH_TITLE"), gs, true, true))

	var total_n: int = gs.achievement_defs.size()
	var unlocked_n: int = gs.achievements_unlocked.size()

	var top := VVUI.panel("SubtlePanel")
	main.add_child(top)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 10)
	top.add_child(th)
	th.add_child(VVUI.label("Unlocked %d of %d Milestones" % [unlocked_n, total_n], 21, VVTheme.GOLD))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(sp)
	th.add_child(VVUI.button("All (%d)" % total_n, func(): filter_tab = "all"; rebuild(), "AccentButton" if filter_tab == "all" else "SubtleButton", Vector2(110, 40)))
	th.add_child(VVUI.button("Unlocked (%d)" % unlocked_n, func(): filter_tab = "unlocked"; rebuild(), "AccentButton" if filter_tab == "unlocked" else "SubtleButton", Vector2(150, 40)))
	th.add_child(VVUI.button("Locked (%d)" % maxi(0, total_n - unlocked_n), func(): filter_tab = "locked"; rebuild(), "AccentButton" if filter_tab == "locked" else "SubtleButton", Vector2(140, 40)))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)

	var shown := 0
	for a in gs.achievement_defs:
		var is_unlocked: bool = gs.achievements_unlocked.has(a.id)
		if filter_tab == "unlocked" and not is_unlocked:
			continue
		if filter_tab == "locked" and is_unlocked:
			continue
		shown += 1
		grid.add_child(_make_ach_card(a, is_unlocked))

	if shown == 0:
		var empty := VVUI.empty_state(
			"No Achievements in This Filter",
			"Play arena bouts, care for your bull in Tholuvam, train, and trade at Sandhai to unlock milestones.",
			"Show All",
			func(): filter_tab = "all"; rebuild()
		)
		grid.add_child(empty)

func _make_ach_card(a: AchievementDef, is_unlocked: bool) -> PanelContainer:
	var card := VVUI.panel("CardPanel" if is_unlocked else "SubtlePanel")
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)

	var badge := VVUI.panel("CardPanel" if is_unlocked else "SubtlePanel")
	badge.custom_minimum_size = Vector2(90, 74)
	row.add_child(badge)
	badge.add_child(VVUI.label(a.badge_label, 18, VVTheme.GOLD if is_unlocked else VVTheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	row.add_child(v)

	var top := HBoxContainer.new()
	var title_l := VVUI.label(a.title, 20, VVTheme.GOLD if is_unlocked else VVTheme.IVORY)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title_l)
	if is_unlocked:
		var d: int = int(gs.achievements_unlocked[a.id].get("day", 1))
		top.add_child(VVUI.label("UNLOCKED Day %d" % d, 14, VVTheme.SUCCESS))
	else:
		top.add_child(VVUI.label("LOCKED", 14, VVTheme.MUTED))
	v.add_child(top)

	v.add_child(VVUI.label(a.description, 16, VVTheme.IVORY if is_unlocked else VVTheme.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))
	var cur_val: int = mini(int(gs.get_stat_value(a.stat_key)), a.target_value)
	if is_unlocked:
		cur_val = a.target_value
	v.add_child(VVUI.meter_row("Progress", float(cur_val), float(maxi(1, a.target_value)), VVTheme.SUCCESS if is_unlocked else VVTheme.GOLD, "%d / %d" % [cur_val, a.target_value], true))
	v.add_child(VVUI.label("Reward: +%d Coins, +%d XP, +%d Rep" % [a.reward_coins, a.reward_xp, a.reward_rep], 15, VVTheme.GOLD))
	return card

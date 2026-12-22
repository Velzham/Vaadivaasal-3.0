extends RevampScreen
## Home: level, XP, stars and coins, the selected bull, energy, daily quest and the four main places.

func _init() -> void:
	shot = "home"

func build_screen() -> void:
	var g := gs()
	var b: Dictionary = g.bull()
	var top := RevampUI.row(14)
	content.add_child(top)
	var me := RevampUI.glass_card()
	me.custom_minimum_size.x = 400
	me.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var mv := RevampUI.column(4)
	var r1 := RevampUI.row(12)
	r1.add_child(RevampUI.line(str(g.profile.get("name", "Veeran")).to_upper(), 26, "crimson", true))
	r1.add_child(RevampUI.chip(RevampUI.t("LEVEL %d") % g.level(), "warm"))
	r1.add_child(RevampUI.icon_line("star", str(g.career.stars), 22, "text", true, "gold"))
	mv.add_child(r1)
	mv.add_child(RevampUI.stat_bar("XP", g.xp_in_level(), "", "text", g.config.xp_per_level, "%d / %d" % [g.xp_in_level(), g.config.xp_per_level]))
	me.add_child(mv)
	top.add_child(me)
	top.add_child(RevampUI.fill())
	top.add_child(purse())
	var gear_b := RevampUI.icon_button("gear", 64)
	gear_b.tooltip_text = "Settings"
	gear_b.pressed.connect(func() -> void: nav("settings"))
	top.add_child(gear_b)

	var mid := RevampUI.row(0)
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(mid)
	var bc := RevampUI.glass_card()
	bc.custom_minimum_size.x = 330
	bc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var bv := RevampUI.column(8)
	bv.add_child(RevampUI.line(b.name, 34, "crimson", true))
	var chips := RevampUI.row(8)
	chips.add_child(RevampUI.chip(b.temperament, "crimson"))
	chips.add_child(RevampUI.chip(RevampUI.t("LEVEL %d") % BullData.bull_level(b), "card_alt"))
	bv.add_child(chips)
	bv.add_child(RevampUI.bull_stats(b))
	bv.add_child(RevampUI.stat_bar("Food", b.hunger, "feed"))
	bv.add_child(RevampUI.stat_bar("Health", b.health, "bond"))
	var more := RevampUI.button("Bull Details", false, 46, "next")
	more.pressed.connect(func() -> void: nav("bull_profile"))
	bv.add_child(more)
	bc.add_child(bv)
	mid.add_child(bc)
	mid.add_child(RevampUI.fill())
	var right := RevampUI.column(12)
	right.custom_minimum_size.x = 310
	mid.add_child(right)
	right.add_child(_quest_card())
	right.add_child(_day_card())

	var menu := RevampUI.row(14)
	content.add_child(menu)
	for item in [["Train", "training", "train"], ["Arena", "arena_select", "horns"], ["Sandai Market", "sandai", "market"], ["Profile", "profile", "person"]]:
		var btn: Button = primary(item[0], 78, item[2]) if item[1] == "arena_select" else RevampUI.button(item[0], false, 78, item[2])
		btn.pressed.connect(func() -> void: nav(item[1]))
		menu.add_child(btn)

func _quest_card() -> PanelContainer:
	var q := Career.quest()
	var c := RevampUI.glass_card()
	var v := RevampUI.column(6)
	v.add_child(RevampUI.icon_line("scroll", "Daily Quest", 20, "crimson", true))
	v.add_child(RevampUI.label(q.title, 19))
	v.add_child(RevampUI.stat_bar("Done" if q.done else "Progress", q.progress, "", "text", q.goal, "%d / %d" % [q.progress, q.goal]))
	v.add_child(RevampUI.coins(q.reward, 19, "+"))
	c.add_child(v)
	return c

func _day_card() -> PanelContainer:
	var g := gs()
	var c := RevampUI.glass_card()
	var v := RevampUI.column(6)
	v.add_child(RevampUI.icon_line("sun", RevampUI.t("Day %d") % g.day, 20, "crimson", true))
	v.add_child(RevampUI.stat_bar("Training energy", g.train_points, "", "text", g.config.daily_train_points, "%d / %d" % [g.train_points, g.config.daily_train_points]))
	if not g.notifications.is_empty():
		v.add_child(RevampUI.label(str(g.notifications[0].text), 16, "muted"))
	var rest := RevampUI.button("Rest until Tomorrow", false, 48)
	rest.pressed.connect(func() -> void:
		g.next_day()
		refresh()
		toast(RevampUI.t("Day %d. Energy is full. New bulls are in the market.") % g.day))
	v.add_child(rest)
	c.add_child(v)
	return c

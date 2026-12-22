extends RevampScreen
## The bull itself. Drag to turn it. Stats, titles, history and gear come from the save.

func _init() -> void:
	shot = "bull"

func build_screen() -> void:
	var g := gs()
	var b: Dictionary = g.bull()
	mouse_filter = Control.MOUSE_FILTER_STOP
	content.add_child(RevampUI.header(b.name, "%s · %s · %s" % [RevampUI.t(b.breed), RevampUI.t(b.coat), RevampUI.t("Age %d") % b.age_years], back,
		RevampUI.chip(RevampUI.t("LEVEL %d") % BullData.bull_level(b), "warm", "star")))
	if g.bulls.size() > 1:
		var opts: Array = []
		for x in g.bulls:
			opts.append([x.name, int(x.id)])
		content.add_child(RevampUI.segments(opts, int(g.selected), func(id: int) -> void:
			if Career.run().get("mode", "") == "owner":
				toast("Finish the tournament before you change bulls.", false)
				return
			g.select_bull(id)
			refresh()))
	var col := scroll_column(side_body(480), 12)
	var c1 := RevampUI.glass_card()
	var v := RevampUI.column(8)
	var chips := RevampUI.row(8)
	chips.add_child(RevampUI.chip(b.temperament, "crimson"))
	chips.add_child(RevampUI.chip(b.personality, "card_alt"))
	v.add_child(chips)
	v.add_child(RevampUI.bull_stats(b, true))
	v.add_child(RevampUI.stat_bar("Food", b.hunger, "feed"))
	v.add_child(RevampUI.stat_bar("Health", b.health, "heart"))
	v.add_child(RevampUI.icon_line("coin", RevampUI.t("Market value %s") % RevampUI.comma(g.price(b)), 20, "text", true, "gold"))
	c1.add_child(v)
	col.add_child(c1)
	var c2 := RevampUI.glass_card()
	var t := RevampUI.column(6)
	t.add_child(RevampUI.line("Titles", 21, "crimson", true))
	if b.titles.is_empty():
		t.add_child(RevampUI.label("No title yet. Send this bull to the arena and win a full run.", 17, "muted"))
	for x in b.titles:
		t.add_child(RevampUI.icon_line("trophy", x, 19, "text", true, "gold"))
	t.add_child(RevampUI.line(RevampUI.t("Arena escapes %d · Stars %d") % [BullData.escapes(b), b.stars], 18))
	c2.add_child(t)
	col.add_child(c2)
	var c3 := RevampUI.glass_card()
	var gv := RevampUI.column(6)
	gv.add_child(RevampUI.line("Gear", 21, "crimson", true))
	var any := false
	for x in Career.GEAR:
		if x["for"] != "bull" or not Career.owned(x.id):
			continue
		any = true
		var on := Career.worn(x.id)
		var gb := RevampUI.button("%s · %s" % [RevampUI.t(x.name), RevampUI.t("Take off" if on else "Wear")], on, 46, x.icon)
		gb.pressed.connect(func() -> void:
			Career.toggle_gear(x.id)
			refresh())
		gv.add_child(gb)
	if not any:
		var shop := RevampUI.button("Buy gear in the market", false, 46, "market")
		shop.pressed.connect(func() -> void: nav("sandai", {"tab": "gear"}))
		gv.add_child(shop)
	c3.add_child(gv)
	col.add_child(c3)
	var c4 := RevampUI.glass_card()
	var h := RevampUI.column(4)
	h.add_child(RevampUI.line("History", 21, "crimson", true))
	if b.history.is_empty():
		h.add_child(RevampUI.label("The story starts with the next drill or bout.", 17, "muted"))
	for x in b.history.slice(0, 8):
		h.add_child(RevampUI.label(str(x), 17))
	c4.add_child(h)
	col.add_child(c4)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and stage:
		stage.turn_bull(event.relative.x * 0.01)

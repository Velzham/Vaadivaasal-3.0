extends RevampScreen
## One shop: buy a bull, sell a bull, buy gear. Every part of a price is shown.

func _init() -> void:
	shot = "market"

func build_screen() -> void:
	var tab: String = params.get("tab", "buy")
	content.add_child(RevampUI.header("Sandai Market", "Bulls and gear. The price shows what you pay for.", back, purse_line()))
	content.add_child(RevampUI.segments([["Buy", "buy"], ["Sell", "sell"], ["Gear", "gear"]], tab, func(x: String) -> void:
		params["tab"] = x
		params["pick"] = 0
		refresh()))
	if tab == "gear":
		_gear()
	else:
		_bulls(tab == "buy")

func _bulls(buying: bool) -> void:
	var g := gs()
	var list: Array = g.market if buying else g.bulls
	var pick := clampi(int(params.get("pick", 0)), 0, maxi(0, list.size() - 1))
	var holder := side_body(560)
	if list.is_empty():
		var none := RevampUI.glass_card()
		none.add_child(RevampUI.label("The market is empty today. New bulls come tomorrow.", 22))
		holder.add_child(none)
		return
	var names := RevampUI.row(8)
	for i in list.size():
		var nb := RevampUI.button(list[i].name, i == pick, 50)
		nb.add_theme_font_size_override("font_size", 18)
		nb.clip_text = true
		nb.pressed.connect(func() -> void:
			params["pick"] = i
			refresh())
		names.add_child(nb)
	holder.add_theme_constant_override("separation", 10)
	holder.add_child(names)
	var b: Dictionary = list[pick]
	shown_bull = b
	var card := RevampUI.glass_card()
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	holder.add_child(card)
	var v := RevampUI.column(8)
	card.add_child(v)
	var top := RevampUI.row(10)
	var n := RevampUI.line(b.name, 30, "crimson", true)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(n)
	top.add_child(RevampUI.chip(b.temperament, "crimson"))
	v.add_child(top)
	v.add_child(RevampUI.line("%s · %s" % [RevampUI.t(b.coat), RevampUI.t(b.personality)], 18, "muted"))
	var cols := RevampUI.row(24)
	v.add_child(cols)
	var stats := RevampUI.bull_stats(b, true)
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(stats)
	var bill := RevampUI.column(3)
	bill.custom_minimum_size.x = 215
	cols.add_child(bill)
	for r in BullData.price_rows(b):
		var line := RevampUI.row(8)
		var k := RevampUI.line(r[0], 17)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(k)
		line.add_child(RevampUI.line(("+" if r[1] >= 0 else "") + str(r[1]), 17, "text", true))
		bill.add_child(line)
	bill.add_child(RevampUI.zari_strip())
	var cost: int = g.price(b) if buying else g.sell_price(b)
	bill.add_child(RevampUI.coins(cost, 26))
	if not buying:
		bill.add_child(RevampUI.label(RevampUI.t("Worth %s. The trader keeps a share.") % RevampUI.comma(g.price(b)), 15, "muted"))
	var why := ""
	if buying:
		if g.is_bull_full_roster():
			why = RevampUI.t("Your shed is full (%d). Sell a bull first.") % g.config.max_bulls
		elif g.coins < cost:
			why = RevampUI.t("You need %s more coins.") % RevampUI.comma(cost - g.coins)
	elif g.bulls.size() <= 1:
		why = RevampUI.t("%s is your only bull. Buy another before you sell.") % b.name
	elif Career.run().get("mode", "") == "owner" and int(b.id) == int(g.selected):
		why = RevampUI.t("%s is in a tournament. Finish it first.") % b.name
	if why != "":
		v.add_child(RevampUI.label(why, 18, "crimson", true))
	var sure: bool = params.get("sure", -1) == int(b.id)
	var text: String = RevampUI.t("Buy %s") % b.name if buying else (RevampUI.t("Yes, sell %s") if sure else RevampUI.t("Sell %s")) % b.name
	var act := primary(text, 60, "coin")
	act.disabled = why != ""
	act.pressed.connect(func() -> void: _deal(buying, pick, b, sure))
	v.add_child(act)

func _deal(buying: bool, pick: int, b: Dictionary, sure: bool) -> void:
	var g := gs()
	if not buying and not sure:
		params["sure"] = int(b.id)
		refresh()
		return
	params.erase("sure")
	params["pick"] = 0
	var r: Dictionary = g.buy_listing(int(b.id)) if buying else g.sell_bull(int(b.id))
	refresh()
	toast(r.message, r.ok)
	if r.ok:
		RevampUI.sound("coin")

func _gear() -> void:
	shown_bull = gs().bull()
	var holder := side_body(620)
	var col := scroll_column(holder, 8)
	for x in Career.GEAR:
		var c := RevampUI.glass_card()
		var r := RevampUI.row(14)
		r.add_child(RevampUI.icon(x.icon, 36, "warm"))
		var t := RevampUI.column(0)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_child(RevampUI.line(x.name, 21, "crimson", true))
		t.add_child(RevampUI.line("%s · %s" % [RevampUI.t("Bull" if x["for"] == "bull" else "Player"), RevampUI.t(x.perk)], 17))
		r.add_child(t)
		var own := Career.owned(x.id)
		if not own:
			r.add_child(RevampUI.coins(x.price, 20))
		var btn := RevampUI.button(("Take off" if Career.worn(x.id) else "Wear") if own else "Buy", not own, 50)
		btn.custom_minimum_size.x = 130
		btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		btn.disabled = not own and gs().coins < int(x.price)
		btn.pressed.connect(func() -> void:
			if own:
				Career.toggle_gear(x.id)
				refresh()
			else:
				var res := Career.buy_gear(x.id)
				refresh()
				toast(res.message, res.ok))
		r.add_child(btn)
		c.add_child(r)
		col.add_child(c)

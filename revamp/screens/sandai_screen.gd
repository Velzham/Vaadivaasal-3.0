extends RevampScreen
## சந்தை: animals, food, ornaments, sale and accounts. Every part of a price is shown.

func _init() -> void:
	shot = "market"

func build_screen() -> void:
	var tab: String = params.get("tab", "buy")
	content.add_child(RevampUI.header("சந்தை  Sandhai", "The price shows what you pay for.", back, purse_line()))
	var tabs := RevampUI.segments([["கால்நடை  Animals", "buy"], ["தீவனம்  Food", "food"], ["அலங்காரம்  Ornaments", "gear"], ["விற்பனை  Sell", "sell"], ["கணக்கு  Accounts", "book"]], tab, func(x: String) -> void:
		params = {"tab": x}
		refresh())
	for b in tabs.get_children():
		b.add_theme_font_size_override("font_size", 17)
	content.add_child(tabs)
	match tab:
		"gear": _gear()
		"food": _food()
		"book": _book()
		_: _bulls(tab == "buy")

func _bulls(buying: bool) -> void:
	var g := gs()
	var list: Array = g.market if buying else g.bulls
	var pick := clampi(int(params.get("pick", 0)), 0, maxi(0, list.size() - 1))
	var holder := side_body(660)
	if list.is_empty():
		var none := RevampUI.glass_card()
		none.add_child(RevampUI.label("The market is empty today. New animals come tomorrow.", 22))
		holder.add_child(none)
		return
	var names := RevampUI.row(8)
	for i in list.size():
		var nb := RevampUI.button(list[i].name, i == pick, 48)
		nb.add_theme_font_size_override("font_size", 18)
		nb.clip_text = true
		nb.pressed.connect(func() -> void:
			params["pick"] = i
			params.erase("sure")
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
	v.add_child(RevampUI.line(" · ".join([b.breed, Animal.STAGE_NAMES[b.stage], b.coat, b.temperament, b.personality].map(func(x: String) -> String: return RevampUI.t(x))), 18, "text", true))
	var cols := RevampUI.row(24)
	v.add_child(cols)
	var stats := GridContainer.new()
	stats.columns = 2
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_theme_constant_override("h_separation", 18)
	stats.add_theme_constant_override("v_separation", 8)
	for s in [["Strength", "strength", "horns"], ["Speed", "speed", "speed"], ["Stamina", "stamina", "heart"], ["Agility", "agility", "dodge"], ["Intelligence", "arivu", "brain"], ["Temper", "iyal", "fire"], ["Potential", "pot", "star"], ["Trainability", "train", "train"]]:
		stats.add_child(RevampUI.stat_bar(s[0], int(b[s[1]]), s[2]))
	cols.add_child(stats)
	var bill := RevampUI.column(1)
	bill.custom_minimum_size.x = 225
	cols.add_child(bill)
	for r in Pricing.rows(b):
		var line := RevampUI.row(8)
		var k := RevampUI.line(r[0], 16)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(k)
		line.add_child(RevampUI.line(("+" if r[1] >= 0 else "") + str(r[1]), 16, "text", true))
		bill.add_child(line)
	bill.add_child(RevampUI.zari_strip())
	var cost: int = g.price(b) if buying else g.sell_price(b)
	bill.add_child(RevampUI.coins(cost, 25))
	var why := ""
	if buying:
		if g.is_bull_full_roster():
			why = RevampUI.t("Your shed is full (%d). Sell a bull first.") % g.config.max_bulls
		elif g.coins < cost:
			why = RevampUI.t("You need %s more coins.") % RevampUI.comma(cost - g.coins)
	else:
		why = Pricing.sale_block(b)
	var sure: bool = params.get("sure", -1) == int(b.id)
	if why != "":
		v.add_child(RevampUI.label(why, 18, "crimson", true))
	elif not buying:
		v.add_child(RevampUI.label(RevampUI.t("%s leaves for good. The trader pays %s.") % [b.name, RevampUI.comma(cost)] if sure else RevampUI.t("Worth %s. The trader keeps a share.") % RevampUI.comma(g.price(b)), 17, "crimson" if sure else "muted"))
	var text: String = RevampUI.t("Buy %s") % b.name if buying else (RevampUI.t("Yes, sell %s") if sure else RevampUI.t("Sell %s")) % b.name
	var act := primary(text, 58, "coin")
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
	var head := ""
	for x in Career.GEAR:
		var kind: String = {"rope": "கயிறுகள்  Ropes", "horn": "கொம்பு அலங்காரம்  Horns"}.get(x.get("slot", ""), "அலங்காரம்  Ornaments" if x["for"] == "bull" else "வீரன்  Veeran")
		if kind != head:
			head = kind
			col.add_child(RevampUI.chip(kind, "crimson"))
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

func _food() -> void:
	var g := gs()
	var col := scroll_column(side_body(620), 8)
	for f in g.config.foods:
		var c := RevampUI.glass_card()
		var r := RevampUI.row(14)
		r.add_child(RevampUI.icon("feed", 32, "warm"))
		var t := RevampUI.column(0)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_child(RevampUI.line("%s  %s" % [f.ta, f.name], 21, "crimson", true))
		t.add_child(RevampUI.line("%s · %s" % [RevampUI.t(f.desc), RevampUI.t("In the shed: %d") % int(g.food.get(f.id, 0))], 17))
		r.add_child(t)
		r.add_child(RevampUI.coins(f.price, 20))
		var btn := RevampUI.button("Buy", true, 50)
		btn.custom_minimum_size.x = 110
		btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		btn.disabled = g.coins < int(f.price)
		btn.pressed.connect(func() -> void:
			var res: Dictionary = g.buy_food(f.id)
			refresh()
			toast(res.message, res.ok))
		r.add_child(btn)
		c.add_child(r)
		col.add_child(c)

func _book() -> void:
	var col := scroll_column(side_body(620), 8)
	var c := RevampUI.glass_card()
	var v := RevampUI.column(6)
	c.add_child(v)
	col.add_child(c)
	var moved: Array = gs().ledger.recent.filter(func(x: Dictionary) -> bool: return int(x.amount) != 0)
	if moved.is_empty():
		v.add_child(RevampUI.label("No coins have moved yet.", 19, "muted"))
	for x in moved:
		var r := RevampUI.row(12)
		var l := RevampUI.line("%s · %s" % [RevampUI.t("Day %d") % int(x.day), RevampUI.t(x.note)], 18)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(l)
		r.add_child(RevampUI.line(("+" if int(x.amount) > 0 else "") + RevampUI.comma(int(x.amount)), 18, "text" if int(x.amount) > 0 else "crimson", true))
		v.add_child(r)

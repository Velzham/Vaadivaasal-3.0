extends Screen
## Screen G: Sandhai — Cattle Market.
## Browse market bulls, rotating 3D preview, compare with owned bull, buy/sell with confirmations,
## capacity & coin checks, sold-out/empty states, and last-bull protection.

var mode: String = "buy" # buy | sell
var market_idx: int = 0
var sell_idx: int = 0
var compare_on: bool = true
var preview: BullPreview3D

func on_init():
	preview = BullPreview3D.new()
	preview.zoom_enabled = true
	preview.custom_minimum_size = Vector2(360, 0)
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preserve_node(preview)

func build():
	if gs.market.size() > 0:
		market_idx = clampi(market_idx, 0, gs.market.size() - 1)
	if gs.bulls.size() > 0:
		sell_idx = clampi(sell_idx, 0, gs.bulls.size() - 1)

	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 12)
	_ui_root.add_child(main)

	main.add_child(VVUI.header_bar(tr("SANDHAI_TITLE"), gs, true, true))

	# Mode & Capacity Banner
	var top_bar := VVUI.panel("SubtlePanel")
	main.add_child(top_bar)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 12)
	top_bar.add_child(th)
	th.add_child(VVUI.button("Buy Bulls (%d Listed)" % gs.market.size(), func(): mode = "buy"; rebuild(), "AccentButton" if mode == "buy" else "SubtleButton", Vector2(210, 42)))
	th.add_child(VVUI.button("Sell Owned (%d/%d)" % [gs.bulls.size(), gs.config.max_bulls], func(): mode = "sell"; rebuild(), "AccentButton" if mode == "sell" else "SubtleButton", Vector2(210, 42)))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(sp)
	th.add_child(VVUI.label("Stable: %d / %d  •  Daily Stock Refreshes Each Day" % [gs.bulls.size(), gs.config.max_bulls], 18, VVTheme.GOLD))

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	main.add_child(cols)

	if mode == "buy":
		_build_buy_mode(cols)
	else:
		_build_sell_mode(cols)

func _build_buy_mode(cols: HBoxContainer):
	if gs.market.is_empty():
		preview.set_preview_active(false)
		var empty := VVUI.empty_state(
			"Today's Sandhai Stock Sold Out",
			"All listed bulls for Day %d have found sheds. Advance to Next Day for fresh offerings." % gs.day,
			"Advance to Next Day",
			func():
				gs.next_day()
				market_idx = 0
				show_toast("Day %d stock arrived at Sandhai!" % gs.day, "success")
				rebuild()
		)
		empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cols.add_child(empty)
		return

	# Left List
	var left := VVUI.panel("CardPanel")
	left.custom_minimum_size = Vector2(290, 0)
	cols.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)
	lv.add_child(VVUI.label("Today's Market Stock", 20, VVTheme.GOLD))

	for i in gs.market.size():
		var m: Dictionary = gs.market[i]
		var cost: int = gs.price(m)
		var sel: bool = (i == market_idx)
		lv.add_child(VVUI.button("%s  (%d Coins)\nAvg Uyir: %d" % [m.name, cost, BullData.uyir_average(m)], func():
			market_idx = i
			rebuild(), "AccentButton" if sel else "", Vector2(0, 62)))

	# Center 3D Preview
	var m_bull: Dictionary = gs.market[market_idx]
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_theme_constant_override("separation", 8)
	cols.add_child(center)
	center.add_child(VVUI.label("%s  •  %s" % [m_bull.name, m_bull.get("personality", "Kangayam")], 26, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	preview.set_bull_stats(m_bull)
	preview.set_preview_active(true)
	center.add_child(preview)

	# Right Inspection + Compare + Buy
	var right := VVUI.panel("CardPanel")
	right.custom_minimum_size = Vector2(430, 0)
	cols.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right.add_child(rv)

	var active_b: Dictionary = gs.bull()
	var hdr := HBoxContainer.new()
	var h_lbl := VVUI.label("Inspection & Uyir", 22, VVTheme.GOLD)
	h_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(h_lbl)
	hdr.add_child(VVUI.button("Vs %s: %s" % [active_b.get("name", "Active"), "ON" if compare_on else "OFF"], func():
		compare_on = not compare_on
		rebuild(), "AccentButton" if compare_on else "SubtleButton", Vector2(165, 38)))
	rv.add_child(hdr)

	rv.add_child(VVUI.label("%s • %d yrs • Health %d%%" % [
		m_bull.get("breed", "Kangayam"),
		int(m_bull.get("age_years", 4)),
		int(m_bull.get("health", 90))
	], 17, VVTheme.MUTED))

	rv.add_child(VVUI.uyir_meters(m_bull, false, active_b if compare_on else {}))

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(sp)

	var cost: int = gs.price(m_bull)
	var full: bool = gs.is_bull_full_roster()
	var short_coins: bool = gs.coins < cost
	if full:
		rv.add_child(VVUI.error_banner("Stable full (%d/%d bulls). Sell a bull first." % [gs.bulls.size(), gs.config.max_bulls]))
	elif short_coins:
		rv.add_child(VVUI.error_banner("Not enough coins (%d needed, you have %d)." % [cost, gs.coins]))

	var buy_btn := VVUI.button("Buy %s — %d Coins" % [m_bull.name, cost], func():
		show_confirm("Buy %s?" % m_bull.name, "Purchase %s for %d coins? (%d/%d stable slots used)" % [m_bull.name, cost, gs.bulls.size() + 1, gs.config.max_bulls], func():
			var res: Dictionary = gs.buy_market_bull(market_idx)
			var audio := get_node_or_null("/root/Audio")
			if res.ok:
				if audio and audio.has_method("play_coin"):
					audio.play_coin()
				show_toast(str(res.message), "success")
				market_idx = 0
			else:
				if audio and audio.has_method("play_error"):
					audio.play_error()
				show_toast(str(res.message), "error")
			rebuild(), "Buy (%d)" % cost, false), "AccentButton" if not (full or short_coins) else "", Vector2(0, 56))
	buy_btn.disabled = full or short_coins
	rv.add_child(buy_btn)

func _build_sell_mode(cols: HBoxContainer):
	var left := VVUI.panel("CardPanel")
	left.custom_minimum_size = Vector2(290, 0)
	cols.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)
	lv.add_child(VVUI.label("Your Bulls", 20, VVTheme.GOLD))

	for i in gs.bulls.size():
		var b: Dictionary = gs.bulls[i]
		var worth: int = gs.sell_price(b)
		var sel: bool = (i == sell_idx)
		var star := " ★" if int(b.id) == gs.selected else ""
		lv.add_child(VVUI.button("%s%s\nSell: +%d Coins" % [b.name, star, worth], func():
			sell_idx = i
			rebuild(), "AccentButton" if sel else "", Vector2(0, 62)))

	var target: Dictionary = gs.bulls[sell_idx]
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_theme_constant_override("separation", 8)
	cols.add_child(center)
	center.add_child(VVUI.label(str(target.name), 26, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	preview.set_bull_stats(target)
	preview.set_preview_active(true)
	center.add_child(preview)

	var right := VVUI.panel("CardPanel")
	right.custom_minimum_size = Vector2(430, 0)
	cols.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right.add_child(rv)
	rv.add_child(VVUI.label("Sell Appraisal", 22, VVTheme.GOLD))
	rv.add_child(VVUI.uyir_meters(target, false))
	rv.add_child(VVUI.condition_meters(target, true))

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(sp)

	var last_bull: bool = (gs.bulls.size() <= 1)
	if last_bull:
		rv.add_child(VVUI.error_banner("You cannot sell your last bull. Buy another bull first."))

	var worth: int = gs.sell_price(target)
	var sell_btn := VVUI.button("Sell %s (+%d Coins)" % [target.name, worth], func():
		show_confirm("Sell %s?" % target.name, "Sell %s to Sandhai traders for +%d coins?" % [target.name, worth], func():
			var res: Dictionary = gs.sell_bull(int(target.id))
			var audio := get_node_or_null("/root/Audio")
			if res.ok:
				if audio and audio.has_method("play_coin"):
					audio.play_coin()
				show_toast(str(res.message), "success")
				sell_idx = 0
			else:
				if audio and audio.has_method("play_error"):
					audio.play_error()
				show_toast(str(res.message), "error")
			rebuild(), "Sell (+%d)" % worth, true), "DangerButton", Vector2(0, 56))
	sell_btn.disabled = last_bull
	rv.add_child(sell_btn)

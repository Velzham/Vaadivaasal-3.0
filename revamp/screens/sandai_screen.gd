extends RevampScreen
## Sandai Shop (north star 06): ONE game shop to buy or sell your bull,
## like existing games (Vi, 21 Dec 2026). Buy/Sell tabs, bull cards with
## temperament + stats + price, your bull sell value, accessories row.
## Economy calculations are pillar 3; placeholder prices for now.

var _tab: String = "buy"
var _body: VBoxContainer
var _calf: Dictionary

func _init() -> void:
	northstar = "06-sandai-shop"
	northstar_dim = 0.22

func build_screen() -> void:
	_calf = params.get("calf", RevampData.calves(1)[0])
	var profile := RevampData.player_profile()
	content.add_child(RevampUI.header("🛖 Sandai Shop", "சந்தைக் கடை · One shop — buy or sell your bull · Balance 🪙 %d" % profile.coins, back))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 14)
	var buy_tab := RevampUI.nav_button("🐂  BUY", _tab == "buy", 64)
	buy_tab.pressed.connect(func() -> void: _set_tab("buy"))
	tabs.add_child(buy_tab)
	var sell_tab := RevampUI.nav_button("🪙  SELL", _tab == "sell", 64)
	sell_tab.pressed.connect(func() -> void: _set_tab("sell"))
	tabs.add_child(sell_tab)
	content.add_child(tabs)
	_body = VBoxContainer.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 12)
	content.add_child(_body)
	_rebuild()

func _set_tab(tab: String) -> void:
	_tab = tab
	# Rebuild whole screen so tab highlight matches concept.
	nav("sandai", {"calf": _calf, "tab": tab, "_replace": true})

func _rebuild() -> void:
	_tab = params.get("tab", _tab)
	if _tab == "sell":
		var card := RevampUI.glass_card()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		v.add_child(RevampUI.label("YOUR BULL", 24, "crimson", true))
		v.add_child(RevampUI.label("🐂 %s · %s · %s" % [_calf.name, _calf.temperament, _calf.coat], 32, "text", true))
		v.add_child(RevampUI.stat_bar("❤ Stamina", int(_calf.stamina)))
		v.add_child(RevampUI.stat_bar("💨 Speed", int(_calf.speed)))
		v.add_child(RevampUI.stat_bar("🐂 Strength", int(_calf.strength)))
		v.add_child(RevampUI.label("Sell value 🪙 %d  (seed, training, wins and fame — pillar 3)" % int(_calf.price), 24, "gold", true))
		var sell := RevampUI.nav_button("SELL  🪙 %d" % int(_calf.price), true, 68)
		sell.disabled = true
		v.add_child(sell)
		card.add_child(v)
		_body.add_child(card)
	else:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		for bull in RevampData.calves(3):
			var card := RevampUI.glass_card()
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", 7)
			v.add_child(RevampUI.label("🐂 %s" % bull.name, 30, "crimson", true))
			var chip_row := HBoxContainer.new()
			chip_row.add_child(RevampUI.chip(str(bull.temperament), "crimson"))
			v.add_child(chip_row)
			v.add_child(RevampUI.stat_bar("❤ Stamina", int(bull.stamina)))
			v.add_child(RevampUI.stat_bar("💨 Speed", int(bull.speed)))
			v.add_child(RevampUI.stat_bar("🐂 Strength", int(bull.strength)))
			v.add_child(RevampUI.label("🪙 %d" % int(bull.price), 28, "gold", true))
			var buy := RevampUI.nav_button("BUY", true, 58)
			buy.disabled = true
			v.add_child(buy)
			card.add_child(v)
			row.add_child(card)
		_body.add_child(row)
	# Accessories row (concept bottom strip)
	var acc := HBoxContainer.new()
	acc.add_theme_constant_override("separation", 12)
	for item in RevampData.market_items():
		var card := RevampUI.glass_card(0.92)
		var v := VBoxContainer.new()
		v.add_child(RevampUI.label(str(item.name), 19, "text", true))
		v.add_child(RevampUI.label("🪙 %d" % int(item.price), 19, "gold", true))
		card.add_child(v)
		acc.add_child(card)
	_body.add_child(acc)

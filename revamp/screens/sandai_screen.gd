extends RevampScreen
## Sandai Market placeholders (economy logic is pillar 3).

func build_screen() -> void:
	var profile := RevampData.player_profile()
	var calf: Dictionary = params.get("calf", RevampData.calves(1)[0])
	content.add_child(RevampUI.header("Sandai Market", "சந்தை · Balance 🪙 %d · Prices reflect seed, training, wins and fame (pillar 3)." % profile.coins, back))
	var col := scroll_column()
	col.add_child(RevampUI.label("Bulls for sale", 30, "gold", true))
	for bull in RevampData.calves(3):
		var card := RevampUI.card()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		v.add_child(RevampUI.label("🐂 %s · %s" % [bull.name, bull.temperament], 26, "text", true))
		v.add_child(RevampUI.label("Seed %d · 🪙 %d" % [bull.seed, bull.price], 19, "muted"))
		var buy := RevampUI.button("Buy (placeholder)", false, 50)
		buy.disabled = true
		v.add_child(buy)
		card.add_child(v)
		col.add_child(card)
	col.add_child(RevampUI.label("Sell your bull: %s · placeholder value 🪙 %d" % [calf.name, calf.price], 22, "warm"))
	col.add_child(RevampUI.label("Accessories", 30, "gold", true))
	for item in RevampData.market_items():
		var card := RevampUI.card()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		v.add_child(RevampUI.label("%s · %s" % [item.name, item.kind], 24, "text", true))
		v.add_child(RevampUI.label("🪙 %d" % item.price, 19, "gold"))
		var buy := RevampUI.button("Buy (placeholder)", false, 50)
		buy.disabled = true
		v.add_child(buy)
		card.add_child(v)
		col.add_child(card)

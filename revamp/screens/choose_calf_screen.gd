extends RevampScreen
## Choose Calf: seeded calf cards.

func build_screen() -> void:
	content.add_child(RevampUI.header("Choose Your Calf", "Every seed is a personality. Training grows skills, never erases temperament.", back))
	var col := scroll_column()
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	col.add_child(grid)
	for calf in RevampData.calves(6):
		var card := RevampUI.card()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		v.add_child(RevampUI.label("🐂 %s" % calf.name, 32, "text", true))
		v.add_child(RevampUI.chip(calf.temperament, "accent"))
		v.add_child(RevampUI.label("%s · Seed %d" % [calf.coat, calf.seed], 17, "muted"))
		v.add_child(RevampUI.stat_bar("Stamina", calf.stamina))
		v.add_child(RevampUI.stat_bar("Speed", calf.speed))
		v.add_child(RevampUI.stat_bar("Strength", calf.strength))
		v.add_child(RevampUI.stat_bar("Intelligence", calf.intelligence))
		var pick := RevampUI.button("Choose %s" % calf.name, true, 56)
		var chosen: Dictionary = calf
		pick.pressed.connect(func() -> void: nav("bull_profile", {"calf": chosen}))
		v.add_child(pick)
		card.add_child(v)
		grid.add_child(card)

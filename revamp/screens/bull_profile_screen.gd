extends RevampScreen
## Bull Profile: hero card (ART_BIBLE: bull as character, not stat block).

func _init() -> void:
	northstar = "07-bull-profile"

func build_screen() -> void:
	var calf: Dictionary = params.get("calf", RevampData.calves(1)[0])
	content.add_child(RevampUI.header("🐂 %s" % calf.name, "%s · %s · Seed %d" % [calf.temperament, calf.coat, calf.seed], back))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	content.add_child(row)
	var hero := RevampUI.glass_card()
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 10)
	var art := TextureRect.new()
	art.texture = KEY_ART
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.custom_minimum_size = Vector2(0, 300)
	art.clip_contents = true
	hv.add_child(art)
	hv.add_child(RevampUI.label("Level %d · ★ %d · Wins %d" % [calf.level, calf.stars, calf.wins], 24, "gold", true))
	hv.add_child(RevampUI.label("3D bull preview placeholder (pillar 2).", 17, "muted"))
	hero.add_child(hv)
	row.add_child(hero)
	var stats := RevampUI.glass_card()
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 12)
	sv.add_child(RevampUI.stat_bar("Stamina", calf.stamina))
	sv.add_child(RevampUI.stat_bar("Speed", calf.speed))
	sv.add_child(RevampUI.stat_bar("Strength", calf.strength))
	sv.add_child(RevampUI.stat_bar("Intelligence", calf.intelligence))
	sv.add_child(RevampUI.label("🏅 Badges: Arena King · First Charge · Escape Artist", 19, "gold", true))
	sv.add_child(RevampUI.label("History: Calf → First Sandai → Debut → Champion → Legend", 18, "muted"))
	sv.add_child(RevampUI.label("Accessories: 🔔 Bells · 🌼 Garland · 🧣 Crimson Cloth", 19, "warm", true))
	sv.add_child(RevampUI.label("Sandai value (placeholder): 🪙 %d" % calf.price, 20, "gold"))
	stats.add_child(sv)
	row.add_child(stats)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	content.add_child(actions)
	var train := RevampUI.button("🌾 Train", false, 64)
	train.pressed.connect(func() -> void: nav("training", {"calf": calf}))
	actions.add_child(train)
	var arena := RevampUI.button("🏟 Enter Arena", true, 64)
	arena.pressed.connect(func() -> void: nav("arena_select", {"mode": "owner", "calf": calf}))
	actions.add_child(arena)
	var sell := RevampUI.button("🛖 Sell in Sandai", false, 64)
	sell.pressed.connect(func() -> void: nav("sandai", {"calf": calf, "tab": "sell"}))
	actions.add_child(sell)
	var home := RevampUI.button("🏠 Home", false, 64)
	home.pressed.connect(func() -> void: nav("home", {"calf": calf}))
	actions.add_child(home)

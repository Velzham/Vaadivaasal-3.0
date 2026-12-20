extends RevampScreen
## Home: bull hero placeholder + main routes.

func build_screen() -> void:
	var profile := RevampData.player_profile()
	var calf: Dictionary = params.get("calf", RevampData.calves(1)[0])
	content.add_child(RevampUI.header("வாடிவாசல்", "Pongal dawn · %s · Level %d · ★ %d · 🪙 %d" % [profile.name, profile.level, profile.stars, profile.coins], Callable()))
	var hero := RevampUI.card()
	var hv := VBoxContainer.new()
	var art := TextureRect.new()
	art.texture = KEY_ART
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.custom_minimum_size = Vector2(0, 64)
	art.clip_contents = true
	hv.add_child(art)
	hv.add_theme_constant_override("separation", 8)
	hv.add_child(RevampUI.label("🐂  %s" % calf.name, 40, "text", true))
	hv.add_child(RevampUI.label("%s · %s · Seed %d" % [calf.temperament, calf.coat, calf.seed], 22, "warm"))
	hv.add_child(RevampUI.label("Your bull at dawn — 3D preview arrives with pillar 2 (engine).", 18, "muted"))
	hero.add_child(hv)
	content.add_child(hero)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	content.add_child(grid)
	var routes := [
		["🐂 Play as Owner", "arena_select", {"mode": "owner", "calf": calf}, true],
		["🤲 Play as Catcher", "arena_select", {"mode": "catcher", "calf": calf}, true],
		["🌾 Training", "training", {"calf": calf}, false],
		["🏺 Sandai Market", "sandai", {"calf": calf}, false],
		["🐄 Choose Calf", "choose_calf", {}, false],
		["👤 Profile", "profile", {"calf": calf}, false],
		["⚙ Settings", "settings", {}, false],
	]
	for r in routes:
		var b := RevampUI.button(r[0], r[3], 52)
		var target: String = r[1]
		var p: Dictionary = r[2]
		b.pressed.connect(func() -> void: nav(target, p))
		grid.add_child(b)

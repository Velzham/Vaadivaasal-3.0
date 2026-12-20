extends RevampScreen
## Home hub (Vi concept, 21 Dec 2026): Veeran level/stars/XP/coins top,
## bull card left, bull+player hero centre in sunrise arena (key art),
## bottom menu Train / Arena / Sandai Market / Profile, daily quest card.
## Returning players land here from splash; no Choose Calf here (one-time
## first-login cutscene only).

const Journey = preload("res://revamp/data/journey_state.gd")

func _init() -> void:
	northstar = "03-home"
	use_key_art = true
	northstar_dim = 0.10

func build_screen() -> void:
	var profile := RevampData.player_profile()
	var calf: Dictionary = params.get("calf", {})
	if calf.is_empty():
		calf = Journey.chosen_calf()
	if calf.is_empty():
		calf = RevampData.calves(1)[0]
	content.add_theme_constant_override("separation", 12)
	content.add_child(_top_bar(profile))
	var middle := HBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 16)
	middle.add_child(_bull_card(calf))
	var hero_space := Control.new()
	hero_space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(hero_space)  # hero bull+player from key art shows centre
	content.add_child(middle)
	content.add_child(_bottom_bar(calf))

func _top_bar(profile: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var player := RevampUI.glass_card()
	player.custom_minimum_size = Vector2(420, 0)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 2)
	pv.add_child(RevampUI.label("👑 %s   LVL %d   %s" % [str(profile.name).to_upper(), profile.level, "★".repeat(maxi(int(profile.stars), 1))], 28, "crimson", true))
	pv.add_child(RevampUI.stat_bar("XP %d / %d" % [profile.xp, profile.xp_next], int(100.0 * float(profile.xp) / float(maxi(int(profile.xp_next), 1)))))
	player.add_child(pv)
	row.add_child(player)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var coins := RevampUI.glass_card()
	coins.add_child(RevampUI.label("🪙 %d    💎 %d" % [profile.coins, profile.gems], 26, "crimson", true))
	row.add_child(coins)
	var settings := RevampUI.button("⚙", false, 64)
	settings.custom_minimum_size = Vector2(72, 64)
	settings.size_flags_horizontal = Control.SIZE_SHRINK_END
	settings.pressed.connect(func() -> void: nav("settings"))
	row.add_child(settings)
	return row

func _bull_card(calf: Dictionary) -> PanelContainer:
	var card := RevampUI.glass_card()
	card.custom_minimum_size = Vector2(350, 0)
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	var name_l := RevampUI.label(str(calf.name).to_upper(), 40, "crimson", true)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_l)
	var chip_row := HBoxContainer.new()
	chip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	chip_row.add_child(RevampUI.chip("🔥 TEMPERAMENT: %s" % str(calf.temperament).to_upper(), "crimson"))
	v.add_child(chip_row)
	v.add_child(RevampUI.stat_bar("❤ Stamina", int(calf.stamina)))
	v.add_child(RevampUI.stat_bar("💨 Speed", int(calf.speed)))
	v.add_child(RevampUI.stat_bar("🐂 Strength", int(calf.strength)))
	var breed := RevampUI.label("%s · AGE %d · SEED %d" % [str(calf.get("breed", "Kangayam Bull")).to_upper(), int(calf.get("age", 3)), int(calf.seed)], 18, "muted", true)
	breed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(breed)
	var details := RevampUI.button("View Details  ›", false, 48)
	details.pressed.connect(func() -> void: nav("bull_profile", {"calf": calf}))
	v.add_child(details)
	card.add_child(v)
	return card

func _bottom_bar(calf: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var menu := [
		["🏋\nTRAIN\nLevel Up", "training", {"calf": calf}, true],
		["⚔\nARENA\nJallikattu Live", "arena_select", {"mode": "owner", "calf": calf}, false],
		["🏺\nSANDAI MARKET\nBuy & Sell", "sandai", {"calf": calf}, false],
		["👤\nPROFILE\nVeeran", "profile", {"calf": calf}, false],
	]
	for item in menu:
		var b := RevampUI.button(item[0], item[3], 84)
		b.custom_minimum_size = Vector2(190, 84)
		var target: String = item[1]
		var p: Dictionary = item[2]
		b.pressed.connect(func() -> void: nav(target, p))
		row.add_child(b)
	var quest := RevampData.daily_quest()
	var qcard := RevampUI.glass_card()
	qcard.custom_minimum_size = Vector2(260, 84)
	var qv := VBoxContainer.new()
	qv.add_theme_constant_override("separation", 4)
	qv.add_child(RevampUI.label("📜 DAILY QUEST", 20, "crimson", true))
	qv.add_child(RevampUI.label("%s  ·  🪙 x%d" % [quest.title, quest.reward], 19, "text"))
	qv.add_child(RevampUI.stat_bar("%d / %d" % [quest.progress, quest.goal], int(100.0 * float(quest.progress) / float(maxi(int(quest.goal), 1)))))
	qcard.add_child(qv)
	row.add_child(qcard)
	return row

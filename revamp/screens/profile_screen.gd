extends RevampScreen
## Player Profile (north star 08): Veeran level/stars/XP, skills, career,
## badges, bulls owned, achievements.

func _init() -> void:
	northstar = "08-player-profile"
	northstar_dim = 0.26

func build_screen() -> void:
	var p := RevampData.player_profile()
	var calf: Dictionary = params.get("calf", RevampData.calves(1)[0])
	content.add_child(RevampUI.header("👤 %s — Bull Tamer" % p.name, "%s · Level %d · ★ %d · Badges %d · 🪙 %d" % [p.village, p.level, p.stars, p.badges, p.coins], back))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var skills := RevampUI.glass_card()
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	sv.add_child(RevampUI.label("🏋 SKILLS", 26, "crimson", true))
	sv.add_child(RevampUI.stat_bar("✊ Grip Strength", int(p.grip)))
	sv.add_child(RevampUI.stat_bar("💨 Speed", int(p.dodge)))
	sv.add_child(RevampUI.stat_bar("🔥 Courage", int(p.stamina)))
	sv.add_child(RevampUI.stat_bar("⏱ Timing", int(p.reading)))
	sv.add_child(RevampUI.stat_bar("XP %d / %d" % [p.xp, p.xp_next], int(100.0 * float(p.xp) / float(maxi(int(p.xp_next), 1)))))
	skills.add_child(sv)
	row.add_child(skills)
	var career := RevampUI.glass_card()
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	cv.add_child(RevampUI.label("🏆 CAREER", 26, "crimson", true))
	cv.add_child(RevampUI.label("Catches 0 · Escapes 0\nTournaments 0 · Wins 0", 22, "text"))
	cv.add_child(RevampUI.label("🏅 Badges %d / 20" % int(p.badges), 22, "gold", true))
	cv.add_child(RevampUI.label("🐂 Bulls owned: %s (%s)" % [calf.name, calf.temperament], 22, "warm", true))
	cv.add_child(RevampUI.label("Achievements: First Catch · Bull Master · Legend of Madurai 🔒", 19, "muted"))
	career.add_child(cv)
	row.add_child(career)
	content.add_child(row)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	var train := RevampUI.nav_button("🏋 TRAIN", false, 64)
	train.pressed.connect(func() -> void: nav("training", {"calf": calf}))
	actions.add_child(train)
	var arena := RevampUI.nav_button("🐂 ENTER ARENA", true, 64)
	arena.pressed.connect(func() -> void: nav("arena_select", {"mode": "catcher", "calf": calf}))
	actions.add_child(arena)
	var settings := RevampUI.nav_button("⚙ SETTINGS", false, 64)
	settings.pressed.connect(func() -> void: nav("settings"))
	actions.add_child(settings)
	content.add_child(actions)

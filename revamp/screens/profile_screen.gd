extends RevampScreen
## Player Profile.

func build_screen() -> void:
	var p := RevampData.player_profile()
	var calf: Dictionary = params.get("calf", RevampData.calves(1)[0])
	content.add_child(RevampUI.header("👤 %s" % p.name, "%s · Level %d · ★ %d · Badges %d · 🪙 %d" % [p.village, p.level, p.stars, p.badges, p.coins], back))
	var card := RevampUI.card()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.add_child(RevampUI.stat_bar("Grip", p.grip))
	v.add_child(RevampUI.stat_bar("Dodge", p.dodge))
	v.add_child(RevampUI.stat_bar("Stamina", p.stamina))
	v.add_child(RevampUI.stat_bar("Reading the Bull", p.reading))
	v.add_child(RevampUI.label("Your bull: %s (%s)" % [calf.name, calf.temperament], 22, "warm"))
	card.add_child(v)
	content.add_child(card)

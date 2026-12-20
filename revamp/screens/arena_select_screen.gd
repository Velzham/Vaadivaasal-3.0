extends RevampScreen
## Arena Select: local ladder; launches existing arena scene.

func build_screen() -> void:
	var mode: String = params.get("mode", "owner")
	var calf: Dictionary = params.get("calf", RevampData.calves(1)[0])
	var mode_text := "Enter your bull" if mode == "owner" else "Play as catcher"
	content.add_child(RevampUI.header("Arena Select", "%s · %s · village → town → Alanganallur" % [mode_text, calf.name], back))
	var col := scroll_column()
	for arena in RevampData.arenas():
		var card := RevampUI.card()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		v.add_child(RevampUI.label("🏟 %s" % arena.name, 32, "text", true))
		v.add_child(RevampUI.label("%s · Reward 🪙 %d · Requires ★ %d" % [arena.place, arena.reward, arena.stars_required], 20, "muted"))
		var enter := RevampUI.button("🔒 Locked" if arena.locked else "Enter Arena", not arena.locked, 60)
		enter.disabled = arena.locked
		if not arena.locked:
			enter.pressed.connect(func() -> void: launch_arena.emit(mode))
		v.add_child(enter)
		card.add_child(v)
		col.add_child(card)

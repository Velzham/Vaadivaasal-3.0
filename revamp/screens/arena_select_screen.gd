extends RevampScreen
## Arena Select (north star 05): tournament ladder Village -> Town ->
## Madurai -> Alanganallur (locked), difficulty stars, entry fee, reward,
## bull count; mode toggle Play as Owner (crimson) / Catcher (cyan).

func _init() -> void:
	northstar = "05-arena-select"
	northstar_dim = 0.24

func build_screen() -> void:
	var mode: String = params.get("mode", "owner")
	var calf: Dictionary = params.get("calf", RevampData.calves(1)[0])
	content.add_child(RevampUI.header("Choose Your Arena", "Village → Town → Madurai → Alanganallur · %s" % calf.name, back))
	var toggle := HBoxContainer.new()
	toggle.add_theme_constant_override("separation", 0)
	var owner := RevampUI.nav_button("🐂  PLAY AS OWNER", mode == "owner", 64)
	owner.pressed.connect(func() -> void: nav("arena_select", {"mode": "owner", "calf": calf, "_replace": true}))
	toggle.add_child(owner)
	var catcher := RevampUI.nav_button("🏃  PLAY AS CATCHER", mode == "catcher", 64)
	catcher.pressed.connect(func() -> void: nav("arena_select", {"mode": "catcher", "calf": calf, "_replace": true}))
	toggle.add_child(catcher)
	content.add_child(toggle)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var ladder := [
		{"name": "1 · Village Arena", "diff": 2, "fee": 100, "reward": 500, "bulls": 5, "locked": false},
		{"name": "2 · Town Arena", "diff": 3, "fee": 250, "reward": 1200, "bulls": 12, "locked": false},
		{"name": "3 · Madurai Arena", "diff": 4, "fee": 500, "reward": 2500, "bulls": 25, "locked": true},
		{"name": "4 · Alanganallur", "diff": 5, "fee": 1000, "reward": 10000, "bulls": 50, "locked": true},
	]
	for arena in ladder:
		var card := RevampUI.glass_card()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		v.add_child(RevampUI.label("🏟 %s" % arena.name, 27, "crimson", true))
		v.add_child(RevampUI.label("Difficulty %s" % "★".repeat(int(arena.diff)), 20, "gold", true))
		v.add_child(RevampUI.label("Entry fee 🪙 %d\nReward 🪙 %d\n%d bulls" % [arena.fee, arena.reward, arena.bulls], 20, "text"))
		var enter := RevampUI.nav_button("🔒 Locked" if arena.locked else "Enter Arena  ▶", not arena.locked, 60)
		enter.disabled = arena.locked
		if not arena.locked:
			enter.pressed.connect(func() -> void: nav("gameplay", {"mode": mode, "calf": calf, "arena": arena.name}))
		v.add_child(enter)
		card.add_child(v)
		row.add_child(card)
	content.add_child(row)

extends RevampScreen
## Victory / Results (north star 11): stars, hold time, score, coins, XP,
## rewards. Arena returns here (never old home/pre-match).

func _init() -> void:
	northstar = "11-victory"
	northstar_dim = 0.14

func build_screen() -> void:
	var calf: Dictionary = params.get("calf", RevampData.calves(1)[0])
	content.add_child(RevampUI.gold_title("🏆 VICTORY", 64))
	var stars := RevampUI.label("★ ★ ★", 54, "gold", true)
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(stars)
	var expand := Control.new()
	expand.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(expand)
	var card := RevampUI.dark_panel(0.84)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.add_child(RevampUI.label("⏱ Hold time 00:47    🔥 Score 12,450    🪙 Coins +850    XP +1,200", 26, "on_accent", true))
	v.add_child(RevampUI.label("“My bull, trained by me, escaped everyone today.” — Veeran & %s, champions" % calf.name, 23, "gold", true))
	card.add_child(v)
	content.add_child(card)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	var next_arena := RevampUI.nav_button("➡ NEXT ARENA", true, 72)
	next_arena.pressed.connect(func() -> void: nav("arena_select", {"mode": "owner", "calf": calf, "_replace": true}))
	actions.add_child(next_arena)
	var train := RevampUI.nav_button("🏋 TRAIN", false, 72)
	train.pressed.connect(func() -> void: nav("training", {"calf": calf, "_replace": true}))
	actions.add_child(train)
	var home := RevampUI.nav_button("🏠 HOME", false, 72)
	home.pressed.connect(func() -> void: nav("home", {"calf": calf, "_replace": true}))
	actions.add_child(home)
	content.add_child(actions)

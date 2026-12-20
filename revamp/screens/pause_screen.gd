extends RevampScreen
## Pause (north star 12): blurred arena behind, match summary,
## Resume / Restart / Training / Settings / Quit to Home (revamp home).

func _init() -> void:
	northstar = "12-pause"
	northstar_dim = 0.10

func build_screen() -> void:
	var calf: Dictionary = params.get("calf", RevampData.calves(1)[0])
	var centre := CenterContainer.new()
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(centre)
	var panel := RevampUI.dark_panel(0.88)
	panel.custom_minimum_size = Vector2(560, 0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.add_child(RevampUI.gold_title("⏸ PAUSED", 48))
	v.add_child(RevampUI.label("⏱ 04:32 remaining · Bulls released 07 · Tamers held 03 · Score 1,250", 20, "ice", true))
	var resume := RevampUI.nav_button("▶  RESUME", true, 64)
	resume.pressed.connect(back)
	v.add_child(resume)
	var restart := RevampUI.nav_button("↻  RESTART", false, 58)
	restart.pressed.connect(func() -> void: nav("gameplay", {"calf": calf, "_replace": true}))
	v.add_child(restart)
	var training := RevampUI.nav_button("🐂  TRAINING", false, 58)
	training.pressed.connect(func() -> void: nav("training", {"calf": calf, "_replace": true}))
	v.add_child(training)
	var settings := RevampUI.nav_button("⚙  SETTINGS", false, 58)
	settings.pressed.connect(func() -> void: nav("settings"))
	v.add_child(settings)
	var home := RevampUI.nav_button("🏠  QUIT TO HOME", false, 58)
	home.pressed.connect(func() -> void: nav("home", {"calf": calf, "_replace": true}))
	v.add_child(home)
	panel.add_child(v)
	centre.add_child(panel)

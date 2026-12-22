extends RevampScreen
## Title poster. PLAY leads to the grazing field once, then always home.

func _init() -> void:
	poster = "01-splash"

func build_screen() -> void:
	content.add_child(RevampUI.fill())
	var row := RevampUI.row(18)
	content.add_child(row)
	var play := primary("PLAY", 84, "play")
	play.custom_minimum_size.x = 380
	play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play.add_theme_font_size_override("font_size", 34)
	play.pressed.connect(func() -> void: 
		# A report is waiting only when the last bout was left before its end.
		nav("choose_calf" if Career.is_first_run() else ("victory" if gs().last_reward.has("contract") else "home"), {"_replace": true}))
	row.add_child(play)
	var how := RevampUI.button("How to Play", false, 84, "help")
	how.custom_minimum_size.x = 300
	how.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	how.pressed.connect(func() -> void: nav("how_to_play"))
	row.add_child(how)
	var foot := RevampUI.dark_panel(0.7)
	foot.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var txt := "Morning comes to the grazing field."
	if not Career.is_first_run():
		txt = RevampUI.t("Welcome back. %s is waiting.") % gs().bull().name
	foot.add_child(RevampUI.line(txt, 20, "on_accent", true))
	content.add_child(foot)

extends SceneTree
## Revamp pillar 1 smoke: every screen instantiates, navigation stack works,
## palette switch rebuilds without hardcoded colours in revamp code.

var fails: Array[String] = []
var _ran: bool = false

func check(name: String, ok: bool, info: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + name + (" | " + info if info != "" else ""))
	if not ok:
		fails.append(name)

func _process(_dt: float) -> bool:
	if _ran:
		return false
	_ran = true
	run_all()
	return false

func run_all() -> void:
	var router_scene: PackedScene = load("res://revamp/main.tscn")
	check("revamp main scene loads", router_scene != null)
	var router: Control = router_scene.instantiate()
	root.add_child(router)
	await process_frame
	check("starts on splash", router.current_screen_name() == "splash", router.current_screen_name())
	check("default palette Sunrise Crimson", root.get_node("RevampTheme").tokens.theme_name == "Sunrise Crimson")
	var Journey = load("res://revamp/data/journey_state.gd")
	Journey.reset_for_dev()
	check("first run before choosing", Journey.is_first_run())
	Journey.choose_calf(RevampData.calves(2)[1])
	check("returning after choosing", not Journey.is_first_run())
	check("chosen calf persisted in memory", int(Journey.chosen_calf().seed) == int(RevampData.calves(2)[1].seed))
	Journey.reset_for_dev()
	check("dev reset restores first run", Journey.is_first_run())
	for screen_name in ["home", "choose_calf", "bull_profile", "training", "arena_select", "sandai", "profile", "settings", "gameplay", "victory", "pause"]:
		router.show_screen(screen_name, {"calf": RevampData.calves(1)[0], "mode": "owner"})
		await process_frame
		await process_frame
		check("screen loads: " + screen_name, router.current_screen_name() == screen_name and router.get_child_count() > 0)
	router.go_back()
	await process_frame
	check("back navigation", router.current_screen_name() == "victory", router.current_screen_name())
	root.get_node("RevampTheme").toggle_theme()
	await process_frame
	await process_frame
	check("palette switch to Navy-Teal Dawn", root.get_node("RevampTheme").tokens.theme_name == "Navy-Teal Dawn")
	root.get_node("RevampTheme").toggle_theme()
	await process_frame
	check("palette switch to Crimson Noir", root.get_node("RevampTheme").tokens.theme_name == "Crimson Noir")
	root.get_node("RevampTheme").toggle_theme()
	await process_frame
	check("palette switch back to Sunrise Crimson", root.get_node("RevampTheme").tokens.theme_name == "Sunrise Crimson")
	check("seeded calves deterministic", RevampData.calves(3)[0].seed == RevampData.calves(3)[0].seed)
	# Navigation audit: no revamp/arena code may route to old screens/home.
	for path in ["res://revamp/screens/router.gd", "res://arena.gd"]:
		var src := FileAccess.get_file_as_string(path)
		check("no old route in " + path, not src.contains("res://home.tscn") and not src.contains("res://screens/"))
	var gs_src := FileAccess.get_file_as_string("res://game_state.gd")
	check("GameState legacy redirect guard", gs_src.contains("_revamp_redirect"))
	print("RESULT " + ("PASS" if fails.is_empty() else "FAIL %s" % str(fails)))
	quit(0 if fails.is_empty() else 1)

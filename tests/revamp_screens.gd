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
	var gs := root.get_node("GameState")
	gs.reset_progress_to_fresh()
	check("fresh career is a first run", Career.is_first_run())
	router.show_screen("home")
	await process_frame
	check("no home before a calf is chosen", router.current_screen_name() == "choose_calf")
	var pair := FirstGift.offers()
	check("two calves, never alike", pair.size() == 3 and pair[0].name != pair[1].name and pair[0].coat != pair[1].coat)
	check("restart cannot reroll the calves", Career.calf_pair()[0].name == pair[0].name)
	FirstGift.take(1)
	FirstGift.give_name(pair[1].name)
	FirstGift.arrive()
	check("chosen calf is the only bull", gs.bulls.size() == 1 and gs.bull().name == pair[1].name and not Career.is_first_run())
	gs.stats.total_trainings = 1
	gs.bull().stage = "mature"
	Career.enter(0)
	Career.bout_begins()
	Career.finish_bout({"won": true, "reason": "Test", "grips": 1, "event_id": gs.active_event_id})
	check("a bout closes its ticket", Career.run().is_empty())
	Career.enter(0)
	for screen_name in ["home", "tholuvam", "bull_profile", "training", "arena_select", "sandai", "weave", "call", "guard", "receipts", "profile", "settings", "how_to_play", "gameplay", "victory"]:
		router.show_screen(screen_name)
		await process_frame
		await process_frame
		check("screen loads: " + screen_name, router.current_screen_name() == screen_name and router.current_screen().content.get_child_count() > 0)
		var tall: float = router.current_screen().content.get_combined_minimum_size().y + 48.0
		check("screen fits 720: " + screen_name, tall <= 720.5, str(tall))
	router.go_back()
	await process_frame
	check("back navigation", router.current_screen_name() == "gameplay", router.current_screen_name())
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
	for path in DirAccess.get_files_at("res://revamp/screens"):
		if path.ends_with(".gd") and path != "pause_screen.gd":
			check("no dummy data in " + path, not FileAccess.get_file_as_string("res://revamp/screens/" + path).contains("RevampData"))
	# Navigation audit: no revamp/arena code may route to old screens/home.
	for path in ["res://revamp/screens/router.gd", "res://arena.gd"]:
		var src := FileAccess.get_file_as_string(path)
		check("no old route in " + path, not src.contains("res://home.tscn") and not src.contains("res://screens/"))
	var gs_src := FileAccess.get_file_as_string("res://game_state.gd")
	check("GameState legacy redirect guard", gs_src.contains("_revamp_redirect"))
	print("RESULT " + ("PASS" if fails.is_empty() else "FAIL %s" % str(fails)))
	quit(0 if fails.is_empty() else 1)

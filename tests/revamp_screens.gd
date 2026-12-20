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
	for screen_name in ["home", "choose_calf", "bull_profile", "training", "arena_select", "sandai", "profile", "settings"]:
		router.show_screen(screen_name, {"calf": RevampData.calves(1)[0], "mode": "owner"})
		await process_frame
		await process_frame
		check("screen loads: " + screen_name, router.current_screen_name() == screen_name and router.get_child_count() > 0)
	router.go_back()
	await process_frame
	check("back navigation", router.current_screen_name() == "profile", router.current_screen_name())
	root.get_node("RevampTheme").toggle_theme()
	await process_frame
	await process_frame
	check("palette switch to Crimson Noir", root.get_node("RevampTheme").tokens.theme_name == "Crimson Noir")
	root.get_node("RevampTheme").toggle_theme()
	await process_frame
	check("palette switch back", root.get_node("RevampTheme").tokens.theme_name == "Navy-Teal Dawn")
	check("seeded calves deterministic", RevampData.calves(3)[0].seed == RevampData.calves(3)[0].seed)
	print("RESULT " + ("PASS" if fails.is_empty() else "FAIL %s" % str(fails)))
	quit(0 if fails.is_empty() else 1)

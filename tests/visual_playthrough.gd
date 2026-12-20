extends SceneTree
## Graphical playthrough & screenshot verifier for all major screens on macOS.
## Run WITHOUT --headless using isolated VV_SAVE_PATH and VV_CAPTURE_DIR!

var gs: Node
var out_dir: String = ""
var current: Node = null
var failures: int = 0

func _initialize():
	out_dir = OS.get_environment("VV_CAPTURE_DIR")
	if out_dir == "":
		out_dir = "/Volumes/ViKiSSD/Production/captures/vv-scaffolding-manual"
	DirAccess.make_dir_recursive_absolute(out_dir)

var _started := false
func _process(_dt: float) -> bool:
	if _started:
		return false
	_started = true
	_run.call_deferred()
	return false

func _wait_frames(n: int = 8):
	for i in n:
		await process_frame

func _snap(filename: String):
	await _wait_frames(10)
	var img := root.get_texture().get_image()
	if img:
		var path := out_dir.path_join(filename)
		img.save_png(path)
		print("SAVED ", path)

func _open_screen(scene_path: String) -> Node:
	if current != null and is_instance_valid(current):
		current.queue_free()
		await _wait_frames(3)
	var packed := load(scene_path) as PackedScene
	if packed == null:
		failures += 1
		push_error("visual_playthrough: missing scene " + scene_path)
		return null
	current = packed.instantiate()
	root.add_child(current)
	await _wait_frames(8)
	return current

func _run():
	gs = root.get_node("GameState")
	gs.apply_settings()

	# 1. Splash intro & menu
	var sp = await _open_screen("res://screens/splash.tscn")
	sp._intro_done = false
	sp._intro_timer = 0.0
	sp._intro_layer.visible = true
	sp._menu_layer.visible = false
	await _snap("01_splash_intro.png")
	sp._finish_intro()
	await _snap("02_splash_menu.png")

	# 2. Onboarding steps (name -> bull -> gameplay)
	var ob = await _open_screen("res://screens/onboarding.tscn")
	ob.player_name = "Kavin"
	ob.village_name = "Alanganallur"
	ob.rebuild()
	await _snap("03_onboarding_name.png")
	ob.step = 2
	ob.rebuild()
	await _snap("04_onboarding_bull.png")
	ob.step = 5
	ob._practice_tested["move"] = true
	ob._practice_tested["grab"] = true
	ob.rebuild()
	await _snap("05_onboarding_gameplay.png")

	# Complete onboarding and buy one extra bull + care + train so screens are rich
	gs.start_new_career_from_onboarding("Kavin", "Alanganallur", "karuppan", "Karuppan", true)
	gs.coins = 1200

	# 3. Home
	await _open_screen("res://home.tscn")
	await _snap("06_home.png")

	# 4. Tholuvam (after a care action so feedback shows)
	var th = await _open_screen("res://tholuvam.tscn")
	gs.perform_care("groom", gs.selected)
	th._last_action_msg = "Groom: +8 Health, +12 Mood, +2 Bond"
	th.rebuild()
	await _snap("07_tholuvam.png")

	# 5. Sandhai (buy a second bull first, then view market with compare)
	gs.buy_market_bull(0)
	var sd = await _open_screen("res://sandhai.tscn")
	sd.compare_on = true
	sd.rebuild()
	await _snap("11_sandhai.png")

	# 6. My Bulls (now 2 bulls, enable compare)
	var mb = await _open_screen("res://select.tscn")
	mb.compare_mode = true
	mb.compare_bull_id = gs.bulls[1].id
	mb.rebuild()
	await _snap("08_my_bulls.png")

	# 7. Training & Training Activity
	var trn = await _open_screen("res://training.tscn")
	await _snap("09_training.png")
	trn._start_drill(gs.config.training_drills[0], gs.bull())
	await _snap("10_training_activity.png")

	# 8. Festivals & Championships
	await _open_screen("res://screens/festivals.tscn")
	await _snap("12_festivals.png")
	await _open_screen("res://screens/championships.tscn")
	await _snap("13_championships.png")

	# 9. Pre-Match
	await _open_screen("res://screens/pre_match.tscn")
	await _snap("14_pre_match.png")

	# 10. Arena live + Pause Menu + Match Result
	var ar = await _open_screen("res://arena.tscn")
	ar.ready_to_start = false
	for i in 90:
		await physics_frame
	await _snap("15_arena.png")
	ar._toggle_pause()
	await _snap("16_arena_pause.png")
	ar._toggle_pause()
	ar.grips = 1
	ar.best_events = 6
	ar.best_hold = 9.4
	ar.moves_survived_total = 6
	ar.horn_counters_hit = 1
	ar.dodges_performed = 2
	ar.passes = 2
	ar.match_time = 16.8
	ar.score = 1
	ar.outcome = "won"
	ar.show_result()
	await _snap("17_match_result.png")

	# 11. Profile & Achievements (now populated with real match + unlocks!)
	await _open_screen("res://screens/profile.tscn")
	await _snap("18_profile.png")
	await _open_screen("res://screens/achievements.tscn")
	await _snap("19_achievements.png")

	# 12. Settings (EN & TA) & How to Play
	await _open_screen("res://screens/settings.tscn")
	await _snap("20_settings_en.png")
	await _open_screen("res://screens/how_to_play.tscn")
	await _snap("22_how_to_play.png")

	gs.update_setting("language", "ta")
	await _open_screen("res://screens/settings.tscn")
	await _snap("21_settings_ta.png")
	await _open_screen("res://home.tscn")
	await _snap("23_home_tamil.png")

	# Restore English default in temp save
	gs.update_setting("language", "en")
	if current != null and is_instance_valid(current):
		current.queue_free()
		current = null
	await _wait_frames(8)
	print("VISUAL PLAYTHROUGH COMPLETE failures=", failures)
	quit(0 if failures == 0 else 1)

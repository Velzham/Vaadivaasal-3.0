extends SceneTree
## Capture every revamp screen (run windowed). VV_OUT sets the folder. PART=field or PART=menus takes one half, so both can run together.
## Use VV_NO_SAVE=1 and a VV_SAVE_PATH that does not exist, so the real save is not read.

var _ran: bool = false
var out := OS.get_environment("VV_OUT") if OS.get_environment("VV_OUT") != "" else "/tmp/vv-screens"
var router: Control

func _process(_dt: float) -> bool:
	if not _ran:
		_ran = true
		run_all()
	return false

func snap(id: String, frames: int = 24) -> void:
	for i in frames:
		await process_frame
	RenderingServer.force_draw(false)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, id])
	# Anything taller than the window is a layout defect.
	var c: Control = router.current_screen().content
	var h := c.get_combined_minimum_size().y + 48.0
	print("CAPTURED ", id, " as ", router.current_screen_name(), " content_height ", h, " OVERFLOW" if h > 720.5 else "")

func run_all() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var gs := root.get_node("GameState")
	router = load("res://revamp/main.tscn").instantiate()
	root.add_child(router)
	if OS.get_environment("PART") != "menus":
		await field()
	else:
		FirstGift.take(2)
	FirstGift.arrive()
	if OS.get_environment("PART") == "field":
		quit(0)
		return
	router.show_screen("home")
	await snap("03_home")
	router.show_screen("training")
	await snap("04_training")
	gs.last_train_feedback = Career.finish_drill("hump", 2.0)
	router.show_screen("training")
	await snap("04_training_result")
	router.show_screen("weave")
	await snap("04_weave", 330)
	router.show_screen("arena_select")
	await snap("05_arena")
	gs.stats.total_trainings = 1
	Career.enter(0)
	router.show_screen("gameplay")
	await snap("06_prebout")
	Career.finish_bout({"won": true, "reason": "Bull held through all 6 moves.", "grips": 1, "best_hold_secs": 11.2, "best_events": 6, "hold_events_target": 6, "moves_survived_total": 6, "duration": 47.0, "event_id": gs.active_event_id})
	router.show_screen("victory")
	await snap("07_victory")
	for t in ["buy", "food", "sell", "gear", "book"]:
		router.show_screen("sandai", {"tab": t})
		await snap("08_sandai_" + t)
	for n in ["tholuvam", "bull_profile", "profile", "settings", "how_to_play"]:
		router.show_screen(n)
		await snap("09_" + n)
	quit(0)

func field() -> void:
	await snap("01_splash")
	router.show_screen("choose_calf")
	await snap("02_calf", 60)
	await snap("02_calf_b", 200)
	router.current_screen().touch(1)
	await snap("02_calf_c", 100)
	router.current_screen()._named()
	router.current_screen()._field.walking = true
	router.current_screen()._held = true
	await snap("02_calf_d", 160)

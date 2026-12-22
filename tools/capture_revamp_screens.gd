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
	paused = true   # a covered window can draw late. A lesson must not run on meanwhile
	RenderingServer.force_draw(false)
	await RenderingServer.frame_post_draw
	paused = false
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
	router.show_screen("call")
	await snap("04_call", 260)
	router.show_screen("guard")
	await snap("04_guard", 300)
	for id in ["rope_red", "horn_sky"]:
		gs.career.gear[id] = 1
		Career.toggle_gear(id)
	router.show_screen("home")
	await snap("10_ornaments_a")
	for id in ["rope_gold", "horn_gold"]:
		gs.career.gear[id] = 1
		Career.toggle_gear(id)
	router.show_screen("home")
	await snap("10_ornaments_b")
	router.show_screen("arena_select")
	await snap("05_arena")
	gs.stats.total_trainings = 1
	Career.enter(0)
	router.show_screen("gameplay")
	await snap("06_prebout")
	Registry.register(int(gs.bull().id), 0)
	var win := {"winner": "veeran", "reason": "grip_metres", "grip_seconds": 11.2, "grip_metres": 15.0, "jumps_survived": 1, "failed_counters": 0}
	Career.bout_begins()
	Career.finish_bout(win)
	router.show_screen("victory")
	await snap("07_victory")
	for k in 2:
		Career.enter(0)
		Career.bout_begins()
		Career.finish_bout(win)
	gs.bull().fatigue = 0
	Registry.register(int(gs.bull().id), 0)
	router.show_screen("receipts")
	await snap("07_receipts")
	for m in ["veeran", "bull", "cup"]:
		router.show_screen("arena_select", {"mode": m})
		await snap("05_arena_" + m)
	gs.coins = maxi(gs.coins, 500)
	Tournament.join(0)
	router.show_screen("arena_select")
	await snap("05_cup_running")
	Career.enter(0)
	Career.bout_begins()
	Career.finish_bout({"winner": "bull", "reason": "failed_counters", "grip_seconds": 3.4, "grip_metres": 2.1, "jumps_survived": 0, "failed_counters": 3})
	router.show_screen("victory")
	await snap("07_loss")
	router.show_screen("arena_select", {"mode": "cup", "table": true})
	await snap("05_cup_table")
	# The fullest report: champion, a registered bull and badges.
	Tournament.join(0)
	gs.bull().fatigue = 0
	Registry.register(int(gs.bull().id), 0)
	for k in 3:
		Career.enter(0)
		Career.bout_begins()
		Career.finish_bout(win)
	router.show_screen("victory")
	await snap("07_champion")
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

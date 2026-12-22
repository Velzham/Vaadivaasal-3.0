extends SceneTree
## Slice A acceptance (GAMEPLAY_SPEC 13, tests 1-6) on a throwaway save. No arena bout here: see full_loop.gd.

var fails: Array[String] = []
var ran := false
var gs: Node
var path := OS.get_environment("VV_SAVE_PATH")

func check(n: String, ok: bool, info: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + n + (" | " + info if info != "" else ""))
	if not ok:
		fails.append(n)

func _process(_dt: float) -> bool:
	if not ran:
		ran = true
		run_all()
	return false

func wait(n: int = 4) -> void:
	for i in n:
		await process_frame

func router() -> Control:
	return current_scene

## Reads the save again from disk, as a relaunch does, and opens the first screen.
func relaunch() -> void:
	gs.load_game()
	change_scene_to_file("res://revamp/main.tscn")
	await wait(6)

func press(text: String) -> bool:
	for b in router().current_screen().find_children("*", "Button", true, false):
		if b.text.begins_with(text) and not b.disabled and b.is_visible_in_tree():
			b.pressed.emit()
			await wait()
			return true
	check("button " + text, false, router().current_screen_name())
	return false

func route(pick: int, kind: String) -> void:
	gs.reset_progress_to_fresh()
	await relaunch()
	await press("PLAY")
	var s: Control = router().current_screen()
	check(kind + ": the first morning opens", router().current_screen_name() == "choose_calf")
	check(kind + ": no button or label before the touch", s.content.find_children("*", "Button", true, false).is_empty() and s.content.find_children("*", "Label", true, false).is_empty())
	await wait(20)
	var n: Node3D = s._field.animals[pick].node
	var at: Vector2 = s._field.camera.unproject_position(n.position + Vector3(0, 0.95 * n.scale.y, 0))
	check(kind + ": can be touched on screen", Rect2(0, 0, 1280, 720).has_point(at) and s._field.touched(at) == pick, str(at))
	s.touch(pick)
	await wait()
	check(kind + ": is the gift", FirstGift.state().kind == kind and gs.bulls.size() == 1)
	s.touch(0)
	s.touch(1)
	check(kind + ": a second touch gives nothing", gs.bulls.size() == 1 and FirstGift.take(1).is_empty())
	await relaunch()
	await press("PLAY")
	s = router().current_screen()
	check(kind + ": relaunch continues at the name", FirstGift.stage() == "name" and s._name != null)
	s._name.text = "x"
	s._named()
	check(kind + ": a bad name is refused", FirstGift.stage() == "name")
	s._name.text = "Kaari"
	s._named()
	await wait()
	check(kind + ": named", gs.bull().name == "Kaari" and FirstGift.stage() == "lead")
	s._held = true
	s._field.walking = true
	for i in 2400:
		await process_frame
		if router().current_screen_name() == "home":
			break
	check(kind + ": led home", router().current_screen_name() == "home" and FirstGift.stage() == "home")
	await relaunch()
	await press("PLAY")
	check(kind + ": relaunch skips the morning", router().current_screen_name() == "home" and gs.bulls.size() == 1 and FirstGift.take(0).is_empty())

func run_all() -> void:
	gs = root.get_node("GameState")
	if path == "" or OS.get_environment("VV_NO_SAVE") == "1":
		check("test save in use", false)
		return done()
	await route(0, "calf")
	await route(2, "bull")
	for p in [["தொழுவம்", "tholuvam"], ["பயிற்சிக்களம்", "training"], ["சந்தை", "sandai"], ["வாடிவாசல்", "arena_select"]]:
		await press(p[0])
		check("home opens " + p[1], router().current_screen_name() == p[1])
		router().go_back()
		await wait()
	# Sandhai
	gs.coins = 5000
	var l: Dictionary = gs.market[0]
	var cost: int = gs.price(l)
	check("buy works", gs.buy_listing(int(l.id)).ok and gs.bulls.size() == 2 and gs.coins <= 5000 - cost + 200)
	var c: int = gs.coins
	check("the same listing cannot be bought twice", not gs.buy_listing(int(l.id)).ok and gs.coins == c and gs.bulls.size() == 2)
	check("an unknown listing is refused", not gs.buy_listing(-5).ok)
	gs.coins = 1
	check("no coins, no bull", not gs.buy_listing(int(gs.market[0].id)).ok and gs.coins == 1)
	var id := int(gs.bulls[1].id)
	check("sell works once", gs.sell_bull(id).ok and not gs.sell_bull(id).ok and gs.bulls.size() == 1)
	check("the last animal stays", not gs.sell_bull(int(gs.bulls[0].id)).ok)
	gs.market.clear()
	gs.save()
	gs.load_game()
	check("an emptied market stays empty after a relaunch", gs.market.is_empty())
	# Rewards
	gs.stats.total_trainings = 1
	for won in [true, false]:
		gs.career.run = {}
		Career.enter(0)
		var run_before: Dictionary = Career.run().duplicate()
		c = gs.coins
		var rounds: int = gs.rounds
		var m := {"won": won, "reason": "Test", "grips": 1, "best_hold_secs": 4.0, "event_id": gs.active_event_id}
		Career.bout_begins()
		var rw := Career.finish_bout(m)
		check("result pays, won=%s" % won, gs.coins > c and gs.rounds == rounds + 1)
		check("contract keeps gaps open", rw.contract.winner == ("veeran" if won else "bull") and rw.contract.grip_metres == null and MatchContract.shown(rw.contract, "grip_metres") == "Not recorded")
		c = gs.coins
		gs.load_game()
		check("coins survive the relaunch", gs.coins == c)
		gs.career.run = run_before   # the same bout again
		gs.match_reward_claimed = false
		Career.bout_begins()
		Career.finish_bout(m)
		check("the same bout never pays twice", gs.coins == c and gs.rounds == rounds + 1)
	done()

func done() -> void:
	print("RESULT " + ("PASS" if fails.is_empty() else "FAIL %s" % str(fails)))
	quit(0 if fails.is_empty() else 1)

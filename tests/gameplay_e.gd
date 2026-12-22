extends SceneTree
## Slice E: the two new lessons can be passed and failed, ornaments persist and change nothing else. Throwaway save.

var fails: Array[String] = []
var ran := false
var gs: Node

func check(n: String, ok: bool, info: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + n + (" | " + info if info != "" else ""))
	if not ok:
		fails.append(n)

func _process(_dt: float) -> bool:
	if not ran:
		ran = true
		run_all()
	return false

func open(id: String) -> Control:
	gs.bull().fatigue = 0
	current_scene.show_screen(id)
	await process_frame
	var s: Control = current_scene.current_screen()
	s.set_process(false)
	s._count = 0.0
	return s

## The game's own rule for a pass.
func passed(s: Control) -> bool:
	var n: int = s._done if s.lesson == "call" else s._good
	return n / float(Career.drill(s.lesson).goal) >= gs.config.lesson_pass

func run_all() -> void:
	gs = root.get_node("GameState")
	if OS.get_environment("VV_SAVE_PATH") == "" or OS.get_environment("VV_NO_SAVE") == "1":
		check("test save in use", false)
		return done()
	gs.reset_progress_to_fresh()
	FirstGift.take(2)
	FirstGift.give_name("Kaari")
	FirstGift.arrive()
	change_scene_to_file("res://revamp/main.tscn")
	for i in 6:
		await process_frame
	for good in [true, false]:
		var s := await open("call")
		for i in 60 * 60:
			if s._over:
				break
			if good and s._mind < 0.4 and s._cool <= 0.0:
				s.call_him()
			var to: Vector3 = s._ring.position - s.stage.veeran.position
			var gap: float = s.stage.bull.position.distance_to(s.stage.veeran.position)
			s.walk(1.0 / 60.0, to if to.length() > 0.3 and (gap < 4.0 or not good) else Vector3.ZERO)
		check("Call and Follow, %s" % ("with calls" if good else "never calls"), passed(s) == good, "%d of 5 in %.0f s" % [s._done, s._time])
		await process_frame
	for good in [true, false]:
		var s := await open("guard")
		s._rng.seed = 7
		for i in 60 * 90:
			if s._over:
				break
			var off := wrapf(s._ang - s._yaw, -PI, PI)
			s.turn(1.0 / 60.0, clampf(-off * 4.0, -1.0, 1.0) if good else 0.0)
		check("Guard the Hump, %s" % ("watching" if good else "standing still"), passed(s) == good, "%d of 6" % s._good)
		await process_frame
	# Ornaments
	gs.coins = 2000
	var before: Array = Animal.ATTRS.map(func(k: String) -> int: return int(gs.bull().get(k)))
	var value: int = gs.price(gs.bull())
	for id in ["rope_red", "rope_gold", "horncaps", "horn_sky"]:
		check("bought " + id, Career.buy_gear(id).ok)
	check("one item in each slot", Career.worn("rope_gold") and not Career.worn("rope_red") and Career.worn("horn_sky") and not Career.worn("horncaps"), str(gs.bull().worn))
	check("ornaments change no value", before == Animal.ATTRS.map(func(k: String) -> int: return int(gs.bull().get(k))) and gs.price(gs.bull()) == value)
	current_scene.show_screen("bull_profile")
	await process_frame
	check("rope and paint are on the bull", current_scene._stage.bull.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.has_meta("vv_rope") or n.has_meta("vv_paint")).size() == 3)
	gs.load_game()
	check("ornaments persist", Career.worn("rope_gold") and Career.worn("horn_sky"))
	done()

func done() -> void:
	print("RESULT " + ("PASS" if fails.is_empty() else "FAIL %s" % str(fails)))
	quit(0 if fails.is_empty() else 1)

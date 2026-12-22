extends SceneTree
## Slice C acceptance (GAMEPLAY_SPEC 13, tests 9-11) on a throwaway save.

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

func start(pick: int) -> void:
	gs.reset_progress_to_fresh()
	FirstGift.take(pick)
	FirstGift.give_name("Kaari")
	FirstGift.arrive()

func bout(i: int, won: bool) -> Dictionary:
	Career.enter(i)
	Career.bout_begins()
	return Career.finish_bout({"won": won, "reason": "Test", "grips": 1, "best_hold_secs": 5.0, "event_id": gs.active_event_id})

func run_all() -> void:
	gs = root.get_node("GameState")
	if OS.get_environment("VV_SAVE_PATH") == "" or OS.get_environment("VV_NO_SAVE") == "1":
		check("test save in use", false)
		return done()
	start(0)
	check("Local asks for a lesson and a grown animal", not Arenas.is_open(0) and not Career.enter(0).ok)
	Career.finish_drill("sprint", 15.0)
	check("a calf keeps Local closed", not Arenas.is_open(0))
	start(2)
	var r := Career.finish_drill("sprint", 15.0)
	check("a grown bull and one lesson open Local", Arenas.is_open(0) and r.opened == ["Local"])
	# Hidden and fixed
	Career.enter(0)
	var opp := str(Career.run().opp)
	var real := Opponents.bull(opp)
	check("the arena gets no name", gs.match_bull.name != real.name and gs.match_bull.iyal == real.iyal)
	gs.load_game()
	Career.enter(0)
	check("relaunch keeps the bull", str(Career.run().opp) == opp)
	gs.career.run = {}
	gs.save()
	gs.load_game()
	Career.enter(0)
	check("a lost ticket cannot reroll", str(Career.run().opp) == opp)
	Career.begin_drill("hump")
	Career.finish_drill("hump", 3.0)
	check("practice does not move the queue or the record", Opponents.next_id("local") == opp and gs.career.rec.at.is_empty() and gs.rounds == 0)
	# Queue
	var last := ""
	var repeat := false
	var seen := {}
	for k in 40:
		var id := Opponents.next_id("local")
		repeat = repeat or id == last
		seen[id] = true
		last = id
		Opponents.advance("local")
	check("every bull comes, none twice in a row", not repeat and seen.size() == Opponents.pool("local").size())
	# Qualification only through results
	start(2)
	Career.finish_drill("sprint", 15.0)
	gs.xp = 99999
	gs.reputation = 9999
	gs.coins = 999999
	check("level, fame and coins open nothing", not Arenas.is_open(1) and not Career.enter(1).ok)
	for k in 4:
		bout(0, true)
	check("four wins are not enough", not Arenas.is_open(1))
	var rw := bout(0, true)
	check("results open Palamedu", Arenas.is_open(1) and rw.opened == ["Palamedu"])
	check("Alanganallur stays closed", not Arenas.is_open(2))
	for k in 12:
		bout(1, k % 3 == 0)
	check("weak form does not open Alanganallur", not Arenas.is_open(2))
	var told := 0
	for k in 3:
		rw = bout(1, true)
		told += rw.opened.count("Alanganallur")
	check("good form does, and is told once", Arenas.is_open(2) and told == 1)
	for k in 5:
		bout(1, false)
	gs.load_game()
	check("an open arena stays open", Arenas.is_open(2))
	check("old rivals are remembered", rw.met.n > 1 and gs.career.met[str(gs.career_history[0].opp)].n > 1)
	# Report
	rw = bout(0, false)
	check("the report names the bull and keeps gaps", rw.foe.name != "" and MatchContract.shown(rw.contract, "grip_metres") == "Not recorded" and MatchContract.shown(rw.contract, "grip_seconds") == "5.0 s")
	# Lessons are limited
	start(2)
	var x0: int = gs.xp
	var rep0: int = gs.reputation
	var steps: Array = []
	for k in 3:
		var s0: float = gs.bull().up.mature.get("agility", 0.0)
		Career.finish_drill("weave", 16.0)
		steps.append(float(gs.bull().up.mature.agility) - s0)
	check("the same lesson teaches less on one day", steps[0] > steps[1] and steps[1] > steps[2], str(steps))
	check("training gives no level or reputation", gs.xp == x0 and gs.reputation == rep0)
	for k in 300:
		Career.finish_drill("weave", 16.0)
		gs.next_day()
	check("training has a limit", Animal.learned(gs.bull(), "agility") <= 0.601)
	check("a failed lesson is a failure", not Career.finish_drill("weave", 5.0).passed)
	await weave()
	done()

## Drives the real Pole Weave screen: once with a good hand, once without steering.
func weave() -> void:
	change_scene_to_file("res://revamp/main.tscn")
	for i in 6:
		await process_frame
	for good in [true, false]:
		gs.bull().fatigue = 0
		current_scene.show_screen("weave")
		await process_frame
		var s: Control = current_scene.current_screen()
		s._count = 0.0
		s.set_process(false)
		for i in 60 * 45:
			if s._over:
				break
			var g: Dictionary = s._gates[s._next]
			var to: Vector3 = g.at + g.along * 0.4 - s.stage.bull.position
			var off := wrapf(atan2(to.x, to.z) - s._yaw, -PI, PI)
			s.run(1.0 / 60.0, clampf(-off * 4.0, -1.0, 1.0) if good else 0.0)
		var out: Dictionary = gs.career.best
		var passed: int = s._passed
		await process_frame
		if good:
			check("Pole Weave can be passed", float(out.get("weave", 0)) >= 10, "%s of 16" % out.get("weave", 0))
		else:
			check("no steering fails Pole Weave", passed < 10, "%d of 16" % passed)
		await process_frame

func done() -> void:
	print("RESULT " + ("PASS" if fails.is_empty() else "FAIL %s" % str(fails)))
	quit(0 if fails.is_empty() else 1)

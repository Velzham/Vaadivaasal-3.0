extends SceneTree
## Slice D acceptance (GAMEPLAY_SPEC 13, tests 12-13) on a throwaway save.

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

func start() -> void:
	gs.reset_progress_to_fresh()
	FirstGift.take(2)
	FirstGift.give_name("Kaari")
	FirstGift.arrive()

func bout(i: int, won: bool) -> Dictionary:
	var r := Career.enter(i)
	if not r.ok:
		return r
	Career.bout_begins()
	return Career.finish_bout({"winner": "veeran" if won else "bull", "reason": "jumps" if won else "left_zone", "grip_seconds": 6.0, "grip_metres": 5.0, "jumps_survived": 3 if won else 0, "failed_counters": 0})

func share(s: int, i: int) -> float:
	var held := 0
	for k in 400:
		held += int(Registry.simulate({"s": [s, s, s, s, s, s], "fatigue": 0}, i, k * 7919 + 3).winner == "veeran")
	return 1.0 - held / 400.0

func run_all() -> void:
	gs = root.get_node("GameState")
	if OS.get_environment("VV_SAVE_PATH") == "" or OS.get_environment("VV_NO_SAVE") == "1":
		check("test save in use", false)
		return done()
	start()
	var id := int(gs.bull().id)
	check("a bull without a lesson cannot register", not Registry.register(id, 0).ok)
	Career.finish_drill("sprint", 15.0)
	gs.bull().fatigue = 0
	var r := Registry.register(id, 0)
	check("registration gives a full receipt", r.ok and ["no", "bull", "breed", "owner", "arena", "day", "status"].all(func(k: String) -> bool: return str(r.reg.get(k, "")) != ""), str(r.get("reg", {}).get("no")))
	check("one arena at a time", not Registry.register(id, 0).ok)
	check("Palamedu is closed to a new bull", not Arenas.is_open(1, gs.bull()))
	check("a registered bull cannot be sold", not gs.sell_bull(id).ok)
	# Frozen
	var frozen := JSON.stringify(gs.career.regs[0].frozen)
	var want := Registry.simulate(gs.career.regs[0].frozen, 0, int(gs.career.regs[0].seed))
	for k in 6:
		Career.finish_drill("sprint", 15.0)
		gs.bull().fatigue = 0
		gs.next_day()
	gs.save()
	gs.load_game()
	check("the receipt survives a relaunch", gs.career.regs.size() == 1 and gs.career.regs[0].status == "registered")
	check("later training does not change it", str(gs.career.regs[0].frozen.s.map(func(v) -> int: return int(v))) == str(JSON.parse_string(frozen).s.map(func(v) -> int: return int(v))))
	check("no result before Veeran's bout", gs.career.regs[0].result.is_empty())
	var xp0: int = int(gs.bull().bull_xp)
	var mine: int = gs.career.rec.at.get("local", {}).get("m", 0)
	var rw := bout(0, true)
	var out: Dictionary = gs.career.regs[0]
	check("the result comes with the next finished bout", rw.regs.size() == 1 and out.status == "finished")
	check("same profile and seed, same result", want.keys().all(func(k: String) -> bool: return str(out.result[k]) == str(want[k])), str(want))
	check("the bull has its own record", int(gs.bull().rec.at.local.m) == 1 and int(gs.career.rec.at.local.m) == mine + 1 and int(gs.bull().bull_xp) > xp0)
	var c: int = gs.coins
	check("nothing pays twice", Registry.resolve_all().is_empty() and gs.coins == c)
	gs.load_game()
	check("finished receipt persists", gs.career.regs[0].status == "finished" and gs.coins == c)
	# Balance and direction of the simulation
	var weak := share(40, 0)
	var strong := share(80, 0)
	check("a better bull escapes more", strong > weak + 0.1 and share(75, 2) < share(75, 0), "40: %.2f  80: %.2f  75 at Alanganallur: %.2f" % [weak, strong, share(75, 2)])
	check("no certain result", weak > 0.1 and strong < 0.97)
	# A bull qualifies with its own results
	for k in 40:
		if Arenas.is_open(1, gs.bull()):
			break
		gs.bull().fatigue = 0
		Registry.register(id, 0)
		bout(0, false)
	check("a bull can qualify for Palamedu", Arenas.is_open(1, gs.bull()), "%s" % str(gs.bull().rec.at.local))
	# Tournament
	start()
	Career.finish_drill("sprint", 15.0)
	gs.coins = 1000
	check("entry rules hold", not Tournament.join(0).ok and not Tournament.join(1).ok)
	bout(0, true)
	bout(0, true)
	c = gs.coins
	check("join costs the fee once", Tournament.join(0).ok and gs.coins == c - int(Tournament.rules(0).fee) and not Tournament.join(0).ok)
	check("eight catchers, four pairs", Tournament.pairs().size() == 4)
	Career.enter(0)
	var opp := str(Career.run().opp)
	gs.save()
	gs.load_game()
	Career.enter(0)
	check("a relaunch keeps the round and the bull", Tournament.running() and int(Tournament.cup().round) == 0 and str(Career.run().opp) == opp)
	bout(0, true)
	gs.load_game()
	check("round two after a relaunch", int(Tournament.cup().round) == 1 and Tournament.pairs().size() == 2 and Tournament.ME in Tournament.cup().left)
	bout(0, true)
	c = gs.coins
	rw = bout(0, true)
	check("the champion is paid", Tournament.cup().status == "done" and int(Tournament.cup().place) == 1 and gs.coins >= c + int(Tournament.rules(0).prize))
	check("final standings are complete", Tournament.standings().size() == 8 and Tournament.standings()[0][1] == Tournament.ME)
	check("champion badge", gs.achievements_unlocked.has("b_c_loc") and gs.achievements_unlocked.has("b_streak"))
	gs.load_game()
	check("badges and title persist", gs.achievements_unlocked.has("b_c_loc") and "local" in gs.career.cups_won)
	check("Veeran's title is not the bull's", gs.bull().titles.is_empty() and int(gs.bull().matches) == 0)
	Tournament.join(0)
	c = gs.reputation
	bout(0, false)
	check("one lost bout ends it", Tournament.cup().status == "done" and int(Tournament.cup().place) == 5 and Tournament.standings().size() == 8 and int(Tournament.cup().prize) == 0)
	# Care gives keepsakes only
	start()
	var rep: int = gs.reputation
	var xp: int = gs.xp
	gs.stats["total_cares"] = 50
	gs.bull().uravu = 100
	gs.evaluate_achievements(false)
	check("care badges give no reputation or level", gs.reputation == rep and gs.xp == xp)
	done()

func done() -> void:
	print("RESULT " + ("PASS" if fails.is_empty() else "FAIL %s" % str(fails)))
	quit(0 if fails.is_empty() else 1)

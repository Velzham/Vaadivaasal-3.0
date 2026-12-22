extends SceneTree
## Crash protection. The parent starts the real game three times on one throwaway save:
## "in" opens a ranked bout with the buttons and kills its own process, "after" and "again" are the next launches.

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

func wait(n: int) -> void:
	for i in n:
		await process_frame

func press(text: String) -> void:
	for b in current_scene.current_screen().find_children("*", "Button", true, false):
		if b.text.begins_with(text) and not b.disabled:
			b.pressed.emit()
			await wait(4)
			return
	check("button " + text, false)

func open_bout() -> void:
	current_scene.show_screen("arena_select")
	await wait(4)
	await press("Continue" if Career.running_at(0) else "Enter")
	await press("Open the Gate")
	await until(true)

func until(arena: bool) -> bool:
	for i in 600:
		await process_frame
		if current_scene and (current_scene.scene_file_path == "res://arena.tscn") == arena:
			await wait(30)
			return true
	check("scene change", false)
	return false

func child(part: String) -> int:
	OS.set_environment("PART", part)
	var out: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--fixed-fps", "120", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/gameplay_f.gd"], out, true)
	for l in str(out[0]).split("\n"):
		if l.begins_with("PASS") or l.begins_with("FAIL") or "SCRIPT ERROR" in l:
			print(l)
	return code

func run_all() -> void:
	gs = root.get_node("GameState")
	if OS.get_environment("VV_SAVE_PATH") == "" or OS.get_environment("VV_NO_SAVE") == "1":
		check("test save in use", false)
		return done()
	match OS.get_environment("PART"):
		"in": await part_in()
		"after": await part_after()
		"again": await part_again()
		_: parent()
	done()

func parent() -> void:
	gs.reset_progress_to_fresh()
	FirstGift.take(2)
	FirstGift.give_name("Kaari")
	FirstGift.arrive()
	gs.stats.total_trainings = 1
	gs.bull().lessons = 1
	Registry.register(int(gs.bull().id), 0)
	gs.evaluate_achievements(false)   # the badge for the lesson pays now, not during the check
	gs.save()
	var coins: int = gs.coins
	check("the game was killed inside the bout", child("in") != 0)
	gs.load_game()
	var opp := str(gs.career.run.get("opp"))
	check("the save says: ranked bout in progress", gs.career.run.get("live", false) and gs.rounds == 0)
	check("next launch", child("after") == 0)
	gs.load_game()
	check("one loss, reason quit", gs.career_history[-1].contract.reason == "quit" and gs.career_history[-1].contract.winner == "bull" and str(gs.career_history[-1].opp) == opp)
	check("no pay for a quit", gs.coins == coins, "%d" % gs.coins)
	check("a quit does not bring contest results", Registry.pending().size() == 1)
	check("launch after that", child("again") == 0)

func part_in() -> void:
	change_scene_to_file("res://revamp/main.tscn")
	await wait(6)
	await open_bout()
	await wait(200)
	OS.kill(OS.get_process_id())
	await wait(100000)

func part_after() -> void:
	check("the loss counts at launch", gs.rounds == 1 and gs.wins == 0 and Career.run().is_empty())
	check("the queue moved on", Opponents.next_id("local") != str(gs.career_history[0].opp))
	change_scene_to_file("res://revamp/main.tscn")
	await wait(6)
	await press("PLAY")
	var text := " ".join(current_scene.current_screen().find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
	check("the player sees the report", current_scene.current_screen_name() == "victory" and "left before its end" in text)
	await open_bout()
	var a = current_scene
	check("no restart in a ranked bout", a.pause_overlay.ranked)
	a.pause_overlay.on_home.call()
	await until(false)
	check("leaving from the pause menu is one loss", gs.rounds == 2 and gs.last_reward.contract.reason == "quit" and current_scene.current_screen_name() == "victory")

func part_again() -> void:
	check("the old losses do not count again", gs.rounds == 2 and not gs.last_reward.has("contract"))
	change_scene_to_file("res://revamp/main.tscn")
	await wait(6)
	await press("PLAY")
	check("no report without a new loss", current_scene.current_screen_name() == "home")
	Career.enter(0)
	Career.finish_bout({"won": true, "reason": "Old path"})
	check("a result without ArenaMatch.begin() does not count", gs.rounds == 2)
	gs.go_to("res://arena.tscn")
	await wait(10)
	check("the older route leads to the arena choice", current_scene.scene_file_path == "res://revamp/main.tscn" and current_scene.current_screen_name() == "arena_select")
	await open_bout()
	var a = current_scene
	a.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	a.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check("closing the window is one loss", gs.rounds == 3 and Career.run().is_empty())
	for id in ["time_up", "quit"]:
		TranslationServer.set_locale("ta")
		var ta := MatchContract.shown({"reason": id}, "reason")
		TranslationServer.set_locale("en")
		check("text for %s in both languages" % id, ta != MatchContract.shown({"reason": id}, "reason") and MatchContract.shown({"reason": id}, "reason") != id, ta)

func done() -> void:
	print("RESULT " + ("PASS" if fails.is_empty() else "FAIL %s" % str(fails)))
	quit(0 if fails.is_empty() else 1)

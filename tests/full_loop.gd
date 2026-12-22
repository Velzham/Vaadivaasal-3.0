extends SceneTree
## The whole game loop through the real buttons, on a throwaway save.
## splash > calf > home > 4 drills > catcher run > victory > Sandai buy, sell, gear > owner bout > home > relaunch.
## STAGE picks one part so parts can run side by side: drills, win, loss, market, relaunch. Empty = all but relaunch.
## Run: VV_SAVE_PATH=/tmp/x.json godot --headless --fixed-fps 120 --path . --script res://tests/full_loop.gd

var fails: Array[String] = []
var ran := false
var gs: Node
var idle_bout := false   # the bot stands still, so the bull leaves
var bot   # BoutModes. Loaded at run time: autoloads do not exist when this script compiles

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
	return current_scene if current_scene and current_scene.has_method("current_screen_name") else null

func at(screen: String) -> bool:
	return router() != null and router().current_screen_name() == screen

func buttons(node: Node) -> Array:
	return node.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree())

func press(text: String, nth: int = 0) -> bool:
	var hits := buttons(router().current_screen()).filter(func(b: Button) -> bool: return b.text.begins_with(text) and not b.disabled)
	if hits.size() <= nth:
		check("button " + text, false, "not on " + router().current_screen_name())
		return false
	hits[nth].pressed.emit()
	await wait()
	return true

func reach_arena() -> bool:
	for i in 400:
		await process_frame
		if current_scene and current_scene.scene_file_path == "res://arena.tscn":
			await wait()
			return true
	return false

## Plays the arena with a capable bot through the touch inputs until the menus return.
func play_arena(limit_s: float) -> bool:
	var a = current_scene
	bot = load("res://revamp/arena/bout_modes.gd").new()
	bot.setup(a, "catcher", "")
	bot.skill = 1.0
	a.ready_to_start = false
	var drill: String = a.modes.drill
	var owner: bool = a.modes.owner_mode()
	for i in int(limit_s * 120):
		await physics_frame
		if current_scene != a:
			break
		if a.brain == null or a.round_done():
			continue
		a.touch.move = Vector2.ZERO
		a.touch.grip = false
		if owner:
			if a.caught and a.brain.ev_kind != "" and a.brain.ev_t > 0.46 and not a.modes.tried:
				a.modes.owner_key(KEY_SPACE)
			elif a.modes.can_break() and a.match_time > 8.0:
				a.modes.owner_key(KEY_E)
			continue
		if idle_bout:   # he only steps away from the fence. In a corner the bull can pin him without an end.
			var home: Vector2 = Vector2(420, 245) - a.p
			if home.length() > 170.0:
				a.touch.move = BroadcastCam.world_to_screen(home.normalized())
			continue
		var goal := Vector2.INF
		if drill == "sprint":
			var hv: Vector2 = a.brain.hv()
			goal = a.b + Vector2(-hv.y, hv.x) * 62.0 + hv * 30.0
		elif drill == "care":
			goal = a.modes.care_spot()
			if a.p.distance_to(goal) < 25.0:
				goal = Vector2.INF
				a.touch.grip = true
		if goal != Vector2.INF:
			a.touch.move = BroadcastCam.world_to_screen((goal - a.p).normalized())
			continue
		if drill == "care":
			continue
		var o: Dictionary = bot.pilot(1.0 / 120.0)
		if drill == "dodge":
			o.grip = false
		a.touch.move = BroadcastCam.world_to_screen(o.move)
		a.touch.grip = o.grip
		a.touch.sprint = o.sprint
		if o.dodge:
			a.dodge_buf = 0.15
	if current_scene == a:
		print("STUCK phase=%s bull=%s t=%.1f outcome=%s bull_at=%s man_at=%s down=%s" % [a.phase, a.brain.st if a.brain else "-", a.match_time, a.outcome, a.b, a.p, a.knockdowns])
	bot.free()
	for i in 200:
		await process_frame
		if router():
			await wait()
			return true
	return false

func run_all() -> void:
	gs = root.get_node("GameState")
	check("test save in use", OS.get_environment("VV_SAVE_PATH") != "" and OS.get_environment("VV_NO_SAVE") != "1")
	if not fails.is_empty():
		quit(1)
		return
	if OS.get_environment("STAGE") == "relaunch":
		await relaunch()
		return
	gs.reset_progress_to_fresh()
	change_scene_to_file("res://revamp/main.tscn")
	await wait(6)
	check("starts on splash", at("splash"))
	await press("PLAY")
	check("first run opens the grazing field", at("choose_calf"))
	router().current_screen().touch(2)
	await wait(4)
	await press("Give the name")
	check("animal named", gs.bulls.size() == 1 and FirstGift.stage() == "lead", str(gs.bull().get("name")))
	var lead: Array = buttons(router().current_screen()).filter(func(b: Button) -> bool: return b.text.begins_with("Hold to lead"))
	lead[0].button_down.emit()
	for i in 3000:
		await process_frame
		if at("home"):
			break
	check("journey leads home", at("home"))
	var part := OS.get_environment("STAGE")
	if part in ["", "drills"]:
		await drills()
	if part in ["", "win"]:
		await catch_run(true)
	if part in ["", "loss"]:
		await catch_run(false)
	if part in ["", "market"]:
		await market_and_owner()
	gs.save()
	var f := FileAccess.open(OS.get_environment("VV_SAVE_PATH") + ".expect", FileAccess.WRITE)
	f.store_string("%d|%d|%d|%s" % [gs.coins, gs.xp, gs.bulls.size(), gs.bull().name])
	f.close()
	done()

func drills() -> void:
	var list: Array = gs.config.lessons.filter(func(d: Dictionary) -> bool: return not d.get("stage", false))
	for d in list:
		await press("பயிற்சிக்களம்")
		check("home to training", at("training"))
		gs.bull().fatigue = 0
		router().current_screen().refresh()
		await wait()
		await press("காளை" if d.who == "bull" else "வீரன்")
		await press("Start", gs.config.lessons.filter(func(x: Dictionary) -> bool: return x.who == d.who).find(d))
		check("lesson opens arena: " + d.id, await reach_arena())
		var n: int = gs.stats.total_trainings
		check("lesson returns: " + d.id, await play_arena(90) and at("training"))
		check("lesson scored: " + d.id, gs.stats.total_trainings == n + 1, "best %s" % gs.career.best.get(d.id, 0))
		router().go_back()
		await wait()
		check("back home after " + d.id, at("home"))

## Plays real bouts until the wanted result came. For a loss the bot stands still.
func catch_run(want_win: bool) -> void:
	gs.stats.total_trainings = maxi(1, int(gs.stats.get("total_trainings", 0)))
	router().show_screen("home")
	await wait()
	var came := false
	idle_bout = not want_win
	for turn in 6:
		await press("வாடிவாசல்")
		await press("Continue" if Career.running_at(0) else "Enter")
		check("pre-bout %d" % turn, at("gameplay"))
		var foe: Dictionary = Opponents.bull(str(Career.run().opp))
		var text := " ".join(router().current_screen().find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
		check("the bull is hidden before the bout", not foe.name in text and not foe.temperament in text)
		var coins: int = gs.coins
		var rounds: int = gs.rounds
		await press("Open the Gate")
		check("bout opens %d" % turn, await reach_arena())
		check("the arena does not know the name", current_scene.bout != null and not foe.name in current_scene.hud.text and not foe.name in current_scene.banner_lbl.text and foe.name != current_scene.card.name)
		check("bout returns %d" % turn, await play_arena(170) and at("victory"), str(gs.last_reward.get("contract", {}).get("reason", "no result")))
		if not at("victory"):
			return
		check("bout pays once %d" % turn, gs.coins > coins and gs.rounds == rounds + 1, "%d > %d" % [gs.coins, coins])
		text = " ".join(router().current_screen().find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
		check("the report names the bull", foe.name in text)
		var res: Dictionary = gs.last_reward.contract
		check("the arena recorded every value", MatchContract.FIELDS.all(func(k: String) -> bool: return res[k] != null), str(res))
		var again: int = gs.coins
		gs.on_match_finished(res)
		check("a second result pays nothing", gs.coins == again and gs.rounds == rounds + 1)
		came = (gs.last_reward.contract.winner == "veeran") == want_win
		if came:
			break
		await press("Home")
	check("a real %s" % ("win" if want_win else "loss"), came)
	idle_bout = false
	await press("Home")

func market_and_owner() -> void:
	router().show_screen("home")
	await wait()
	await press("சந்தை")
	check("home to Sandai", at("sandai"))
	gs.coins = maxi(gs.coins, 3000)
	router().current_screen().refresh()
	await wait()
	var had: int = gs.bulls.size()
	var before: int = gs.coins
	await press("விற்பனை")
	check("the gift cannot be sold", buttons(router().current_screen()).any(func(b: Button) -> bool: return b.text.begins_with("Sell ") and b.disabled))
	await press("கால்நடை")
	await press("Buy ")
	check("bought a bull", gs.bulls.size() == had + 1 and gs.coins < before)
	await press("விற்பனை")
	await press(str(gs.bulls.back().name))
	before = gs.coins
	var pr: int = gs.sell_price(gs.bulls.back())
	await press("Sell ")
	await press("Yes, sell")
	check("sold a bull at the shown price", gs.bulls.size() == had and gs.coins == before + pr)
	await press("அலங்காரம்")
	await press("Buy")
	check("gear bought and worn", Career.owned("bells") and Career.worn("bells"))
	gs.bull().lessons = 1
	gs.bull().fatigue = 0
	router().show_screen("home")
	await wait()
	await press("வாடிவாசல்")
	await press("என் காளை")
	await press("பதிவு செய்")
	check("a bull is registered through the button", at("receipts") and Registry.registered(gs.bull()))
	router().show_screen("home")
	await wait()
	check("loop ends at home", at("home"))

func relaunch() -> void:
	var want := FileAccess.get_file_as_string(OS.get_environment("VV_SAVE_PATH") + ".expect")
	check("progress survives a relaunch", "%d|%d|%d|%s" % [gs.coins, gs.xp, gs.bulls.size(), gs.bull().name] == want, want)
	change_scene_to_file("res://revamp/main.tscn")
	await wait(6)
	await press("PLAY")
	check("returning player goes straight home", at("home"))
	done()

func done() -> void:
	print("RESULT " + ("PASS" if fails.is_empty() else "FAIL %s" % str(fails)))
	quit(0 if fails.is_empty() else 1)

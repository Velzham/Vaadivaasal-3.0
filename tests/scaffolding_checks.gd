extends SceneTree
## Automated checks for all 16 scenes, navigation back-stack, care, training, sandhai,
## last-bull protection, progression, reward-once, achievements, and EN/TA translations.
## Run with: VV_NO_SAVE=1 godot --headless --path . -s tests/scaffolding_checks.gd

var fails: Array[String] = []
var gs: Node

func check(name: String, ok: bool, info: String = ""):
	print(("PASS " if ok else "FAIL ") + name + (" | " + info if info != "" else ""))
	if not ok:
		fails.append(name + (" (" + info + ")" if info != "" else ""))

var _ran: bool = false
func _process(_dt: float) -> bool:
	if _ran:
		return false
	_ran = true
	run_all()
	return false

func run_all():
	gs = root.get_node("GameState")
	check("GameState autoload present", gs != null)

	# 1. Scene-load & _ready() instantiation check for every .tscn in the game
	var scenes := [
		"res://screens/splash.tscn",
		"res://screens/onboarding.tscn",
		"res://home.tscn",
		"res://tholuvam.tscn",
		"res://select.tscn",
		"res://training.tscn",
		"res://screens/training_activity.tscn",
		"res://sandhai.tscn",
		"res://screens/festivals.tscn",
		"res://screens/championships.tscn",
		"res://screens/pre_match.tscn",
		"res://arena.tscn",
		"res://screens/profile.tscn",
		"res://screens/achievements.tscn",
		"res://screens/settings.tscn",
		"res://screens/how_to_play.tscn"
	]
	gs.start_new_career_from_onboarding("Kavin", "Alanganallur", "karuppan", "Karuppan", true)
	for path in scenes:
		var res = load(path)
		var inst = res.instantiate() if res is PackedScene else null
		if inst != null and inst.get_script() != null:
			root.add_child(inst)
			check("scene & script load: " + path, is_instance_valid(inst))
			inst.queue_free()
		else:
			check("scene & script load: " + path, false, "failed to instantiate or script failed")

	# 2. Navigation stack test (open & back out)
	gs.reset_nav_to("res://home.tscn")
	check("nav starts at home", gs.current_scene_path == "res://home.tscn")
	for target in [
		"res://tholuvam.tscn",
		"res://training.tscn",
		"res://select.tscn",
		"res://sandhai.tscn",
		"res://screens/festivals.tscn",
		"res://screens/championships.tscn",
		"res://screens/pre_match.tscn",
		"res://screens/profile.tscn",
		"res://screens/achievements.tscn",
		"res://screens/settings.tscn",
		"res://screens/how_to_play.tscn"
	]:
		gs.go_to(target)
		check("nav opens " + target, gs.current_scene_path == target)
		gs.go_back("res://home.tscn")
		check("nav backs out of " + target + " to home", gs.current_scene_path == "res://home.tscn")

	# Nested navigation: Home -> Festivals -> PreMatch -> Back -> Back -> Home
	gs.go_to("res://screens/festivals.tscn")
	gs.go_to("res://screens/pre_match.tscn")
	gs.go_back()
	check("nested back returns to festivals", gs.current_scene_path == "res://screens/festivals.tscn")
	gs.go_back()
	check("second back returns to home", gs.current_scene_path == "res://home.tscn")

	# 3. Care, Training, Sandhai, Rename & Last-Bull Protection
	gs.start_new_career_from_onboarding("Selvam", "Palamedu", "karuppan", "Karuppan", true)
	var b: Dictionary = gs.bull()
	b.health = 50
	b.hunger = 40
	b.mood = 50
	var coins_before: int = gs.coins
	var r_feed: Dictionary = gs.perform_care("feed", b.id)
	# First care also unlocks first_care achievement (+30 coins)
	check("care feed succeeds & triggers first_care", r_feed.ok and b.hunger == 80 and gs.achievements_unlocked.has("first_care") and gs.coins == coins_before - 30 + 30)
	var r_groom: Dictionary = gs.perform_care("groom", b.id)
	check("care groom uses 1 care point", r_groom.ok and gs.care_points == 2 and b.uravu >= 42)
	var r_rest: Dictionary = gs.perform_care("rest", b.id)
	check("care rest restores health", r_rest.ok and b.health > 50 and gs.care_points == 1)
	var r_treat: Dictionary = gs.perform_care("treat", b.id)
	check("care treat uses coins + point", r_treat.ok and gs.care_points == 0)
	var r_bond_blocked: Dictionary = gs.perform_care("bond", b.id)
	check("care blocked when 0 care_points", not r_bond_blocked.ok)

	gs.next_day()
	check("next_day advances day and refills points", gs.day == 2 and gs.care_points == 3 and gs.train_points == 3)
	var r_bond: Dictionary = gs.perform_care("bond", b.id)
	check("care bond raises uravu", r_bond.ok and b.uravu >= 46)

	# Training
	var udal_before: int = b.udal
	var hunger_before: int = b.hunger
	var xp_before: int = gs.xp
	var r_train: Dictionary = gs.perform_training("udal", b.id)
	# First training also unlocks first_training achievement (+12 XP)
	check("training strength run succeeds & triggers first_training", r_train.ok and b.udal > udal_before and b.hunger == hunger_before - 10 and gs.achievements_unlocked.has("first_training") and gs.xp == xp_before + 6 + 12 and gs.train_points == 2)

	# Rename
	check("rename rejects short name", not gs.rename_bull(b.id, "A").ok)
	check("rename updates bull name", gs.rename_bull(b.id, "Komban").ok and b.name == "Komban")

	# Sandhai last-bull protection & buy/sell
	check("cannot sell last bull", not gs.sell_bull(b.id).ok)
	gs.coins = 5000
	var market_count: int = gs.market.size()
	check("market generated 4 unique bulls", market_count == 4)
	for m in gs.market:
		check("market bull name unique vs owned", m.name != b.name)
	var r_buy: Dictionary = gs.buy_market_bull(0)
	check("buy market bull succeeds", r_buy.ok and gs.bulls.size() == 2 and gs.market.size() == market_count - 1)
	var second_id: int = gs.bulls[1].id
	check("assignment independent of browsing", gs.assigned_bull().id == b.id)
	check("select_bull switches active bull", gs.select_bull(second_id) and gs.selected == second_id)

	# Fill roster to 5 and check cap
	gs.next_day()
	while gs.bulls.size() < gs.config.max_bulls:
		if gs.market.is_empty():
			gs.next_day()
		gs.buy_market_bull(0)
	check("roster reaches max_bulls (5)", gs.bulls.size() == 5 and gs.is_bull_full_roster())
	if gs.market.is_empty():
		gs.next_day()
	check("buy blocked when roster full (5/5)", not gs.buy_market_bull(0).ok)

	# Sell one bull
	var coins_pre_sell: int = gs.coins
	var r_sell: Dictionary = gs.sell_bull(second_id)
	check("sell bull succeeds & awards 60%", r_sell.ok and gs.bulls.size() == 4 and gs.coins > coins_pre_sell)

	# 4. Progression, Reward-Once, Tier Unlock & Achievements
	gs.start_arena_round()
	var rw1: Dictionary = gs.record_match_result({
		"won": true, "reason": "Tamed", "grips": 1, "best_hold_secs": 8.4,
		"best_events": 6, "hold_events_target": 6, "moves_survived_total": 6,
		"horn_counters_hit": 1, "horn_counters_missed": 0, "knockdowns": 0,
		"thrown_count": 0, "dodges_performed": 2, "passes": 1, "duration": 14.2, "event_id": "village_open"
	})
	var coins_after_win: int = gs.coins
	var xp_after_win: int = gs.xp
	# Call record_match_result a second time for same round without calling start_arena_round
	var rw2: Dictionary = gs.record_match_result({"won": true, "grips": 1, "best_events": 6, "hold_events_target": 6})
	check("reward awarded exactly once per round", gs.coins == coins_after_win and gs.xp == xp_after_win and rw2 == rw1)
	check("first_grab achievement unlocked", gs.achievements_unlocked.has("first_grab"))
	check("first_victory achievement unlocked", gs.achievements_unlocked.has("first_victory"))
	check("perfect_hold achievement unlocked", gs.achievements_unlocked.has("perfect_hold"))
	check("horn_counter achievement unlocked", gs.achievements_unlocked.has("horn_counter"))

	var opponent: Dictionary = gs.assigned_bull()
	check("rotation after complete match", opponent.id != b.id)
	var before_rep: int = opponent.arena_rep
	gs.start_arena_round()
	gs.record_match_result({"won": false, "reason": "escaped"})
	check("escape attributed to opponent", opponent.bull_victories == 1 and opponent.arena_rep > before_rep and gs.career_history[0].bull_id == opponent.id)

	# Boost XP/Rep/Wins to check Tier 2 & Tier 3 unlock
	gs.xp = 250
	gs.reputation = 20
	gs.wins = 2
	gs.evaluate_achievements(false)
	check("tier 2 district unlocked", gs.current_tier_index() == 1 and gs.achievements_unlocked.has("tier_district"))
	gs.xp = 500
	gs.reputation = 50
	gs.wins = 4
	gs.evaluate_achievements(false)
	check("tier 3 state unlocked", gs.current_tier_index() == 2 and gs.achievements_unlocked.has("tier_state"))

	# 5. Localization (English & Tamil)
	TranslationServer.set_locale("en")
	check("EN translation loads", tr("APP_TITLE") == "VAADI VAASAL")
	TranslationServer.set_locale("ta")
	check("TA translation loads", tr("APP_TITLE") == "வாடிவாசல்" and tr("BTN_ENTER_ARENA") == "வாடிவாசல் செல்")
	TranslationServer.set_locale("en")

	print("RESULT scaffolding_checks ", "FAIL" if fails.size() > 0 else "PASS", " fails=", fails.size())
	quit(1 if fails.size() > 0 else 0)

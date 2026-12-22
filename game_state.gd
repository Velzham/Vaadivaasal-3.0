extends Node
## Single persistent source of player data, progression, economy, events,
## achievements, settings, navigation history, and versioned atomic saves.

const DEFAULT_SAVE_PATH := "user://save.json"
const SCHEMA_VERSION := 3
const CONFIG_PATH := "res://data/game_config.tres"
const EVENTS_DIR := "res://data/events"
const ACHIEVEMENTS_DIR := "res://data/achievements"
const TRANSLATIONS_CSV := "res://localization/translations.csv"

const NAMES := [
	"Kaalai", "Sengodan", "Veeran", "Kombu", "Mayil", "Rudran",
	"Karuppan", "Thangam", "Pottu", "Sivappu", "Vellai", "Ayyanar",
	"Marudhu", "Kombai", "Chellappan", "Muthu"
]

const STARTER_PRESETS := [
	{
		"id": "karuppan",
		"name": "Karuppan",
		"breed": "Kangayam",
		"tagline": "Balanced village champion — steady in every bout.",
		"uyir": {"udal": 45, "iyal": 50, "arivu": 40, "uravu": 40}
	},
	{
		"id": "sengodan",
		"name": "Sengodan",
		"breed": "Pulikulam",
		"tagline": "Fierce & explosive — high nature and charging power.",
		"uyir": {"udal": 55, "iyal": 60, "arivu": 35, "uravu": 25}
	},
	{
		"id": "mayil",
		"name": "Mayil",
		"breed": "Kangayam",
		"tagline": "Calm & clever — high mind and strong handler bond.",
		"uyir": {"udal": 40, "iyal": 30, "arivu": 50, "uravu": 55}
	}
]

const VILLAGE_PRESETS := [
	"Alanganallur",
	"Palamedu",
	"Avaniyapuram",
	"Pudukkottai",
	"Melur",
	"Sivaganga"
]

const DEFAULT_SETTINGS := {
	"music_volume": 0.65,
	"sfx_volume": 0.85,
	"graphics_quality": 1, # 0=Standard, 1=Balanced, 2=High
	"fps_limit": 60,       # 60 | 120 | 0 (Unlimited)
	"vsync": true,
	"camera_shake": 1.0,   # 0.0 .. 1.5
	"language": "en",      # "en" | "ta"
	"large_text": false,
	"high_contrast": false,
	"reduced_flash": false
}

# Backward-compatible TIERS constant for any legacy inspection
const TIERS := [
	{"level": 1, "name": "Village ring"},
	{"level": 3, "name": "District festival"},
	{"level": 5, "name": "State championship"}
]

## Achievements on these come from arena results. All others are keepsakes without reputation.
## Bull badges do not raise Veeran: the two careers stay apart.
const ARENA_STATS := ["total_grabs", "wins", "perfect_holds", "total_horn_counters", "stars", "best_streak", "strong_wins", "open_palamedu", "open_alanganallur", "cup_local", "cup_palamedu", "cup_alanganallur"]

signal changed
signal toast_requested(message: String, kind: String)
signal achievement_unlocked(ach: AchievementDef)

var config: GameConfig
var events: Array[EventDef] = []
var achievement_defs: Array[AchievementDef] = []

# Core persistent state
var schema_version: int = SCHEMA_VERSION
var coins: int = 600
var xp: int = 0
var reputation: int = 0
var day: int = 1
var care_points: int = 3
var train_points: int = 3
var rounds: int = 0
var wins: int = 0
var selected: int = 0
var bulls: Array = []
var market: Array = []
var next_id: int = 1

# Extended persistent state (v2)
var profile: Dictionary = {}
var stats: Dictionary = {}
var achievements_unlocked: Dictionary = {}
var career_history: Array = []
var event_records: Dictionary = {}
var settings: Dictionary = {}
var notifications: Array = []
var food: Dictionary = {}      # food in the shed {id: count}
var ledger: Dictionary = {}    # unique references of gifts, rewards and transactions. See gameplay/ledger.gd
var career: Dictionary = {}    # skills, tournament run, champions, gear, palette. See scripts/career.gd

# Runtime / session state
var has_save: bool = false
var save_notice: String = ""
var last_reward: Dictionary = {}
var active_event_id: String = "village_open"
var match_reward_claimed: bool = false
var nav_stack: Array[String] = []
var nav_context: Dictionary = {}
var current_scene_path: String = ""
var last_care_feedback: Dictionary = {}
var last_train_feedback: Dictionary = {}
var match_bull: Dictionary = {}   # the bull in the next bout. Empty = legacy rotation
var match_mode: String = "catcher" # catcher | owner
var _batch: int = 0               # above 0: save() waits, so one event is one write

func _ready():
	_load_translations_csv()
	_load_config()
	_load_events()
	_load_achievements()
	settings = DEFAULT_SETTINGS.duplicate(true)
	if not load_game():
		_init_default_state(false)
		has_save = false
	Career.recover_bout()
	if OS.has_environment("VV_TEST_BULLS") and bulls.size() < 4:
		add_test_bulls()
	apply_settings()
	get_tree().root.theme = VVTheme.shared()

func _load_config():
	if ResourceLoader.exists(CONFIG_PATH):
		var res := load(CONFIG_PATH)
		if res is GameConfig:
			config = res
			return
	config = GameConfig.new()

func _load_events():
	events.clear()
	var dir := DirAccess.open(EVENTS_DIR)
	if dir == null:
		return
	var files: Array[String] = []
	dir.list_dir_begin()
	var fn := dir.get_next()
	while fn != "":
		fn = fn.trim_suffix(".remap")   # exported builds list converted resources as .tres.remap
		if not dir.current_is_dir() and fn.ends_with(".tres"):
			files.append(fn)
		fn = dir.get_next()
	dir.list_dir_end()
	files.sort()
	for f in files:
		var ev := load(EVENTS_DIR + "/" + f)
		if ev is EventDef:
			events.append(ev)
	for a in config.arenas:   # the three arenas are events too, so the arena shows their name
		var ring := EventDef.new()
		ring.id = "ring_" + a.id
		ring.title = a.name
		ring.location = a.ta
		ring.category = "arena"
		ring.difficulty_mult = a.speed
		ring.bonus_coins = a.purse
		ring.bonus_rep = a.rep
		ring.sort_order = 50 + events.size()
		events.append(ring)
	events.sort_custom(func(a: EventDef, b: EventDef): return a.sort_order < b.sort_order)

func _load_achievements():
	achievement_defs.clear()
	var dir := DirAccess.open(ACHIEVEMENTS_DIR)
	if dir == null:
		return
	var files: Array[String] = []
	dir.list_dir_begin()
	var fn := dir.get_next()
	while fn != "":
		fn = fn.trim_suffix(".remap")   # exported builds list converted resources as .tres.remap
		if not dir.current_is_dir() and fn.ends_with(".tres"):
			files.append(fn)
		fn = dir.get_next()
	dir.list_dir_end()
	files.sort()
	for f in files:
		var a := load(ACHIEVEMENTS_DIR + "/" + f)
		if a is AchievementDef:
			achievement_defs.append(a)
	for x in config.badges:
		var d := AchievementDef.new()
		d.id = x.id
		d.title = x.title
		d.description = x.desc
		d.stat_key = x.stat
		d.target_value = x.n
		d.reward_coins = x.coins
		d.reward_xp = 20 if x.who == "veeran" else 0
		d.reward_rep = 3 if x.who == "veeran" else 0
		d.sort_order = 100 + achievement_defs.size()
		achievement_defs.append(d)
	achievement_defs.sort_custom(func(a: AchievementDef, b: AchievementDef): return a.sort_order < b.sort_order)

func _load_translations_csv():
	if not FileAccess.file_exists(TRANSLATIONS_CSV):
		return
	var f := FileAccess.open(TRANSLATIONS_CSV, FileAccess.READ)
	if f == null:
		return
	var header := f.get_csv_line()
	if header.size() < 2:
		return
	var locales: Array[String] = []
	var trs: Array[Translation] = []
	for col in range(1, header.size()):
		var loc := header[col].strip_edges()
		locales.append(loc)
		var t := Translation.new()
		t.locale = loc
		trs.append(t)
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() < 2:
			continue
		var key := row[0].strip_edges()
		if key == "":
			continue
		for col in range(1, mini(row.size(), header.size())):
			var val := row[col]
			if val.strip_edges() != "":
				trs[col - 1].add_message(key, val)
	for t in trs:
		TranslationServer.add_translation(t)

# Test aid, enabled by env VV_TEST_BULLS. Not saved to disk until the next normal save.
func add_test_bulls():
	for tb in [
		make_bull("Test Calm", {"udal": 35, "iyal": 15, "arivu": 30, "uravu": 90}),
		make_bull("Test Fierce", {"udal": 90, "iyal": 95, "arivu": 40, "uravu": 10}),
		make_bull("Test Cunning", {"udal": 60, "iyal": 50, "arivu": 95, "uravu": 45})
	]:
		tb["test"] = true
		bulls.append(tb)

func _default_profile(onboarding_done: bool = false) -> Dictionary:
	return {
		"player_name": "Veeran",
		"village": "Alanganallur",
		"onboarding_done": onboarding_done,
		"calf_chosen": false,
		"tutorial_done": onboarding_done
	}

func _default_stats() -> Dictionary:
	return {
		"total_grabs": 0,
		"total_cares": 0,
		"total_trainings": 0,
		"bulls_bought": 0,
		"bulls_sold": 0,
		"perfect_holds": 0,
		"total_horn_counters": 0,
		"total_dodges": 0,
		"total_knockdowns": 0,
		"best_hold_secs": 0.0,
		"best_hold_pct": 0,
		"best_moves_survived": 0,
		"total_moves_survived": 0
	}

func _init_default_state(save_immediately: bool = true):
	schema_version = SCHEMA_VERSION
	coins = config.starter_coins
	xp = 0
	reputation = 0
	day = 1
	care_points = config.daily_care_points
	train_points = config.daily_train_points
	rounds = 0
	wins = 0
	selected = 0
	next_id = 1
	profile = _default_profile(false)
	stats = _default_stats()
	achievements_unlocked = {}
	career_history = []
	event_records = {}
	notifications = []
	career = Career.fresh()
	ledger = Ledger.fresh()
	food = config.start_food.duplicate()
	match_bull = {}
	match_mode = "catcher"
	active_event_id = "village_open"
	last_reward = {}
	var starter := make_bull(config.starter_bull_name, config.starter_bull_uyir)
	bulls = [starter]
	selected = starter.id
	roll_market()
	if save_immediately:
		save()

func new_game():
	_init_default_state(true)
	has_save = true

func start_new_career_from_onboarding(p_name: String, village_name: String, preset_id: String, bull_name: String, tutorial_done: bool = true):
	_init_default_state(false)
	profile["player_name"] = p_name.strip_edges() if p_name.strip_edges() != "" else "Veeran"
	profile["village"] = village_name.strip_edges() if village_name.strip_edges() != "" else "Alanganallur"
	profile["onboarding_done"] = true
	profile["tutorial_done"] = tutorial_done
	var preset := STARTER_PRESETS[0]
	for p in STARTER_PRESETS:
		if p.id == preset_id:
			preset = p
			break
	next_id = 1
	var final_bull_name := bull_name.strip_edges() if bull_name.strip_edges() != "" else str(preset.name)
	var starter := make_bull(final_bull_name, preset.uyir, {"breed": preset.breed})
	bulls = [starter]
	selected = starter.id
	roll_market()
	push_notification("Welcome %s from %s! %s awaits in the shed." % [profile.player_name, profile.village, starter.name])
	has_save = true
	save()

func reset_progress_to_fresh():
	var preserved_settings := settings.duplicate(true)
	_init_default_state(false)
	settings = preserved_settings
	has_save = false
	delete_save_files()
	apply_settings()
	changed.emit()

func make_bull(bull_name: String, u: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var raw := {"id": next_id, "name": bull_name, "health": 100, "hunger": 70, "mood": 60}
	next_id += 1
	for k in u:
		raw[k] = u[k]
	for k in extra:
		raw[k] = extra[k]
	return BullData.normalize_bull(raw, raw.id)

func roll_market():
	market = []
	var rng := RandomNumberGenerator.new()
	rng.seed = day * 7919 + level() * 104729
	var owned_names := {}
	for b in bulls:
		owned_names[str(b.get("name", "")).to_lower()] = true
	var pool: Array = []
	for nm in NAMES:
		if not owned_names.has(nm.to_lower()):
			pool.append(nm)
	if pool.size() < config.market_slots:
		for nm in NAMES:
			if not (nm in pool):
				pool.append(nm)
	for i in config.market_slots:
		if pool.is_empty():
			break
		# Stock improves with the player's level. The first places are calves: weaker today, easier to teach.
		var calf := i < config.market_calves
		var base := config.market_base_offset + level() * config.market_level_step + rng.randi_range(-8, 12)
		var nm: String = str(pool.pop_at(rng.randi() % pool.size()))
		var m := BullData.from_seed(rng.randi_range(10000, 99999), clampi(base, 18, 80), nm, 1 if calf else rng.randi_range(4, 7))
		m["id"] = 9000 + day * 10 + i
		m["uravu"] = 10
		if not calf:
			Animal.raise_before_sale(m)
		market.append(m)

func level() -> int:
	return 1 + int(xp / maxi(1, config.xp_per_level))

func xp_in_level() -> int:
	return xp % maxi(1, config.xp_per_level)

func current_tier_index() -> int:
	var best := 0
	for i in config.tier_defs.size():
		if tier_unlocked(i):
			best = i
	return best

func tier_unlocked(idx: int) -> bool:
	if idx < 0 or idx >= config.tier_defs.size():
		return false
	var t: Dictionary = config.tier_defs[idx]
	return level() >= int(t.get("min_level", 1)) and reputation >= int(t.get("min_rep", 0)) and wins >= int(t.get("min_wins", 0))

func tier_name(idx: int = -1) -> String:
	var i := current_tier_index() if idx == -1 else clampi(idx, 0, config.tier_defs.size() - 1)
	if config.tier_defs.is_empty():
		return "Village Ring"
	var t: Dictionary = config.tier_defs[i]
	var key := str(t.get("name_key", ""))
	if key != "" and tr(key) != key:
		return tr(key)
	return str(t.get("name", "Village Ring"))

func bull(id: int = -1) -> Dictionary:
	if id == -1:
		id = selected
	for b in bulls:
		if int(b.get("id", -1)) == id:
			return b
	return bulls[0] if bulls.size() > 0 else {}

func uyir(id: int = -1) -> Dictionary:
	var b := bull(id)
	if b.is_empty():
		return {"udal": 50, "iyal": 50, "arivu": 50, "uravu": 50}
	return {"udal": int(b.udal), "iyal": int(b.iyal), "arivu": int(b.arivu), "uravu": int(b.uravu)}

func price(b: Dictionary) -> int:
	return BullData.price(b)

func sell_price(b: Dictionary) -> int:
	return int(price(b) * config.sell_refund_ratio)

func is_bull_full_roster() -> bool:
	return bulls.size() >= config.max_bulls

# Difficulty derived from Uyir and the rank of the ring (plus active event multiplier if any).
func charge_speed_mult(u: Dictionary) -> float:
	var base := (0.86 + 0.30 * float(u.udal) / 100.0) * (1.0 + 0.03 * float(level() - 1))
	var ev := get_event_by_id(active_event_id)
	if ev != null and active_event_id != "":
		base *= ev.difficulty_mult
	return base

func lane_track_mult(u: Dictionary) -> float:
	return 0.8 + 0.5 * float(u.arivu) / 100.0

func get_event_by_id(ev_id: String) -> EventDef:
	for ev in events:
		if ev.id == ev_id:
			return ev
	return events[0] if events.size() > 0 else null

func get_active_event() -> EventDef:
	return get_event_by_id(active_event_id)

# Roster browsing must never reroll the opponent. Only a completed match
# advances the rotation. Stable IDs break ties across saves.
func assigned_bull() -> Dictionary:
	if not match_bull.is_empty():
		return match_bull
	var pick: Dictionary = {}
	for candidate in bulls:
		if pick.is_empty() or candidate.matches < pick.matches or (candidate.matches == pick.matches and candidate.id < pick.id):
			pick = candidate
	return pick

func get_eligible_events_today() -> Array[EventDef]:
	var out: Array[EventDef] = []
	var b := assigned_bull()
	for ev in events:
		if check_event_eligibility(ev, b).ok:
			out.append(ev)
	return out

func check_event_eligibility(ev: EventDef, b: Dictionary = {}) -> Dictionary:
	if b.is_empty():
		b = assigned_bull()
	var reasons: Array[String] = []
	if ev == null:
		return {"ok": false, "reasons": ["Event missing"]}
	if not ev.is_active_on_day(day):
		reasons.append("Opens on Day %d" % ev.next_active_day(day))
	if level() < ev.min_level:
		reasons.append("Requires Level %d" % ev.min_level)
	if reputation < ev.min_reputation:
		reasons.append("Requires %d Reputation" % ev.min_reputation)
	if wins < ev.min_wins:
		reasons.append("Requires %d Career Wins" % ev.min_wins)
	if coins < ev.entry_fee:
		reasons.append("Requires %d coins entry fee" % ev.entry_fee)
	if b.is_empty() or int(b.get("health", 0)) < ev.min_bull_health:
		reasons.append("Bull needs %d+ Health" % ev.min_bull_health)
	if not b.is_empty() and BullData.uyir_average(b) < ev.min_bull_uyir_avg:
		reasons.append("Bull avg Uyir %d+ required" % ev.min_bull_uyir_avg)
	return {"ok": reasons.is_empty(), "reasons": reasons}

func begin_match(ev_id: String) -> Dictionary:
	var ev := get_event_by_id(ev_id)
	var elig := check_event_eligibility(ev, assigned_bull())
	if not elig.ok:
		return {"ok": false, "reason": ", ".join(elig.reasons)}
	active_event_id = ev.id
	if ev.entry_fee > 0:
		Ledger.post(Ledger.next_id("event"), -ev.entry_fee, ev.title)
		save()
	match_reward_claimed = false
	return {"ok": true, "event": ev}

## ArenaMatch.finished: the arena gives the result once. Coins, record and save happen here, once for each ticket.
func on_match_finished(result: Dictionary) -> void:
	Career.finish_bout(result)

func start_arena_round():
	match_reward_claimed = false

# Care in Tholuvam. Each kind works once a day for each animal. Neglect never harms.
func perform_care(action_id: String, bull_id: int = -1) -> Dictionary:
	var b := bull(bull_id)
	var i := config.care_actions.find_custom(func(x: Dictionary) -> bool: return x.id == action_id)
	if b.is_empty() or i < 0:
		return {"ok": false, "message": "Unknown care action"}
	var act: Dictionary = config.care_actions[i]
	if Animal.done_today(b, action_id):
		return {"ok": false, "message": "Done for today"}
	if int(act.coins) > 0 and not Ledger.post("care:%s:%d:%s" % [b.uid, day, action_id], -int(act.coins), act.title):
		return {"ok": false, "message": "Not enough coins (%d needed)." % int(act.coins)}
	return _cared(b, action_id, str(act.counts), str(act.title), act.fx, str(act.anim))

## Food comes from the shed. One meal a day counts for growth.
func feed(food_id: String, bull_id: int = -1) -> Dictionary:
	var b := bull(bull_id)
	var i := config.foods.find_custom(func(x: Dictionary) -> bool: return x.id == food_id)
	if b.is_empty() or i < 0 or int(food.get(food_id, 0)) <= 0:
		return {"ok": false, "message": "No food of this kind in the shed."}
	if Animal.done_today(b, "meal"):
		return {"ok": false, "message": "%s has eaten well today." % b.name}
	food[food_id] = int(food[food_id]) - 1
	var f: Dictionary = config.foods[i]
	return _cared(b, "meal", "feed", str(f.name), f.fx, "head_lower_raise")

func _cared(b: Dictionary, key: String, counts: String, title: String, fx: Dictionary, anim: String) -> Dictionary:
	var counted := Animal.done_today(b, "c_" + counts)
	Animal.do_today(b, key)
	Animal.do_today(b, "c_" + counts)
	if not counted:
		Animal.count(b, counts)
	var got := Animal.apply(b, fx)
	stats["total_cares"] = int(stats.get("total_cares", 0)) + 1
	FirstGift.mark(counts, int(b.id))
	Animal.remember(b, {"feed": "First meal from your hand", "groom": "First grooming", "bond": "First quiet hour together"}.get(counts, "First day of rest"))
	var parts: Array[String] = []
	for pair in [["hunger", "Food"], ["health", "Condition"], ["mood", "Mood"], ["uravu", "Bond"], ["rested", "Rested"]]:
		if int(got[pair[0]]) > 0:
			parts.append("%s +%d" % [pair[1], int(got[pair[0]])])
	var summary := "%s: %s" % [title, ", ".join(parts) if not parts.is_empty() else "he enjoyed it"]
	last_care_feedback = {"action": key, "deltas": got, "anim": anim, "summary": summary}
	evaluate_achievements(false)
	save()
	return {"ok": true, "message": summary, "deltas": got, "anim": anim}

func buy_food(food_id: String) -> Dictionary:
	var i := config.foods.find_custom(func(x: Dictionary) -> bool: return x.id == food_id)
	if i < 0:
		return {"ok": false, "message": "Not sold here."}
	var f: Dictionary = config.foods[i]
	if not Ledger.post(Ledger.next_id("food"), -int(f.price), "Bought %s" % f.name):
		return {"ok": false, "message": "You need %d coins" % int(f.price)}
	food[food_id] = int(food.get(food_id, 0)) + 1
	save()
	return {"ok": true, "message": "%s is in the shed" % f.name}

func grow_bull(bull_id: int = -1) -> Dictionary:
	var b := bull(bull_id)
	if not Animal.grow(b):
		return {"ok": false, "message": "Not ready to grow yet."}
	if b.stage == "young":
		b["raised"] = true   # he was a calf in this Tholuvam
	FirstGift.mark("grow", int(b.id))
	BullData.append_history(b, "Day %d · Grew into a %s" % [day, Animal.STAGE_NAMES[b.stage].to_lower()])
	save()
	return {"ok": true, "message": "%s is a %s now." % [b.name, Animal.STAGE_NAMES[b.stage].to_lower()]}

# Training drills
func expected_training_gain(b: Dictionary) -> int:
	if b.is_empty():
		return 1
	var fit := BullData.condition_factor(b)
	return maxi(1, int(round(4.0 * fit)))

func perform_training(drill_key: String, bull_id: int = -1, timing_bonus: int = 0) -> Dictionary:
	var b := bull(bull_id)
	if b.is_empty():
		return {"ok": false, "message": "No bull selected"}
	var drill := {}
	for d in config.training_drills:
		if d.key == drill_key:
			drill = d
			break
	if drill.is_empty():
		return {"ok": false, "message": "Unknown training drill"}
	var cost := int(drill.get("cost", 40))
	var pts := int(drill.get("train_points", 1))
	if train_points < pts:
		return {"ok": false, "message": "No training points left today. Advance to Next Day."}
	if coins < cost:
		return {"ok": false, "message": "Not enough coins (%d needed)." % cost}
	if int(b.get(drill_key, 0)) >= 100:
		return {"ok": false, "message": "%s is already at 100!" % drill.name}

	var before_val := int(b.get(drill_key, 0))
	var before_hunger := int(b.get("hunger", 0))
	var before_xp := xp
	var before_lvl := level()
	var fit := BullData.condition_factor(b)
	var gain := maxi(1, int(round(float(drill.get("base_gain", 4.0)) * fit))) + maxi(0, timing_bonus)
	train_points -= pts
	Ledger.post(Ledger.next_id("drill"), -cost, drill.name)
	b[drill_key] = mini(100, before_val + gain)
	b["hunger"] = maxi(0, before_hunger - int(drill.get("hunger_cost", 10)))
	var xp_gain := int(drill.get("xp_reward", 6))
	xp += xp_gain
	b["personality"] = BullData.derive_personality(b)
	stats["total_trainings"] = int(stats.get("total_trainings", 0)) + 1
	var actual_gain := int(b[drill_key]) - before_val
	var msg := "%s: +%d %s, +%d XP" % [drill.name, actual_gain, drill_key.capitalize(), xp_gain]
	BullData.append_history(b, "Day %d · %s (+%d %s)" % [day, drill.name, actual_gain, drill_key.capitalize()])
	last_train_feedback = {
		"drill": drill,
		"before_val": before_val,
		"after_val": int(b[drill_key]),
		"gain": actual_gain,
		"before_hunger": before_hunger,
		"after_hunger": int(b.hunger),
		"xp_gain": xp_gain,
		"before_xp": before_xp,
		"level_up": level() > before_lvl,
		"level": level(),
		"fit_pct": int(round(fit * 100))
	}
	evaluate_achievements(false)
	save()
	return {"ok": true, "message": msg, "result": last_train_feedback}

# Sandhai market buy / sell
func buy_market_bull(index: int) -> Dictionary:
	return buy_listing(int(market[index].id) if index >= 0 and index < market.size() else -1)

## A listing has its own ID. The same listing can never be bought twice.
func buy_listing(listing_id: int) -> Dictionary:
	var index := market.find_custom(func(x: Dictionary) -> bool: return int(x.id) == listing_id)
	if index < 0:
		return {"ok": false, "message": "Bull is no longer available."}
	if is_bull_full_roster():
		return {"ok": false, "message": "Stable full (%d/%d bulls). Sell a bull first." % [bulls.size(), config.max_bulls]}
	var m: Dictionary = market[index]
	var cost := price(m)
	if coins < cost:
		return {"ok": false, "message": "Not enough coins (%d required)." % cost}
	if not Ledger.post("buy:%d" % listing_id, -cost, "Bought %s" % m.name):
		return {"ok": false, "message": "Bull is no longer available."}
	var nb := make_bull(m.name, {}, m.duplicate(true))
	nb["id"] = next_id - 1
	nb["stage_season"] = Animal.season(day)
	Animal.remember(nb, "Came home from the Sandhai")
	BullData.append_history(nb, "Day %d · Bought at Sandhai for %d coins" % [day, cost])
	bulls.append(nb)
	market.remove_at(index)
	stats["bulls_bought"] = int(stats.get("bulls_bought", 0)) + 1
	push_notification("%s joined your shed from Sandhai!" % nb.name)
	evaluate_achievements(false)
	save()
	return {"ok": true, "bull": nb, "message": "%s joins your shed!" % nb.name}

func sell_bull(bull_id: int) -> Dictionary:
	var target := {}
	for b in bulls:
		if int(b.get("id", -1)) == bull_id:
			target = b
			break
	if target.is_empty():
		return {"ok": false, "message": "Bull not found."}
	var stop := Pricing.sale_block(target)
	if stop != "":
		return {"ok": false, "message": stop}
	var worth := sell_price(target)
	if not Ledger.post("sell:%d" % bull_id, worth, "Sold %s" % target.name):
		return {"ok": false, "message": "This bull is already sold."}
	Career.return_gear(target)
	bulls.erase(target)
	if selected == bull_id:
		selected = int(bulls[0].id)
	stats["bulls_sold"] = int(stats.get("bulls_sold", 0)) + 1
	push_notification("Sold %s for %d coins." % [target.name, worth])
	save()
	return {"ok": true, "coins_gained": worth, "message": "Sold %s for +%d coins" % [target.name, worth]}

func rename_bull(bull_id: int, new_name: String) -> Dictionary:
	var clean := new_name.strip_edges()
	if clean.length() < 2:
		return {"ok": false, "message": "Name must be at least 2 characters."}
	if clean.length() > 20:
		clean = clean.substr(0, 20)
	var b := bull(bull_id)
	if b.is_empty():
		return {"ok": false, "message": "Bull not found."}
	var old := str(b.name)
	b.name = clean
	BullData.append_history(b, "Day %d · Renamed from %s to %s" % [day, old, clean])
	save()
	return {"ok": true, "message": "Renamed to %s" % clean}

func select_bull(bull_id: int) -> bool:
	for b in bulls:
		if int(b.id) == bull_id:
			selected = bull_id
			save()
			return true
	return false

# Backward-compatible record_round wrapper
func record_round(won: bool, holds: int, passes: int):
	record_match_result({
		"won": won,
		"reason": "Victory — held bull through 6 moves" if won else "Bull escaped",
		"grips": holds,
		"best_hold_secs": 0.0,
		"best_events": 6 if won else 0,
		"hold_events_target": 6,
		"moves_survived_total": 6 if won else 0,
		"horn_counters_hit": 0,
		"horn_counters_missed": 0,
		"knockdowns": 0,
		"thrown_count": 0,
		"dodges_performed": 0,
		"passes": passes,
		"duration": 0.0,
		"event_id": active_event_id
	})

func record_match_result(m: Dictionary) -> Dictionary:
	if match_reward_claimed and not m.get("force_test", false):
		return last_reward
	match_reward_claimed = true

	var won := bool(m.get("won", false))
	var owner_bout := match_mode == "owner"
	var bull_won := won if owner_bout else not won
	var grips := int(m.get("grips", 0))
	var passes := int(m.get("passes", 1))
	var best_events := int(m.get("best_events", 0))
	var target_events := maxi(1, int(m.get("hold_events_target", 6)))
	var hold_pct := int(clampf(float(best_events) / float(target_events) * 100.0, 0.0, 100.0))
	var best_hold_secs := float(m.get("best_hold_secs", 0.0))
	var moves_total := int(m.get("moves_survived_total", best_events))
	var counters_hit := int(m.get("horn_counters_hit", 0))
	var knockdowns := int(m.get("knockdowns", 0))
	var thrown_count := int(m.get("thrown_count", 0))
	var dodges := int(m.get("dodges_performed", 0))
	var duration := float(m.get("duration", 0.0))
	var ev_id := str(m.get("event_id", active_event_id))
	var ev := get_event_by_id(ev_id)

	var holds_for_formula := 3 if won else (1 if grips > 0 else 0)
	rounds += 1
	var xp_gain := config.round_base_xp + holds_for_formula * config.round_hold_xp + (config.round_win_xp if won else 0)
	var coin_gain := config.round_base_coins + holds_for_formula * config.round_hold_coins + (config.round_win_coins if won else 0)
	var rep_gain := (config.round_win_rep if won else 0) + holds_for_formula * config.round_hold_rep

	var bonus_xp := 0
	var bonus_coins := 0
	var bonus_rep := 0
	if won and ev != null:
		bonus_xp = ev.bonus_xp
		bonus_coins = ev.bonus_coins
		bonus_rep = ev.bonus_rep
		xp_gain += bonus_xp
		coin_gain += bonus_coins
		rep_gain += bonus_rep

	if m.get("forfeit", false):
		xp_gain = 0
		coin_gain = 0
		rep_gain = 0
	var before_lvl := level()
	var before_tier := current_tier_index()
	xp += xp_gain
	Ledger.post(Ledger.next_id("purse"), coin_gain, "Bout purse")
	reputation += rep_gain
	if won:
		wins += 1

	# Update persistent lifetime stats (strictly real gameplay metrics)
	if not owner_bout:
		stats["total_grabs"] = int(stats.get("total_grabs", 0)) + grips
		stats["total_horn_counters"] = int(stats.get("total_horn_counters", 0)) + counters_hit
		stats["total_dodges"] = int(stats.get("total_dodges", 0)) + dodges
		stats["total_knockdowns"] = int(stats.get("total_knockdowns", 0)) + knockdowns
		stats["total_moves_survived"] = int(stats.get("total_moves_survived", 0)) + moves_total
		stats["best_hold_secs"] = maxf(float(stats.get("best_hold_secs", 0.0)), best_hold_secs)
		stats["best_hold_pct"] = maxi(int(stats.get("best_hold_pct", 0)), hold_pct)
		stats["best_moves_survived"] = maxi(int(stats.get("best_moves_survived", 0)), best_events)
	if owner_bout:
		pass   # the hold belongs to the rival catcher
	elif m.get("clean", false) or (won and knockdowns == 0 and int(m.get("horn_counters_missed", 0)) == 0 and best_events >= target_events and thrown_count == 0):
		stats["perfect_holds"] = int(stats.get("perfect_holds", 0)) + 1
	elif won and best_events >= target_events and thrown_count == 0:
		# Also count clean single-grab undefeated hold as unbroken clench
		if grips == 1:
			stats["perfect_holds"] = int(stats.get("perfect_holds", 0)) + 1

	var b := assigned_bull()
	var bull_name := "Kaalai"
	var bull_id := selected
	if not b.is_empty():
		bull_name = str(b.name)
		bull_id = int(b.id)
		b.hunger = maxi(mini(int(b.hunger), config.day_hunger_floor), int(b.hunger) - config.round_hunger_cost)
		b.health = maxi(10, int(b.health) - config.round_health_cost)
		b["fatigue"] = mini(100, int(b.get("fatigue", 0)) + config.match_strain)
		b.mood = clampi(int(b.mood) + (config.round_loss_mood_delta if bull_won else config.round_win_mood_delta), 0, 100)
		b["matches"] = int(b.get("matches", 0)) + 1
		if not bull_won:
			b["wins"] = int(b.get("wins", 0)) + 1
		else:
			b["bull_victories"] = int(b.get("bull_victories", 0)) + 1
		b["arena_rep"] = int(b.get("arena_rep", 0)) + (3 if bull_won else 1)
		b["best_hold_pct"] = maxi(int(b.get("best_hold_pct", 0)), hold_pct)
		var ev_title := ev.title if ev != null else "Arena"
		BullData.append_history(b, "Day %d · %s — %s (%d%% hold)" % [day, ev_title, "escaped" if bull_won else "held", hold_pct])

	# Track per-event records
	if ev != null:
		var rec: Dictionary = event_records.get(ev.id, {"entries": 0, "wins": 0, "best_hold_pct": 0, "last_day": day})
		rec["entries"] = int(rec.get("entries", 0)) + 1
		if won:
			rec["wins"] = int(rec.get("wins", 0)) + 1
		rec["best_hold_pct"] = maxi(int(rec.get("best_hold_pct", 0)), hold_pct)
		rec["last_day"] = day
		event_records[ev.id] = rec

	# Performance label
	var perf := "Outmatched"
	if owner_bout:
		perf = "Untouched" if won and grips == 0 else ("Broke Free" if won else "Held at the Hump")
	elif won:
		if counters_hit > 0 and thrown_count == 0:
			perf = "Gold Vaagai"
		elif grips == 1:
			perf = "Clean Clench"
		else:
			perf = "Vaagai Victory"
	elif hold_pct >= 50:
		perf = "Strong Hold"
	elif grips > 0:
		perf = "Brave Attempt"

	# Career history entry
	var hist_entry := {
		"day": day,
		"event_id": ev.id if ev != null else "arena",
		"event_name": ev.title if ev != null else "Arena",
		"bull_id": bull_id,
		"bull_name": bull_name,
		"won": won,
		"reason": str(m.get("reason", "")),
		"grips": grips,
		"best_hold_pct": hold_pct,
		"best_hold_secs": snapped(best_hold_secs, 0.1),
		"moves_survived": best_events,
		"counters": counters_hit,
		"xp": xp_gain,
		"coins": coin_gain,
		"rep": rep_gain,
		"performance": perf
	}
	career_history.push_front(hist_entry)
	if career_history.size() > 50:
		career_history.resize(50)

	var unlocked_now := evaluate_achievements(false)
	var after_tier := current_tier_index()
	var tier_up := after_tier > before_tier
	if tier_up:
		push_notification("Career Tier Unlocked: %s!" % tier_name(after_tier))

	last_reward = {
		"won": won,
		"reason": str(m.get("reason", "")),
		"performance": perf,
		"grips": grips,
		"best_hold_secs": best_hold_secs,
		"best_hold_pct": hold_pct,
		"best_events": best_events,
		"hold_events_target": target_events,
		"moves_survived_total": moves_total,
		"horn_counters_hit": counters_hit,
		"dodges_performed": dodges,
		"knockdowns": knockdowns,
		"duration": duration,
		"passes": passes,
		"xp": xp_gain,
		"coins": coin_gain,
		"rep": rep_gain,
		"bonus_xp": bonus_xp,
		"bonus_coins": bonus_coins,
		"bonus_rep": bonus_rep,
		"level_up": level() > before_lvl,
		"level": level(),
		"tier_up": tier_up,
		"tier_name": tier_name(after_tier),
		"achievements_unlocked": unlocked_now,
		"event_name": ev.title if ev != null else "Arena",
		"bull_name": bull_name
	}
	save()
	return last_reward

func next_day():
	day += 1
	care_points = config.daily_care_points
	train_points = config.daily_train_points
	var hungry_warnings: Array[String] = []
	for b in bulls:
		# A day passes. An animal gets ready to eat again and heals a little. It never starves.
		b.hunger = maxi(mini(int(b.hunger), config.day_hunger_floor), int(b.hunger) - config.daily_hunger_drain)
		b.health = mini(100, int(b.health) + config.daily_health_well_fed_delta)
		if int(b.hunger) <= config.day_hunger_floor:
			hungry_warnings.append(str(b.name))
	roll_market()
	push_notification("Day %d dawned. Sandhai market stock refreshed." % day)
	for ev in events:
		if ev.repeat_every_days > 1 and ev.is_active_on_day(day) and ev.min_level <= level():
			push_notification("Festival active today: %s!" % ev.title)
			break
	if not hungry_warnings.is_empty():
		push_notification("%s would like to eat." % ", ".join(hungry_warnings))
	save()

func get_stat_value(stat_key: String) -> int:
	match stat_key:
		"wins":
			return wins
		"rounds":
			return rounds
		"tier":
			return current_tier_index() + 1
		"max_uravu":
			var m := 0
			for b in bulls:
				m = maxi(m, int(b.get("uravu", 0)))
			return m
		"ladder_rank":
			return career.get("champions", []).size()
		"total_escapes":
			return int(career.get("escapes", 0))
		"stars", "best_streak", "strong_wins", "bull_streak", "homegrown":
			return int(career.get(stat_key, 0))
		"open_palamedu", "open_alanganallur":
			return int(stat_key.trim_prefix("open_") in career.rec.open)
		"cup_local", "cup_palamedu", "cup_alanganallur":
			return int(stat_key.trim_prefix("cup_") in career.cups_won)
		"bull_palamedu", "bull_alanganallur":
			return int(bulls.any(func(b: Dictionary) -> bool: return stat_key.trim_prefix("bull_") in b.get("rec", {}).get("open", [])))
		"best_hold_int":
			return int(float(stats.get("best_hold_secs", 0.0)))
		_:
			return int(stats.get(stat_key, 0))

func evaluate_achievements(should_save: bool = true) -> Array[Dictionary]:
	var newly_unlocked: Array[Dictionary] = []
	for a in achievement_defs:
		if achievements_unlocked.has(a.id):
			continue
		if get_stat_value(a.stat_key) >= a.target_value:
			achievements_unlocked[a.id] = {"day": day}
			if not Ledger.post("ach:" + a.id, a.reward_coins, a.title):
				continue
			if a.stat_key in ARENA_STATS:   # only arena results build reputation and levels
				xp += a.reward_xp
				reputation += a.reward_rep
			newly_unlocked.append({
				"id": a.id,
				"title": a.title,
				"coins": a.reward_coins,
				"xp": a.reward_xp,
				"rep": a.reward_rep
			})
			push_notification("Achievement Unlocked: %s (+%d coins)" % [a.title, a.reward_coins])
			achievement_unlocked.emit(a)
			toast_requested.emit("Achievement: %s!" % a.title, "achievement")
	if should_save and not newly_unlocked.is_empty():
		save()
	return newly_unlocked

func push_notification(msg: String):
	if msg.strip_edges() == "":
		return
	notifications.push_front({"day": day, "text": msg})
	if notifications.size() > 12:
		notifications.resize(12)

# Settings & Accessibility helpers
func camera_shake_scale() -> float:
	return clampf(float(settings.get("camera_shake", 1.0)), 0.0, 1.5)

func flash_scale() -> float:
	return 0.25 if bool(settings.get("reduced_flash", false)) else 1.0

func apply_settings():
	for k in DEFAULT_SETTINGS:
		if not settings.has(k):
			settings[k] = DEFAULT_SETTINGS[k]
	var loc := str(settings.get("language", "en"))
	TranslationServer.set_locale(loc)
	VVTheme.apply_settings(get_tree(), bool(settings.get("large_text", false)), bool(settings.get("high_contrast", false)))
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("set_volumes"):
		audio.set_volumes(float(settings.get("music_volume", 0.65)), float(settings.get("sfx_volume", 0.85)))
	# Frame rate & VSync
	var use_vsync := bool(settings.get("vsync", true))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if use_vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(settings.get("fps_limit", 60))
	# Graphics quality (MSAA & directional shadow resolution)
	var qual := clampi(int(settings.get("graphics_quality", 1)), 0, 2)
	var vp := get_tree().root
	if vp:
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][qual]
	var shadow_sizes := [2048, 4096, 4096]
	RenderingServer.directional_shadow_atlas_set_size(shadow_sizes[qual], qual >= 2)

func update_setting(key: String, value):
	settings[key] = value
	apply_settings()
	save()

# Navigation helpers

## Revamp north-star guard (Vi, 21 Dec 2026): old screens are unreachable.
## Any legacy route redirects into the revamp router instead.
func _revamp_redirect(scene_path: String) -> bool:
	if scene_path == "res://arena.tscn" and not ArenaPractice.practice:
		scene_path = "res://screens/pre_match.tscn"   # a ranked bout starts only through MatchContract.begin()
	var map := {
		"res://home.tscn": "home",
		"res://screens/splash.tscn": "splash",
		"res://screens/onboarding.tscn": "choose_calf",
		"res://screens/settings.tscn": "settings",
		"res://screens/profile.tscn": "profile",
		"res://screens/achievements.tscn": "profile",
		"res://screens/pre_match.tscn": "arena_select",
		"res://screens/festivals.tscn": "arena_select",
		"res://screens/championships.tscn": "arena_select",
		"res://screens/how_to_play.tscn": "training",
		"res://screens/training_activity.tscn": "training",
		"res://tholuvam.tscn": "tholuvam",
		"res://training.tscn": "training",
		"res://select.tscn": "arena_select",
		"res://sandhai.tscn": "sandai",
	}
	if map.has(scene_path):
		nav_stack.clear()
		current_scene_path = "res://revamp/main.tscn"
		Engine.set_meta("revamp_start", map[scene_path])
		get_tree().change_scene_to_file("res://revamp/main.tscn")
		return true
	return false

func go_to(scene_path: String, push_history: bool = true):
	if _revamp_redirect(scene_path):
		return
	if push_history and current_scene_path != "" and current_scene_path != scene_path:
		if nav_stack.is_empty() or nav_stack.back() != current_scene_path:
			nav_stack.append(current_scene_path)
			if nav_stack.size() > 16:
				nav_stack.pop_front()
	current_scene_path = scene_path
	get_tree().change_scene_to_file(scene_path)

func go_back(fallback: String = "res://revamp/main.tscn"):
	var target := fallback
	while not nav_stack.is_empty():
		var candidate: String = nav_stack.pop_back()
		if candidate != current_scene_path and ResourceLoader.exists(candidate):
			target = candidate
			break
	if _revamp_redirect(target):
		return
	current_scene_path = target
	get_tree().change_scene_to_file(target)

func reset_nav_to(scene_path: String):
	if _revamp_redirect(scene_path):
		return
	nav_stack.clear()
	current_scene_path = scene_path
	get_tree().change_scene_to_file(scene_path)

# Persistence (versioned, atomic write + backup + migration + corrupt recovery)
func get_save_path() -> String:
	var env_path := OS.get_environment("VV_SAVE_PATH").strip_edges()
	return env_path if env_path != "" else DEFAULT_SAVE_PATH

func _no_save_active() -> bool:
	var v := OS.get_environment("VV_NO_SAVE").strip_edges()
	return v != "" and v != "0"

func to_dict() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"coins": coins,
		"xp": xp,
		"reputation": reputation,
		"day": day,
		"care_points": care_points,
		"train_points": train_points,
		"rounds": rounds,
		"wins": wins,
		"selected": selected,
		"next_id": next_id,
		"bulls": bulls.filter(func(x): return not x.get("test", false)),
		"market": market,
		"profile": profile,
		"stats": stats,
		"achievements_unlocked": achievements_unlocked,
		"career_history": career_history,
		"event_records": event_records,
		"settings": settings,
		"career": career,
		"ledger": ledger,
		"food": food,
		"notifications": notifications,
		"active_event_id": active_event_id
	}

## Group the changes of one event into one write.
func begin_batch() -> void:
	_batch += 1

func end_batch() -> void:
	_batch = maxi(0, _batch - 1)
	if _batch == 0:
		save()

func save():
	if _batch > 0:
		return
	if _no_save_active():
		changed.emit()
		return
	var save_path := get_save_path()
	var abs_path := ProjectSettings.globalize_path(save_path)
	var tmp_abs := abs_path + ".tmp"
	var bak_abs := abs_path + ".bak"
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())

	var payload := JSON.stringify(to_dict(), "\t")
	var tf := FileAccess.open(tmp_abs, FileAccess.WRITE)
	if tf == null:
		push_warning("GameState: failed to open temp save file: " + tmp_abs)
		changed.emit()
		return
	tf.store_string(payload)
	tf.flush()
	tf.close()

	# Verify tmp file parses cleanly before overwriting production save
	var check_parse := JSON.new()
	if check_parse.parse(FileAccess.get_file_as_string(tmp_abs)) != OK or typeof(check_parse.data) != TYPE_DICTIONARY:
		push_warning("GameState: temp save validation failed")
		changed.emit()
		return

	if FileAccess.file_exists(abs_path):
		DirAccess.copy_absolute(abs_path, bak_abs)

	var err := DirAccess.rename_absolute(tmp_abs, abs_path)
	if err != OK:
		# Fallback direct write if rename across filesystems fails
		var df := FileAccess.open(abs_path, FileAccess.WRITE)
		if df:
			df.store_string(payload)
			df.flush()
			df.close()
	has_save = true
	changed.emit()

func delete_save_files():
	if _no_save_active():
		return
	var abs_path := ProjectSettings.globalize_path(get_save_path())
	for p in [abs_path, abs_path + ".bak", abs_path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

func _try_parse_save_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var raw_text := FileAccess.get_file_as_string(path)
	if raw_text.strip_edges() == "":
		return {}
	var json := JSON.new()
	if json.parse(raw_text) != OK:
		return {}
	var d = json.data
	if typeof(d) != TYPE_DICTIONARY or not d.has("bulls") or typeof(d["bulls"]) != TYPE_ARRAY or d["bulls"].is_empty():
		return {}
	return d

func load_game() -> bool:
	var save_path := get_save_path()
	var abs_path := ProjectSettings.globalize_path(save_path)
	var bak_abs := abs_path + ".bak"
	var d := _try_parse_save_file(abs_path)
	var used_backup := false
	if d.is_empty():
		var primary_existed := FileAccess.file_exists(abs_path)
		d = _try_parse_save_file(bak_abs)
		if not d.is_empty():
			used_backup = true
			save_notice = "Save file was unreadable; restored from backup."
			if primary_existed:
				DirAccess.copy_absolute(abs_path, abs_path + ".corrupt")
		else:
			if primary_existed:
				DirAccess.copy_absolute(abs_path, abs_path + ".corrupt")
				save_notice = "Save file was corrupted; started fresh defaults."
			return false

	var file_ver := int(d.get("schema_version", 1))
	for k in ["coins", "xp", "reputation", "day", "care_points", "train_points", "rounds", "wins", "selected", "next_id"]:
		if d.has(k):
			set(k, int(d[k]))

	bulls = []
	for raw_b in d.bulls:
		if typeof(raw_b) == TYPE_DICTIONARY:
			bulls.append(BullData.normalize_bull(raw_b, next_id))
			next_id = maxi(next_id, int(bulls.back().id) + 1)
	if bulls.is_empty():
		return false

	var sel_ok := false
	for b in bulls:
		if int(b.id) == selected:
			sel_ok = true
			break
	if not sel_ok:
		selected = int(bulls[0].id)

	market = []
	for raw_m in d.get("market", []):
		if typeof(raw_m) == TYPE_DICTIONARY:
			market.append(BullData.normalize_bull(raw_m, 9000))
	if not d.has("market"):   # an emptied market stays empty until the next day
		roll_market()

	# Migrate v1 -> v2 or hydrate v2 fields safely
	if file_ver < 2:
		profile = _default_profile(true)
		stats = _default_stats()
		achievements_unlocked = {}
		career_history = []
		event_records = {}
		settings = DEFAULT_SETTINGS.duplicate(true)
		notifications = [{"day": day, "text": "Migrated existing save to v2."}]
	else:
		profile = _default_profile(true)
		var p_in = d.get("profile", {})
		if typeof(p_in) == TYPE_DICTIONARY:
			for k in p_in:
				profile[k] = p_in[k]
		stats = _default_stats()
		var s_in = d.get("stats", {})
		if typeof(s_in) == TYPE_DICTIONARY:
			for k in s_in:
				stats[k] = float(s_in[k]) if k == "best_hold_secs" else int(s_in[k])
		achievements_unlocked = d.get("achievements_unlocked", {}) if typeof(d.get("achievements_unlocked", {})) == TYPE_DICTIONARY else {}
		career_history = d.get("career_history", []) if typeof(d.get("career_history", [])) == TYPE_ARRAY else []
		event_records = d.get("event_records", {}) if typeof(d.get("event_records", {})) == TYPE_DICTIONARY else {}
		settings = DEFAULT_SETTINGS.duplicate(true)
		var cfg_in = d.get("settings", {})
		if typeof(cfg_in) == TYPE_DICTIONARY:
			for k in cfg_in:
				settings[k] = cfg_in[k]
		notifications = d.get("notifications", []) if typeof(d.get("notifications", [])) == TYPE_ARRAY else []

	career = Career.fresh()
	var c_in = d.get("career", {})
	if typeof(c_in) == TYPE_DICTIONARY:
		career.merge(c_in, true)
	career = Career.clean(career)
	ledger = Ledger.clean(d.get("ledger", {}))
	food = config.start_food.duplicate()
	if typeof(d.get("food")) == TYPE_DICTIONARY:
		food = {}
		for k in d.food:
			food[k] = int(d.food[k])
	if bool(profile.get("calf_chosen", false)) and not Ledger.seen(FirstGift.REF):
		ledger.refs[FirstGift.REF] = day   # an older career already had its gift
	for a_id in achievements_unlocked:
		ledger.refs["ach:" + str(a_id)] = day
	active_event_id = str(d.get("active_event_id", "village_open"))
	if get_event_by_id(active_event_id) == null and not events.is_empty():
		active_event_id = events[0].id
	schema_version = SCHEMA_VERSION
	has_save = true
	evaluate_achievements(false)
	apply_settings()
	if file_ver < SCHEMA_VERSION and not used_backup and not _no_save_active():
		DirAccess.copy_absolute(abs_path, abs_path + ".v%d" % file_ver)   # the older file is kept
	if used_backup or file_ver < SCHEMA_VERSION:
		save()
	return true

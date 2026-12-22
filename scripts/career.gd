class_name Career
extends RefCounted
## Career rules on top of GameState: first calf, skills, drills, tournament ladder,
## daily quest and gear. All values live in GameState.career and save with it.
## Offline and deterministic: rivals, stock and quests come from seeds.

const SKILLS := ["grip", "speed", "courage", "timing"]
const SKILL_BASE := 40   # a skill of 40 plays exactly like the untrained player

## Tournament ladder (docs/NORTH_STAR.md 05). Win every bout in one run to be champion.
const LADDER := [
	{"id": "ladder_village", "name": "Village Arena", "stars": 2, "fee": 0, "reward": 500, "bulls": 5, "bouts": 2, "base": 34, "skill": 0.30, "badge": "Village Champion"},
	{"id": "ladder_town", "name": "Town Arena", "stars": 3, "fee": 250, "reward": 1200, "bulls": 12, "bouts": 3, "base": 46, "skill": 0.45, "badge": "Town Champion"},
	{"id": "ladder_madurai", "name": "Madurai Arena", "stars": 4, "fee": 500, "reward": 2500, "bulls": 25, "bouts": 3, "base": 60, "skill": 0.62, "badge": "Madurai Champion"},
	{"id": "ladder_alanganallur", "name": "Alanganallur", "stars": 5, "fee": 1000, "reward": 10000, "bulls": 50, "bouts": 4, "base": 74, "skill": 0.78, "badge": "Legend of Alanganallur"},
]
const RIVAL_NAMES := ["Selvam", "Muthu", "Kavin", "Ilango", "Bala", "Durai", "Pandi", "Sundar"]

const DRILLS := [
	{"id": "sprint", "name": "Sprint Run", "icon": "speed", "who": "Bull + Player", "raises": "Speed, Stamina", "desc": "Run beside your bull. Stay at the shoulder for 15 seconds.", "goal": 15.0, "unit": "s"},
	{"id": "hump", "name": "Hump Hold", "icon": "grip", "who": "Bull + Player", "raises": "Strength, Grip", "desc": "Catch the hump and survive 3 moves.", "goal": 3.0, "unit": ""},
	{"id": "dodge", "name": "Dodge Drill", "icon": "dodge", "who": "Player", "raises": "Timing, Courage", "desc": "Read 3 attacks and get clear of each one.", "goal": 3.0, "unit": ""},
	{"id": "care", "name": "Feed and Care", "icon": "feed", "who": "Bull + Player", "raises": "Bond, Health", "desc": "Walk up calmly. Feed, groom and settle your bull.", "goal": 3.0, "unit": ""},
]

## Gear. favour = share added to bout coins. grip and dodge act in the arena.
const GEAR := [
	{"id": "bells", "name": "Brass Bells", "icon": "bell", "for": "bull", "price": 150, "favour": 0.05, "perk": "+5% bout coins"},
	{"id": "horncaps", "name": "Painted Horn Caps", "icon": "horns", "for": "bull", "price": 400, "favour": 0.08, "perk": "+8% bout coins"},
	{"id": "cloth", "name": "Zari Cloth", "icon": "cloth", "for": "bull", "price": 900, "favour": 0.15, "perk": "+15% bout coins"},
	{"id": "towel", "name": "Signal Towel", "icon": "towel", "for": "player", "price": 200, "dodge": 0.15, "perk": "Dodge ready 15% sooner"},
	{"id": "wraps", "name": "Grip Wraps", "icon": "grip", "for": "player", "price": 350, "grip": 0.10, "perk": "Grip drains 10% slower"},
]

const QUESTS := [
	{"id": "hold", "title": "Hold the hump for 8 seconds", "goal": 8, "reward": 60},
	{"id": "drills", "title": "Finish 2 drills", "goal": 2, "reward": 50},
	{"id": "bouts", "title": "Finish 2 arena bouts", "goal": 2, "reward": 60},
	{"id": "wins", "title": "Win an arena bout", "goal": 1, "reward": 80},
	{"id": "stars", "title": "Earn 3 stars", "goal": 3, "reward": 80},
]

static func gs() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("GameState")

static func fresh() -> Dictionary:
	return {"skills": {"grip": 40, "speed": 40, "courage": 40, "timing": 40}, "run": {}, "champions": [],
		"stars": 0, "escapes": 0, "tournaments": 0, "best": {}, "gear": {}, "player_worn": [], "quest": {}, "palette": "",
		"calf_seed": 0}

## JSON turns integers into floats and a hand-edited save can hold anything. Normalise once on load.
static func clean(c: Dictionary) -> Dictionary:
	var out := fresh()
	for k in out:
		if c.has(k) and (typeof(c[k]) == typeof(out[k]) or (typeof(c[k]) == TYPE_FLOAT and typeof(out[k]) == TYPE_INT)):
			out[k] = c[k]
	for k in ["stars", "escapes", "tournaments", "calf_seed"]:
		out[k] = int(out[k])
	for k in SKILLS:
		out.skills[k] = clampi(int(out.skills.get(k, SKILL_BASE)), 0, 100)
	for k in out.gear:
		out.gear[k] = int(out.gear[k])
	for k in out.run:
		if typeof(out.run[k]) == TYPE_FLOAT:
			out.run[k] = int(out.run[k])
	if not out.run.is_empty() and (not out.run.has("mode") or int(out.run.get("arena", -1)) < 0 or int(out.run.get("arena", 9)) >= LADDER.size()):
		out.run = {}
	for k in out.quest:
		if typeof(out.quest[k]) == TYPE_FLOAT:
			out.quest[k] = int(out.quest[k])
	return out

# --- First calf -----------------------------------------------------------------------

static func is_first_run() -> bool:
	return not bool(gs().profile.get("calf_chosen", false))

## The same two calves until one is chosen, so a restart cannot reroll them. They never share a name, coat or temperament.
static func calf_pair() -> Array:
	var g := gs()
	if int(g.career.calf_seed) == 0:
		g.career.calf_seed = randi_range(10000, 60000)
	var s: int = g.career.calf_seed
	var a := BullData.from_seed(s, 40, "", 1)
	var b := a
	var k := 1
	while b.name == a.name or b.coat == a.coat or b.temperament == a.temperament:
		b = BullData.from_seed(s + k * 131, 40, "", 1)
		k += 1
	return [a, b]

static func choose_calf(calf: Dictionary) -> Dictionary:
	var g := gs()
	var kept: bool = g.has_save and g.rounds > 0   # an older career keeps its bulls, coins and history
	var b: Dictionary = g.make_bull(calf.name, {}, calf.duplicate(true))
	b["id"] = g.next_id - 1
	BullData.append_history(b, "Day %d · Chosen in the grazing field" % g.day)
	if kept:
		g.bulls.push_front(b)
	else:
		g.bulls = [b]
	g.selected = b.id
	g.profile["calf_chosen"] = true
	g.profile["onboarding_done"] = true
	g.save()
	return b

# --- Player skills --------------------------------------------------------------------

static func skill(k: String) -> int:
	return int(gs().career.skills.get(k, SKILL_BASE))

## Signed share from the neutral value: 40 gives 0, 100 gives 1.
static func edge(k: String) -> float:
	return (skill(k) - SKILL_BASE) / 60.0

static func raise_skill(k: String, n: int) -> int:
	var old := skill(k)
	gs().career.skills[k] = mini(100, old + n)
	return skill(k) - old

# --- Tournament ladder ----------------------------------------------------------------

static func arena(i: int) -> Dictionary:
	return LADDER[clampi(i, 0, LADDER.size() - 1)]

static func unlocked(i: int) -> bool:
	return i == 0 or LADDER[i - 1].id in gs().career.champions

static func run() -> Dictionary:
	return gs().career.run

static func running_at(i: int, mode: String) -> bool:
	var r := run()
	return not r.is_empty() and int(r.arena) == i and str(r.mode) == mode

## Why the player cannot enter now. Empty text means he can.
static func blocked(i: int, mode: String) -> String:
	var g := gs()
	if not unlocked(i):
		return "Win %s to unlock" % LADDER[i - 1].name
	if mode == "owner":
		var b: Dictionary = g.bull()
		if int(b.get("health", 0)) < 25:
			return "%s is hurt. Rest or care first" % b.name
		if int(b.get("hunger", 0)) < 15:
			return "%s is hungry. Feed first" % b.name
	if not running_at(i, mode) and g.coins < int(LADDER[i].fee):
		return "You need %d coins" % int(LADDER[i].fee)
	return ""

static func enter(i: int, mode: String) -> Dictionary:
	var why := blocked(i, mode)
	if why != "":
		return {"ok": false, "message": why}
	var g := gs()
	if not running_at(i, mode):
		g.coins -= int(LADDER[i].fee)
		g.career.tournaments += 1
		g.career.run = {"arena": i, "mode": mode, "bout": 1, "seed": randi_range(10000, 90000)}
	prepare_bout()
	g.save()
	return {"ok": true, "message": ""}

## Sets the bull, mode and event for the next bout from the active run.
static func prepare_bout() -> void:
	var g := gs()
	var r := run()
	if r.is_empty():
		return
	var a := arena(r.arena)
	g.match_mode = r.mode
	g.active_event_id = a.id
	g.match_reward_claimed = false
	if r.mode == "owner":
		g.match_bull = g.bull()
	else:
		var m := BullData.from_seed(int(r.seed) + int(r.bout) * 977, int(a.base) + (int(r.bout) - 1) * 5, "", 3 + int(r.arena))
		m["id"] = 7000 + int(r.bout)
		g.match_bull = m

static func rival_name() -> String:
	var r := run()
	return RIVAL_NAMES[(int(r.get("seed", 0)) + int(r.get("bout", 0))) % RIVAL_NAMES.size()]

static func rival_skill() -> float:
	var r := run()
	return clampf(float(arena(int(r.get("arena", 0))).skill) + 0.05 * (int(r.get("bout", 1)) - 1), 0.1, 0.92)

static func bout_stars(m: Dictionary, mode: String) -> int:
	if not bool(m.get("won", false)):
		return 0
	if mode == "owner":
		return 1 + int(int(m.get("best_events", 0)) < 3) + int(int(m.get("grips", 0)) == 0)
	return 1 + int(int(m.get("knockdowns", 0)) == 0) + int(int(m.get("grips", 9)) <= 1)

## Records a bout, then moves the run on. The result dictionary drives the victory screen.
static func finish_bout(m: Dictionary) -> Dictionary:
	var g := gs()
	if g.match_reward_claimed:
		return g.last_reward
	var r := run()
	var mode: String = g.match_mode
	var mine: Dictionary = g.match_bull if mode == "owner" else {}
	var before: int = g.level()
	var rw: Dictionary = g.record_match_result(m)
	var stars := bout_stars(m, mode)
	rw["mode"] = mode
	rw["stars"] = stars
	rw["champion"] = false
	rw["arena"] = int(r.get("arena", 0))
	rw["bout"] = int(r.get("bout", 1))
	rw["bouts"] = int(arena(rw.arena).bouts)
	var favour := 0.0
	for id in g.bull().get("worn", []):
		favour += float(gear(id).get("favour", 0.0))
	var extra := int(round(int(rw.coins) * favour))
	rw["favour"] = extra
	rw.coins = int(rw.coins) + extra
	g.coins += extra
	g.career.stars += stars
	if mode == "owner" and rw.won:
		g.career.escapes += 1
	if not mine.is_empty():
		mine["stars"] = int(mine.stars) + stars
		mine["bull_xp"] = int(mine.bull_xp) + (30 if rw.won else 12)
	if not r.is_empty():
		if not rw.won:
			g.career.run = {}
		elif int(r.bout) >= int(rw.bouts):
			var a := arena(r.arena)
			rw.champion = true
			rw["prize"] = int(a.reward)
			g.coins += int(a.reward)
			if not a.id in g.career.champions:
				g.career.champions.append(a.id)
			if not mine.is_empty():
				mine.titles.append(a.badge)
				BullData.append_history(mine, "Day %d · %s" % [g.day, a.badge])
			g.career.run = {}
		else:
			r.bout = int(r.bout) + 1
	quest_add("bouts", 1)
	if rw.won:
		quest_add("wins", 1)
	quest_add("stars", stars)
	if mode == "catcher":
		quest_best("hold", int(float(m.get("best_hold_secs", 0.0))))
	rw.achievements_unlocked.append_array(g.evaluate_achievements(false))
	rw["level_up"] = g.level() > before
	rw["level"] = g.level()
	g.last_reward = rw
	g.save()
	return rw

# --- Drills ---------------------------------------------------------------------------

static func drill(id: String) -> Dictionary:
	for d in DRILLS:
		if d.id == id:
			return d
	return {}

static func drill_blocked(id: String) -> String:
	var g := gs()
	if int(g.train_points) <= 0:
		return "No energy left today. Rest until tomorrow"
	if id != "care" and int(g.bull().get("hunger", 0)) < 10:
		return "%s is hungry. Do Feed and Care first" % g.bull().name
	return ""

static func begin_drill(id: String) -> void:
	var g := gs()
	g.match_mode = "catcher"
	g.match_bull = g.bull()

## amount is the raw result in the drill's own unit. Better work gives a better gain.
static func finish_drill(id: String, amount: float) -> Dictionary:
	var g := gs()
	var d := drill(id)
	var b: Dictionary = g.bull()
	var score := clampf(amount / float(d.goal), 0.0, 1.0)
	var lvl: int = g.level()
	var fit := BullData.condition_factor(b)
	var n := 0 if score < 0.15 else 1 + int(round(4.0 * score * fit))
	var half := int(ceil(n / 2.0))
	var gains: Array = []
	var bull_gain := func(label: String, key: String, v: int) -> void:
		var old := int(b[key])
		b[key] = mini(100, old + v)
		if int(b[key]) > old:
			gains.append([label, old, int(b[key])])
	var man_gain := func(label: String, key: String, v: int) -> void:
		var old := skill(key)
		if raise_skill(key, v) > 0:
			gains.append([label, old, skill(key)])
	match id:
		"sprint":
			bull_gain.call("Bull speed", "speed", n)
			bull_gain.call("Bull stamina", "stamina", half)
			man_gain.call("Your speed", "speed", half)
		"hump":
			bull_gain.call("Bull strength", "strength", n)
			man_gain.call("Your grip", "grip", n)
		"dodge":
			man_gain.call("Your timing", "timing", n)
			man_gain.call("Your courage", "courage", half)
			bull_gain.call("Bull mind", "arivu", half)
		"care":
			var stage := int(floor(amount + 0.01))
			if stage >= 1: bull_gain.call("Fed", "hunger", 45)
			if stage >= 2: bull_gain.call("Health", "health", 18)
			if stage >= 3: bull_gain.call("Mood", "mood", 18)
			bull_gain.call("Bond", "uravu", n)
			g.stats["total_cares"] = int(g.stats.get("total_cares", 0)) + 1
	BullData.sync_body(b)
	b["personality"] = BullData.derive_personality(b)
	if id != "care":
		b["hunger"] = maxi(0, int(b.hunger) - 10)
	b["bull_xp"] = int(b.bull_xp) + 6 + int(round(8 * score))
	g.train_points = maxi(0, int(g.train_points) - 1)
	var xp_gain := 6 + int(round(10 * score))
	g.xp += xp_gain
	g.stats["total_trainings"] = int(g.stats.get("total_trainings", 0)) + 1
	var record := amount > float(g.career.best.get(id, 0.0))
	if record:
		g.career.best[id] = snappedf(amount, 0.1)
	quest_add("drills", 1)
	BullData.append_history(b, "Day %d · %s %d%%" % [g.day, d.name, int(round(score * 100))])
	var out := {"drill": id, "score": score, "amount": amount, "gains": gains, "xp": xp_gain, "record": record,
		"unlocked": g.evaluate_achievements(false), "level_up": g.level() > lvl, "level": g.level()}
	g.last_train_feedback = out
	g.save()
	return out

# --- Daily quest ----------------------------------------------------------------------

static func quest() -> Dictionary:
	var g := gs()
	var q: Dictionary = g.career.quest
	if int(q.get("day", 0)) != int(g.day):
		q = {"day": int(g.day), "progress": 0, "done": false}
		g.career.quest = q
	var def: Dictionary = QUESTS[(int(g.day) - 1) % QUESTS.size()]
	return {"id": def.id, "title": def.title, "goal": def.goal, "reward": def.reward, "progress": mini(int(q.progress), int(def.goal)), "done": bool(q.done)}

static func quest_add(id: String, n: int) -> void:
	if quest().id == id:
		_quest_set(int(gs().career.quest.progress) + n)

static func quest_best(id: String, v: int) -> void:
	if quest().id == id:
		_quest_set(maxi(int(gs().career.quest.progress), v))

static func _quest_set(v: int) -> void:
	var g := gs()
	var q := quest()
	g.career.quest.progress = v
	if v >= int(q.goal) and not q.done:
		g.career.quest.done = true
		g.coins += int(q.reward)
		g.push_notification("Daily quest done: %s (+%d coins)" % [q.title, q.reward])

# --- Gear -----------------------------------------------------------------------------

static func gear(id: String) -> Dictionary:
	for x in GEAR:
		if x.id == id:
			return x
	return {}

static func owned(id: String) -> bool:
	return int(gs().career.gear.get(id, 0)) > 0

static func worn(id: String) -> bool:
	var g := gs()
	return id in (g.bull().get("worn", []) if gear(id).get("for", "") == "bull" else g.career.player_worn)

static func buy_gear(id: String) -> Dictionary:
	var g := gs()
	var x := gear(id)
	if x.is_empty() or owned(id):
		return {"ok": false, "message": "You already own this"}
	if g.coins < int(x.price):
		return {"ok": false, "message": "You need %d coins" % int(x.price)}
	g.coins -= int(x.price)
	g.career.gear[id] = 1
	toggle_gear(id)
	return {"ok": true, "message": "%s bought and worn" % x.name}

## Each item exists once. Putting it on one bull takes it off the others.
static func toggle_gear(id: String) -> void:
	var g := gs()
	if not owned(id):
		return
	var was := worn(id)
	if gear(id)["for"] == "bull":
		for b in g.bulls:
			b.worn.erase(id)
		if not was:
			g.bull().worn.append(id)
	elif was:
		g.career.player_worn.erase(id)
	else:
		g.career.player_worn.append(id)
	g.save()

## A sold bull leaves its gear with the player.
static func return_gear(b: Dictionary) -> void:
	b["worn"] = []

static func player_wears(id: String) -> bool:
	return id in gs().career.player_worn

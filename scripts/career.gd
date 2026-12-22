class_name Career
extends RefCounted
## Career rules on top of GameState: first animal, skills, lessons, the bout as Veeran
## and gear. All values live in GameState.career and save with it.
## Offline and deterministic: rivals and stock come from seeds.

const SKILLS := ["grip", "speed", "courage", "timing"]
const SKILL_BASE := 40   # a skill of 40 plays exactly like the untrained player

const RIVAL_NAMES := ["Selvam", "Muthu", "Kavin", "Ilango", "Bala", "Durai", "Pandi", "Sundar"]

## Gear. favour = share added to bout coins. Nothing here changes a bout.
const GEAR := [
	{"id": "bells", "name": "Brass Bells", "icon": "bell", "for": "bull", "price": 150, "favour": 0.05, "perk": "+5% bout coins"},
	{"id": "cloth", "name": "Zari Cloth", "icon": "cloth", "for": "bull", "price": 900, "favour": 0.15, "perk": "+15% bout coins"},
	{"id": "rope_red", "name": "Red Rope", "icon": "bond", "for": "bull", "price": 60, "perk": "For the look", "slot": "rope", "color": "accent", "color2": "base"},
	{"id": "rope_gold", "name": "Gold Rope", "icon": "bond", "for": "bull", "price": 120, "perk": "For the look", "slot": "rope", "color": "gold", "color2": "crimson"},
	{"id": "rope_sky", "name": "Sky Rope", "icon": "bond", "for": "bull", "price": 90, "perk": "For the look", "slot": "rope", "color": "ice", "color2": "base"},
	{"id": "horncaps", "name": "Painted Horn Caps", "icon": "horns", "for": "bull", "price": 400, "favour": 0.08, "perk": "+8% bout coins", "slot": "horn"},
	{"id": "horn_sky", "name": "Sky Horn Tips", "icon": "horns", "for": "bull", "price": 180, "perk": "For the look", "slot": "horn", "paint": "tips", "color": "ice", "color2": "gold"},
	{"id": "horn_gold", "name": "Gold Horn Rings", "icon": "horns", "for": "bull", "price": 260, "perk": "For the look", "slot": "horn", "paint": "rings", "color": "gold", "color2": "accent"},
	{"id": "towel", "name": "Signal Towel", "icon": "towel", "for": "player", "price": 200, "perk": "For the look"},
	{"id": "wraps", "name": "Grip Wraps", "icon": "grip", "for": "player", "price": 350, "perk": "For the look"},
]

static func gs() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("GameState")

static func fresh() -> Dictionary:
	return {"skills": {"grip": 40, "speed": 40, "courage": 40, "timing": 40}, "run": {}, "champions": [],
		"stars": 0, "escapes": 0, "tournaments": 0, "best": {}, "gear": {}, "player_worn": [], "palette": "",
		"calf_seed": 0, "rec": Arenas.fresh_record(), "queues": {}, "met": {}, "fate": 0,
		"streak": 0, "best_streak": 0, "strong_wins": 0, "drilled": {},
		"regs": [], "cup": {}, "cups_won": [], "bull_streak": 0, "homegrown": 0}

## JSON turns integers into floats and a hand-edited save can hold anything. Normalise once on load.
static func clean(c: Dictionary) -> Dictionary:
	var out := fresh()
	for k in out:
		if c.has(k) and (typeof(c[k]) == typeof(out[k]) or (typeof(c[k]) == TYPE_FLOAT and typeof(out[k]) == TYPE_INT)):
			out[k] = c[k]
	for k in ["stars", "escapes", "tournaments", "calf_seed", "fate", "streak", "best_streak", "strong_wins", "bull_streak", "homegrown"]:
		out[k] = int(out[k])
	for k in SKILLS:
		out.skills[k] = clampi(int(out.skills.get(k, SKILL_BASE)), 0, 100)
	for k in out.gear:
		out.gear[k] = int(out.gear[k])
	for k in out.run:
		if typeof(out.run[k]) == TYPE_FLOAT:
			out.run[k] = int(out.run[k])
	# A run of the old four-arena ladder has no opponent of the new kind. It ends without cost.
	if not out.run.is_empty() and not out.run.has("id"):
		out.run = {}
	out.rec = Arenas.clean_record(out.rec)
	# Titles won on the old ladder keep their arenas open.
	for pair in [["ladder_village", "palamedu"], ["ladder_town", "alanganallur"]]:
		if pair[0] in out.champions:
			for id in ["local", pair[1]]:
				if not id in out.rec.open:
					out.rec.open.append(id)
	return out

# --- First calf -----------------------------------------------------------------------

static func is_first_run() -> bool:
	return FirstGift.stage() != "home"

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

# --- The bout as Veeran ----------------------------------------------------------------
## career.run is the open ticket: {id, arena, mode, bout, seed, opp, live}. It survives a relaunch.
## live: the ranked bout is in progress. Only MatchContract.begin() sets it, and only a live bout can have a result.
## The owner mode of the arena (BoutModes) is kept but no longer used: an owner does not intervene (spec 11).

static func run() -> Dictionary:
	return gs().career.run

static func running_at(i: int, mode: String = "catcher") -> bool:
	var r := run()
	return not r.is_empty() and int(r.arena) == i and str(r.mode) == mode

static func enter(i: int, mode: String = "catcher") -> Dictionary:
	var g := gs()
	if not Arenas.is_open(i):
		return {"ok": false, "message": "This arena is not open to you yet."}
	if Tournament.running() and int(Tournament.cup().arena) != i:
		return {"ok": false, "message": "Finish your tournament first."}
	if not running_at(i, mode):
		var id := Ledger.next_id("run")
		g.career.run = {"id": id, "arena": i, "mode": mode, "bout": 1, "seed": absi(hash(id + str(g.career.fate))) % 90000 + 1, "opp": Opponents.next_id(Arenas.at(i).id)}
	prepare_bout()
	g.save()
	return {"ok": true, "message": ""}

## Sets the hidden bull and the event of the open ticket.
static func prepare_bout() -> void:
	var g := gs()
	var r := run()
	if r.is_empty():
		return
	g.match_mode = r.mode
	g.active_event_id = "ring_" + str(Arenas.at(r.arena).id)
	g.match_reward_claimed = false
	g.match_bull = Opponents.masked(str(r.opp))

static func bout_begins() -> void:
	if run().is_empty():
		return
	run()["live"] = true
	gs().save()

## At launch: a bout that was in progress has no result, so the game ended inside it. That is one loss.
## The loss and the closed ticket are one write, so it cannot count twice.
static func recover_bout() -> bool:
	if not run().get("live", false):
		return false
	prepare_bout()
	finish_bout({"winner": "bull", "reason": "quit"})
	return true

static func rival_name() -> String:
	return RIVAL_NAMES[int(run().get("seed", 0)) % RIVAL_NAMES.size()]

static func rival_skill() -> float:
	return clampf(float(Arenas.at(int(run().get("arena", 0))).rival), 0.1, 0.92)

## One star for the win, one for no failed counter, one for a long grip. A value not recorded gives no star.
static func bout_stars(res: Dictionary) -> int:
	if res.winner != "veeran":
		return 0
	return 1 + int(res.failed_counters != null and int(res.failed_counters) == 0) + int(res.grip_seconds != null and float(res.grip_seconds) >= gs().config.star_grip_seconds)

## The arena calls this once with its raw result. One ticket is paid once, also after a relaunch.
## The returned dictionary is the whole report.
static func finish_bout(m: Dictionary) -> Dictionary:
	var g := gs()
	var r := run()
	if not r.get("live", false) or g.match_reward_claimed or not Ledger.post("match:" + str(r.id), 0, "Bout"):
		return g.last_reward
	g.begin_batch()
	var i := int(r.arena)
	var before: int = g.level()
	var res := MatchContract.result(m)
	var won: bool = res.winner == "veeran"
	var played: bool = res.reason != "quit"   # a quit is a loss, but it pays nothing and moves nothing else on
	var rw: Dictionary = g.record_match_result(MatchContract.record_input(res, g.active_event_id))
	var stars := bout_stars(res)
	g.career.stars += stars
	g.career.streak = int(g.career.streak) + 1 if won else 0
	g.career.best_streak = maxi(int(g.career.best_streak), int(g.career.streak))
	var met := Opponents.remember(str(r.opp), won, g.match_bull.get("engine", {}))
	Opponents.advance(Arenas.at(i).id)
	var foe := Opponents.bull(str(r.opp))
	var opened := Arenas.add_result(g.career.rec, i, won)
	if won and Opponents.is_strong(foe, Arenas.at(i).id):
		g.career.strong_wins += 1
	for x in (g.bulls if played else []):   # the animals at home rest while you are away
		x["fatigue"] = maxi(0, int(x.fatigue) - g.config.match_rest)
		Animal.sync(x)
	g.career.run = {}
	var in_cup := Tournament.running()
	if in_cup:
		Tournament.bout_done(won)
	rw["cup"] = in_cup
	rw["regs"] = Registry.resolve_all() if played else []   # registered bulls get their result now
	rw.merge({"mode": "catcher", "stars": stars, "arena": i, "contract": res, "foe": foe, "met": met, "opened": opened, "favour": 0}, true)
	var favour := 0.0
	for id in g.bull().get("worn", []):
		favour += float(gear(id).get("favour", 0.0))
	rw.favour = int(round(int(rw.coins) * favour))
	Ledger.post("favour:" + str(r.id), rw.favour, "Crowd favour")
	var h: Dictionary = g.career_history[0]
	h.merge({"bull_name": foe.name, "opp": r.opp, "event_name": Arenas.at(i).name, "contract": res}, true)
	rw.bull_name = foe.name
	if played:
		FirstGift.mark("arena")
	rw.achievements_unlocked.append_array(g.evaluate_achievements(false))
	rw["level_up"] = g.level() > before
	rw["level"] = g.level()
	g.last_reward = rw
	g.end_batch()
	return rw

# --- Lessons ----------------------------------------------------------------------------

static func drill(id: String) -> Dictionary:
	for d in gs().config.lessons:
		if d.id == id:
			return d
	return {}

static func drill_blocked(id: String) -> String:
	var b: Dictionary = gs().bull()
	if id != "care" and int(b.get("fatigue", 0)) >= 85:
		return "%s is tired. Care for him in the Tholuvam first." % b.name
	return ""

static func begin_drill(_id: String) -> void:
	var g := gs()
	g.match_mode = "catcher"
	g.match_bull = g.bull()

## How often this lesson was done today with this animal. Later times teach less.
static func times_today(id: String) -> int:
	var d: Dictionary = gs().career.drilled
	return int(d.get("n", {}).get("%s:%d" % [id, int(gs().bull().id)], 0)) if int(d.get("day", 0)) == int(gs().day) else 0

static func repeat_share(id: String) -> float:
	var steps: Array = gs().config.lesson_repeat
	return float(steps[mini(times_today(id), steps.size() - 1)])

## amount is the raw result in the lesson's own unit. A better score teaches more; a failed lesson teaches little.
static func finish_drill(id: String, amount: float) -> Dictionary:
	var g := gs()
	var d := drill(id)
	var b: Dictionary = g.bull()
	var score := clampf(amount / float(d.goal), 0.0, 1.0)
	var passed: bool = score >= g.config.lesson_pass
	var share := score * repeat_share(id) * (1.0 if passed else 0.35)
	var gains: Array = []
	var names := {"strength": "Strength", "speed": "Speed", "stamina": "Stamina", "agility": "Agility", "arivu": "Intelligence", "iyal": "Temper"}
	for k in d.bull:
		var old := int(b[k])
		Animal.learn(b, k, float(d.bull[k]) * share * float(g.config.lesson_temper.get(b.temperament, {}).get(k, 1.0)))
		if int(b[k]) != old:
			gains.append([names[k], old, int(b[k])])
	for k in d.man:
		var old := skill(k)
		if raise_skill(k, int(round(int(d.man[k]) * share))) > 0:
			gains.append(["Your " + k, old, skill(k)])
	if d.has("bond"):
		var old := int(b.uravu)
		b.uravu = mini(100, old + int(round(int(d.bond) * share)))
		if int(b.uravu) > old:
			gains.append(["Bond", old, int(b.uravu)])
	if times_today(id) == 0:
		Animal.count(b, "train")
	if int(g.career.drilled.get("day", 0)) != int(g.day):
		g.career.drilled = {"day": int(g.day), "n": {}}
	g.career.drilled.n["%s:%d" % [id, int(b.id)]] = times_today(id) + 1
	b["lessons"] = int(b.lessons) + 1
	if id != "care":
		b["hunger"] = maxi(mini(int(b.hunger), g.config.day_hunger_floor), int(b.hunger) - 10)
		b["fatigue"] = mini(100, int(b.fatigue) + g.config.lesson_fatigue)
	Animal.sync(b)
	g.stats["total_trainings"] = int(g.stats.get("total_trainings", 0)) + 1
	var record := amount > float(g.career.best.get(id, 0.0))
	if record:
		g.career.best[id] = snappedf(amount, 0.1)
	BullData.append_history(b, "Day %d · %s %d%%" % [g.day, d.name, int(round(score * 100))])
	Animal.remember(b, "First lesson: %s" % d.name)
	FirstGift.mark("train", int(b.id))
	var opened: Array = []
	if not "local" in g.career.rec.open and Arenas.is_open(0):
		g.career.rec.open.append("local")
		opened.append("Local")
	var out := {"drill": id, "score": score, "amount": amount, "passed": passed, "gains": gains, "record": record, "opened": opened,
		"unlocked": g.evaluate_achievements(false)}
	g.last_train_feedback = out
	g.save()
	return out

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
	if not Ledger.post("gear:" + id, -int(x.price), x.name):
		return {"ok": false, "message": "You already own this"}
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
			var slot: String = gear(id).get("slot", id)
			g.bull().worn = g.bull().worn.filter(func(o: String) -> bool: return gear(o).get("slot", o) != slot)
			g.bull().worn.append(id)
	elif was:
		g.career.player_worn.erase(id)
	else:
		g.career.player_worn.append(id)
	g.save()

## A sold bull leaves its gear with the player.
static func return_gear(b: Dictionary) -> void:
	b["worn"] = []

## The arena asks this for its grip and dodge bonus. Nothing bought gives an edge (spec 3.2), so the answer is no.
static func player_wears(_id: String) -> bool:
	return false

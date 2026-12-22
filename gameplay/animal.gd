class_name Animal
extends RefCounted
## Nature and nurture (GAMEPLAY_SPEC section 7). Rules only, no nodes.
## Permanent: uid, seed, nat (inborn values), pot, train. Learned: up {stage: {attribute: share 0..1}}.
## The shown attributes are always worked out from both, so upbringing never erases nature.

const ATTRS := ["strength", "speed", "stamina", "agility", "arivu", "iyal"]
const BODY := ["strength", "speed", "stamina", "agility"]
const STAGES := ["calf", "young", "mature"]
const STAGE_NAMES := {"calf": "Calf", "young": "Young bull", "mature": "Mature bull"}
const SEASONS := ["கார்", "கூதிர்", "முன்பனி", "பின்பனி", "இளவேனில்", "முதுவேனில்"]

static func cfg() -> GameConfig:
	return Career.gs().config

static func breed(b: Dictionary) -> Dictionary:
	for x in cfg().breeds:
		if x.name == b.get("breed", ""):
			return x
	return cfg().breeds[0]

# --- Identity ----------------------------------------------------------------------------

## Fills what an older or new record lacks. Current values of an older animal become its nature, so nothing drops.
static func hydrate(b: Dictionary) -> void:
	var s := int(b.get("seed", 1))
	if not str(b.get("stage", "")) in STAGES:
		b["stage"] = "calf" if int(b.get("age_years", 3)) <= 1 else ("young" if int(b.age_years) == 2 else "mature")
	if not b.has("agility"):
		b["agility"] = clampi(int((int(b.speed) + int(b.arivu)) / 2.0) + s % 9 - 4, 5, 100)
	if typeof(b.get("nat")) != TYPE_DICTIONARY:
		b["nat"] = {}
		for k in ATTRS:
			b.nat[k] = clampi(int(b.get(k, 45)), 5, 98)
	for k in ATTRS:
		b.nat[k] = int(b.nat.get(k, 45))
	if not b.has("uid"):
		b["uid"] = "%s-%d-%d" % [breed(b).id, s, int(b.id)]
	b["pot"] = clampi(int(b.get("pot", 45 + (s * 7) % 50)), 0, 100)
	b["train"] = clampi(int(b.get("train", 40 + (s * 13) % 55)), 0, 100)
	if typeof(b.get("up")) != TYPE_DICTIONARY:
		b["up"] = {}
	for st in STAGES:
		if typeof(b.up.get(st)) != TYPE_DICTIONARY:
			b.up[st] = {}
	b["fatigue"] = clampi(int(b.get("fatigue", 0)), 0, 100)
	b["rec"] = Arenas.clean_record(b.get("rec"))
	b["lessons"] = int(b.get("lessons", 0))
	b["stage_season"] = int(b.get("stage_season", 0))
	if typeof(b.get("miles")) != TYPE_DICTIONARY:
		b["miles"] = {}
	if typeof(b.get("today")) != TYPE_DICTIONARY:
		b["today"] = {}
	if typeof(b.get("memories")) != TYPE_ARRAY:
		b["memories"] = []

# --- Attributes ----------------------------------------------------------------------------

## How far upbringing has moved one attribute, 0..0.60 over a whole life.
static func learned(b: Dictionary, attr: String) -> float:
	var w := 0.0
	for st in STAGES:
		w += float(cfg().learn_cap[st]) * clampf(float(b.up[st].get(attr, 0.0)), 0.0, 1.0)
	return w

## 0..1. A tired or unhappy animal falls back on its nature.
static func pressure(b: Dictionary) -> float:
	return clampf(maxf((int(b.fatigue) - 50) / 50.0, (30 - int(b.mood)) / 30.0), 0.0, 1.0)

## Training leads the body and the mind to the limit of his potential, and the temper to calm courage.
static func goal(b: Dictionary, attr: String) -> float:
	if attr == "iyal":
		return cfg().steady_temper
	return maxf(float(b.nat[attr]), lerpf(cfg().potential_floor, 100.0, int(b.pot) / 100.0))

static func value(b: Dictionary, attr: String) -> int:
	var w := learned(b, attr)
	if attr in ["iyal", "arivu"]:
		w *= 1.0 - 0.8 * pressure(b)
	var v := lerpf(float(b.nat[attr]), goal(b, attr), w)
	if attr in BODY:
		v *= float(cfg().stage_body[b.stage])
	return clampi(int(round(v)), 3, 100)

## Writes the shown values. Everything that reads a bull (arena, screens, price) reads these.
static func sync(b: Dictionary) -> void:
	for k in ATTRS:
		b[k] = value(b, k)
	BullData.sync_body(b)
	b["personality"] = BullData.derive_personality(b)

## amount 0..1 is the share of this stage's learning won in one lesson. Returns the gain in points.
static func learn(b: Dictionary, attr: String, amount: float) -> int:
	var old := int(b[attr])
	var up: Dictionary = b.up[b.stage]
	var pace := 0.6 + 0.8 * int(b.train) / 100.0
	var have := clampf(float(up.get(attr, 0.0)), 0.0, 1.0)
	# The nearer to the limit, the smaller the step.
	up[attr] = snappedf(minf(1.0, have + maxf(0.0, amount) * pace * (1.0 - 0.7 * have)), 0.001)
	sync(b)
	return int(b[attr]) - old

## Upbringing an animal from the market already has, fixed by its seed.
static func raise_before_sale(b: Dictionary, least: float = 0.25, most: float = 0.85) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(b.seed) * 3 + 11
	for st in STAGES.slice(0, STAGES.find(b.stage)):
		for k in ATTRS:
			b.up[st][k] = snappedf(rng.randf_range(least, most), 0.01)
	sync(b)

static func abilities(b: Dictionary) -> Array:
	var out: Array = []
	for x in cfg().abilities:
		if learned(b, x.attr) >= float(x.need):
			out.append(x.name)
	return out

# --- Growth ----------------------------------------------------------------------------------

static func season(day: int) -> int:
	return int((day - 1) / float(cfg().season_days))

static func season_name(day: int) -> String:
	return SEASONS[season(day) % SEASONS.size()]

static func count(b: Dictionary, what: String) -> void:
	b.miles[what] = int(b.miles.get(what, 0)) + 1

## Rows [milestone, have, need] for the next stage. Empty for a mature bull.
static func growth_rows(b: Dictionary) -> Array:
	var need: Dictionary = cfg().growth.get(b.stage, {})
	var out: Array = []
	for k in need:
		out.append([k, mini(int(b.miles.get(k, 0)), int(need[k])), int(need[k])])
	return out

static func season_turned(b: Dictionary) -> bool:
	return season(Career.gs().day) > int(b.stage_season)

static func can_grow(b: Dictionary) -> bool:
	var rows := growth_rows(b)
	return not rows.is_empty() and rows.all(func(r: Array) -> bool: return r[1] >= r[2]) and season_turned(b)

## The player decides when. Childhood learning stays for life, but a calf learns most.
static func grow(b: Dictionary) -> bool:
	if not can_grow(b):
		return false
	b.stage = STAGES[STAGES.find(b.stage) + 1]
	b.age_years = maxi(int(b.age_years) + 1, 2 if b.stage == "young" else 3)
	b.miles = {}
	b.stage_season = season(Career.gs().day)
	remember(b, "Grew into a %s" % STAGE_NAMES[b.stage].to_lower())
	sync(b)
	return true

static func remember(b: Dictionary, text: String) -> void:
	for x in b.memories:
		if x[1] == text:
			return
	if b.memories.size() < 12:
		b.memories.append([int(Career.gs().day), text])

# --- Care -------------------------------------------------------------------------------------

static func done_today(b: Dictionary, what: String) -> bool:
	return int(b.today.get(what, 0)) == int(Career.gs().day)

static func do_today(b: Dictionary, what: String) -> void:
	b.today[what] = int(Career.gs().day)

## Effects of care or food. Nothing here can lower condition: neglect never harms an animal.
static func apply(b: Dictionary, fx: Dictionary) -> Dictionary:
	var out := {}
	for pair in [["hunger", "hunger", 1], ["health", "health", 1], ["mood", "mood", 1], ["uravu", "uravu", 1], ["rested", "fatigue", -1]]:
		var n := int(fx.get(pair[0], 0))
		var old := int(b[pair[1]])
		b[pair[1]] = clampi(old + n * int(pair[2]), 0, 100)
		out[pair[0]] = absi(int(b[pair[1]]) - old)
	for k in fx.get("learn", {}):
		learn(b, k, float(fx.learn[k]))
	sync(b)
	return out

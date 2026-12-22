class_name BullData
extends RefCounted
## Helper functions for bull dictionary normalization, personality, condition, and pricing.

const PERSONALITIES := [
	{"key": "fierce", "label": "Fierce Charger", "desc": "High nature, relentless rushes and horn pressure."},
	{"key": "cunning", "label": "Clever Tactician", "desc": "High mind, sharper tracking and feints."},
	{"key": "loyal", "label": "Steady Partner", "desc": "High bond, calmer temperament in the shed."},
	{"key": "iron", "label": "Iron Hump", "desc": "High body, heavy momentum and endurance."},
	{"key": "balanced", "label": "Balanced Kangayam", "desc": "Even temperament suited to every ring."}
]

const COAT_LOOKS := ["Charcoal Ash", "Silver Grey", "Smoke Slate", "Temple Ivory"]
const HORN_STYLES := ["Inward Swept", "High Crescent", "Broad Crown"]
const BREEDS := ["Kangayam", "Pulikulam", "Umblachery"]

static func normalize_bull(raw: Dictionary, fallback_id: int = 1, rng: RandomNumberGenerator = null) -> Dictionary:
	var b := {}
	for k in raw:
		b[k] = int(raw[k]) if typeof(raw[k]) == TYPE_FLOAT else raw[k]
	b["id"] = int(b.get("id", fallback_id))
	b["name"] = str(b.get("name", "Kaalai"))
	b["health"] = clampi(int(b.get("health", 100)), 0, 100)
	b["hunger"] = clampi(int(b.get("hunger", 70)), 0, 100)
	b["mood"] = clampi(int(b.get("mood", 60)), 0, 100)
	b["udal"] = clampi(int(b.get("udal", 45)), 0, 100)
	b["iyal"] = clampi(int(b.get("iyal", 45)), 0, 100)
	b["arivu"] = clampi(int(b.get("arivu", 45)), 0, 100)
	b["uravu"] = clampi(int(b.get("uravu", 40)), 0, 100)
	# Future-ready optional fields with safe defaults for v1 saves
	if not b.has("breed"):
		b["breed"] = BREEDS[b["id"] % BREEDS.size()]
	if not b.has("age_years"):
		b["age_years"] = 3 + (b["id"] % 4)
	if not b.has("appearance") or typeof(b["appearance"]) != TYPE_DICTIONARY:
		var idx: int = b["id"]
		if rng != null:
			idx = rng.randi_range(0, 99)
		b["appearance"] = {
			"coat": COAT_LOOKS[idx % COAT_LOOKS.size()],
			"horns": HORN_STYLES[idx % HORN_STYLES.size()]
		}
	if not b.has("personality") or str(b["personality"]).is_empty():
		b["personality"] = derive_personality(b)
	if not b.has("history") or typeof(b["history"]) != TYPE_ARRAY:
		b["history"] = []
	if not b.has("achievements") or typeof(b["achievements"]) != TYPE_ARRAY:
		b["achievements"] = []
	_fill_character(b)
	b["matches"] = int(b.get("matches", 0))
	b["wins"] = int(b.get("wins", 0))
	b["best_hold_pct"] = int(b.get("best_hold_pct", 0))
	b["bull_victories"] = maxi(0, int(b.get("bull_victories", int(b.matches) - int(b.wins))))
	b["arena_rep"] = maxi(0, int(b.get("arena_rep", int(b.wins) + 3 * int(b.bull_victories))))
	return b

static func derive_personality(b: Dictionary) -> String:
	var u := int(b.get("udal", 45))
	var i := int(b.get("iyal", 45))
	var a := int(b.get("arivu", 45))
	var r := int(b.get("uravu", 40))
	var top := maxi(maxi(u, i), maxi(a, r))
	if top - mini(mini(u, i), mini(a, r)) < 10:
		return "Balanced Kangayam"
	if i == top:
		return "Fierce Charger"
	if a == top:
		return "Clever Tactician"
	if r == top:
		return "Steady Partner"
	return "Iron Hump"

static func uyir_average(b: Dictionary) -> int:
	return int(round((int(b.get("udal", 0)) + int(b.get("iyal", 0)) + int(b.get("arivu", 0)) + int(b.get("uravu", 0))) / 4.0))

static func condition_factor(b: Dictionary) -> float:
	return clampf((float(b.get("health", 100)) + float(b.get("hunger", 70))) / 200.0, 0.0, 1.0)

static func append_history(b: Dictionary, entry: String, max_entries: int = 20):
	if not b.has("history") or typeof(b["history"]) != TYPE_ARRAY:
		b["history"] = []
	var arr: Array = b["history"]
	arr.push_front(entry)
	if arr.size() > max_entries:
		arr.resize(max_entries)

# --- Character sheet (docs/NORTH_STAR.md 06/07): seed, temperament, coat and the
# three body stats. Older saves get values derived from their Uyir, so nothing resets.
const TEMPERAMENTS := ["Calm", "Feisty", "Cunning", "Proud"]
const COATS := ["Dark navy-black", "Deep brown", "Ash grey", "Red-brown", "Cream white"]
const CALF_NAMES := ["Karuppan", "Ponmari", "Minnal", "Mayilan", "Sengodan", "Kombai", "Vellaiyan", "Thangam",
	"Kaalai", "Kombu", "Rudran", "Sivappu", "Vellai", "Ayyanar", "Marudhu", "Muthu", "Kaveri", "Pulikutti"]
const XP_PER_LEVEL := 60

static func _fill_character(b: Dictionary) -> void:
	if int(b.get("seed", 0)) == 0:
		b["seed"] = 10000 + absi(hash("%s:%d" % [b["name"], b["id"]])) % 89999
	var s: int = int(b["seed"])
	if not (str(b.get("temperament", "")) in TEMPERAMENTS):
		b["temperament"] = {"Fierce Charger": "Feisty", "Clever Tactician": "Cunning",
			"Steady Partner": "Calm", "Iron Hump": "Proud"}.get(derive_personality(b), TEMPERAMENTS[s % 4])
	if not (str(b.get("coat", "")) in COATS):
		b["coat"] = COATS[int(s / 7.0) % COATS.size()]
	var spread := (s % 17) - 8
	var udal := int(b["udal"])
	if not b.has("stamina"):
		b["stamina"] = clampi(udal + spread, 5, 100)
	if not b.has("strength"):
		b["strength"] = clampi(udal - spread, 5, 100)
	if not b.has("speed"):
		b["speed"] = clampi(int(round(udal * 0.6 + int(b["iyal"]) * 0.4)) + (s % 11) - 5, 5, 100)
	for k in ["stamina", "strength", "speed"]:
		b[k] = clampi(int(b[k]), 0, 100)
	b["stars"] = maxi(0, int(b.get("stars", 0)))
	b["bull_xp"] = maxi(0, int(b.get("bull_xp", 0)))
	b["titles"] = b["titles"] if typeof(b.get("titles")) == TYPE_ARRAY else []
	b["worn"] = b["worn"] if typeof(b.get("worn")) == TYPE_ARRAY else []

## Body stats feed the arena through Udal (mass, strength, endurance).
static func sync_body(b: Dictionary) -> void:
	b["udal"] = clampi(int(round((int(b.get("stamina", 45)) + int(b.get("strength", 45))) / 2.0)), 0, 100)

static func bull_level(b: Dictionary) -> int:
	return 1 + int(int(b.get("bull_xp", 0)) / float(XP_PER_LEVEL))

static func escapes(b: Dictionary) -> int:
	return int(b.get("bull_victories", 0))

## One seed gives one bull, always the same. `base` is the quality of the stock it comes from.
static func from_seed(seed_value: int, base: int, bull_name: String = "", age: int = 3) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var temper: String = TEMPERAMENTS[rng.randi_range(0, 3)]
	var lift: Dictionary = {"Calm": {"iyal": -14, "uravu": 24}, "Feisty": {"iyal": 22, "uravu": -10},
		"Cunning": {"arivu": 22, "iyal": -4}, "Proud": {"iyal": 8, "arivu": 4}}[temper]
	var raw := {"id": 0, "seed": seed_value, "temperament": temper,
		"name": bull_name if bull_name != "" else CALF_NAMES[rng.randi_range(0, CALF_NAMES.size() - 1)],
		"coat": COATS[rng.randi_range(0, COATS.size() - 1)], "breed": "Kangayam", "age_years": age}
	for k in ["stamina", "speed", "strength"]:
		raw[k] = clampi(base + rng.randi_range(-12, 16), 10, 98)
	if temper == "Proud":
		raw["strength"] = mini(98, raw["strength"] + 12)
	for k in ["iyal", "arivu", "uravu"]:
		raw[k] = clampi(base + rng.randi_range(-10, 12) + int(lift.get(k, 0)), 8, 98)
	sync_body(raw)
	raw["appearance"] = {"coat": raw["coat"], "horns": HORN_STYLES[rng.randi_range(0, 2)]}
	raw["personality"] = derive_personality(raw)
	raw["health"] = 100
	raw["hunger"] = 80
	raw["mood"] = 70
	return normalize_bull(raw, 0)

# --- Sandai price. Every part is visible to the player (sandai_screen.gd shows the rows).
const TEMPER_VALUE := {"Calm": 0.94, "Proud": 1.06, "Feisty": 1.12, "Cunning": 1.18}
const PERSONALITY_VALUE := {"Fierce Charger": 1.10, "Clever Tactician": 1.12, "Iron Hump": 1.06,
	"Steady Partner": 1.02, "Balanced Kangayam": 1.0}

static func price_rows(b: Dictionary) -> Array:
	var body := 0.0
	var rows: Array = []
	for pair in [["Stamina", "stamina", 2.2], ["Speed", "speed", 2.8], ["Strength", "strength", 2.5]]:
		var v := int(b.get(pair[1], 45))
		# Convex: an exceptional stat is worth more than the same points spread thin.
		var worth := v * float(pair[2]) * (0.6 + 0.8 * v / 100.0)
		body += worth
		rows.append([pair[0], int(round(worth))])
	var temper := body * (float(TEMPER_VALUE.get(b.get("temperament", ""), 1.0)) - 1.0)
	rows.append(["Temperament", int(round(temper))])
	var person := body * (float(PERSONALITY_VALUE.get(b.get("personality", ""), 1.0)) - 1.0)
	rows.append(["Personality", int(round(person))])
	var fame: int = escapes(b) * 45 + int(b.get("stars", 0)) * 12 + (bull_level(b) - 1) * 25 + b.get("titles", []).size() * 220
	fame -= mini(int(b.get("wins", 0)) * 10, 120)   # times a catcher held it to the end
	rows.append(["History", fame])
	var fit := (condition_factor(b) - 1.0) * 0.25 * body
	rows.append(["Condition", int(round(fit))])
	return rows

static func price(b: Dictionary) -> int:
	var total := 60
	for r in price_rows(b):
		total += int(r[1])
	return maxi(80, int(round(total / 10.0)) * 10)

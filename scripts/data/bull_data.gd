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

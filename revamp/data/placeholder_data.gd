class_name RevampData
extends RefCounted
## Placeholder data for revamp screens (pillar 1). Seeded calves are generated
## deterministically; real economy/save logic is pillar 3, engine is pillar 2.

const CALF_NAMES: Array[String] = ["Karuppan", "Ponmari", "Minnal", "Mayilan", "Sengodan", "Kombai", "Vellaiyan", "Thangam"]
const TEMPERAMENTS: Array[String] = ["Calm", "Feisty", "Cunning", "Proud"]
const COATS: Array[String] = ["Dark navy-black", "Deep brown", "Ash grey", "Red-brown", "Cream white"]

static func calves(count: int = 6) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in count:
		var seed_value := 20261221 + i * 7919
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		out.append({
			"id": i,
			"seed": seed_value,
			"name": CALF_NAMES[i % CALF_NAMES.size()],
			"temperament": TEMPERAMENTS[rng.randi_range(0, TEMPERAMENTS.size() - 1)],
			"coat": COATS[rng.randi_range(0, COATS.size() - 1)],
			"stamina": rng.randi_range(35, 90),
			"speed": rng.randi_range(35, 95),
			"strength": rng.randi_range(35, 95),
			"intelligence": rng.randi_range(30, 95),
			"breed": "Kangayam Bull",
			"age": 3,
			"wins": 0,
			"stars": 0,
			"level": 1,
			"price": rng.randi_range(400, 2400),
		})
	return out

static func player_profile() -> Dictionary:
	return {"name": "Veeran", "village": "Alanganallur", "level": 1, "stars": 0, "badges": 0, "coins": 1250, "gems": 0, "xp": 35, "xp_next": 100,
		"grip": 42, "dodge": 38, "stamina": 45, "reading": 36}

static func arenas() -> Array[Dictionary]:
	return [
		{"name": "Village Vaadivaasal", "place": "Home village", "stars_required": 0, "reward": 120, "locked": false},
		{"name": "Town Arena", "place": "Madurai outskirts", "stars_required": 3, "reward": 300, "locked": true},
		{"name": "Alanganallur", "place": "The legend", "stars_required": 10, "reward": 1000, "locked": true},
	]

static func training_drills() -> Array[Dictionary]:
	# Main arena = training ground for bull AND player (Vi, 21 Dec 2026).
	return [
		{"name": "Sprint Run", "icon": "💨", "who": "Bull + Player", "skill": "Speed · Stamina", "desc": "Run beside your bull down the arena lane, gate to barricade."},
		{"name": "Hump Hold", "icon": "🤲", "who": "Bull + Player", "skill": "Strength · Grip", "desc": "Catch the hump at the gate and hold while the bull shakes."},
		{"name": "Dodge Drill", "icon": "🌀", "who": "Player", "skill": "Dodge · Reading", "desc": "Veeran reads the charge and dodges between the barricades."},
		{"name": "Feed and Care", "icon": "🌾", "who": "Bull + Player", "skill": "Bond · Stamina", "desc": "Feed, groom and calm your bull in the arena shade."},
	]

static func market_items() -> Array[Dictionary]:
	return [
		{"name": "Marigold Garland", "kind": "Bull accessory", "price": 150},
		{"name": "Painted Horn Caps", "kind": "Bull accessory", "price": 400},
		{"name": "Zari Saddle Cloth", "kind": "Bull accessory", "price": 900},
		{"name": "Signal Towel", "kind": "Player accessory", "price": 200},
		{"name": "Grip Gloves", "kind": "Player accessory", "price": 350},
	]

static func daily_quest() -> Dictionary:
	return {"title": "Hold the Bull for 8 sec", "progress": 3, "goal": 8, "reward": 50}

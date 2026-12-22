class_name GameConfig
extends Resource
## Central editable configuration Resource for all provisional economy, progression,
## care, training, market, and tier thresholds.
## Missing Master Design V1.2 / Decision Register: every value here is PROVISIONAL.

@export_group("Starter & Limits")
@export var starter_coins: int = 600
@export var starter_bull_name: String = "Karuppan"
@export var starter_bull_uyir: Dictionary = {"udal": 45, "iyal": 50, "arivu": 40, "uravu": 40}
@export var daily_care_points: int = 3
@export var daily_train_points: int = 3
@export var max_bulls: int = 5
@export var market_slots: int = 4

@export_group("First Gift")
@export var gift_bull_base: int = 47   # grown, but he does not trust you
@export var gift_bull_bond: int = 12

@export_group("Animals")
## asset: only breeds with an existing model are offered. Add a row to add a breed.
@export var breeds: Array[Dictionary] = [
	{"id": "kangayam", "name": "Kangayam", "ta": "காங்கேயம்", "value": 90, "asset": true},
	{"id": "pulikulam", "name": "Pulikulam", "ta": "புலிக்குளம்", "value": 110, "asset": false},
	{"id": "bargur", "name": "Bargur", "ta": "பர்கூர்", "value": 100, "asset": false},
	{"id": "umblachery", "name": "Umblachery", "ta": "உம்பளாச்சேரி", "value": 90, "asset": false},
]
@export var learn_cap: Dictionary = {"calf": 0.35, "young": 0.20, "mature": 0.05}
@export var stage_body: Dictionary = {"calf": 0.60, "young": 0.85, "mature": 1.0}
@export var potential_floor: float = 72.0
@export var steady_temper: float = 45.0
@export var season_days: int = 4
@export var growth: Dictionary = {"calf": {"feed": 3, "groom": 3, "bond": 3}, "young": {"feed": 3, "bond": 3, "train": 4}}
@export var abilities: Array[Dictionary] = [
	{"name": "Long wind", "attr": "stamina", "need": 0.30}, {"name": "Quick turn", "attr": "agility", "need": 0.30},
	{"name": "Reads the ring", "attr": "arivu", "need": 0.30}, {"name": "Steady at the gate", "attr": "iyal", "need": 0.25},
	{"name": "Hard push", "attr": "strength", "need": 0.30}, {"name": "Fast break", "attr": "speed", "need": 0.30},
]
@export var day_hunger_floor: int = 40   # an untended animal is ready to eat, never starving
@export var match_rest: int = 15         # fatigue a waiting bull loses when you finish a bout
@export var match_strain: int = 30       # fatigue of the bull that fought
@export var start_food: Dictionary = {"straw": 3, "cottonseed": 2}
@export var foods: Array[Dictionary] = [
	{"id": "straw", "name": "Paddy straw", "ta": "வைக்கோல்", "price": 12, "desc": "Fills the stomach", "fx": {"hunger": 35}},
	{"id": "cottonseed", "name": "Cotton seed", "ta": "பருத்திக்கொட்டை", "price": 28, "desc": "Food and condition", "fx": {"hunger": 40, "health": 8}},
	{"id": "horsegram", "name": "Horse gram", "ta": "கொள்ளு", "price": 40, "desc": "Slowly builds stamina", "fx": {"hunger": 30, "learn": {"stamina": 0.02}}},
	{"id": "ragi", "name": "Ragi mash", "ta": "கேழ்வரகு", "price": 34, "desc": "Takes tiredness away", "fx": {"hunger": 30, "rested": 15}},
	{"id": "jaggery", "name": "Jaggery", "ta": "வெல்லம்", "price": 20, "desc": "He likes it", "fx": {"hunger": 10, "mood": 18, "uravu": 1}},
]

@export_group("Animal Price")
@export var price_parts: Dictionary = {"stage": {"calf": 40, "young": 90, "mature": 130}, "body": 1.35, "mind": 1.4, "temper": 0.9,
	"personality": {"Fierce Charger": 0, "Clever Tactician": 45, "Iron Hump": 35, "Steady Partner": 40, "Balanced Kangayam": 25},
	"future": {"calf": 1.5, "young": 0.9, "mature": 0.3}, "title": 200, "record": 900, "record_bouts": 6, "condition": 0.6, "least": 80}
@export var market_calves: int = 2   # of market_slots

@export_group("Economy & Pricing")
@export var market_base_offset: int = 30
@export var market_level_step: int = 6
@export var price_uyir_mult: float = 2.2
@export var price_base: int = 60
@export var sell_refund_ratio: float = 0.6

@export_group("Progression & Tiers")
@export var xp_per_level: int = 100
@export var tier_defs: Array[Dictionary] = [
	{
		"id": "village",
		"tier": 1,
		"name_key": "TIER_1_NAME",
		"name": "Village Ring",
		"min_level": 1,
		"min_rep": 0,
		"min_wins": 0,
		"subtitle": "Local village munjivirattu & vaadivaasal qualifiers"
	},
	{
		"id": "district",
		"tier": 2,
		"name_key": "TIER_2_NAME",
		"name": "District Festival",
		"min_level": 3,
		"min_rep": 15,
		"min_wins": 1,
		"subtitle": "Regional Pongal & temple-festival arenas"
	},
	{
		"id": "state",
		"tier": 3,
		"name_key": "TIER_3_NAME",
		"name": "State Championship",
		"min_level": 5,
		"min_rep": 40,
		"min_wins": 3,
		"subtitle": "Premier state-level Vaadivaasal title bouts"
	}
]

@export_group("Round Rewards & Condition")
@export var round_base_xp: int = 10
@export var round_hold_xp: int = 12
@export var round_win_xp: int = 20
@export var round_base_coins: int = 15
@export var round_hold_coins: int = 25
@export var round_win_coins: int = 60
@export var round_win_rep: int = 5
@export var round_hold_rep: int = 1
@export var round_hunger_cost: int = 15
@export var round_health_cost: int = 6
@export var round_win_mood_delta: int = -6
@export var round_loss_mood_delta: int = 8

@export_group("Daily Condition Decay")
@export var daily_hunger_drain: int = 25
@export var daily_well_fed_threshold: int = 30
@export var daily_health_well_fed_delta: int = 8
@export var daily_health_hungry_delta: int = -10
@export var daily_mood_well_fed_delta: int = 2
@export var daily_mood_hungry_delta: int = -8

@export_group("Care")
## Each kind of care works once a day for each animal. fx keys: hunger, health, mood, uravu, rested, learn.
@export var care_actions: Array[Dictionary] = [
	{"id": "graze", "title": "Graze", "coins": 0, "counts": "feed", "anim": "sniff_ground", "desc": "Free grass on the common. Always open.", "fx": {"hunger": 25, "mood": 4, "rested": 5}},
	{"id": "groom", "title": "Groom", "coins": 0, "counts": "groom", "anim": "weight_shift", "desc": "Brush the coat and oil the horns.", "fx": {"health": 8, "mood": 12, "uravu": 2, "rested": 10}},
	{"id": "bond", "title": "Sit together", "coins": 0, "counts": "bond", "anim": "head_toss", "desc": "Quiet time and your voice. Trust and a calm temper.", "fx": {"mood": 14, "uravu": 4, "learn": {"iyal": 0.06}}},
	{"id": "rest", "title": "Rest in shade", "coins": 0, "counts": "rest", "anim": "idle_breathe", "desc": "Takes tiredness away.", "fx": {"health": 20, "mood": 6, "rested": 35}},
	{"id": "treat", "title": "Herbal care", "coins": 45, "counts": "treat", "anim": "snort", "desc": "Turmeric and herbs after a hard day.", "fx": {"health": 38, "mood": 6, "rested": 25}},
]

@export_group("Training Drills")
@export var training_drills: Array[Dictionary] = [
	{
		"key": "udal",
		"title_key": "DRILL_UDAL",
		"name": "Strength Run",
		"cost": 40,
		"train_points": 1,
		"base_gain": 4.0,
		"hunger_cost": 10,
		"xp_reward": 6,
		"anim": "trot",
		"desc": "Heavy sand sprints to build Udal (Body power and stamina)."
	},
	{
		"key": "iyal",
		"title_key": "DRILL_IYAL",
		"name": "Temper Trial",
		"cost": 40,
		"train_points": 1,
		"base_gain": 4.0,
		"hunger_cost": 10,
		"xp_reward": 6,
		"anim": "paw_ground",
		"desc": "Arena drum and flag drills to sharpen Iyalbu (fierce nature)."
	},
	{
		"key": "arivu",
		"title_key": "DRILL_ARIVU",
		"name": "Lane Tracking",
		"cost": 40,
		"train_points": 1,
		"base_gain": 4.0,
		"hunger_cost": 10,
		"xp_reward": 6,
		"anim": "alert_scan",
		"desc": "Obstacle weaving to heighten Arivu (mind, awareness and feints)."
	},
	{
		"key": "uravu",
		"title_key": "DRILL_URAVU",
		"name": "Handler Bonding",
		"cost": 25,
		"train_points": 1,
		"base_gain": 4.0,
		"hunger_cost": 10,
		"xp_reward": 6,
		"anim": "weight_shift",
		"desc": "Hump-touch rhythm & voice cues to grow Uravu (handler bond)."
	}
]

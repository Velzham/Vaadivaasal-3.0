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

@export_group("Arenas")
## needs: results at the arena before. Everything a player must do is shown on the arena screen.
@export var arenas: Array[Dictionary] = [
	{"id": "local", "name": "Local", "ta": "உள்ளூர்", "stars": 1, "speed": 1.0, "purse": 0, "rep": 0, "rival": 0.32},
	{"id": "palamedu", "name": "Palamedu", "ta": "பாலமேடு", "stars": 3, "speed": 1.05, "purse": 120, "rep": 4, "rival": 0.52, "needs": {"bouts": 5, "wins": 3, "last": 4, "form": 2}},
	{"id": "alanganallur", "name": "Alanganallur", "ta": "அலங்காநல்லூர்", "stars": 5, "speed": 1.10, "purse": 320, "rep": 10, "rival": 0.74, "needs": {"bouts": 7, "wins": 4, "last": 5, "form": 3}},
]
## s: strength, speed, stamina, agility, intelligence, temper. r: escapes, times held before you met.
@export var opponents: Array[Dictionary] = [
	{"id": "o01", "arena": "local", "name": "Vellaiyan", "age": 4, "temper": "Calm", "coat": "Cream white", "seed": 31011, "s": [42, 34, 48, 36, 38, 24], "r": [3, 6]},
	{"id": "o02", "arena": "local", "name": "Pottu", "age": 3, "temper": "Feisty", "coat": "Red-brown", "seed": 31027, "s": [32, 46, 32, 44, 30, 58], "r": [5, 5]},
	{"id": "o03", "arena": "local", "name": "Muthukaalai", "age": 6, "temper": "Proud", "coat": "Deep brown", "seed": 31033, "s": [50, 30, 44, 28, 36, 46], "r": [6, 7]},
	{"id": "o04", "arena": "local", "name": "Nari", "age": 4, "temper": "Cunning", "coat": "Ash grey", "seed": 31049, "s": [34, 38, 36, 46, 54, 36], "r": [7, 4]},
	{"id": "o05", "arena": "local", "name": "Sembattai", "age": 3, "temper": "Feisty", "coat": "Red-brown", "seed": 31051, "s": [40, 42, 38, 36, 34, 52], "r": [4, 4]},
	{"id": "o06", "arena": "palamedu", "name": "Idimuzhakkam", "age": 6, "temper": "Proud", "coat": "Dark navy-black", "seed": 42013, "s": [66, 48, 60, 42, 46, 58], "r": [14, 8]},
	{"id": "o07", "arena": "palamedu", "name": "Minnal", "age": 4, "temper": "Feisty", "coat": "Red-brown", "seed": 42021, "s": [48, 70, 46, 64, 48, 66], "r": [12, 7]},
	{"id": "o08", "arena": "palamedu", "name": "Sirappu", "age": 5, "temper": "Cunning", "coat": "Ash grey", "seed": 42037, "s": [52, 54, 52, 60, 72, 46], "r": [16, 6]},
	{"id": "o09", "arena": "palamedu", "name": "Kallan", "age": 7, "temper": "Calm", "coat": "Deep brown", "seed": 42043, "s": [60, 44, 72, 46, 60, 30], "r": [15, 11]},
	{"id": "o10", "arena": "palamedu", "name": "Kombuvetti", "age": 5, "temper": "Feisty", "coat": "Dark navy-black", "seed": 42059, "s": [62, 58, 50, 52, 44, 74], "r": [13, 6]},
	{"id": "o11", "arena": "alanganallur", "name": "Karuppasamy", "age": 7, "temper": "Proud", "coat": "Dark navy-black", "seed": 53017, "s": [84, 66, 78, 62, 66, 70], "r": [31, 6]},
	{"id": "o12", "arena": "alanganallur", "name": "Soorakaatru", "age": 5, "temper": "Feisty", "coat": "Red-brown", "seed": 53023, "s": [66, 88, 64, 82, 62, 84], "r": [27, 5]},
	{"id": "o13", "arena": "alanganallur", "name": "Sagunii", "age": 6, "temper": "Cunning", "coat": "Ash grey", "seed": 53039, "s": [68, 70, 70, 76, 92, 58], "r": [33, 4]},
	{"id": "o14", "arena": "alanganallur", "name": "Malai", "age": 8, "temper": "Calm", "coat": "Deep brown", "seed": 53047, "s": [88, 56, 90, 54, 70, 40], "r": [29, 8]},
	{"id": "o15", "arena": "alanganallur", "name": "Vellithirai", "age": 6, "temper": "Cunning", "coat": "Cream white", "seed": 53051, "s": [74, 78, 72, 78, 80, 66], "r": [35, 5]},
]
@export var defence_traits: Array[Dictionary] = [
	{"attr": "speed", "need": 54, "name": "Sudden charge"}, {"attr": "strength", "need": 58, "name": "Heavy shake"},
	{"attr": "agility", "need": 58, "name": "Tight turn"}, {"attr": "arivu", "need": 54, "name": "Reads your side"},
	{"attr": "stamina", "need": 60, "name": "Does not tire"}, {"attr": "iyal", "need": 58, "name": "Quick horns"},
]

@export var star_grip_seconds: float = 12.0

@export_group("Bull Careers")
@export var reg_fatigue_max: int = 70
@export var bull_purse: Array[int] = [90, 200, 450]
@export var bull_loss_purse: int = 20
## Simulated catcher: [base, share of the arena skill] for reaching the hump and for answering a power move.
@export var sim_reach: Array[float] = [0.65, 0.5]
@export var sim_counter: Array[float] = [0.95, 0.35]

@export_group("Tournaments")
## One format: 8 catchers, 3 knockout rounds, an unknown bull each round. wins: wins needed in that arena first.
@export var cups: Array[Dictionary] = [
	{"fee": 80, "prize": 500, "final": 200, "semi": 90, "wins": 2, "skill": 0.45},
	{"fee": 200, "prize": 1300, "final": 520, "semi": 230, "wins": 2, "skill": 0.55},
	{"fee": 450, "prize": 4000, "final": 1500, "semi": 600, "wins": 2, "skill": 0.65},
]

@export_group("Badges")
## who: veeran, bull (arena results) or keepsake (care and collection: no reputation, no level).
@export var badges: Array[Dictionary] = [
	{"id": "b_streak", "title": "Three without defeat", "desc": "Win 3 bouts in a row.", "stat": "best_streak", "n": 3, "who": "veeran", "coins": 100},
	{"id": "b_strong", "title": "Giant tamer", "desc": "Hold 3 bulls that are stronger than their arena.", "stat": "strong_wins", "n": 3, "who": "veeran", "coins": 120},
	{"id": "b_q_pal", "title": "Palamedu qualified", "desc": "Open Palamedu with your results.", "stat": "open_palamedu", "n": 1, "who": "veeran", "coins": 100},
	{"id": "b_q_ala", "title": "Alanganallur qualified", "desc": "Open Alanganallur with your results.", "stat": "open_alanganallur", "n": 1, "who": "veeran", "coins": 200},
	{"id": "b_c_loc", "title": "Local champion", "desc": "Win the Local tournament.", "stat": "cup_local", "n": 1, "who": "veeran", "coins": 0},
	{"id": "b_c_pal", "title": "Palamedu champion", "desc": "Win the Palamedu tournament.", "stat": "cup_palamedu", "n": 1, "who": "veeran", "coins": 0},
	{"id": "b_c_ala", "title": "Alanganallur champion", "desc": "Win the Alanganallur tournament.", "stat": "cup_alanganallur", "n": 1, "who": "veeran", "coins": 0},
	{"id": "b_home", "title": "Home-grown", "desc": "A calf you raised stands in an arena.", "stat": "homegrown", "n": 1, "who": "bull", "coins": 100},
	{"id": "b_bstreak", "title": "Nobody holds him", "desc": "One bull escapes 3 times in a row.", "stat": "bull_streak", "n": 3, "who": "bull", "coins": 100},
	{"id": "b_bq_pal", "title": "A bull for Palamedu", "desc": "One of your bulls opens Palamedu.", "stat": "bull_palamedu", "n": 1, "who": "bull", "coins": 100},
	{"id": "b_bq_ala", "title": "A bull for Alanganallur", "desc": "One of your bulls opens Alanganallur.", "stat": "bull_alanganallur", "n": 1, "who": "bull", "coins": 200},
]
## Badges of the old ladder and of values the arena no longer reports. Not shown as open goals.
@export var retired_badges: Array[String] = ["champion_village", "champion_town", "champion_madurai", "champion_alanganallur", "horn_counter"]

@export_group("Lessons")
## bull and man: share of the learning each lesson gives at a perfect score.
@export var lessons: Array[Dictionary] = [
	{"id": "sprint", "who": "bull", "name": "Long Run", "icon": "heart", "raises": "Bull stamina and speed", "desc": "Run beside him. Stay at the shoulder for 15 seconds.", "goal": 15.0, "unit": "s", "bull": {"stamina": 0.16, "speed": 0.10}, "man": {"speed": 2}},
	{"id": "weave", "who": "bull", "stage": true, "name": "Pole Weave", "icon": "dodge", "raises": "Bull agility and mind", "desc": "Steer him through 16 gates with A and D.", "goal": 16.0, "unit": "", "bull": {"agility": 0.18, "arivu": 0.08}, "man": {}},
	{"id": "dodge", "who": "man", "name": "Read the Attack", "icon": "time", "raises": "Your timing and reaction", "desc": "Read 3 attacks and get clear of each one.", "goal": 3.0, "unit": "", "bull": {"arivu": 0.06}, "man": {"timing": 3, "courage": 2}},
	{"id": "hump", "who": "man", "name": "Hump Practice", "icon": "grip", "raises": "Your grip, bull strength", "desc": "Catch the hump and hold through 3 moves.", "goal": 3.0, "unit": "", "bull": {"strength": 0.14}, "man": {"grip": 3}},
	{"id": "care", "who": "bull", "name": "Calm Approach", "icon": "bond", "raises": "Bond and a steady temper", "desc": "Walk up slowly. Feed, groom and settle him.", "goal": 3.0, "unit": "", "bull": {"iyal": 0.12}, "man": {}, "bond": 3},
	{"id": "call", "who": "bull", "stage": true, "name": "Call and Follow", "icon": "bell", "raises": "Bond and attention", "desc": "Walk through 5 rings. Call him when he looks away.", "goal": 5.0, "unit": "", "bull": {"arivu": 0.10, "iyal": 0.05}, "man": {}, "bond": 3},
	{"id": "guard", "who": "bull", "stage": true, "name": "Guard the Hump", "icon": "horns", "raises": "Bull mind and agility", "desc": "Turn his horns to the catcher 6 times. Watch for feints.", "goal": 6.0, "unit": "", "bull": {"arivu": 0.14, "agility": 0.08}, "man": {}},
]
@export var lesson_pass: float = 0.6
@export var lesson_repeat: Array[float] = [1.0, 0.4, 0.1]   # first, second and later times on the same day
@export var lesson_temper: Dictionary = {"Calm": {"stamina": 1.15, "iyal": 1.2, "speed": 0.9}, "Feisty": {"speed": 1.2, "agility": 1.1, "iyal": 0.75},
	"Cunning": {"arivu": 1.25, "agility": 1.1, "strength": 0.9}, "Proud": {"strength": 1.2, "arivu": 0.9}}
@export var lesson_fatigue: int = 12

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

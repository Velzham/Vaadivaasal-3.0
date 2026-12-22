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
@export var gift_bull_base: int = 46   # grown, but he does not trust you
@export var gift_bull_bond: int = 12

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

@export_group("Care Actions (Tholuvam)")
@export var care_actions: Array[Dictionary] = [
	{
		"id": "feed",
		"title_key": "CARE_FEED",
		"title": "Feed",
		"coins": 30,
		"care_points": 0,
		"hunger": 40,
		"health": 0,
		"mood": 5,
		"uravu": 1,
		"uravu_chance": 0.5,
		"anim": "head_lower_raise",
		"desc": "Fresh fodder & grain. Restores feeding and keeps strength steady."
	},
	{
		"id": "groom",
		"title_key": "CARE_GROOM",
		"title": "Groom",
		"coins": 0,
		"care_points": 1,
		"hunger": 0,
		"health": 8,
		"mood": 12,
		"uravu": 2,
		"uravu_chance": 1.0,
		"anim": "weight_shift",
		"desc": "Brush coat and horn oil. Builds trust and lifts mood."
	},
	{
		"id": "rest",
		"title_key": "CARE_REST",
		"title": "Rest",
		"coins": 0,
		"care_points": 1,
		"hunger": 0,
		"health": 25,
		"mood": 6,
		"uravu": 0,
		"uravu_chance": 0.0,
		"anim": "idle_breathe",
		"desc": "Shade rest in the shed. Recovers health after hard bouts."
	},
	{
		"id": "treat",
		"title_key": "CARE_TREAT",
		"title": "Treat",
		"coins": 45,
		"care_points": 1,
		"hunger": 0,
		"health": 38,
		"mood": 10,
		"uravu": 1,
		"uravu_chance": 1.0,
		"anim": "snort",
		"desc": "Turmeric & herbal poultice for quick physical recovery."
	},
	{
		"id": "bond",
		"title_key": "CARE_BOND",
		"title": "Bond",
		"coins": 0,
		"care_points": 1,
		"hunger": 0,
		"health": 0,
		"mood": 14,
		"uravu": 4,
		"uravu_chance": 1.0,
		"anim": "head_toss",
		"desc": "Quiet walk & voice cues. Deepens Uravu (Bond) directly."
	}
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

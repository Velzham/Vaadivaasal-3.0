class_name AchievementDef
extends Resource
## Data-driven achievement definition triggered by real gameplay stats.

@export var id: String = ""
@export var title: String = ""
@export var description: String = ""
@export var stat_key: String = "" # total_grabs | wins | total_trainings | bulls_bought | perfect_holds | max_uravu | tier | total_horn_counters | total_cares
@export var target_value: int = 1
@export var reward_coins: int = 50
@export var reward_xp: int = 15
@export var reward_rep: int = 3
@export var badge_label: String = "★"
@export var sort_order: int = 0

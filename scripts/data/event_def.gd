class_name EventDef
extends Resource
## Editable competition / festival / championship event definition (PROVISIONAL).

@export var id: String = "village_open"
@export var title: String = "Village Open Ring"
@export var location: String = "Local Sand Ring"
@export var tier: int = 1
@export var category: String = "village" # practice | village | festival | championship
@export var description: String = "Daily community ring open to every tamer and bull."
@export var rules_note: String = "Catch the hump beside or behind the shoulder and survive 6 resistance moves before the bull escapes."
@export var start_day: int = 1
@export var repeat_every_days: int = 1 # 1 = available every day from start_day; N = active on days where (day - start_day) % N < duration_days
@export var duration_days: int = 1
@export var min_level: int = 1
@export var min_reputation: int = 0
@export var min_wins: int = 0
@export var entry_fee: int = 0
@export var min_bull_health: int = 15
@export var min_bull_uyir_avg: int = 0
@export var bonus_coins: int = 0
@export var bonus_xp: int = 0
@export var bonus_rep: int = 0
@export var difficulty_mult: float = 1.0
@export var sort_order: int = 0

func is_active_on_day(day: int) -> bool:
	if day < start_day:
		return false
	if repeat_every_days <= 1:
		return true
	var offset: int = (day - start_day) % repeat_every_days
	return offset < maxi(1, duration_days)

func next_active_day(day: int) -> int:
	if day <= start_day:
		return start_day
	if repeat_every_days <= 1:
		return day
	var offset: int = (day - start_day) % repeat_every_days
	if offset < maxi(1, duration_days):
		return day
	return day + (repeat_every_days - offset)

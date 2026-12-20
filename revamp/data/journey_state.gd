extends RefCounted
## First-run journey state (Vi, 21 Dec 2026): Choose Calf is a ONE-TIME
## first-login cutscene. First run: splash -> grazing POV -> choose calf ->
## home. Returning players: splash -> home directly, with their bull/ratings.
## Persists the chosen calf seed in user://revamp_journey.cfg.
## Test/dev hooks: VV_REVAMP_FIRST_RUN=1 forces first run, =0 forces
## returning; VV_NO_SAVE=1 keeps state in memory only (test runner);
## VV_REVAMP_SAVE_PATH overrides the cfg path.

const DEFAULT_PATH := "user://revamp_journey.cfg"

static var _loaded: bool = false
static var _chosen: Dictionary = {}

static func _save_path() -> String:
	var p := OS.get_environment("VV_REVAMP_SAVE_PATH").strip_edges()
	return p if p != "" else DEFAULT_PATH

static func _no_save() -> bool:
	return OS.get_environment("VV_NO_SAVE").strip_edges() != ""

static func _forced() -> int:
	# -1 = not forced, 1 = force first run, 0 = force returning.
	var v := OS.get_environment("VV_REVAMP_FIRST_RUN").strip_edges()
	if v == "1":
		return 1
	if v == "0":
		return 0
	return -1

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if _forced() == 1:
		_chosen = {}
		return
	var cfg := ConfigFile.new()
	if cfg.load(_save_path()) == OK:
		var seed_value: int = int(cfg.get_value("journey", "calf_seed", 0))
		if seed_value != 0:
			for calf in RevampData.calves(8):
				if int(calf.seed) == seed_value:
					_chosen = calf
					return
			_chosen = {"seed": seed_value, "name": str(cfg.get_value("journey", "calf_name", "Karuppan")),
				"temperament": "Calm", "coat": "Dark navy-black", "stamina": 50, "speed": 50,
				"strength": 50, "intelligence": 50, "wins": 0, "stars": 0, "level": 1}
	if _forced() == 0 and _chosen.is_empty():
		_chosen = RevampData.calves(1)[0]

static func is_first_run() -> bool:
	_load()
	if _forced() == 1:
		return _chosen.is_empty()
	return _chosen.is_empty()

static func chosen_calf() -> Dictionary:
	_load()
	return _chosen

static func choose_calf(calf: Dictionary) -> void:
	_loaded = true
	_chosen = calf
	if _no_save():
		return
	var cfg := ConfigFile.new()
	cfg.set_value("journey", "calf_seed", int(calf.get("seed", 0)))
	cfg.set_value("journey", "calf_name", str(calf.get("name", "")))
	cfg.set_value("journey", "chosen_unix", int(Time.get_unix_time_from_system()))
	cfg.save(_save_path())

static func reset_for_dev() -> void:
	_loaded = true
	_chosen = {}
	if _no_save():
		return
	var abs_path := ProjectSettings.globalize_path(_save_path())
	if FileAccess.file_exists(_save_path()):
		DirAccess.remove_absolute(abs_path)

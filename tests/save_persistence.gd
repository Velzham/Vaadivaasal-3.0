extends SceneTree
## Persistence, v1->v2 migration, atomic backup, and corrupt-save recovery tests.
## MUST be run with VV_SAVE_PATH pointing to an isolated temporary file! Never touches user://save.json.

var fails: Array[String] = []
var gs: Node

func check(name: String, ok: bool, info: String = ""):
	print(("PASS " if ok else "FAIL ") + name + (" | " + info if info != "" else ""))
	if not ok:
		fails.append(name + (" (" + info + ")" if info != "" else ""))

var _ran: bool = false
func _process(_dt: float) -> bool:
	if _ran:
		return false
	_ran = true
	run_all()
	return false

func run_all():
	var save_path := OS.get_environment("VV_SAVE_PATH")
	if save_path == "":
		check("VV_SAVE_PATH provided", false, "refusing to run without isolated VV_SAVE_PATH")
		quit(1)
		return
	gs = root.get_node("GameState")
	var abs_p := ProjectSettings.globalize_path(save_path)
	var bak_p := abs_p + ".bak"
	var corrupt_p := abs_p + ".corrupt"
	for f in [abs_p, bak_p, corrupt_p, abs_p + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)

	# 1. New career, progress, atomic save, reload
	gs.start_new_career_from_onboarding("Muthu", "Alanganallur", "sengodan", "Kombai", true)
	gs.perform_care("feed", gs.selected)
	gs.perform_training("udal", gs.selected)
	gs.start_arena_round()
	gs.record_match_result({
		"won": true, "reason": "Won cleanly", "grips": 1, "best_hold_secs": 9.1,
		"best_events": 6, "hold_events_target": 6, "moves_survived_total": 6,
		"horn_counters_hit": 1, "horn_counters_missed": 0, "knockdowns": 0,
		"thrown_count": 0, "dodges_performed": 1, "passes": 1, "duration": 15.0, "event_id": "village_open"
	})
	gs.update_setting("camera_shake", 0.5)
	gs.save()

	check("save file created", FileAccess.file_exists(abs_p))
	check("backup .bak file created on second save", FileAccess.file_exists(bak_p))

	var saved_coins: int = gs.coins
	var saved_xp: int = gs.xp
	var saved_udal: int = gs.bull().udal
	var saved_ach_count: int = gs.achievements_unlocked.size()

	# Mutate in-memory then reload from disk
	gs.coins = 0
	gs.xp = 0
	gs.bulls.clear()
	check("load_game restores saved v2 data", gs.load_game())
	check("restored profile name & village", gs.profile.get("player_name") == "Muthu" and gs.profile.get("village") == "Alanganallur")
	check("restored coins & xp", gs.coins == saved_coins and gs.xp == saved_xp)
	check("restored bull name & stats", gs.bull().name == "Kombai" and gs.bull().udal == saved_udal)
	check("restored achievements & history", gs.achievements_unlocked.size() == saved_ach_count and gs.career_history.size() == 1)
	check("restored settings", absf(float(gs.settings.get("camera_shake", 1.0)) - 0.5) < 0.01)

	# 2. Corrupt primary save recovery from .bak
	var cf := FileAccess.open(abs_p, FileAccess.WRITE)
	cf.store_string("{NOT VALID JSON!!!")
	cf.close()
	gs.save_notice = ""
	check("recovers cleanly from corrupt primary using .bak", gs.load_game())
	check("corrupt notice set & coins preserved", gs.save_notice != "" and gs.coins == saved_coins)
	check("corrupt file archived", FileAccess.file_exists(corrupt_p))

	# 3. Both primary and backup corrupt -> safe failure
	for p in [abs_p, bak_p]:
		var f2 := FileAccess.open(p, FileAccess.WRITE)
		f2.store_string("INVALID")
		f2.close()
	check("both corrupt returns false cleanly without crash", not gs.load_game())

	# 4. Backward-compatible v1 save migration
	var v1_dict := {
		"coins": 910, "xp": 140, "reputation": 12, "day": 4,
		"care_points": 2, "train_points": 1, "rounds": 5, "wins": 2,
		"selected": 1, "next_id": 2,
		"bulls": [{"id": 1, "name": "LegacyBull", "health": 88, "hunger": 64, "mood": 72, "udal": 58, "iyal": 61, "arivu": 49, "uravu": 52}],
		"market": []
	}
	var vf := FileAccess.open(abs_p, FileAccess.WRITE)
	vf.store_string(JSON.stringify(v1_dict))
	vf.close()
	if FileAccess.file_exists(bak_p):
		DirAccess.remove_absolute(bak_p)
	check("loads legacy v1 save cleanly", gs.load_game())
	# Retroactive first_victory (+80 coins, +25 xp) unlocks safely on v1->v2 migration
	check("v1 fields preserved (with retroactive first_victory)", gs.coins == 990 and gs.xp == 165 and gs.day == 4 and gs.wins == 2 and gs.achievements_unlocked.has("first_victory"))
	check("v1 bull migrated with defaults", gs.bull().name == "LegacyBull" and gs.bull().has("breed") and gs.bull().has("personality") and gs.bull().has("history"))
	check("v1 migrated to schema_version 3", gs.schema_version == 3 and bool(gs.profile.get("onboarding_done", false)))

	# Clean up temp files
	for f in [abs_p, bak_p, corrupt_p, abs_p + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)

	print("RESULT save_persistence ", "FAIL" if fails.size() > 0 else "PASS", " fails=", fails.size())
	quit(1 if fails.size() > 0 else 0)

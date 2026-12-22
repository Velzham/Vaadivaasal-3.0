class_name MatchContract
extends RefCounted
## The one adapter between the arena and the career (GAMEPLAY_SPEC section 4).
## A value the arena does not return stays null and is shown as "Not recorded".

const FIELDS := ["winner", "reason", "grip_seconds", "grip_metres", "jumps_survived", "failed_counters"]

static func request(bull_profile: Dictionary, arena_id: String, ranked: bool) -> Dictionary:
	return {"bull_profile": bull_profile, "arena_id": arena_id, "ranked": ranked}

## raw is what arena.gd passes to Career.finish_bout today. Contract names win when they exist.
static func result(raw: Dictionary, owner_mode: bool) -> Dictionary:
	var veeran_won: bool = bool(raw.get("won", false)) != owner_mode
	return {
		"winner": str(raw.get("winner", "veeran" if veeran_won else "bull")),
		"reason": str(raw.get("reason", "")),
		"grip_seconds": raw.get("grip_seconds", raw.get("best_hold_secs")),
		"grip_metres": raw.get("grip_metres"),
		"jumps_survived": raw.get("jumps_survived"),
		"failed_counters": raw.get("failed_counters"),
	}

static func shown(res: Dictionary, field: String) -> String:
	var v = res.get(field)
	if v == null or str(v) == "":
		return str(TranslationServer.translate("Not recorded"))
	match field:
		"grip_seconds": return "%.1f s" % float(v)
		"grip_metres": return "%.1f m" % float(v)
		"jumps_survived", "failed_counters": return str(int(v))
	return str(v)

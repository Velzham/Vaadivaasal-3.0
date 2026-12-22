class_name MatchContract
extends RefCounted
## The one adapter between the arena and the career (GAMEPLAY_SPEC section 4).
## In: ArenaMatch.begin(bull_profile, arena_id, ranked). Out: ArenaMatch.finished(result), read once.
## The arena pays and saves nothing. GameState receives the result and Career.finish_bout pays once.
## A value the arena does not return stays null and is shown as "Not recorded".

const FIELDS := ["winner", "reason", "grip_seconds", "grip_metres", "jumps_survived", "failed_counters"]
const REASONS := {
	"grip_metres": "Veeran held the hump for the full distance.",
	"grip_seconds": "Veeran held the hump for the full time.",
	"jumps": "Veeran stayed on through every leap.",
	"left_zone": "The bull left the ring.",
	"grip_broken": "The bull broke the grip.",
	"failed_counters": "Three power moves went unanswered. Veeran is down.",
	"time_up": "Time ran out. The bull was not held long enough.",
	"quit": "The ranked bout was left before its end. The bull wins.",
}

## The only way to start a ranked bout. The ticket is saved as "in progress" first, see Career.recover_bout().
## The result goes to an autoload, because the menu screen is freed.
static func begin(ranked: bool = true) -> ArenaMatch:
	var g := Career.gs()
	Career.prepare_bout()
	if ranked:
		Career.bout_begins()
	var m := ArenaMatch.begin(g.match_bull, g.active_event_id, ranked)
	m.return_screen = "victory"
	m.finished.connect(g.on_match_finished)
	return m

static func result(raw: Dictionary) -> Dictionary:
	var out := {}
	for k in FIELDS:
		out[k] = raw.get(k)
	if out.winner == null:   # a raw result from the arena's older path
		out.winner = "veeran" if raw.get("won", false) else "bull"
	if out.grip_seconds == null:
		out.grip_seconds = raw.get("best_hold_secs")
	return out

## The same result in the words of GameState.record_match_result.
static func record_input(res: Dictionary, event_id: String) -> Dictionary:
	var won: bool = res.winner == "veeran"
	var secs := float(res.grip_seconds) if res.grip_seconds != null else 0.0
	var jumps := int(res.jumps_survived) if res.jumps_survived != null else 0
	var missed := int(res.failed_counters) if res.failed_counters != null else 0
	return {"won": won, "forfeit": res.reason == "quit", "reason": str(res.reason), "grips": int(secs > 0.0), "best_hold_secs": secs, "best_events": jumps, "hold_events_target": 3,
		"moves_survived_total": jumps, "thrown_count": missed, "event_id": event_id, "clean": won and res.failed_counters != null and missed == 0}

static func shown(res: Dictionary, field: String) -> String:
	var v = res.get(field)
	if v == null or str(v) == "":
		return str(TranslationServer.translate("Not recorded"))
	match field:
		"reason": return str(TranslationServer.translate(REASONS.get(v, str(v))))
		"grip_seconds": return "%.1f s" % float(v)
		"grip_metres": return "%.1f m" % float(v)
		"jumps_survived", "failed_counters": return str(int(v))
	return str(v)

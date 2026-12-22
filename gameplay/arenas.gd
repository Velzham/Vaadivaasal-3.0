class_name Arenas
extends RefCounted
## The three arenas and who may stand in them (GAMEPLAY_SPEC section 10). Numbers live in GameConfig.arenas.
## Veeran's record is career.rec. Each bull has its own record in bull.rec. They never mix.

static func gs() -> Node:
	return Career.gs()

static func all() -> Array:
	return gs().config.arenas

static func at(i: int) -> Dictionary:
	return all()[clampi(i, 0, all().size() - 1)]

static func fresh_record() -> Dictionary:
	return {"open": [], "at": {}}

static func clean_record(r) -> Dictionary:
	var out := fresh_record()
	if typeof(r) != TYPE_DICTIONARY:
		return out
	if typeof(r.get("open")) == TYPE_ARRAY:
		out.open = r.open
	for k in r.get("at", {}):
		var x: Dictionary = r.at[k]
		out.at[k] = {"m": int(x.get("m", 0)), "w": int(x.get("w", 0)), "form": x.get("form", []).map(func(v) -> int: return int(v))}
	return out

static func record_at(rec: Dictionary, id: String) -> Dictionary:
	return rec.at.get(id, {"m": 0, "w": 0, "form": []})

## Rows [text, have, need] of what is still asked. who: {} for Veeran, or a bull.
static func needs(i: int, who: Dictionary = {}) -> Array:
	var a := at(i)
	var g := gs()
	var rec: Dictionary = g.career.rec if who.is_empty() else who.rec
	if a.id in rec.open:
		return []
	if i == 0:
		if who.is_empty():
			var grown: bool = g.bulls.any(func(b: Dictionary) -> bool: return b.stage != "calf")
			return [["Finish a lesson", mini(int(g.stats.get("total_trainings", 0)), 1), 1], ["Raise your animal past calfhood", int(grown), 1]]
		return [["Finish a lesson", mini(int(who.get("lessons", 0)), 1), 1], ["Grow past calfhood", int(who.stage != "calf"), 1]]
	var n: Dictionary = a.needs
	var r := record_at(rec, at(i - 1).id)
	var form: Array = r.form.slice(0, int(n.last))
	return [["Bouts at %s" % at(i - 1).name, mini(r.m, n.bouts), n.bouts], ["Wins at %s" % at(i - 1).name, mini(r.w, n.wins), n.wins],
		["Wins in the last %d bouts" % int(n.last), mini(form.count(1), n.form), n.form]]

static func is_open(i: int, who: Dictionary = {}) -> bool:
	return needs(i, who).all(func(r: Array) -> bool: return r[1] >= r[2])

## Adds one result and returns the arenas it opened. Only results come here, so only results open arenas.
static func add_result(rec: Dictionary, i: int, won: bool, who: Dictionary = {}) -> Array:
	var id: String = at(i).id
	var r := record_at(rec, id).duplicate(true)
	r.m += 1
	r.w += int(won)
	r.form.push_front(int(won))
	r.form = r.form.slice(0, 5)
	rec.at[id] = r
	var opened: Array = []
	for k in all().size():
		if not all()[k].id in rec.open and is_open(k, who):
			rec.open.append(all()[k].id)
			if k > 0:
				opened.append(all()[k].name)
	return opened

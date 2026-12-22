class_name Opponents
extends RefCounted
## Fate: the player chooses the arena, never the bull. One saved, shuffled queue for each arena.
## The next bull changes only when a ranked bout is finished.

static func gs() -> Node:
	return Career.gs()

static func pool(arena_id: String) -> Array:
	return gs().config.opponents.filter(func(o: Dictionary) -> bool: return o.arena == arena_id)

static func find(id: String) -> Dictionary:
	for o in gs().config.opponents:
		if o.id == id:
			return o
	return {}

static func _queue(arena_id: String) -> Dictionary:
	var c: Dictionary = gs().career
	if int(c.fate) == 0:
		c.fate = randi_range(100000, 900000)
	if not c.queues.has(arena_id):
		c.queues[arena_id] = {"order": _shuffled(arena_id, 0, ""), "pos": 0, "round": 0}
	return c.queues[arena_id]

static func _shuffled(arena_id: String, cycle: int, last: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%s:%d" % [int(gs().career.fate), arena_id, cycle])
	var ids: Array = pool(arena_id).map(func(o: Dictionary) -> String: return o.id)
	for i in range(ids.size() - 1, 0, -1):
		var k := rng.randi_range(0, i)
		var t: String = ids[i]
		ids[i] = ids[k]
		ids[k] = t
	if ids.size() > 1 and ids[0] == last:   # never the same bull twice in a row
		ids.push_back(ids.pop_front())
	return ids

static func next_id(arena_id: String) -> String:
	var q := _queue(arena_id)
	return str(q.order[int(q.pos)])

static func advance(arena_id: String) -> void:
	var q := _queue(arena_id)
	var last: String = q.order[int(q.pos)]
	q.pos = int(q.pos) + 1
	if int(q.pos) >= q.order.size():
		q["round"] = int(q["round"]) + 1
		q.order = _shuffled(arena_id, int(q["round"]), last)
		q.pos = 0

static func meetings(id: String) -> Dictionary:
	return gs().career.met.get(id, {"n": 0, "held": 0})

## The full bull. Only the report may show it.
static func bull(id: String) -> Dictionary:
	var o := find(id)
	var raw := {"id": 7000, "seed": int(o.seed), "name": o.name, "breed": "Kangayam", "age_years": int(o.age), "temperament": o.temper, "coat": o.coat, "uravu": 30, "stage": "mature"}
	var k := 0
	for key in ["strength", "speed", "stamina", "agility", "arivu", "iyal"]:
		raw[key] = int(o.s[k])
		k += 1
	raw["udal"] = int((int(o.s[0]) + int(o.s[2])) / 2.0)
	var m := meetings(id)
	raw["bull_victories"] = int(o.r[0]) + int(m.n) - int(m.held)
	raw["wins"] = int(o.r[1]) + int(m.held)
	raw["matches"] = int(raw.bull_victories) + int(raw.wins)
	if m.has("engine"):
		raw["engine"] = m.engine
	return BullData.normalize_bull(raw, 7000)

## What the arena gets: the same bull without its name. The arena writes the name on screen.
static func masked(id: String) -> Dictionary:
	var b := bull(id)
	b.name = str(TranslationServer.translate("Unknown bull"))
	b["opp"] = id
	return b

static func traits(b: Dictionary) -> Array:
	var out: Array = []
	for t in gs().config.defence_traits:
		if int(b[t.attr]) >= int(t.need):
			out.append(t.name)
	return out if not out.is_empty() else ["Plain and honest"]

static func difficulty(b: Dictionary) -> int:
	var sum := 0
	for k in Animal.ATTRS:
		sum += int(b[k])
	return clampi(int(round(sum / 6.0 / 16.0)), 1, 5)

## Above the middle of the bulls that fight in this arena.
static func is_strong(b: Dictionary, arena_id: String) -> bool:
	var mean := 0.0
	var all := pool(arena_id)
	for o in all:
		for v in o.s:
			mean += float(v) / (6.0 * all.size())
	var mine := 0.0
	for k in Animal.ATTRS:
		mine += int(b[k]) / 6.0
	return mine > mean

## Called once, after a finished ranked bout.
static func remember(id: String, held: bool, engine: Dictionary) -> Dictionary:
	var m := meetings(id).duplicate()
	m.n = int(m.n) + 1
	m.held = int(m.held) + int(held)
	if not engine.is_empty():
		m["engine"] = engine
	gs().career.met[id] = m
	return m

class_name Tournament
extends RefCounted
## One format: 8 catchers, 3 knockout rounds, one unknown bull in each round (GAMEPLAY_SPEC section 11).
## Veeran plays his bouts in the arena. The other 7 catchers are simulated from the stored seed.
## career.cup = {id, arena, round 0..2, seed, left [names], out [[names of round]], status running|done, place, prize}

const ROUNDS := ["Quarter-final", "Semi-final", "Final"]
const ME := "@me"
const NAMES := ["Selvam", "Muthu", "Kavin", "Ilango", "Bala", "Durai", "Pandi", "Sundar", "Arivu", "Kathir", "Maaran", "Velan"]

static func gs() -> Node:
	return Career.gs()

static func cup() -> Dictionary:
	return gs().career.cup

static func running() -> bool:
	return cup().get("status", "") == "running"

static func rules(i: int) -> Dictionary:
	return gs().config.cups[i]

static func blocked(i: int) -> String:
	if not Arenas.is_open(i):
		return "This arena is not open to you yet."
	if running():
		return "Finish your tournament at %s first." % Arenas.at(int(cup().arena)).name
	var w := int(Arenas.record_at(gs().career.rec, Arenas.at(i).id).w)
	if w < int(rules(i).wins):
		return "Win %d bouts here first (%d / %d)" % [rules(i).wins, w, rules(i).wins]
	if gs().coins < int(rules(i).fee):
		return "You need %d coins" % int(rules(i).fee)
	return ""

static func join(i: int) -> Dictionary:
	var why := blocked(i)
	if why != "":
		return {"ok": false, "message": why}
	var g := gs()
	var id := Ledger.next_id("cup")
	if not Ledger.post("fee:" + id, -int(rules(i).fee), "Tournament entry, %s" % Arenas.at(i).name):
		return {"ok": false, "message": "You need %d coins" % int(rules(i).fee)}
	var s := absi(hash("%s:%d" % [id, int(g.career.fate)]))
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	var pool := NAMES.duplicate()
	var left: Array = [ME]
	while left.size() < 8:
		left.append(pool.pop_at(rng.randi() % pool.size()))
	g.career.cup = {"id": id, "arena": i, "round": 0, "seed": s, "left": left, "out": [], "status": "running", "place": 0, "prize": 0}
	g.career.run = {}   # an open single bout has no cost, and the queue keeps its bull
	g.career.tournaments += 1
	g.save()
	return {"ok": true, "message": ""}

## Neighbours in the list are a pair. A catcher who holds his bull goes on.
static func pairs() -> Array:
	var out: Array = []
	var left: Array = cup().left
	for k in range(0, left.size(), 2):
		out.append([left[k], left[k + 1]])
	return out

static func shown(name: String) -> String:
	return str(gs().profile.get("player_name", "Veeran")) if name == ME else name

static func _round(won: bool) -> void:
	var c := cup()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c.seed) + int(c.round) * 101
	var next: Array = []
	var lost: Array = []
	for p in pairs():
		var first: bool = rng.randf() < 0.5
		if ME in p:
			first = (p[0] == ME) == won
		next.append(p[0] if first else p[1])
		lost.append(p[1] if first else p[0])
	c.left = next
	c.out.append(lost)
	c.round = int(c.round) + 1

## Called from the one finished bout of the round. The caller saves.
static func bout_done(won: bool) -> void:
	var g := gs()
	var c := cup()
	_round(won)
	if won and int(c.round) < 3:
		return
	c.place = 1 if won else [5, 3, 2][int(c.round) - 1]
	while c.left.size() > 1:   # the rest of the table plays on without Veeran
		_round(false)
	c.status = "done"
	var x := rules(int(c.arena))
	c.prize = int({1: x.prize, 2: x.final, 3: x.semi}.get(int(c.place), 0))
	if Ledger.post("prize:" + str(c.id), int(c.prize), "Tournament prize, %s" % Arenas.at(int(c.arena)).name) and int(c.place) == 1:
		g.reputation += 5 * (int(c.arena) + 1)
		var id := str(Arenas.at(int(c.arena)).id)
		if not id in g.career.cups_won:
			g.career.cups_won.append(id)

## Rows [place, name], best first. Only complete when the tournament is done.
static func standings() -> Array:
	var c := cup()
	var out: Array = [["1", c.left[0]]]
	for k in range(c.out.size() - 1, -1, -1):
		var place: String = ["5–8", "3–4", "2"][k]
		for n in c.out[k]:
			out.append([place, n])
	return out

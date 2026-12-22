class_name Ledger
extends RefCounted
## Every gift, reward and transaction has one unique reference. A reference is accepted once, ever.
## Stored in GameState.ledger: {seq, refs{ref: day}, recent[]}.

const RECENT := 40

static func gs() -> Node:
	return Career.gs()

static func fresh() -> Dictionary:
	return {"seq": 0, "refs": {}, "recent": []}

static func clean(d) -> Dictionary:
	var out := fresh()
	if typeof(d) != TYPE_DICTIONARY:
		return out
	out.seq = int(d.get("seq", 0))
	if typeof(d.get("refs")) == TYPE_DICTIONARY:
		out.refs = d.refs
	if typeof(d.get("recent")) == TYPE_ARRAY:
		out.recent = d.recent
	return out

static func next_id(kind: String) -> String:
	var l: Dictionary = gs().ledger
	l.seq = int(l.seq) + 1
	return "%s%d" % [kind, l.seq]

static func seen(ref: String) -> bool:
	return gs().ledger.refs.has(ref)

## Moves coins once for one reference. False: already used, or not enough coins. The caller saves.
static func post(ref: String, amount: int, note: String) -> bool:
	var g := gs()
	if ref == "" or seen(ref) or g.coins + amount < 0:
		return false
	g.ledger.refs[ref] = int(g.day)
	g.coins += amount
	g.ledger.recent.push_front({"ref": ref, "amount": amount, "note": note, "day": int(g.day)})
	if g.ledger.recent.size() > RECENT:
		g.ledger.recent.resize(RECENT)
	return true

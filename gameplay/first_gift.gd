class_name FirstGift
extends RefCounted
## The only free animal, once (GAMEPLAY_SPEC section 5). Rules only, no nodes.
## profile.gift = {stage: touch|name|lead|home, kind: calf|bull, pick, bull_id}

const REF := "gift:first"
const ADULT := 2
const STEPS := {
	"calf": [["groom", "Groom %s", "tholuvam"], ["feed", "Feed %s", "tholuvam"], ["bond", "Sit with %s", "tholuvam"], ["grow", "Help %s grow up", "tholuvam"],
		["train", "Train with %s", "training"], ["arena", "Stand in the arena", "arena_select"]],
	"bull": [["bond", "Earn the trust of %s", "tholuvam"], ["train", "Train with %s", "training"], ["arena", "Stand in the arena", "arena_select"]],
}

static func gs() -> Node:
	return Career.gs()

static func state() -> Dictionary:
	var p: Dictionary = gs().profile
	if typeof(p.get("gift")) != TYPE_DICTIONARY:
		p["gift"] = {"stage": "home" if bool(p.get("calf_chosen", false)) else "touch", "kind": "", "pick": -1, "bull_id": -1}
	return p.gift

static func stage() -> String:
	return str(state().get("stage", "touch"))

## Two calves and one grown bull. The same three until one is touched, so a restart cannot reroll them.
static func offers() -> Array:
	var out := Career.calf_pair()
	var s := int(gs().career.calf_seed) + 7717
	var b := BullData.from_seed(s, gs().config.gift_bull_base, "", 5)
	while b.name == out[0].name or b.name == out[1].name:
		s += 131
		b = BullData.from_seed(s, gs().config.gift_bull_base, "", 5)
	b["uravu"] = gs().config.gift_bull_bond   # he does not know you yet
	Animal.raise_before_sale(b, 0.8, 0.95)   # raised well, so he ends where a well raised calf ends
	out.append(b)
	return out

## The first animal touched is the gift. A second call never gives another one.
static func take(i: int) -> Dictionary:
	var g := gs()
	if stage() != "touch" or Ledger.seen(REF) or i < 0 or i > ADULT:
		return {}
	g.begin_batch()
	Ledger.post(REF, 0, "First gift")
	var b := Career.choose_calf(offers()[i])
	b["gift"] = true
	g.profile["gift"] = {"stage": "name", "kind": "bull" if i == ADULT else "calf", "pick": i, "bull_id": int(b.id), "done": []}
	g.end_batch()
	return b

static func give_name(text: String) -> Dictionary:
	var g := gs()
	var clean := text.strip_edges()
	if clean != str(g.bull(int(state().bull_id)).name):
		var r: Dictionary = g.rename_bull(int(state().bull_id), clean)
		if not r.ok:
			return r
	if stage() == "name":
		state()["stage"] = "lead"
	g.save()
	return {"ok": true, "message": ""}

static func arrive() -> void:
	state()["stage"] = "home"
	gs().save()

## The next first step, or empty when the first days are over.
static func next_step() -> Dictionary:
	var s := state()
	if s.stage != "home" or not STEPS.has(s.kind):
		return {}
	for x in STEPS[s.kind]:
		if not x[0] in s.get("done", []):
			return {"id": x[0], "text": str(TranslationServer.translate(x[1])).replace("%s", str(gs().bull(int(s.bull_id)).name)), "screen": x[2]}
	return {}

static func mark(id: String, bull_id: int = -1) -> void:
	var s := state()
	if not STEPS.has(s.kind) or (bull_id >= 0 and bull_id != int(s.bull_id)):
		return
	if not s.has("done"):
		s["done"] = []
	if not id in s.done:
		s.done.append(id)

class_name Pricing
extends RefCounted
## One animal gives one price, always the same. Every part is shown to the player (section 8).

static func cfg() -> GameConfig:
	return Career.gs().config

static func rows(b: Dictionary) -> Array:
	var p: Dictionary = cfg().price_parts
	var out: Array = []
	out.append(["Breed and stage", int(Animal.breed(b).value) + int(p.stage[b.stage])])
	var body := 0.0
	for k in Animal.BODY:
		var v := int(b[k])
		body += v * float(p.body) * (0.6 + 0.8 * v / 100.0)   # an exceptional value is worth more
	out.append(["Body", int(round(body))])
	out.append(["Mind", int(round(int(b.arivu) * float(p.mind)))])
	# A fierce temper alone adds nothing. It counts only as far as the mind can steer it.
	var steer := minf(int(b.iyal), int(b.arivu)) + (100 - absi(int(b.iyal) - int(b.arivu))) * 0.3
	out.append(["Temperament", int(round(steer * float(p.temper)))])
	out.append(["Personality", int(p.personality.get(b.personality, 0))])
	var future := float(p.future[b.stage])
	out.append(["Potential", int(round((int(b.pot) + int(b.train)) * future))])
	out.append(["Titles", b.titles.size() * int(p.title)])
	out.append(["Arena record", record_value(b)])
	var worn := (100 - int(b.health)) * 0.5 + int(b.fatigue) * 0.5
	out.append(["Condition", -int(round(worn * float(p.condition)))])
	return out

## Win rate pulled to the middle until there are enough bouts, so one lucky win is worth almost nothing.
static func record_value(b: Dictionary) -> int:
	var w := int(b.get("bull_victories", 0))
	var n := w + int(b.get("wins", 0))
	var k := float(cfg().price_parts.record_bouts)
	var edge := (w - n * 0.5) / (n + k)
	return int(round(maxf(0.0, edge) * n / (n + k) * float(cfg().price_parts.record)))

static func price(b: Dictionary) -> int:
	var total := 0
	for r in rows(b):
		total += int(r[1])
	return maxi(int(cfg().price_parts.least), int(round(total / 10.0)) * 10)

## Why this animal cannot be sold now. Empty text means it can.
static func sale_block(b: Dictionary) -> String:
	if b.get("gift", false):
		return "%s was a gift. He stays with you." % b.name
	if typeof(b.get("reg")) == TYPE_DICTIONARY and not b.reg.is_empty():
		return "%s is registered for a contest." % b.name
	if Career.run().get("mode", "") == "owner" and int(b.id) == int(Career.gs().selected):
		return "%s is in a tournament. Finish it first." % b.name
	if Career.gs().bulls.size() <= 1:
		return "%s is your only bull." % b.name
	return ""

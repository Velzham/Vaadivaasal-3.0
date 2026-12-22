extends SceneTree
## Slice B acceptance (GAMEPLAY_SPEC 13, tests 7-8) on a throwaway save.

var fails: Array[String] = []
var ran := false
var gs: Node

func check(n: String, ok: bool, info: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + n + (" | " + info if info != "" else ""))
	if not ok:
		fails.append(n)

func _process(_dt: float) -> bool:
	if not ran:
		ran = true
		run_all()
	return false

func start(pick: int) -> Dictionary:
	gs.reset_progress_to_fresh()
	FirstGift.take(pick)
	FirstGift.give_name("Kaari")
	FirstGift.arrive()
	return gs.bull()

## A caring player: every care and one lesson in each attribute, each day.
func live_a_day(b: Dictionary, lessons: bool = true) -> void:
	for id in ["graze", "groom", "bond", "rest"]:
		gs.perform_care(id, int(b.id))
	if lessons:
		Animal.count(b, "train")
		for k in Animal.ATTRS:
			Animal.learn(b, k, 0.12)
	gs.next_day()

func raise_fully(b: Dictionary) -> int:
	var days := 0
	while days < 150:
		live_a_day(b)
		days += 1
		var full: bool = Animal.ATTRS.all(func(k: String) -> bool: return float(b.up[b.stage].get(k, 0.0)) >= 1.0)
		if full and b.stage == "mature":
			break
		if full:
			gs.grow_bull(int(b.id))
	return days

func body(b: Dictionary) -> float:
	return (int(b.strength) + int(b.speed) + int(b.stamina) + int(b.agility)) / 4.0

func run_all() -> void:
	gs = root.get_node("GameState")
	if OS.get_environment("VV_SAVE_PATH") == "" or OS.get_environment("VV_NO_SAVE") == "1":
		check("test save in use", false)
		return done()
	var b := start(0)
	check("a calf is a calf", b.stage == "calf" and FirstGift.next_step().id == "groom")
	var seed0 := int(b.seed)
	var nat0: Dictionary = b.nat.duplicate()
	var sync0 := JSON.stringify(b)
	Animal.sync(b)
	check("working out the values twice changes nothing", JSON.stringify(b) == sync0)
	check("care works once a day", gs.perform_care("groom").ok and not gs.perform_care("groom").ok)
	check("food comes from the shed", gs.feed("straw").ok and int(gs.food.straw) == 2 and not gs.feed("straw").ok)
	check("cannot grow yet", not gs.grow_bull().ok)
	for i in 4:
		gs.next_day()
		gs.perform_care("graze")
		gs.perform_care("groom")
		gs.perform_care("bond")
	gs.save()
	var before: Dictionary = b.duplicate(true)
	gs.load_game()
	b = gs.bull()
	check("care, growth and personality persist", JSON.stringify(b.up) == JSON.stringify(before.up) and b.uravu == before.uravu and b.personality == before.personality and Animal.growth_rows(b) == Animal.growth_rows(before))
	check("he grows after milestones and a season", gs.grow_bull().ok and b.stage == "young" and FirstGift.next_step().id == "train")
	# Limits of learning
	for c in [["calf", 0.35], ["young", 0.20], ["mature", 0.05]]:
		var x := BullData.from_seed(4242, 40, "T", 1)
		x.stage = c[0]
		for i in 200:
			Animal.learn(x, "strength", 0.5)
		check("learning limit " + c[0], is_equal_approx(Animal.learned(x, "strength"), c[1]), str(Animal.learned(x, "strength")))
	# Both routes
	b = start(0)
	seed0 = int(b.seed)
	nat0 = b.nat.duplicate()
	raise_fully(b)
	var calf_end := body(b)
	gs.load_game()
	b = gs.bull()
	check("the nature never changes in a whole life", int(b.seed) == seed0 and JSON.stringify(b.nat) == JSON.stringify(nat0) and b.stage == "mature", "%s %s %s" % [b.stage, b.nat, nat0])
	b.fatigue = 100
	var calm := int(b.iyal)
	Animal.sync(b)
	check("under pressure nature comes back", absi(int(b.iyal) - int(b.nat.iyal)) <= absi(calm - int(b.nat.iyal)), "%d -> %d, nature %d" % [calm, b.iyal, b.nat.iyal])
	# The average over many careers must not favour a route.
	var sums := [0.0, 0.0]
	for s in 40:
		gs.reset_progress_to_fresh()
		gs.career.calf_seed = 12000 + s * 37
		var o := FirstGift.offers()
		for k in 2:
			var x: Dictionary = o[0 if k == 0 else 2]
			for st in Animal.STAGES.slice(Animal.STAGES.find(x.stage)):
				x.stage = st
				for a in Animal.ATTRS:
					x.up[st][a] = 1.0
			Animal.sync(x)
			sums[k] += body(x) / 40.0
	check("both first animals have equal long-term potential", absf(sums[0] - sums[1]) < 3.0, "calf %.1f, bull %.1f (one calf raised in play %.1f)" % [sums[0], sums[1], calf_end])
	# Absence
	b = start(0)
	for i in 60:
		gs.next_day()
	check("absence never harms", int(b.health) == 100 and int(b.hunger) >= gs.config.day_hunger_floor and gs.bulls.size() == 1, "food %d, mood %d" % [b.hunger, b.mood])
	# Price
	start(0)
	gs.coins = 10000000
	var loops := 0
	var worst := -INF
	var seen := 0
	for i in 60:
		for m in gs.market.duplicate():
			var p1: int = gs.price(m)
			if p1 != gs.price(m.duplicate(true)):
				loops += 1
			var c0: int = gs.coins
			gs.buy_listing(int(m.id))
			var mine: Dictionary = gs.bulls.back()
			if gs.price(mine) != p1:
				loops += 1
			for id in ["graze", "groom", "bond", "rest"]:
				gs.perform_care(id, int(mine.id))
			gs.sell_bull(int(mine.id))
			worst = maxf(worst, float(gs.coins - c0) / p1)
			seen += 1
			if gs.coins >= c0:
				loops += 1
		gs.next_day()
	check("prices repeat and buying to sell always costs", loops == 0 and seen > 150, "%d animals, best case %.0f%%" % [seen, worst * 100])
	var a := BullData.from_seed(777, 45, "P", 4)
	var plain := Pricing.price(a)
	a.bull_victories = 1
	var once := Pricing.price(a)
	a.bull_victories = 16
	a.wins = 4
	check("one lucky win adds almost nothing", once - plain <= plain * 0.05 and Pricing.price(a) - plain > 100, "%d, %d, %d" % [plain, once, Pricing.price(a)])
	a = BullData.from_seed(777, 45, "P", 4)
	a.arivu = 30
	a.iyal = 30
	var t1: int = Pricing.rows(a)[3][1]
	a.iyal = 95
	check("aggression alone adds no value", int(Pricing.rows(a)[3][1]) <= t1)
	check("the gift cannot be sold", not gs.sell_bull(int(gs.bulls[0].id)).ok)
	gs.coins = 5
	check("no negative balance", not gs.buy_food("straw").ok and gs.coins == 5)
	b = start(0)
	raise_fully(b)
	var small := b.duplicate(true)
	print("INFO profile size %d bytes after a whole life" % JSON.stringify(small).length())
	done()

func done() -> void:
	print("RESULT " + ("PASS" if fails.is_empty() else "FAIL %s" % str(fails)))
	quit(0 if fails.is_empty() else 1)

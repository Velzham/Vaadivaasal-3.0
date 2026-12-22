class_name Registry
extends RefCounted
## பதிவு: the owner registers a bull and then does nothing (GAMEPLAY_SPEC section 11).
## The profile is frozen at registration. The result is worked out on this computer against simulated catchers,
## from the frozen profile and a stored seed, after Veeran's next finished bout.
## career.regs, newest first: {no, bull_id, bull, breed, owner, arena, day, seed, status, frozen, result}

const KEEP := 30

static func gs() -> Node:
	return Career.gs()

static func pending() -> Array:
	return gs().career.regs.filter(func(r: Dictionary) -> bool: return r.status == "registered")

static func registered(b: Dictionary) -> bool:
	return pending().any(func(r: Dictionary) -> bool: return int(r.bull_id) == int(b.id))

static func blocked(b: Dictionary, i: int) -> String:
	if registered(b):
		return "%s is already registered." % b.name
	if not Arenas.is_open(i, b):
		return "%s has not qualified for this arena." % b.name
	if int(b.fatigue) > gs().config.reg_fatigue_max:
		return "%s is tired. Let him rest first." % b.name
	return ""

static func freeze(b: Dictionary) -> Dictionary:
	return {"uid": b.uid, "name": b.name, "breed": b.breed, "stage": b.stage, "temper": b.temperament, "bond": int(b.uravu), "fatigue": int(b.fatigue),
		"s": Animal.ATTRS.map(func(k: String) -> int: return int(b[k]))}

static func register(bull_id: int, i: int) -> Dictionary:
	var g := gs()
	var b: Dictionary = g.bull(bull_id)
	var why := blocked(b, i)
	if int(b.id) != bull_id or why != "":
		return {"ok": false, "message": why if why != "" else "Bull not found."}
	var id := Ledger.next_id("VV-")
	var r := {"no": id, "bull_id": bull_id, "bull": b.name, "breed": b.breed, "owner": str(g.profile.get("player_name", "Veeran")), "arena": i,
		"day": int(g.day), "seed": absi(hash("%s:%d" % [id, int(g.career.fate)])), "status": "registered", "frozen": freeze(b), "result": {}}
	g.career.regs.push_front(r)
	if g.career.regs.size() > KEEP:
		g.career.regs.resize(KEEP)
	g.save()
	return {"ok": true, "message": "%s is registered. Number %s" % [b.name, id], "reg": r}

## The whole contest from the frozen profile and the seed. Same input, same result. It uses the arena's own win rules.
static func simulate(f: Dictionary, i: int, seed_value: int) -> Dictionary:
	var rules := MatchRules.load_config()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var s := {}
	for k in Animal.ATTRS.size():
		s[Animal.ATTRS[k]] = float(f.s[k]) / 100.0
	var tired := float(f.fatigue) / 100.0
	var skill := float(Arenas.at(i).rival)
	var cfg = gs().config
	# How well the catcher reaches and keeps the hump against this bull.
	var reach := clampf(cfg.sim_reach[0] + cfg.sim_reach[1] * skill - 0.35 * s.speed - 0.25 * s.agility - 0.1 * s.arivu + 0.15 * tired, 0.08, 0.92)
	var counter := clampf(cfg.sim_counter[0] + cfg.sim_counter[1] * skill - 0.40 * s.strength - 0.20 * s.arivu - 0.10 * s.iyal + 0.15 * tired, 0.10, 0.94)
	var best := {"grip_seconds": 0.0, "grip_metres": 0.0, "jumps_survived": 0}
	var failed := 0
	var out := {"winner": "bull", "reason": "left_zone"}
	var tries := 2 + int(round(2.0 * s.stamina))
	for t in tries:
		if rng.randf() > reach:
			continue
		var secs := 0.0
		var metres := 0.0
		var jumps := 0
		while true:
			var dt := rng.randf_range(1.6, 3.2)
			secs += dt
			metres += dt * rng.randf_range(0.4, 0.8) * (0.7 + 0.6 * s.speed)
			best.grip_seconds = maxf(best.grip_seconds, minf(secs, rules.win_grip_seconds))
			best.grip_metres = maxf(best.grip_metres, minf(metres, rules.win_grip_metres))
			if metres >= rules.win_grip_metres or secs >= rules.win_grip_seconds:
				out = {"winner": "veeran", "reason": "grip_metres" if metres >= rules.win_grip_metres else "grip_seconds"}
				break
			if rng.randf() < 0.55:   # a power move
				if rng.randf() < counter:
					jumps += 1
					best.jumps_survived = maxi(best.jumps_survived, jumps)
					if jumps >= int(rules.win_jumps):
						out = {"winner": "veeran", "reason": "jumps"}
						break
				else:
					failed += 1
					if failed >= int(rules.lose_failed_counters):
						out = {"winner": "bull", "reason": "failed_counters"}
						break
					if rng.randf() < 0.45 + 0.3 * s.strength:
						out = {"winner": "bull", "reason": "grip_broken"}
						break
		break   # one established grip decides the contest
	out.merge({"grip_seconds": snappedf(best.grip_seconds, 0.1), "grip_metres": snappedf(best.grip_metres, 0.1), "jumps_survived": best.jumps_survived, "failed_counters": failed,
		"catcher": Career.RIVAL_NAMES[seed_value % Career.RIVAL_NAMES.size()]})
	return out

## After Veeran's finished bout. The caller saves. Each registration pays once.
static func resolve_all() -> Array:
	var g := gs()
	var out: Array = []
	for r in pending():
		var i := int(r.arena)
		r.result = simulate(r.frozen, i, int(r.seed))
		r.status = "finished"
		if not Ledger.post("reg:" + str(r.no), 0, "Contest"):
			continue
		var won: bool = r.result.winner == "bull"
		var pay := int(g.config.bull_purse[i]) if won else int(g.config.bull_loss_purse)
		Ledger.post("regpay:" + str(r.no), pay, "%s at %s" % [r.bull, Arenas.at(i).name])
		r.result["coins"] = pay
		out.append(r)
		var k: int = g.bulls.find_custom(func(b: Dictionary) -> bool: return int(b.id) == int(r.bull_id))
		if k < 0:
			continue
		var b: Dictionary = g.bulls[k]
		b.matches = int(b.matches) + 1
		b[ "bull_victories" if won else "wins"] = int(b["bull_victories" if won else "wins"]) + 1
		b["streak"] = int(b.get("streak", 0)) + 1 if won else 0
		b.arena_rep = int(b.arena_rep) + (3 if won else 1)
		b.fatigue = mini(100, int(b.fatigue) + g.config.match_strain)
		b.bull_xp = int(b.bull_xp) + (30 if won else 12)
		b.stars = int(b.stars) + (1 + int(int(r.result.jumps_survived) == 0) + int(float(r.result.grip_seconds) == 0.0) if won else 0)
		for name in Arenas.add_result(b.rec, i, won, b):
			b.titles.append("%s qualified" % name)
			r.result["opened"] = name
			Animal.remember(b, "Qualified for %s" % name)
		Animal.sync(b)
		Animal.remember(b, "First time in an arena")
		BullData.append_history(b, "Day %d · %s, %s" % [g.day, Arenas.at(i).name, "escaped" if won else "held by %s" % r.result.catcher])
		if won:
			g.career.escapes += 1
		g.career.bull_streak = maxi(int(g.career.bull_streak), int(b.streak))
		if b.get("raised", false):
			g.career.homegrown = 1
	return out

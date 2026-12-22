extends "res://tests/duel.gd"
# Rage over whole bouts: duel, catch, hold, throw, bucking, duel again. One man who baits, waits, sometimes walks in.
#   BOUTS=n FIRST=seed, so that parts can run side by side.
# Never idle for 1.5 s. Every bout over 30 s shows paw, root, buck and rear. No move twice in a row.
const LONG := 45.0
const FOUR := ["paw", "root", "buck", "rear"]
var bouts := int(OS.get_environment("BOUTS")) if OS.get_environment("BOUTS") != "" else 10
var first_seed := int(OS.get_environment("FIRST"))
var table := []
var quiet := 0.0
var quiet_max := 0.0
var quiet_at := ""
var bones := []
var was := []
var drawn := []
var flung := 0.0
var trod := 0.0             # s with a hoof on the man while he lies
var trod_at := {}
var mood := 0.0
var plan := ""
var holds := 0
var twice := []
var seconds_of := {}
var sk2: Skeleton3D
var worn := {}

func _initialize():
	super()
	bots = ["man"]
	OS.set_environment("RUNS", str(bouts))

func begin():
	run_i += first_seed
	super()
	run_i -= first_seed
	mood = 0.0
	holds = 0
	a.struggle.rng.seed = 900 + first_seed + run_i
	was.clear()

# What the eye sees as movement: bones of the drawn bull, in the world.
func look():
	if sk2 == null:
		if a.bull_skel == null: return
		sk2 = a.bull_skel
		# The final pose exists only in this signal, after all layers.
		sk2.skeleton_updated.connect(func(): drawn = bones.map(func(i): return (sk2.global_transform * sk2.get_bone_global_pose(i)).origin))
		bones = ["head", "chest", "pelvis", "fN_hoof", "fF_hoof", "hN_hoof", "hF_hoof"].map(func(x): return sk2.find_bone(x))
	if (a.fall_t > 0 or a.getup_t > 0 or a.struggle.free) and a.launch_t <= 0 and not a.caught and drawn.size() == 7:
		var ms: Skeleton3D = a.man_limit.get_skeleton()
		var on := false
		for b in ["pelvis", "spine_03", "Head"]:
			var m: Vector3 = (ms.global_transform * ms.get_bone_global_pose(ms.find_bone(b))).origin
			for j in range(3, 7): on = on or m.y < .5 and drawn[j].y < .5 and Vector2(m.x - drawn[j].x, m.z - drawn[j].z).length() < .28
		# A man who gets up and walks into a bull that stands in the corner does that himself.
		if on and (a.duel.vel.length() > .1 or absf(a.duel.turn) > .2 or a.duel.act in ["rear", "buck"] or a.fall_t > 0):
			trod += 1.0 / rate
			trod_at[a.duel.act] = trod_at.get(a.duel.act, 0.0) + 1.0 / rate
	# Movement that a player can see: a bone at least 4 cm away from its place a quarter of a second ago.
	was.append(drawn)
	while was.size() > int(.25 * rate) + 1: was.pop_front()
	var far := 0.0
	if was[0].size() == drawn.size():
		for i in drawn.size(): far = maxf(far, drawn[i].distance_to(was[0][i]))
	quiet = 0.0 if far > .04 else quiet + 1.0 / rate
	if quiet > quiet_max:
		quiet_max = quiet
		quiet_at = "bout %d, %.1f s, %s" % [run_i + 1 + first_seed, n / rate, a.struggle.move if a.caught else a.duel.act]

func _process(d_t):
	f += 1
	if d_t > 0: rate = 1.0 / d_t
	if f < 4: return false
	if bot == "":
		if bots.is_empty(): return report()
		bot = bots.pop_front()
		run_i = 0
		runs = bouts
		begin()
		return false
	n += 1
	look()
	if a.struggle.free: flung = maxf(flung, a.struggle.mass_v.length())
	var key_now: String = "hold" if a.caught else a.duel.act if a.duel.on(a.brain) else "-"
	seconds_of[key_now] = seconds_of.get(key_now, 0.0) + 1.0 / rate
	if a.caught:
		if press >= 0 or keys.get(KEY_SHIFT, false):
			key(KEY_SHIFT, false)
			press = -1
		steer(Vector2.ZERO)
		key(KEY_SPACE, a.struggle.bot(.45, 0.0, .55).grip)
		if a.held_for < 1.5 / rate: holds += 1
		past.clear()
	else:
		if past.is_empty(): key(KEY_SPACE, false)
		play()
	# A bout ends when he holds the bull to the end, or here after 45 s.
	if n > LONG * rate or a.outcome == "won" and a.over_t > 1.4:
		var row := {"seconds": n / rate, "holds": holds, "falls": a.fight.falls.size(), "log": a.duel.rage.log.duplicate()}
		for id in FOUR: row[id] = a.duel.rage.count.get(id, 0)
		for i in range(1, row.log.size()):
			if row.log[i] == row.log[i - 1]: twice.append([run_i + first_seed, row.log[i]])
		table.append(row)
		run_i += 1
		if run_i >= runs: bot = ""
		else: begin()
	return false

func play():
	var d = a.duel
	if press >= 0 and n >= press:
		key(KEY_SPACE, false)
		key(KEY_SHIFT, false)
		press = -1
	past.append([a.brain.b, a.brain.h, d.act, d.t, d.is_open(), a.leap_ready(), d.man_side])
	while past.size() > int(.22 * rate) + 1: past.pop_front()
	mood -= 1.0 / rate
	if mood <= 0.0:
		mood = r.randf_range(2.5, 6.0)
		plan = ["bait", "bait", "bait", "wait", "walk"][r.randi() % 5]
	match plan:
		"bait": bait(past[0])
		"walk": walk(past[0])
		"wait":
			# He plays for time: dodges, and does not take the opening.
			var s: Array = past[0].duplicate()
			s[4] = false
			s[5] = false
			bait(s)

func report():
	print("bout  seconds  holds  falls   paw  root  buck  rear")
	for i in table.size():
		var x: Dictionary = table[i]
		print("%4d  %7.0f  %5d  %5d  %4d  %4d  %4d  %4d" % [i + 1 + first_seed, x.seconds, x.holds, x.falls, x.paw, x.root, x.buck, x.rear])
		if OS.get_environment("VERBOSE") != "": print("      ", x.log)
	print("s: ", seconds_of)
	ok(quiet_max < 1.5, "never idle for 1.5 s (longest %.2f s: %s)" % [quiet_max, quiet_at])
	ok(table.all(func(x): return x.seconds <= 30.0 or FOUR.all(func(id): return x[id] > 0)), "every bout over 30 s shows paw, root, buck and rear")
	ok(twice.is_empty(), "no move twice in a row %s" % str(twice))
	ok(trod < .05, "no hoof on a fallen man (%.2f s) %s" % [trod, trod_at])
	ok(flung < 9.5, "no throw faster than a bull can throw (%.1f m/s)" % flung)
	print("RAGE ", "PASS" if fails == 0 else "FAIL")
	quit(fails)
	return true

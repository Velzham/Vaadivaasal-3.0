extends "res://tests/duel.gd"
# The bull's body in the duel, measured on the drawn skeleton: hoof drift for each act, joint limits, speed changes.
#   godot --headless --fixed-fps 60 --path . --script res://tests/bull_body.gd      BOT=bait|run|walk|stand|tease   LIST=1 prints each long slide
const HOOF := ["fN_hoof", "fF_hoof", "hN_hoof", "hF_hoof"]
var sk: Skeleton3D
var rest := []
var ids := []
var contact := [null, null, null, null]        # {"at", "act", "worst", "n"}
var slides := {}                                # act -> [m, ...]
var v_was := Vector2.INF
var h_was := 0.0
var t_was := 0.0
var side_g := []
var long_a := []
var spin := []                                  # rad/s2
var frames := 0
var planted_turn := 0
var turn_frames := 0

# Dodges each charge and never leaps, keeps his distance and walks round him.
var side_way := 1.0
func tease(s):
	var hv := Vector2.from_angle(s[1])
	var rel: Vector2 = a.p - s[0]
	if a.fall_t > 0 or a.getup_t > 0: return steer(Vector2.ZERO)
	if s[2] in ["launch", "charge"]:
		var q: Array = s.duplicate()
		q[4] = false
		q[5] = false
		return bait(q)
	var way := rel.normalized().rotated(PI / 2 * side_way) + rel.normalized() * clampf((390.0 - rel.length()) / 60.0, -1.0, 1.0)
	if not Rect2(60, 30, 740, 430).has_point(a.p + way.normalized() * 40):
		if n % 20 == 0: side_way = -side_way
		way = Vector2(420, 245) - a.p
	steer(way)
	if s[2] in ["hook", "kick"] and rel.length() < 190 and press < 0 and a.cooldown <= 0: tap(KEY_SHIFT)

var calm_t := 0.0
var calms := []
var missed_at := -1.0
var back_t := []          # s from the end of an opening that he did not take to the next attack
var still := 0.0
var still_max := 0.0
var acts_t := {}
func _initialize():
	super()
	if OS.get_environment("BOT") == "":
		bots = ["bait", "run", "walk", "tease"]
		OS.set_environment("RUNS", "3")

var hunt_was := 0.0
func hunt():
	var d = a.duel
	var now_dt: float = clampf(d.time - hunt_was, 0.0, .1)
	hunt_was = d.time
	acts_t[d.act] = acts_t.get(d.act, 0.0) + 1 / 60.0
	if d.calm > 0.0: calm_t += now_dt
	elif calm_t > 0.0:
		if calm_t > 1.0 or a.brain.b.distance_to(a.p) > 330.0: calms.append(calm_t)      # shorter: the man came in
		calm_t = 0.0
	if d.is_open(): missed_at = d.time
	elif missed_at >= 0.0:
		if a.fall_t > 0 or a.getup_t > 0 or d.calm > 0.0: missed_at = -1.0
		elif d.act in ["tell", "hook", "kick", "launch", "rear", "buck"]:
			back_t.append(d.time - missed_at)
			missed_at = -1.0
	# The man comes in and the bull does nothing at all.
	var rel: Vector2 = a.brain.b - a.p
	var idle_now: bool = d.act in ["watch", "circle", "show"] and d.vel.length() < .1 and absf(d.turn) < .15
	still = still + now_dt if idle_now and rel.length() < 300.0 and d.man_v.dot(rel.normalized()) > 70.0 and a.fall_t <= 0 and a.getup_t <= 0 else 0.0
	still_max = maxf(still_max, still)

# Veeran, degrees from rest; knees signed.
var man := {}
func man_now():
	var rp = a.man_limit
	if rp == null or rp.limits < 1.0: return
	var ms: Skeleton3D = rp.get_skeleton()
	for k in RunPose.MOST:
		var i: int = rp.ids.get(k, -1)
		if i < 0: continue
		var x := (ms.get_bone_rest(i).basis.get_rotation_quaternion().inverse() * ms.get_bone_pose_rotation(i)).normalized().get_angle()
		man[k] = maxf(man.get(k, 0.0), minf(x, TAU - x))
	for k in ["calf_l", "calf_r"]:
		var x: float = rp.knee(ms, k)
		man[k + "+"] = maxf(man.get(k + "+", 0.0), x)
		man[k + "-"] = minf(man.get(k + "-", 0.0), x)

func hook():
	a.man_limit.get_skeleton().skeleton_updated.connect(man_now)
	sk = a.bull_skel
	for b in HOOF:
		ids.append(sk.find_bone(b))
		rest.append(0.0)
	for j in 4: rest[j] = (sk.global_transform.basis * sk.get_bone_global_rest(ids[j]).origin).y
	sk.skeleton_updated.connect(sample)

func sample():
	if a.brain == null or a.caught or not a.duel.on(a.brain): 
		contact = [null, null, null, null]
		return
	frames += 1
	joints_now()
	var act: String = a.duel.act
	var down := 0
	for j in 4:
		var at: Vector3 = sk.global_transform * sk.get_bone_global_pose(ids[j]).origin
		# A hoof that paws, stomps or kicks slides on purpose.
		if a.duel.clip_legs and a.bull_rig._anchors.has(j) or acting(j):
			contact[j] = null
			continue
		if at.y < rest[j] + .012:
			down += 1
			if contact[j] == null: contact[j] = {"at": at, "act": act, "worst": 0.0, "n": 0, "miss": 0.0}
			var c = contact[j]
			c.n += 1
			var goal: Vector3 = a.bull_rig.foot[j]
			c.miss = maxf(c.miss, Vector2(at.x - goal.x, at.z - goal.z).length())
			var d := Vector2(at.x - c.at.x, at.z - c.at.z).length()
			if d > c.worst:
				c.worst = d
				c.act = act
		elif contact[j] != null:
			close(j)
	if absf(a.duel.turn) > 1.5:
		turn_frames += 1
		planted_turn += int(down == 4)

func acting(j: int) -> bool:
	return (a.duel_body._ease.get(j, Vector3.ZERO) as Vector3) != Vector3.ZERO

# Angle of each leg joint against the rest pose, + = folded the way cattle fold it. Degrees.
var joints := {}
const CHAIN := [["scap", "hum", "rad", "can", "pas", "hoof"], ["fem", "tib", "mt", "pas", "hoof"]]
func bend_of(pose: Callable, j: int) -> Dictionary:
	var out := {}
	var names: Array = CHAIN[0 if j < 2 else 1]
	var at := names.map(func(x): return pose.call(sk.find_bone(HOOF[j].left(2) + "_" + x)).origin)
	for k in range(1, names.size() - 1):
		var up: Vector3 = at[k] - at[k - 1]
		var low: Vector3 = at[k + 1] - at[k]
		out[names[k]] = rad_to_deg(atan2(up.cross(low).x, up.y * low.y + up.z * low.z))
	return out

var rest_bend := []
func joints_now():
	if rest_bend.is_empty():
		for j in 4: rest_bend.append(bend_of(sk.get_bone_global_rest, j))
	for j in 4:
		var b := bend_of(sk.get_bone_global_pose, j)
		for k in b:
			var x := wrapf(b[k] - rest_bend[j][k], -180.0, 180.0)
			var id: String = ("fore " if j < 2 else "hind ") + k
			var e: Array = joints.get_or_add(id, [0.0, 0.0, "", ""])
			if x < e[0]: joints[id] = [x, e[1], a.duel.act, e[3]]
			elif x > e[1]: joints[id] = [e[0], x, e[2], a.duel.act]
	for b in BullBody.LIMIT:
		var i := sk.find_bone(b)
		var x := rad_to_deg((sk.get_bone_rest(i).basis.get_rotation_quaternion().inverse() * sk.get_bone_pose_rotation(i)).normalized().get_angle())
		x = minf(x, 360.0 - x)
		var e: Array = joints.get_or_add(b, [0.0, 0.0, "", ""])
		if x > e[1]: joints[b] = [0.0, x, "", a.duel.act]

func close(j: int):
	var c = contact[j]
	contact[j] = null
	if c.n < 3: return
	slides.get_or_add(c.act, []).append(c.worst)
	if OS.get_environment("LIST") != "" and c.worst > .03: print("slide %.2f m  %s  %s  %d frames  t %.2f  run %.1f turn %.1f off target %.2f gait %s pivot %s" % [c.worst, c.act, HOOF[j], c.n, a.duel.time, a.duel.run, a.duel.turn, c.miss, a.bull_rig.gait_name, a.bull_rig._pivoting])

func watch_bull():
	super()
	if ids.is_empty(): hook()
	var d = a.duel
	if not a.caught and n > 2 and d.on(a.brain): hunt()
	if n <= 2: contact = [null, null, null, null]
	if n <= 2 or a.caught or not d.on(a.brain): 
		v_was = Vector2.INF
		return
	var step: float = d.time - t_was
	t_was = d.time
	if v_was != Vector2.INF and step > .004 and step < .1 and d.log.size() > 1:
		var acc: Vector2 = (d.vel - v_was) / step
		var way: Vector2 = d.vel.normalized() if d.vel.length() > 1.0 else a.brain.hv()
		side_g.append(absf(acc.cross(way)) / 9.81)
		long_a.append(acc.dot(way))
		spin.append(absf(d.turn - h_was) / step)
		if spin[-1] > 20.0 and OS.get_environment("LIST") != "": print("turn jump %.0f in %s at %.2f s, was %.2f now %.2f, log %s" % [spin[-1], d.act, d.t, h_was, d.turn, d.log.slice(-3)])
	v_was = d.vel
	h_was = d.turn

func report() -> bool:
	print("frames ", frames)
	for k in joints: print("joint %-10s %5.0f (%s) .. %4.0f (%s)" % [k, joints[k][0], joints[k][2], joints[k][1], joints[k][3]])
	for act in slides:
		var s: Array = slides[act]
		s.sort()
		print("%-7s contacts %4d  drift median %.1f cm  p95 %.1f cm  max %.1f cm" % [act, s.size(), s[s.size() / 2] * 100, s[int(s.size() * .95)] * 100, s[-1] * 100])
	side_g.sort()
	long_a.sort()
	spin.sort()
	print("side p99 %.2f g  max %.2f g   speed up max %.1f  brake max %.1f m/s2   turn change max %.0f rad/s2" % [side_g[int(side_g.size() * .99)], side_g[-1], long_a[-1], -long_a[0], spin[-1]])
	print("turning with all four hooves down: %.0f %%" % (100.0 * planted_turn / maxf(1, turn_frames)))
	print("time in s: ", acts_t.keys().map(func(k): return "%s %.1f" % [k, acts_t[k]]), "  calm: ", calms.map(func(x): return snappedf(x, .1)), "  back after a miss: ", back_t.map(func(x): return snappedf(x, .01)))
	print("man (deg): ", man.keys().map(func(k): return "%s %.0f" % [k, rad_to_deg(man[k])]))
	var worst := 0.0
	var where := ""
	for act in slides: if slides[act][-1] > worst:
		worst = slides[act][-1]
		where = act
	ok(worst < .03, "a planted hoof drifts under 3 cm (widest %.1f cm, %s)" % [worst * 100, where])
	ok(side_g[-1] <= .9, "side force at most 0.8 g (+0.1 for the change of speed in a side step): %.2f" % side_g[-1])
	ok(long_a[-1] < 16.0 and -long_a[0] < 12.5, "no instant change of speed")
	ok(spin[-1] < 20.0, "no instant change of turn")
	var out := []
	for j in 2:
		for k in BullBody.LEG_LIMIT[j]:
			var got: Array = joints.get(("fore " if j == 0 else "hind ") + k, [0, 0])
			if got[0] < BullBody.LEG_LIMIT[j][k][0] - 3.0 or got[1] > BullBody.LEG_LIMIT[j][k][1] + 3.0: out.append([j, k, got])
	for k in BullBody.LIMIT: if joints.get(k, [0, 0])[1] > rad_to_deg(BullBody.LIMIT[k]) + 1.0: out.append([k, joints[k]])
	ok(out.is_empty(), "the bull's joints stay in range %s" % str(out))
	var bad := []
	for k in RunPose.MOST: if man.get(k, 0.0) > RunPose.MOST[k] + .02: bad.append([k, rad_to_deg(man[k])])
	for k in ["calf_l", "calf_r"]: if man.get(k + "+", 0.0) > RunPose.KNEE[1] + .02 or man.get(k + "-", 0.0) < RunPose.KNEE[0] - .02: bad.append([k, man[k + "+"], man[k + "-"]])
	ok(bad.is_empty(), "Veeran's joints stay in range %s" % str(bad))
	ok(still_max < .35, "he never stands still while the man comes in (longest %.2f s)" % still_max)
	if not back_t.is_empty(): ok(back_t.max() < 2.0, "after an opening that is not taken he attacks again (%.2f s)" % back_t.max())
	if not calms.is_empty(): ok(calms.max() < 4.6, "between some attacks he circles and paws, 4 s at most: %s" % str(calms.map(func(x): return snappedf(x, .1))))
	return super()

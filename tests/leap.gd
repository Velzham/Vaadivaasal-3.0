# The running jump and clench. Run with VV_NO_SAVE=1 --fixed-fps 60.
# CASE=clean|weak|miss|horn GAIT=stand|trot|gallop SIDE=1|-1 plays one scene (used for the clips).
# Without CASE it checks every one. REVIEW=1 looks from the side and hides the HUD, for the clips.
extends SceneTree

const SPEED := {"stand": 0.0, "trot": 137.0, "gallop": 330.0}
var list: Array = []
var i := -1
var a
var lead
var n := 0
var fails: Array[String] = []
var c := {}
var m := {}
var cam: Camera3D
var centre := Vector3.ZERO

func _initialize():
	if OS.get_environment("CASE") != "":
		list = [{"case": OS.get_environment("CASE"), "gait": OS.get_environment("GAIT"), "side": float(OS.get_environment("SIDE"))}]
	else:
		for g in SPEED:
			for s in [1.0, -1.0]:
				list.append({"case": "clean", "gait": g, "side": s})
		for extra in [["weak", "trot"], ["miss", "stand"], ["horn", "stand"]]:
			list.append({"case": extra[0], "gait": extra[1], "side": 1.0})

func next_scene():
	if a:
		a.queue_free()
		a = null
	i += 1
	n = 0
	if i >= list.size():
		print("RESULT ", "PASS" if fails.is_empty() else "FAIL %s" % str(fails))
		quit(0 if fails.is_empty() else 1)
		return
	c = list[i]
	m = {"step": 0.0, "low": 9.0, "palm": 0.0, "joint": 0.0, "last": null, "started": -1, "caught": -1, "kind": "", "down": false, "pose": {}}
	a = load("res://arena.tscn").instantiate()
	root.add_child(a)

func _process(_dt):
	if a == null:
		next_scene()
		return false
	n += 1
	if n == 2:
		a.ready_to_start = false
		a.rules.cfg.merge({"win_grip_metres": 1e6, "win_grip_seconds": 1e6, "win_jumps": 99}, true)
		a.ai.rng.seed = 7
		lead = load("res://tests/leap_lib.gd").new()
		lead.setup(a, "catcher", "")
		a.modes = lead
		a.hand_ik.get_skeleton().skeleton_updated.connect(measure)
		return false
	if a.brain == null:
		return false
	var br = a.brain
	var s: float = c.side
	if n == 4:
		br.b = Vector2(110 if c.gait == "gallop" else 260, 245)
		br.h = 0.0
		lead.v = SPEED[c.gait]
		var off := {"clean": Vector2(-25, 140), "weak": Vector2(-150, 34), "miss": Vector2(-20, 130), "horn": Vector2(150, 6)}[c.case] as Vector2
		if c.gait == "gallop":
			off = Vector2(-50, 105)
		a.p = br.b + Vector2(off.x, off.y * s)
		a.vel = Vector2(lead.v, 0)
		a.man_prev = a.world(a.p)
	if n < 4:
		return false
	steer(br, s)
	if OS.get_environment("REVIEW") != "":
		review(br, s)
	if c.case == "miss" and a.leap.phase == "air":
		lead.v = 320.0        # it bolts as he leaves the ground
	if a.leap.active() and m.started < 0:
		m.started = n
		m.kind = a.leap.kind
	if a.caught and m.caught < 0:
		m.caught = n
	if a.fall_t > 0.0:
		m.down = true
	if n >= 150 or br.b.x > 800.0:
		judge()
		next_scene()
	return false

## A side view of the same scene, close enough to see hands and feet.
func review(br, s: float):
	var want: Vector3 = a.world(br.b).lerp(a.world(a.p), .65) + Vector3(0, .95, 0)
	if cam == null:
		cam = Camera3D.new()
		root.add_child(cam)
		cam.fov = 34
		centre = want
		for layer in a.find_children("*", "CanvasLayer", true, false):
			layer.visible = false
	centre = centre.lerp(want, .2)
	cam.current = true
	cam.global_position = centre + Vector3(1.6, .75, s * 5.6)
	cam.look_at(centre)

## Runs at the hump and presses when it is in reach, as a player would.
func steer(br, s: float):
	var hump: Vector2 = br.b + Vector2(0, 32.0 * s)
	a.touch.sprint = c.gait == "gallop"
	if a.caught:
		a.touch.move = Vector2.ZERO
		a.touch.grip = true
		return
	if m.started >= 0 or n < 14:
		a.touch.grip = false
		var keep := Vector2(1, 0) if c.gait == "gallop" and m.started < 0 else Vector2.ZERO
		a.touch.move = BroadcastCam.world_to_screen(keep) if keep != Vector2.ZERO else Vector2.ZERO
		return
	var goal: Vector2 = hump + Vector2(lead.v * .25, 0) - a.p
	if c.case == "horn":
		goal = br.b - a.p
	elif c.case == "weak":
		goal = hump + Vector2(lead.v * .5, 0) - a.p
	a.touch.move = BroadcastCam.world_to_screen(goal.normalized())
	var dist: float = a.p.distance_to(hump)
	var reach: float = a.leap.reach(a.vel.length())
	var want := .9
	if c.case == "horn":
		want = 1.0
	elif c.case == "weak":
		want = .98
	if dist <= reach * want or (c.case == "horn" and a.p.distance_to(br.b) < 100.0):
		a.touch.grip = true
		a.grip_press()

func measure():
	if a == null or m.started < 0 or n < m.started:
		return
	var sk: Skeleton3D = a.hand_ik.get_skeleton()
	var at: Vector3 = a.veeran.position
	var flying: bool = a.leap.active()
	var holding: bool = a.caught
	if m.last != null and m.last_n != n and (flying or holding):
		if OS.get_environment("TRACE") != "" and at.distance_to(m.last) / maf(n - m.last_n) > .18:
			print("STEP f", n, " caught ", m.caught, " u ", a.leap.u, " ", a.leap.phase, " d ", at - m.last, " p ", a.p, " b ", a.b)
		var step := at.distance_to(m.last) / maf(n - m.last_n)
		# In the leap he may not jump about. On the hump the bull whips him: up to 25 m/s for a moment.
		if holding and n > m.caught + 2: m.swing = maxf(m.get("swing", 0.0), step)
		elif holding: m.land = maxf(m.get("land", 0.0), step)      # hump and man both move in these frames
		else: m.step = maxf(m.step, step)
	if m.last == null or m.last_n != n:
		m.last = at
		m.last_n = n
		for arm in a.hand_ik.arms:
			for bone in [arm.a, arm.b, arm.c]:
				var q: Quaternion = sk.get_bone_pose_rotation(bone)
				if m.pose.has(bone) and holding and n <= m.caught + 12:
					m.joint = maxf(m.joint, rad_to_deg(q.angle_to(m.pose[bone])))
				m.pose[bone] = q
	if holding and m.caught >= 0 and n - m.caught > 36:
		for name in ["foot_l", "foot_r"]:
			m.low = minf(m.low, (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(name))).origin.y)
		for k in 2:
			var arm = a.hand_ik.arms[k]
			if arm.w < .99:
				continue
			var palm: Vector3 = sk.global_transform * (sk.get_bone_global_pose(arm.c) * arm.palm)
			m.palm = maxf(m.palm, arm.t.global_position.distance_to(palm))

func maf(x: int) -> float:
	return float(maxi(1, x))

func judge():
	var tag := "%s %s side %d" % [c.case, c.gait, int(c.side)]
	var info := "leap=%s frame %d, contact %d, max move %.3f m/frame, palm %.3f m, lowest ankle %.3f, joint step %.1f" % [m.kind, m.started, m.caught, m.step, m.palm, m.low, m.joint]
	var ok: bool = m.started >= 0
	match c.case:
		"clean", "weak":
			ok = ok and m.caught > 0 and m.kind == c.case
			ok = ok and m.step < .22 and m.get("land", 0.0) < .36 and m.get("swing", 0.0) < .5 and m.palm < .04 and m.low > .03 and m.joint < 32.0
		"miss":
			ok = ok and m.caught < 0 and a.missed
		"horn":
			ok = ok and m.caught < 0 and m.kind == "horn" and m.down
	print(("PASS " if ok else "FAIL ") + tag + " | " + info)
	if not ok:
		fails.append(tag)

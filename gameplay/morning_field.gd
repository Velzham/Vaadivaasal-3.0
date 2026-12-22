class_name MorningField
extends GrazingStage
## The first morning: two calves come close, a grown bull grazes far to the right.
## Uses the existing field, rig and clips. Nothing on screen points at the bull; he only snorts.

const WALK := 1.25
const HOME_M := 9.0
const EYE := 1.42

var animals: Array = []
var look := 0.0
var look_want := 0.0
var walked := 0.0
var walking := false
var _rng := RandomNumberGenerator.new()

func fill_field(offers: Array) -> void:
	_rng.seed = int(offers[0].seed)
	add_calves(offers.slice(0, 2))
	animals = calves.duplicate()
	for i in 2:
		var bold: bool = offers[i].temperament in ["Feisty", "Proud"]
		_ready_acts(animals[i], ["head_toss", "snort"] if bold else ["alert_scan", "weight_shift"])
		if not bold:   # a careful calf stops a little further away
			animals[i].goal += Vector3(animals[i].side * 0.35, 0, -0.9)
	add_calves([offers[2]])
	var c: Dictionary = calves.pop_back()
	var n: Node3D = c.node
	n.find_child("Skeleton3D", true, false).get_children().filter(func(x: Node) -> bool: return x is CalfShape).map(func(x: Node) -> void: x.queue_free())
	n.scale = Vector3.ONE * 1.4
	n.position = Vector3(11.0, 0, -15.0)
	n.rotation.y = 2.2
	c.merge({"goal": n.position, "state": "graze", "side": 1.0, "v": 0.0, "adult": true}, true)
	_ready_acts(c, ["snort"])
	animals.append(c)

## After a relaunch the chosen animal already stands with the player.
func resume_with(i: int) -> void:
	pick(i)
	for k in animals.size():
		animals[k].node.position = animals[k].goal
		animals[k].v = 0.0

func _ready_acts(c: Dictionary, acts: Array) -> void:
	c["acts"] = acts
	c["act"] = ""
	c["next"] = _rng.randf_range(2.0, 5.0)
	var ap: AnimationPlayer = c.anim
	var lib := ap.get_animation_library("")
	var src_root: Node = load(ArenaStage.CLIPS).instantiate()
	var src: AnimationPlayer = src_root.get_node("AnimationPlayer")
	for a in ["snort", "alert_scan", "weight_shift", "sniff_ground", "head_toss"]:
		if src.has_animation(a) and not lib.has_animation(a):
			lib.add_animation(a, src.get_animation(a).duplicate())
	src_root.free()
	if lib.has_animation("sniff_ground"):
		lib.get_animation("sniff_ground").loop_mode = Animation.LOOP_LINEAR

func pick(i: int) -> void:
	_picked = i
	for k in animals.size():
		var c: Dictionary = animals[k]
		c.act = ""
		if k == i:
			c.goal = Vector3(0.0, 0, -0.5 if c.has("adult") else 0.1)
			c.state = "come"
		elif not c.has("adult"):
			c.goal = Vector3(c.side * 5.5, 0, -8.0)
			c.state = "leave"
	look_want = 0.0

## Index of the animal under the point, or -1.
func touched(at: Vector2) -> int:
	var best := -1
	var near := INF
	for i in animals.size():
		var n: Node3D = animals[i].node
		var mid := n.position + Vector3(0, 0.95 * n.scale.y, 0)
		if camera.is_position_behind(mid):
			continue
		var d := at.distance_to(camera.unproject_position(mid))
		var reach := clampf(720.0 * n.scale.y / maxf(1.0, camera.position.distance_to(mid)), 46.0, 230.0)
		if d < reach and d < near:
			near = d
			best = i
	return best

func turn(amount: float) -> void:
	look_want = clampf(look_want + amount, -0.75, 0.5)

func close_by() -> bool:
	return _picked >= 0 and animals[_picked].node.position.distance_to(animals[_picked].goal) < 0.4

func home_share() -> float:
	return walked / HOME_M

func _process(dt: float) -> void:
	_time += dt
	if walking and walked < HOME_M:
		walked = minf(HOME_M, walked + WALK * dt)
	look = lerpf(look, look_want, 1.0 - exp(-6.0 * dt))
	var step := 0.035 * absf(sin(walked * 3.2))
	camera.position = Vector3(0.05 * sin(_time * 0.6), EYE + 0.02 * sin(_time * 1.9) + step, 3.4 - walked)
	camera.rotation = Vector3(-0.174, look, 0)
	if walked > 0.0:
		# The animal walks at the player's shoulder, a little ahead.
		var c: Dictionary = animals[_picked]
		c.goal = Vector3(1.15, 0, camera.position.z - (4.0 if c.has("adult") else 2.9))
	for c in animals:
		_step(c, dt)

func _step(c: Dictionary, dt: float) -> void:
	var n: Node3D = c.node
	var to: Vector3 = c.goal - n.position
	var d := to.length()
	var top: float = {"run": 5.6, "come": 3.0 if d > 4.0 else 1.9, "leave": 2.5, "wait": 0.0, "graze": 0.0}[c.state]
	c.v = move_toward(c.v, minf(top, sqrt(maxf(d - 0.05, 0.0) * 5.0)), dt * 4.5)
	var face := camera.position - n.position if d < 0.3 or c.state == "wait" else to
	if c.state == "graze":
		face = Vector3(c.side, 0, -0.9)
	n.rotation.y = lerp_angle(n.rotation.y, atan2(face.x, face.z), 1.0 - exp(-3.5 * dt))
	if d > 0.06:
		n.position += to.normalized() * minf(c.v * dt, d)
	elif c.state == "run":
		c.state = "wait"
	elif c.state == "leave":
		c.state = "graze"
	var ap: AnimationPlayer = c.anim
	var rest := "sniff_ground" if c.state == "graze" else "idle_breathe"
	var clip := "run" if c.v > 3.2 else ("trot" if c.v > 2.1 else ("walk_slow" if c.v > 0.12 else rest))
	if clip == rest:
		c.next -= dt
		if c.act == "" and c.next <= 0.0:
			c.act = c.acts[_rng.randi_range(0, c.acts.size() - 1)]
			ap.speed_scale = 1.0
			ap.play(c.act, 0.35)
		if c.act != "":
			if ap.current_animation == c.act:
				return
			c.act = ""
			c.next = _rng.randf_range(4.0, 8.0)
	else:
		c.act = ""
	if ap.current_animation != clip and ap.has_animation(clip):
		ap.play(clip, 0.28)
	ap.speed_scale = {"run": c.v / 4.0, "trot": c.v / 1.55, "walk_slow": c.v / 0.62}.get(clip, 1.0)

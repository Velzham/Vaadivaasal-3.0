class_name GrazingStage
extends Node3D
## First morning. The player stands in the grass and two calves run up to the camera.
## The calves are the game's own bull rig, scaled down with young proportions.

const RUN_SPEED := 3.1
var camera := Camera3D.new()
var calves: Array = []      # {node, anim, side, z, speed, state}
var _time := 0.0
var _picked := -1
var _grass: MultiMeshInstance3D

## Young proportions: larger head and ears, small horns, low hump, longer legs for the body.
class CalfShape extends SkeletonModifier3D:
	func _process_modification() -> void:
		var sk := get_skeleton()
		for pair in [["head", 1.16], ["horn_L", 0.24], ["horn_R", 0.24], ["hump", 0.55], ["ear_L", 1.25], ["ear_R", 1.25], ["dew1", 0.6]]:
			var i := sk.find_bone(pair[0])
			sk.set_bone_pose_scale(i, Vector3.ONE * float(pair[1]))

func _ready() -> void:
	var pal := RevampTheme.tokens
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = pal.color("ice").lerp(pal.color("secondary"), 0.45)
	sm.sky_horizon_color = pal.color("base").lerp(pal.color("gold"), 0.35)
	sm.ground_horizon_color = pal.color("gold").lerp(pal.color("base"), 0.45)
	sm.ground_bottom_color = pal.color("leaf")
	sky.sky_material = sm
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = pal.color("base")
	e.ambient_light_energy = 0.6
	e.fog_enabled = true
	e.fog_light_color = pal.color("base").lerp(pal.color("ice"), 0.3)
	e.fog_density = 0.006
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-24, 38, 0)
	sun.light_color = pal.color("gold").lerp(pal.color("base"), 0.5)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)
	var disc := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 4.0
	sph.height = 8.0
	disc.mesh = sph
	disc.material_override = _flat(pal.color("gold").lerp(pal.color("base"), 0.4), true)
	disc.position = Vector3(9, 5.5, -58)
	add_child(disc)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(160, 130)
	ground.mesh = plane
	ground.material_override = _flat(pal.color("grass"))
	ground.position.z = -45
	add_child(ground)
	for i in 9:
		var hill := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = 1.0
		hm.height = 2.0
		hill.mesh = hm
		hill.scale = Vector3(13 + (i * 7) % 9, 2.6 + (i * 5) % 4, 7)
		hill.position = Vector3(-52 + i * 13, -0.6, -62 - (i * 11) % 10)
		hill.material_override = _flat(pal.color("leaf").lerp(pal.color("base"), 0.28))
		add_child(hill)
	for spot in [[-9.5, -17], [10.5, -21], [-15, -30], [17, -34], [4.5, -40]]:
		_palm(Vector3(spot[0], 0, spot[1]), pal)
	_make_grass(pal)
	camera.position = Vector3(0, 1.42, 3.4)
	camera.fov = 52
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	add_child(camera)
	camera.look_at(Vector3(0, 0.12, -4))
	camera.current = true

func _flat(c: Color, unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func _palm(at: Vector3, pal: VVPaletteTokens) -> void:
	var trunk := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.height = 5.6
	cyl.top_radius = 0.13
	cyl.bottom_radius = 0.22
	trunk.mesh = cyl
	trunk.material_override = _flat(pal.color("timber"))
	trunk.position = at + Vector3(0, 2.8, 0)
	add_child(trunk)
	for k in 9:
		var leaf := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.6, 2.5, 0.05)
		leaf.mesh = pm
		leaf.material_override = _flat(pal.color("leaf"))
		var a := TAU * k / 9.0
		leaf.basis = Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 1.95)
		leaf.position = at + Vector3(sin(a) * 1.1, 5.35, cos(a) * 1.1)
		add_child(leaf)

func _make_grass(pal: VVPaletteTokens) -> void:
	var blade := PrismMesh.new()
	blade.size = Vector3(0.045, 0.34, 0.01)
	var mat := _flat(pal.color("grass").lerp(pal.color("leaf"), 0.45))
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color.WHITE
	blade.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = blade
	mm.instance_count = 5200
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in mm.instance_count:
		var z := 2.6 - pow(rng.randf(), 1.7) * 26.0
		var x := rng.randf_range(-1.0, 1.0) * (3.5 + absf(z - 3.0) * 0.75)
		var s := rng.randf_range(0.6, 1.35)
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3))
		mm.set_instance_transform(i, Transform3D(b.scaled(Vector3(1, s, 1)), Vector3(x, 0.13 * s, z)))
		mm.set_instance_color(i, pal.color("grass").lerp(pal.color("leaf"), rng.randf()).lerp(pal.color("gold"), rng.randf() * 0.35))
	_grass = MultiMeshInstance3D.new()
	_grass.multimesh = mm
	_grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_grass)

func add_calves(pair: Array) -> void:
	for i in pair.size():
		var n: Node3D = load("res://rigs/bull_rig.glb").instantiate()
		add_child(n)
		n.scale = Vector3.ONE * 0.80
		Wardrobe.dress_bull(n, pair[i])
		for g in n.find_children("VV_Garland*", "", true, false):
			g.visible = false   # a free calf wears nothing yet
		var sk: Skeleton3D = n.find_child("Skeleton3D", true, false)
		sk.add_child(CalfShape.new())
		var ap: AnimationPlayer = n.get_node("AnimationPlayer")
		var lib := ap.get_animation_library("")
		var src_root: Node = load(ArenaStage.CLIPS).instantiate()
		var src: AnimationPlayer = src_root.get_node("AnimationPlayer")
		for a in ["idle_breathe", "trot", "walk_slow", "head_toss"]:
			lib.add_animation(a, src.get_animation(a).duplicate())
		src_root.free()
		for a in ["run", "trot", "idle_breathe", "walk_slow"]:
			lib.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		var side := -1.0 if i == 0 else 1.0
		n.position = Vector3(side * 2.6, 0, -17.0 - i * 1.4)
		ap.play("run")
		calves.append({"node": n, "anim": ap, "side": side, "goal": Vector3(side * 1.25, 0, -1.1 - i * 0.25), "state": "run", "v": 5.6})

func pick(i: int) -> void:
	_picked = i
	for k in calves.size():
		var c: Dictionary = calves[k]
		c.goal = Vector3(0.0, 0, 0.1) if k == i else Vector3(c.side * 5.5, 0, -8.0)
		c.state = "come" if k == i else "leave"

func arrived() -> bool:
	return calves.all(func(c: Dictionary) -> bool: return c.state == "wait")

func _process(dt: float) -> void:
	_time += dt
	camera.position = Vector3(0.05 * sin(_time * 0.6), 1.42 + 0.02 * sin(_time * 1.9), 3.4)
	for c in calves:
		var n: Node3D = c.node
		var to: Vector3 = c.goal - n.position
		var d := to.length()
		var top: float = {"run": 5.6, "come": 1.5, "leave": 2.5, "wait": 0.0, "graze": 0.0}[c.state]
		var want := minf(top, sqrt(maxf(d - 0.05, 0.0) * 5.0))
		c.v = move_toward(c.v, want, dt * 4.5)
		var face := camera.position - n.position if d < 0.3 or c.state in ["wait", "graze"] else to
		if c.state == "graze":
			face = Vector3(c.side, 0, -0.2)
		n.rotation.y = lerp_angle(n.rotation.y, atan2(face.x, face.z), 1.0 - exp(-3.5 * dt))
		if d > 0.06:
			n.position += to.normalized() * minf(c.v * dt, d)
		elif c.state == "run":
			c.state = "wait"
		elif c.state == "leave":
			c.state = "graze"
		var ap: AnimationPlayer = c.anim
		var clip := "run" if c.v > 3.2 else ("trot" if c.v > 1.7 else ("walk_slow" if c.v > 0.12 else "idle_breathe"))
		if ap.current_animation != clip:
			ap.play(clip, 0.28)
		ap.speed_scale = {"run": c.v / 4.0, "trot": c.v / 1.55, "walk_slow": c.v / 0.62, "idle_breathe": 1.0}[clip]

func screen_point(i: int) -> Vector2:
	return camera.unproject_position(calves[i].node.position + Vector3(0, 1.45, 0))

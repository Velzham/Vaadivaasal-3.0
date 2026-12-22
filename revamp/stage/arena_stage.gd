class_name ArenaStage
extends "res://arena.gd"
## Live backdrop for every menu: the real arena, the player's real bull and Veeran.
## It reuses the arena builder, so the menus and the bout always show one place.
## No bout runs here: arena.gd's _ready, input and physics are replaced.

const CLIPS := "res://bull/clips_trellis.glb"
const SHOTS := {
	# camera position, look point, horizontal fov, bull at, bull yaw, man at, man yaw, man clip
	"home": [Vector3(5.6, 1.75, -0.9), Vector3(0.0, 1.35, -0.75), 52.0, Vector3(-0.2, 0, -1.55), 1.05, Vector3(0.55, 0, 0.0), 1.5, "Idle"],
	"wide": [Vector3(21.0, 8.2, 0.0), Vector3(-6.0, 1.6, 0), 56.0, Vector3(-3.0, 0, -0.6), 1.45, Vector3(-1.6, 0, 1.0), 1.4, "Idle"],
	"bull": [Vector3(4.9, 1.7, 1.9), Vector3(-0.1, 1.05, 0.95), 50.0, Vector3(0, 0, 0), 0.95, Vector3.INF, 0.0, "Idle"],
	"market": [Vector3(5.6, 1.8, 2.2), Vector3(-0.3, 0.95, 1.75), 52.0, Vector3(0, 0, 0), 1.0, Vector3.INF, 0.0, "Idle"],
	"man": [Vector3(3.6, 1.65, 0.3), Vector3(0, 1.30, 1.15), 44.0, Vector3(-3.4, 0, -1.9), 1.0, Vector3(0, 0, 0), 1.45, "Idle"],
	"train": [Vector3(6.6, 2.0, 2.6), Vector3(0, 0.55, 0.2), 56.0, Vector3(-0.8, 0, -0.9), 0.9, Vector3(0.9, 0, 0.9), 1.2, "Idle"],
	"win": [Vector3(7.0, 2.1, 0.4), Vector3(0, 1.0, 0.1), 50.0, Vector3(-0.7, 0, -0.7), 1.15, Vector3(0.7, 0, 0.75), 1.45, "Dance"],
	"loss": [Vector3(7.0, 2.1, 0.4), Vector3(0, 1.0, 0.1), 50.0, Vector3(-0.7, 0, -0.7), 1.15, Vector3(0.7, 0, 0.75), 1.45, "Crouch_Idle"],
}

var shot_name := ""
var _bull_anim: AnimationPlayer
var _man_anim: AnimationPlayer
var _master := ""
var _next_act := 4.0
var _acting_now := false
var _spin := 0.0
var _drift := 0.0

func _ready() -> void:
	ease_curve.add_point(Vector2(0, 0), 0, 0)
	ease_curve.add_point(Vector2(1, 1), 2.0, 0)
	field()
	make_doors()
	lane.visible = false
	crowd_material.set_shader_parameter("cheer", 0.15)
	bull = load_scene_guarded("res://rigs/bull_rig.glb")
	add_child(bull)
	bull.scale = Vector3.ONE * 1.49
	_bull_anim = bull.get_node("AnimationPlayer")
	_load_clips()
	veeran = load_scene_guarded("res://rigs/player_rig.glb")
	add_child(veeran)
	_man_anim = veeran.get_node("AnimationPlayer")
	camera.far = 90.0
	camera.current = true
	set_physics_process(false)
	show_shot("wide")

func _physics_process(_dt: float) -> void:
	pass

func _input(_event: InputEvent) -> void:
	pass

func _exit_tree() -> void:
	pass

func _load_clips() -> void:
	var lib := _bull_anim.get_animation_library("")
	var src_root: Node = load(CLIPS).instantiate()
	var src: AnimationPlayer = src_root.get_node("AnimationPlayer")
	for a in ["idle_breathe", "alert_scan", "head_toss", "snort", "weight_shift", "tail_flick", "paw_ground", "sniff_ground"]:
		if src.has_animation(a) and not lib.has_animation(a):
			lib.add_animation(a, src.get_animation(a).duplicate())
	lib.get_animation("idle_breathe").loop_mode = Animation.LOOP_LINEAR
	src_root.free()
	_bull_anim.animation_finished.connect(func(_n: StringName) -> void:
		_acting_now = false
		_bull_anim.play("idle_breathe", 0.45))
	_bull_anim.play("idle_breathe")

func dress(b: Dictionary) -> void:
	Wardrobe.dress_bull(bull, b)
	var body := 0.94 + 0.12 * float(b.get("strength", 50)) / 100.0
	var young := 0.78 if int(b.get("age_years", 3)) <= 1 else 1.0
	bull.scale = Vector3.ONE * 1.49 * body * young
	Wardrobe.dress_player(veeran, Career.gs().career.get("player_worn", []))

func show_shot(id: String) -> void:
	var s: Array = SHOTS.get(id, SHOTS.wide)
	var changed := shot_name != id
	shot_name = id
	bull.position = s[3]
	bull.rotation.y = s[4]
	_spin = 0.0
	veeran.visible = s[5] != Vector3.INF
	if veeran.visible:
		veeran.position = s[5]
		veeran.rotation.y = s[6]
		var clip := _man_anim.get_animation(s[7])
		clip.loop_mode = Animation.LOOP_LINEAR
		_man_anim.play(s[7], 0.3)
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = s[2]
	if changed:
		_drift = 0.0
	_place_camera()

func turn_bull(amount: float) -> void:
	_spin += amount

func act(clip: String) -> void:
	if _bull_anim.has_animation(clip):
		_acting_now = true
		_bull_anim.play(clip, 0.3)

func _place_camera() -> void:
	var s: Array = SHOTS[shot_name]
	# A slow broadcast drift keeps the still frame alive.
	var sway := Vector3(0, 0.05 * sin(_drift * 0.31), 0.14 * sin(_drift * 0.23))
	camera.position = s[0] + sway
	camera.look_at(s[1])

func _process(dt: float) -> void:
	_drift += dt
	_place_camera()
	bull.rotation.y = lerp_angle(bull.rotation.y, float(SHOTS[shot_name][4]) + _spin, 1.0 - exp(-8.0 * dt))
	_next_act -= dt
	if _next_act <= 0.0:
		_next_act = randf_range(4.5, 8.0)
		if not _acting_now:
			act(["alert_scan", "snort", "weight_shift", "head_toss", "tail_flick"].pick_random())

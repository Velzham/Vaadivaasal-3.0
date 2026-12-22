class_name LessonScreen
extends RevampScreen
## Base of the lessons that run on the menu stage. It borrows the bull, Veeran and the camera and gives them back on exit.
## A lesson overrides open_lesson() and step(), then calls finish_with(result).

const LEFT := [KEY_A, KEY_LEFT]
const RIGHT := [KEY_D, KEY_RIGHT]
const UP := [KEY_W, KEY_UP]
const DOWN := [KEY_S, KEY_DOWN]

var lesson := ""
var hint := ""
var _hud: Label
var _props := Node3D.new()
var _count := 3.0
var _time := 0.0
var _over := false
var _yaw := 0.0

func _init() -> void:
	shot = "train"

func build_screen() -> void:
	content.add_child(RevampUI.header(Career.drill(lesson).name, hint, back))
	content.add_child(RevampUI.fill())
	_hud = RevampUI.gold_title("", 34)
	content.add_child(_hud)

func _ready() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_STOP
	stage.set_process(false)
	stage.add_child(_props)
	var lib: AnimationLibrary = stage._bull_anim.get_animation_library("")
	var src: Node = load(ArenaStage.CLIPS).instantiate()
	for clip in ["trot", "walk_slow", "pivot_left", "pivot_right"]:
		if not lib.has_animation(clip):
			lib.add_animation(clip, src.get_node("AnimationPlayer").get_animation(clip).duplicate())
		lib.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	src.free()
	for clip in ["Walk", "Sprint"]:
		stage._man_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	stage._bull_anim.play("idle_breathe", 0.2)
	open_lesson()

func open_lesson() -> void:
	pass

func step(_dt: float) -> void:
	pass

func _process(dt: float) -> void:
	if _over:
		return
	if _count > 0.0:
		_count -= dt
		_hud.text = str(ceili(_count)) if _count > 0.0 else ""
		return
	step(dt)

func down(keys: Array) -> bool:
	return keys.any(func(k: Key) -> bool: return Input.is_key_pressed(k))

## -1 left, 1 right. The left and right half of the window work too.
func steer() -> float:
	var s := float(down(RIGHT)) - float(down(LEFT))
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and get_local_mouse_position().y > 120.0:
		s += 1.0 if get_local_mouse_position().x > size.x * 0.5 else -1.0
	return clampf(s, -1.0, 1.0)

func play(ap: AnimationPlayer, clip: String, speed: float = 1.0) -> void:
	if ap.current_animation != clip:
		ap.play(clip, 0.25)
	ap.speed_scale = speed

func finish_with(result: float) -> void:
	_over = true
	Career.finish_drill(lesson, result)
	nav("training", {"_replace": true})

func _exit_tree() -> void:
	if is_instance_valid(_props):
		_props.queue_free()
	# The next screen is already open. If it is a lesson too, the stage belongs to it.
	if is_instance_valid(stage) and not get_parent().current_screen() is LessonScreen:
		stage._bull_anim.speed_scale = 1.0
		stage._man_anim.speed_scale = 1.0
		stage._bull_anim.play("idle_breathe", 0.2)
		stage.set_process(true)

extends Control
## Navigation: screen stack, back, palette rebuild, the shared live stage and the arena launch.

const SCREEN_SCRIPTS := {
	"splash": preload("res://revamp/screens/splash_screen.gd"),
	"home": preload("res://revamp/screens/home_screen.gd"),
	"choose_calf": preload("res://revamp/screens/choose_calf_screen.gd"),
	"tholuvam": preload("res://revamp/screens/tholuvam_screen.gd"),
	"bull_profile": preload("res://revamp/screens/bull_profile_screen.gd"),
	"training": preload("res://revamp/screens/training_screen.gd"),
	"weave": preload("res://revamp/screens/weave_screen.gd"),
	"call": preload("res://revamp/screens/call_screen.gd"),
	"guard": preload("res://revamp/screens/guard_screen.gd"),
	"arena_select": preload("res://revamp/screens/arena_select_screen.gd"),
	"receipts": preload("res://revamp/screens/receipts_screen.gd"),
	"sandai": preload("res://revamp/screens/sandai_screen.gd"),
	"profile": preload("res://revamp/screens/profile_screen.gd"),
	"settings": preload("res://revamp/screens/settings_screen.gd"),
	"gameplay": preload("res://revamp/screens/gameplay_screen.gd"),
	"victory": preload("res://revamp/screens/victory_screen.gd"),
	"how_to_play": preload("res://revamp/screens/how_to_play_screen.gd"),
}
## Screens that need a bull. Until the calf is chosen they lead to the grazing field.
const OPEN_EARLY := ["splash", "choose_calf", "settings", "how_to_play"]

var _stack: Array[Dictionary] = []
var _current: Control
var _stage: Node3D
var _fade: ColorRect

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var saved: String = str(GameState.career.get("palette", ""))
	if saved != "" and saved != RevampTheme.tokens.theme_name:
		RevampTheme.set_theme_by_name(saved)
	RevampTheme.theme_changed.connect(_on_theme_changed)
	_fade = ColorRect.new()
	_fade.color = RevampTheme.color("ink")
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.z_index = 50
	_fade.modulate.a = 0.0
	add_child(_fade)
	# The arena returns here through this Engine meta.
	var start := "splash"
	if Engine.has_meta("revamp_start"):
		start = str(Engine.get_meta("revamp_start"))
		Engine.remove_meta("revamp_start")
		if not SCREEN_SCRIPTS.has(start):
			start = "home"
	if start not in ["splash", "home"]:
		_stack.append({"name": "home", "params": {}})
		show_screen(start)
	else:
		show_screen(start, {}, false)

func show_screen(screen_name: String, params: Dictionary = {}, push: bool = true) -> void:
	if not SCREEN_SCRIPTS.has(screen_name):
		push_warning("Unknown revamp screen: " + screen_name)
		return
	if Career.is_first_run() and screen_name not in OPEN_EARLY:
		screen_name = "choose_calf"
	if screen_name == "gameplay" and Career.run().is_empty():
		screen_name = "arena_select"
	if screen_name == "victory" and not GameState.last_reward.has("contract"):
		screen_name = "home"
	if params.get("_replace", false):
		params = params.duplicate()
		params.erase("_replace")
		push = false
	if screen_name == "home":
		_stack.clear()
	var entry := {"name": screen_name, "params": params}
	if push or _stack.is_empty():
		_stack.append(entry)
	else:
		_stack[_stack.size() - 1] = entry
	_instantiate(screen_name, params)

func _instantiate(screen_name: String, params: Dictionary) -> void:
	if _current:
		_current.queue_free()
	if _stage == null and screen_name not in ["splash", "choose_calf"]:
		_stage = ArenaStage.new()
		add_child(_stage)
	if _stage:
		_stage.visible = screen_name not in ["splash", "choose_calf"]
		if _stage.visible:
			_stage.camera.current = true
	var screen: Control = SCREEN_SCRIPTS[screen_name].new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.params = params
	screen.stage = _stage
	screen.navigate.connect(show_screen)
	screen.go_back.connect(go_back)
	screen.launch_arena.connect(_launch_arena)
	_current = screen
	add_child(screen)
	move_child(_fade, -1)

func go_back() -> void:
	if _stack.size() > 1:
		_stack.pop_back()
		var top: Dictionary = _stack[_stack.size() - 1]
		_instantiate(top.name, top.params)
	elif _stack.size() == 1 and _stack[0].name not in ["home", "splash", "choose_calf"]:
		show_screen("home")

func current_screen_name() -> String:
	return _stack[_stack.size() - 1].name if not _stack.is_empty() else ""

func current_screen() -> Control:
	return _current

## mode is "bout" or a drill id from Career.DRILLS.
func _launch_arena(mode: String) -> void:
	ArenaPractice.drill = "" if mode == "bout" else mode
	var bout: ArenaMatch = MatchContract.begin() if mode == "bout" else null
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0, 0.22)
	tw.tween_callback(func() -> void:
		if bout:
			bout.open(get_tree())
		else:
			get_tree().change_scene_to_file("res://arena.tscn"))

func _on_theme_changed(theme_name: String) -> void:
	GameState.career["palette"] = theme_name
	GameState.save()
	_fade.color = RevampTheme.color("ink")
	if _stage:
		_stage.free()
		_stage = null
	if not _stack.is_empty():
		var top: Dictionary = _stack[_stack.size() - 1]
		_instantiate(top.name, top.params)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		go_back()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()

extends Control
## Revamp navigation router: screen stack, back handling, theme rebuild,
## arena launch into the existing arena scene (pillar 2 owns the engine).

const SCREEN_SCRIPTS := {
	"splash": preload("res://revamp/screens/splash_screen.gd"),
	"home": preload("res://revamp/screens/home_screen.gd"),
	"choose_calf": preload("res://revamp/screens/choose_calf_screen.gd"),
	"bull_profile": preload("res://revamp/screens/bull_profile_screen.gd"),
	"training": preload("res://revamp/screens/training_screen.gd"),
	"arena_select": preload("res://revamp/screens/arena_select_screen.gd"),
	"sandai": preload("res://revamp/screens/sandai_screen.gd"),
	"profile": preload("res://revamp/screens/profile_screen.gd"),
	"settings": preload("res://revamp/screens/settings_screen.gd"),
	"gameplay": preload("res://revamp/screens/gameplay_screen.gd"),
	"victory": preload("res://revamp/screens/victory_screen.gd"),
	"pause": preload("res://revamp/screens/pause_screen.gd"),
}

var _stack: Array[Dictionary] = []
var _current: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	RevampTheme.theme_changed.connect(_on_theme_changed)
	# Arena returns here via Engine meta (never old home/pre-match).
	var start := "splash"
	if Engine.has_meta("revamp_start"):
		start = str(Engine.get_meta("revamp_start"))
		Engine.remove_meta("revamp_start")
		if not SCREEN_SCRIPTS.has(start):
			start = "home"
	show_screen(start, {}, false)

func show_screen(screen_name: String, params: Dictionary = {}, push: bool = true) -> void:
	if params.get("_replace", false):
		params = params.duplicate()
		params.erase("_replace")
		push = false
	if not SCREEN_SCRIPTS.has(screen_name):
		push_warning("Unknown revamp screen: " + screen_name)
		return
	if push and not _stack.is_empty():
		pass  # current entry already on stack
	if push:
		_stack.append({"name": screen_name, "params": params})
	elif _stack.is_empty():
		_stack.append({"name": screen_name, "params": params})
	else:
		_stack[_stack.size() - 1] = {"name": screen_name, "params": params}
	_instantiate(screen_name, params)

func _instantiate(screen_name: String, params: Dictionary) -> void:
	if _current:
		_current.queue_free()
	var screen: Control = SCREEN_SCRIPTS[screen_name].new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.params = params
	screen.navigate.connect(show_screen)
	screen.go_back.connect(go_back)
	screen.launch_arena.connect(_launch_arena)
	_current = screen
	add_child(screen)

func go_back() -> void:
	if _stack.size() > 1:
		_stack.pop_back()
		var top: Dictionary = _stack[_stack.size() - 1]
		_instantiate(top.name, top.params)
	elif _stack.size() == 1 and _stack[0].name != "home":
		show_screen("home", {}, false)

func current_screen_name() -> String:
	return _stack[_stack.size() - 1].name if not _stack.is_empty() else ""

func _launch_arena(_mode: String) -> void:
	# Existing arena stays reachable; mode wiring is pillar 2/3.
	get_tree().change_scene_to_file("res://arena.tscn")

func _on_theme_changed(_theme_name: String) -> void:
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

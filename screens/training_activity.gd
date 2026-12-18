class_name TrainingActivityPanel
extends PanelContainer
## Reusable Training Activity runner inside a pluggable drill framework.
## Can host interactive mini-games per drill; keeps existing GameState training math intact.

signal drill_finished(result: Dictionary)
signal drill_cancelled

var drill: Dictionary = {}
var bull: Dictionary = {}
var _stage: String = "active" # active | result
var _cursor: float = 0.0
var _dir: float = 1.0
var _running: bool = false
var _elapsed: float = 0.0
var _marker: ColorRect
var _track: ColorRect
var _status_lbl: Label
var _result_data: Dictionary = {}

func _ready():
	theme_type_variation = "CardPanel"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL

func begin(d: Dictionary, b: Dictionary):
	drill = d
	bull = b
	_stage = "active"
	_cursor = 0.1
	_dir = 1.0
	_elapsed = 0.0
	_running = true
	_rebuild()

func _process(dt: float):
	if not _running or _stage != "active":
		return
	_elapsed += dt
	_cursor += _dir * dt * 1.35
	if _cursor >= 1.0:
		_cursor = 1.0
		_dir = -1.0
	elif _cursor <= 0.0:
		_cursor = 0.0
		_dir = 1.0
	if is_instance_valid(_marker) and is_instance_valid(_track):
		var w := maxf(10.0, _track.size.x - 16.0)
		_marker.position.x = _cursor * w
	if _elapsed >= 3.2:
		_complete_drill(false)

func _input(ev: InputEvent):
	if _running and _stage == "active" and ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_SPACE or ev.keycode == KEY_ENTER:
			get_viewport().set_input_as_handled()
			_strike()

func _strike():
	if not _running or _stage != "active":
		return
	var in_sweet_spot := absf(_cursor - 0.5) <= 0.16
	_complete_drill(in_sweet_spot)

func _complete_drill(sweet_hit: bool):
	_running = false
	var gs = get_node("/root/GameState")
	# Keep exact documented training math (timing bonus = 0; sweet_hit adds execution grade)
	var res: Dictionary = gs.perform_training(str(drill.key), int(bull.id), 0)
	var audio = get_node_or_null("/root/Audio")
	if res.ok:
		if audio and audio.has_method("play_train"):
			audio.play_train()
		_result_data = res.result.duplicate(true)
		_result_data["form_grade"] = "Peak Form!" if sweet_hit else "Steady Form"
	else:
		if audio and audio.has_method("play_error"):
			audio.play_error()
		_result_data = {"error": str(res.message)}
	_stage = "result"
	_rebuild()

func _rebuild():
	for c in get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	add_child(v)

	if _stage == "active":
		v.add_child(VVUI.label("%s  —  %s" % [drill.get("name", "Drill"), bull.get("name", "Kaalai")], 28, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(VVUI.label(str(drill.get("desc", "")), 19, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_CENTER, true))

		var info := VVUI.panel("SubtlePanel")
		v.add_child(info)
		info.add_child(VVUI.label("Interactive Drill: Press SPACE or click STRIKE when the marker crosses the gold center zone!", 19, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER, true))

		var track_box := VBoxContainer.new()
		track_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		track_box.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(track_box)

		_track = ColorRect.new()
		_track.color = Color(0, 0, 0, 0.55)
		_track.custom_minimum_size = Vector2(540, 44)
		_track.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		track_box.add_child(_track)

		var zone := ColorRect.new()
		zone.color = Color(VVTheme.GOLD, 0.42)
		zone.anchor_left = 0.34
		zone.anchor_right = 0.66
		zone.anchor_top = 0.0
		zone.anchor_bottom = 1.0
		_track.add_child(zone)

		_marker = ColorRect.new()
		_marker.color = VVTheme.IVORY
		_marker.size = Vector2(16, 44)
		_track.add_child(_marker)

		_status_lbl = VVUI.label("Building drill rhythm...", 17, VVTheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		track_box.add_child(_status_lbl)

		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 16)
		v.add_child(row)
		row.add_child(VVUI.button("Cancel", func():
			_running = false
			drill_cancelled.emit(), "SubtleButton", Vector2(150, 50)))
		var strike_btn := VVUI.button("STRIKE  [SPACE]", func(): _strike(), "AccentButton", Vector2(240, 54))
		row.add_child(strike_btn)
		strike_btn.call_deferred("grab_focus")
	else:
		if _result_data.has("error"):
			v.add_child(VVUI.label("Drill Cancelled", 28, VVTheme.RED.lightened(0.25), HORIZONTAL_ALIGNMENT_CENTER))
			v.add_child(VVUI.label(str(_result_data.error), 20, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_CENTER, true))
		else:
			var d_info: Dictionary = _result_data.drill
			var attr_name := TranslationServer.translate(VVUI.UYIR_LABELS.get(d_info.key, "UYIR_UDAL"))
			v.add_child(VVUI.label("%s Complete — %s" % [d_info.name, _result_data.get("form_grade", "Steady")], 28, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER))

			var res_panel := VVUI.panel("SubtlePanel")
			v.add_child(res_panel)
			var rv := VBoxContainer.new()
			rv.add_theme_constant_override("separation", 10)
			res_panel.add_child(rv)
			rv.add_child(VVUI.label("%s:  %d  ->  %d   (+%d)" % [
				attr_name,
				int(_result_data.before_val),
				int(_result_data.after_val),
				int(_result_data.gain)
			], 24, VVTheme.SUCCESS, HORIZONTAL_ALIGNMENT_CENTER))
			rv.add_child(VVUI.label("Condition factor: %d%%   •   Feeding: %d%% -> %d%%" % [
				int(_result_data.fit_pct),
				int(_result_data.before_hunger),
				int(_result_data.after_hunger)
			], 18, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_CENTER))
			rv.add_child(VVUI.label("Reward: +%d Player XP%s" % [
				int(_result_data.xp_gain),
				"   •   LEVEL UP! Level %d" % int(_result_data.level) if bool(_result_data.level_up) else ""
			], 20, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER))

		var done_btn := VVUI.button("Done", func(): drill_finished.emit(_result_data), "AccentButton", Vector2(220, 52))
		done_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(done_btn)
		done_btn.call_deferred("grab_focus")

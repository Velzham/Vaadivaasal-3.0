class_name PauseMenuOverlay
extends Control
## Arena pause: resume, controls, settings, restart and leave. Palette tokens only.

var on_resume: Callable
var on_restart: Callable
var on_home: Callable
var ranked := false   # a ranked bout has no restart, and leaving it is a loss
var _subview: String = "main" # main | controls | settings | confirm_restart | confirm_home

func setup(resume_cb: Callable, restart_cb: Callable, home_cb: Callable):
	on_resume = resume_cb
	on_restart = restart_cb
	on_home = home_cb

func _ready():
	theme = RevampTheme.build_theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rebuild()

func _drill() -> bool:
	return ArenaPractice.drill != ""

func _input(ev: InputEvent):
	if not visible:
		return
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode in [KEY_ESCAPE, KEY_P]:
		get_viewport().set_input_as_handled()
		if _subview != "main":
			_open("main")
		else:
			on_resume.call()

func _open(view: String):
	_subview = view
	_rebuild()

func _rebuild():
	for c in get_children():
		c.queue_free()
	var dim := ColorRect.new()
	dim.color = Color(RevampTheme.color("ink"), 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var card := RevampUI.glass_card(0.97)
	card.custom_minimum_size = Vector2(460 if _subview == "main" else 720, 0)
	center.add_child(card)
	var v := RevampUI.column(12)
	card.add_child(v)
	match _subview:
		"main": _main(v)
		"controls": _controls(v)
		"settings": _settings(v)
		"confirm_restart": _confirm(v, "Start again?", "This attempt is lost. The bout begins again at the gate.", "Restart", on_restart)
		"confirm_home": _confirm(v, "Leave the arena?", "This is a ranked bout. If you leave now, the bull wins." if ranked else "This attempt does not count. A tournament waits for you at the same bout.", "Leave", on_home)

func _title(v: VBoxContainer, text: String):
	var l := RevampUI.line(text, 34, "crimson", true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	v.add_child(RevampUI.zari_strip())

func _add(v: Control, text: String, cb: Callable, main: bool = false, icon_id: String = "") -> Button:
	var b := RevampUI.button(text, main, 56, icon_id)
	b.pressed.connect(cb)
	v.add_child(b)
	if main:
		b.grab_focus.call_deferred()
	return b

func _main(v: VBoxContainer):
	_title(v, "Paused")
	_add(v, "Resume", func(): on_resume.call(), true, "play")
	_add(v, "Controls", func(): _open("controls"), false, "help")
	_add(v, "Settings", func(): _open("settings"), false, "gear")
	if not ranked:
		_add(v, "Restart", func(): _open("confirm_restart"), false, "restart")
	_add(v, "Back to Training" if _drill() else "Home", func(): _open("confirm_home"), false, "train" if _drill() else "home")

func _controls(v: VBoxContainer):
	_title(v, "Controls")
	var owner_mode: bool = not _drill() and GameState.match_mode == "owner" and not Career.run().is_empty()
	for k in RevampGameplayRows.rows(owner_mode):
		var r := RevampUI.row(14)
		var chip := RevampUI.chip(k[0], "card_alt")
		chip.custom_minimum_size.x = 110
		r.add_child(chip)
		var l := RevampUI.label(k[1], 20)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(l)
		v.add_child(r)
	_add(v, "Back", func(): _open("main"), true, "back")

func _settings(v: VBoxContainer):
	_title(v, "Settings")
	for s in [["Sound effects", "sfx_volume", 1.0], ["Camera shake", "camera_shake", 1.5]]:
		var r := RevampUI.row(14)
		var l := RevampUI.line(s[0], 20, "text", true)
		l.custom_minimum_size.x = 180
		r.add_child(l)
		var sl := HSlider.new()
		sl.max_value = s[2]
		sl.step = 0.05
		sl.value = float(GameState.settings.get(s[1], 1.0))
		sl.custom_minimum_size.y = 40
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.value_changed.connect(func(x: float): GameState.update_setting(s[1], x))
		r.add_child(sl)
		v.add_child(r)
	var f := RevampUI.row(14)
	var fl := RevampUI.line("Arena flashes", 20, "text", true)
	fl.custom_minimum_size.x = 180
	f.add_child(fl)
	var seg := RevampUI.segments([["Full", false], ["Reduced", true]], bool(GameState.settings.get("reduced_flash", false)), func(x):
		GameState.update_setting("reduced_flash", x)
		_rebuild())
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.add_child(seg)
	v.add_child(f)
	_add(v, "Back", func(): _open("main"), true, "back")

func _confirm(v: VBoxContainer, title: String, body: String, ok: String, cb: Callable):
	_title(v, title)
	var l := RevampUI.label(body, 21)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var r := RevampUI.row(14)
	v.add_child(r)
	_add(r, "Cancel", func(): _open("main"))
	_add(r, ok, func(): cb.call(), true)

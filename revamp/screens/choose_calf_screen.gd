extends RevampScreen
## The first morning, once. Touch an animal, name it, lead it home. No menu, marker or statistics.
## Drag or A/D looks around. SPACE touches the animal in the centre of the view.

var _field: MorningField
var _down := Vector2.INF
var _dragged := 0.0
var _quiet := 0.0
var _name: LineEdit
var _bar: ProgressBar
var _leaving := false

func build_screen() -> void:
	var st := FirstGift.stage()
	if _field == null:
		_field = MorningField.new()
		add_child(_field)
		_field.fill_field(FirstGift.offers())
		if st != "touch":
			_field.resume_with(int(FirstGift.state().get("pick", 0)))
	content.add_child(RevampUI.fill())
	match st:
		"name": _build_name()
		"lead": _build_lead()

func _enter_tree() -> void:
	set_deferred("mouse_filter", Control.MOUSE_FILTER_STOP)
	set_deferred("focus_mode", Control.FOCUS_ALL)
	grab_focus.call_deferred()

func _process(dt: float) -> void:
	var st := FirstGift.stage()
	if st == "touch":
		_field.turn((Input.get_axis("ui_right", "ui_left") + float(Input.is_key_pressed(KEY_A)) - float(Input.is_key_pressed(KEY_D))) * dt * 0.9)
		_quiet += dt
		if _quiet > 9.0 and _quiet - dt <= 9.0:
			var l := RevampUI.gold_title("Reach out your hand.", 30)
			l.modulate.a = 0.0
			content.add_child(l)
			l.create_tween().tween_property(l, "modulate:a", 1.0, 1.2)
	elif st == "lead" and _bar:
		if Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_W):
			_field.walking = true
		elif not _held:
			_field.walking = false
		_bar.value = _field.home_share()
		if _field.home_share() >= 1.0 and not _leaving:
			_leaving = true
			FirstGift.arrive()
			nav("home", {"_replace": true})

func _gui_input(event: InputEvent) -> void:
	if FirstGift.stage() != "touch":
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_down = event.position
			_dragged = 0.0
		elif _down != Vector2.INF:
			_down = Vector2.INF
			if _dragged < 14.0:
				touch(_field.touched(event.position))
	elif event is InputEventMouseMotion and _down != Vector2.INF:
		_dragged += event.relative.length()
		if _dragged >= 14.0:
			_field.turn(event.relative.x * 0.0016)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER]:
		touch(_field.touched(size * 0.5))

func touch(i: int) -> void:
	if i < 0 or FirstGift.take(i).is_empty():
		return
	_field.pick(i)
	RevampUI.sound("care")
	refresh()

func _build_name() -> void:
	var b: Dictionary = gs().bull(int(FirstGift.state().bull_id))
	var card := RevampUI.glass_card(0.94)
	card.custom_minimum_size.x = 760
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var v := RevampUI.column(10)
	v.add_child(RevampUI.line("What will you call this bull?" if FirstGift.state().kind == "bull" else "What will you call this calf?", 28, "crimson", true))
	var r := RevampUI.row(14)
	_name = LineEdit.new()
	_name.text = str(b.name)
	_name.max_length = 20
	_name.select_all_on_focus = true
	_name.custom_minimum_size = Vector2(0, 60)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.add_theme_font_size_override("font_size", 28)
	_name.add_theme_color_override("font_color", RevampTheme.color("text"))
	_name.add_theme_color_override("caret_color", RevampTheme.color("accent"))
	_name.add_theme_stylebox_override("normal", RevampTheme.panel_style("base", "gold", 12, 2))
	_name.add_theme_stylebox_override("focus", RevampTheme.panel_style("base", "ice", 12, 3))
	_name.text_submitted.connect(func(_t: String) -> void: _named())
	r.add_child(_name)
	var ok := RevampUI.button("Give the name", true, 60, "check")
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	ok.custom_minimum_size.x = 250
	ok.pressed.connect(_named)
	r.add_child(ok)
	v.add_child(r)
	card.add_child(v)
	content.add_child(card)
	_name.grab_focus.call_deferred()

func _named() -> void:
	var r := FirstGift.give_name(_name.text)
	if r.ok:
		RevampUI.sound("confirm")
		refresh()
	else:
		toast(r.message, false)

var _held := false

func _build_lead() -> void:
	var b: Dictionary = gs().bull(int(FirstGift.state().bull_id))
	var card := RevampUI.glass_card(0.94)
	card.custom_minimum_size.x = 620
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var v := RevampUI.column(10)
	var go := primary(RevampUI.t("Hold to lead %s home") % b.name, 68, "next")
	go.button_down.connect(func() -> void:
		_held = true
		_field.walking = true)
	go.button_up.connect(func() -> void:
		_held = false
		_field.walking = false)
	v.add_child(go)
	_bar = RevampUI.bar(0.0, 1.0)
	v.add_child(_bar)
	card.add_child(v)
	content.add_child(card)

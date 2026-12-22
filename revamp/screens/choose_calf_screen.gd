extends RevampScreen
## One time only. Two calves run up, the player chooses one, the career starts.

var _field: GrazingStage
var _pair: Array = []
var _cards: Array = []
var _chosen: int = -1
var _bottom: VBoxContainer

func build_screen() -> void:
	_pair = Career.calf_pair()
	if _field == null:
		_field = GrazingStage.new()
		add_child(_field)
		_field.add_calves(_pair)
	content.add_child(RevampUI.header("The Grazing Field", "Your first morning. Two calves run to you. Choose the one you will raise.", Callable()))
	content.add_child(RevampUI.fill())
	_bottom = RevampUI.column(10)
	content.add_child(_bottom)
	var row := RevampUI.row(26)
	_bottom.add_child(row)
	for i in 2:
		var b: Dictionary = _pair[i]
		var card := RevampUI.glass_card(0.92)
		var v := RevampUI.column(8)
		var top := RevampUI.row(12)
		var n := RevampUI.line(b.name, 30, "crimson", true)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(n)
		top.add_child(RevampUI.chip(b.temperament, "crimson"))
		v.add_child(top)
		v.add_child(RevampUI.line(b.coat, 18, "muted"))
		var stats := RevampUI.row(16)
		stats.add_child(RevampUI.stat_bar("Stamina", b.stamina, "heart"))
		stats.add_child(RevampUI.stat_bar("Speed", b.speed, "speed"))
		stats.add_child(RevampUI.stat_bar("Strength", b.strength, "horns"))
		v.add_child(stats)
		var pick := primary(RevampUI.t("Choose %s") % b.name, 56)
		pick.pressed.connect(func() -> void: choose(i))
		v.add_child(pick)
		card.add_child(v)
		row.add_child(card)

func _gui_input(event: InputEvent) -> void:
	# A tap on a calf itself also chooses it.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _chosen < 0 and _field:
		for i in 2:
			if event.position.distance_to(_field.screen_point(i)) < 120.0:
				choose(i)
				return

func _enter_tree() -> void:
	set_deferred("mouse_filter", Control.MOUSE_FILTER_STOP)

func choose(i: int) -> void:
	if _chosen >= 0:
		return
	_chosen = i
	var b := Career.choose_calf(_pair[i])
	_field.pick(i)
	RevampUI.sound("care")
	for c in _bottom.get_children():
		c.queue_free()
	var card := RevampUI.glass_card(0.94)
	var row := RevampUI.row(20)
	var v := RevampUI.column(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(RevampUI.line(RevampUI.t("%s has joined you.") % b.name, 32, "crimson", true))
	v.add_child(RevampUI.label("Train together. Win together. One day the whole village will know this name.", 20))
	row.add_child(v)
	var go := primary("Begin the Journey", 68, "next")
	go.size_flags_horizontal = Control.SIZE_SHRINK_END
	go.custom_minimum_size.x = 320
	go.pressed.connect(func() -> void: nav("home", {"_replace": true}))
	row.add_child(go)
	card.add_child(row)
	_bottom.add_child(card)
	go.grab_focus.call_deferred()

class_name RevampScreen
extends Control
## Base for revamp screens. The live 3D arena (ArenaStage) stands behind the UI.
## A screen can use a poster instead. refresh() rebuilds the UI from GameState.

signal navigate(screen_name: String, params: Dictionary)
signal go_back
signal launch_arena(mode: String)

var params: Dictionary = {}
var content: VBoxContainer
var stage: Node3D          # ArenaStage, set by the router
var shot: String = "wide"  # ArenaStage.SHOTS key
var shown_bull: Dictionary = {}
var poster: String = ""
var _margin: MarginContainer
var _toast: PanelContainer

func gs() -> Node:
	return Career.gs()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = RevampTheme.build_theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if poster != "":
		var art := TextureRect.new()
		art.texture = load("res://revamp/art/northstar/%s.webp" % poster)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(art)
	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		_margin.add_theme_constant_override("margin_" + side, 36)
	for side in ["top", "bottom"]:
		_margin.add_theme_constant_override("margin_" + side, 24)
	add_child(_margin)
	refresh()

func refresh() -> void:
	if content:
		_margin.remove_child(content)
		content.queue_free()
	content = RevampUI.column(14)
	_margin.add_child(content)
	shown_bull = {}
	build_screen()
	if stage:
		stage.visible = poster == ""
		var on_show: Dictionary = shown_bull if not shown_bull.is_empty() else gs().bull()
		stage.dress(on_show)
		Ornaments.dress(stage.bull, on_show)
		stage.show_shot(shot)
	_focus_first.call_deferred()

## Keyboard and gamepad users always have a starting point.
func _focus_first() -> void:
	if not is_inside_tree() or not content:
		return
	for n in content.find_children("*", "Button", true, false):
		if n.has_meta("primary") and not n.disabled and n.is_visible_in_tree():
			n.grab_focus()
			return

func build_screen() -> void:
	pass

func nav(screen_name: String, p: Dictionary = {}) -> void:
	navigate.emit(screen_name, p)

func back() -> void:
	go_back.emit()

func primary(text: String, height: int = 64, icon_id: String = "") -> Button:
	var b := RevampUI.button(text, true, height, icon_id)
	b.set_meta("primary", true)
	return b

func purse() -> PanelContainer:
	var p := RevampUI.card()
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	p.add_child(RevampUI.coins(gs().coins, 24))
	return p

func purse_line() -> HBoxContainer:
	return RevampUI.coins(gs().coins, 26)

func toast(text: String, good: bool = true) -> void:
	if _toast:
		_toast.queue_free()
	RevampUI.sound("confirm" if good else "error")
	_toast = RevampUI.chip(text, "ink" if good else "danger")
	add_child(_toast)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast.offset_bottom = -110
	var mine := _toast
	var tw := mine.create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(mine, "modulate:a", 0.0, 0.4)
	tw.tween_callback(mine.queue_free)

func scroll_column(parent: Control = null, gap: int = 12) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	(parent if parent else content).add_child(scroll)
	var col := RevampUI.column(gap)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)
	return col

## Two-column body: UI on one side, the live bull or player stays visible on the other.
func side_body(width: int, on_left: bool = true) -> VBoxContainer:
	var r := RevampUI.row(0)
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(r)
	var holder := RevampUI.column(0)
	holder.custom_minimum_size.x = width
	if on_left:
		r.add_child(holder)
		r.add_child(RevampUI.fill())
	else:
		r.add_child(RevampUI.fill())
		r.add_child(holder)
	return holder

## One button for each animal. The choice is the active animal everywhere.
func bull_tabs() -> HBoxContainer:
	var opts: Array = []
	for x in gs().bulls:
		opts.append([x.name, int(x.id)])
	return RevampUI.segments(opts, int(gs().selected), func(id: int) -> void:
		if Career.run().get("mode", "") == "owner":
			toast("Finish the tournament before you change bulls.", false)
			return
		gs().select_bull(id)
		refresh())

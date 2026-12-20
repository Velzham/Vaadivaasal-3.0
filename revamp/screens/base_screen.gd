class_name RevampScreen
extends Control
## Base for revamp screens: full-bleed dawn background from theme tokens,
## optional key-art poster, safe margins, navigation signals for the router.

signal navigate(screen_name: String, params: Dictionary)
signal go_back
signal launch_arena(mode: String)

const KEY_ART := preload("res://revamp/art/key_art_sunrise.webp")

var params: Dictionary = {}
var content: VBoxContainer
var use_key_art: bool = false
var key_art_dim: float = 0.10
## North-star concept background (docs/NORTH_STAR.md), e.g. "03-home".
var northstar: String = ""
var northstar_dim: float = 0.16

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = RevampTheme.build_theme()
	if northstar != "":
		var art := TextureRect.new()
		art.texture = load("res://revamp/art/northstar/%s.webp" % northstar)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(art)
		var ndim := ColorRect.new()
		ndim.color = Color(RevampTheme.color("base"), northstar_dim)
		ndim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(ndim)
	elif use_key_art:
		var art := TextureRect.new()
		art.texture = KEY_ART
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(art)
		var dim := ColorRect.new()
		dim.color = Color(RevampTheme.color("base"), key_art_dim)
		dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(dim)
	else:
		var bg := ColorRect.new()
		bg.color = RevampTheme.color("base")
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		var glow := ColorRect.new()
		glow.color = Color(RevampTheme.color("secondary"), 0.16)
		glow.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		glow.offset_bottom = 240
		add_child(glow)
		var dawn := ColorRect.new()
		dawn.color = Color(RevampTheme.color("warm"), 0.14)
		dawn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		dawn.offset_top = -220
		add_child(dawn)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 56)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 40)
	margin.add_theme_constant_override("margin_bottom", 40)
	add_child(margin)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 18)
	margin.add_child(content)
	build_screen()

func build_screen() -> void:
	pass

func nav(screen_name: String, p: Dictionary = {}) -> void:
	navigate.emit(screen_name, p)

func back() -> void:
	go_back.emit()

func scroll_column() -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 16)
	scroll.add_child(col)
	return col

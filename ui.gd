class_name UI
extends RefCounted
## Legacy absolute-positioned helpers kept for backward compatibility with arena.gd & existing scripts.
## All new container-based UI builders live in VVUI (`res://ui/vv_ui.gd`).

const TEAL = VVTheme.TEAL
const DEEP = VVTheme.DEEP
const GOLD = VVTheme.GOLD
const RED = VVTheme.RED
const IVORY = VVTheme.IVORY
const SAND = VVTheme.SAND

static func backdrop(parent: Control):
	VVUI.make_backdrop(parent)

static func style(bg: Color = VVTheme.DEEP, border: Color = VVTheme.GOLD, radius: int = 14, bw: int = 3) -> StyleBoxFlat:
	return VVTheme.style(bg, border, radius, bw)

static func panel(parent: Control, pos: Vector2, size: Vector2) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = size
	parent.add_child(p)
	return p

static func label(parent: Control, text: String, pos: Vector2, size_px: int = 26, color: Color = IVORY, width: float = 0.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	if size_px != VVTheme.FS_BODY:
		l.add_theme_font_size_override("font_size", size_px)
	l.modulate = color
	if width > 0:
		l.size.x = width
		l.horizontal_alignment = align
	parent.add_child(l)
	return l

static func button(parent: Control, text: String, pos: Vector2, size: Vector2, cb: Callable, accent: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = size
	if accent:
		b.theme_type_variation = "AccentButton"
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

static func bar(parent: Control, pos: Vector2, width: float, value: float, color: Color = GOLD, height: float = 18.0):
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.45)
	back.position = pos
	back.size = Vector2(width, height)
	parent.add_child(back)
	var fill := ColorRect.new()
	fill.color = color
	fill.position = pos
	fill.size = Vector2(width * clampf(value / 100.0, 0, 1), height)
	parent.add_child(fill)

const UYIR_NAMES := {"udal": "உடல்  Body", "iyal": "இயல்பு  Nature", "arivu": "அறிவு  Mind", "uravu": "உறவு  Bond"}
static func uyir_block(parent: Control, pos: Vector2, u: Dictionary, width: float = 300.0):
	var y := 0.0
	for k in ["udal", "iyal", "arivu", "uravu"]:
		label(parent, UYIR_NAMES[k], pos + Vector2(0, y), 22, IVORY)
		label(parent, str(int(u[k])), pos + Vector2(width - 40, y), 22, GOLD, 40, HORIZONTAL_ALIGNMENT_RIGHT)
		bar(parent, pos + Vector2(0, y + 32), width, u[k])
		y += 62

static func header(parent: Control, title: String, tree: SceneTree, home: bool = true):
	var bar_bg := ColorRect.new()
	bar_bg.color = VVTheme.BAR_BG
	bar_bg.size = Vector2(1280, 86)
	parent.add_child(bar_bg)
	label(parent, title, Vector2(36, 18), 38, GOLD)
	var ml := Engine.get_main_loop() as SceneTree
	var gs = ml.root.get_node("GameState") if ml else null
	if gs:
		label(parent, "Day %d     Level %d     %d coins" % [gs.day, gs.level(), gs.coins], Vector2(300, 26), 26, IVORY, 760, HORIZONTAL_ALIGNMENT_RIGHT)
	if home:
		button(parent, "Home", Vector2(1090, 12), Vector2(160, 62), func(): tree.change_scene_to_file("res://home.tscn"))

static func bull_card(parent: Control, pos: Vector2, b: Dictionary, note: String = "") -> Panel:
	var p := panel(parent, pos, Vector2(330, 400))
	label(p, b.name, Vector2(0, 14), 34, GOLD, 330, HORIZONTAL_ALIGNMENT_CENTER)
	uyir_block(p, Vector2(20, 70), b, 290)
	if note != "":
		label(p, note, Vector2(0, 330), 24, IVORY, 330, HORIZONTAL_ALIGNMENT_CENTER)
	return p

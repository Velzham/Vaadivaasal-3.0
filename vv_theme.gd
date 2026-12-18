class_name VVTheme
extends RefCounted
## Single source for colours, font sizes, Tamil/Latin fonts and widget styles.
## Change values here to restyle every screen consistently.

const HEX_TEAL = "15544e"
const HEX_DEEP = "103631"
const HEX_GOLD = "efaa32"
const HEX_RED = "bd4124"
const HEX_IVORY = "fff0cc"
const HEX_SAND = "c97a35"
const HEX_CLAY = "8c4a22"
const HEX_LIGHT_AMBIENT = "ffeddb"
const HEX_LIGHT_SUN = "fff3dd"

const TEAL = Color(HEX_TEAL)
const DEEP = Color(HEX_DEEP)
const GOLD = Color(HEX_GOLD)
const RED = Color(HEX_RED)
const IVORY = Color(HEX_IVORY)
const SAND = Color(HEX_SAND)
const CLAY = Color(HEX_CLAY)
const BAR_BG = Color(HEX_DEEP + "f7")

# Derived semantic tones from the core palette
const PANEL_DARK = Color(0.055, 0.165, 0.145, 0.94)
const PANEL_CARD = Color(0.075, 0.225, 0.20, 0.95)
const PANEL_ALT = Color(0.11, 0.29, 0.26, 0.92)
const SUCCESS = Color(0.32, 0.78, 0.45)
const MUTED = Color(0.88, 0.80, 0.65, 0.78)
const BORDER_SUBTLE = Color(0.94, 0.67, 0.20, 0.45)

# Font: SystemFont with Latin + Tamil Unicode fallbacks; set FONT_PATH for a bundled OFL font if provided later.
const FONT_PATH = ""
const FS_BODY = 24
const FS_SMALL = 20
const FS_CAPTION = 17
const FS_BUTTON = 24
const FS_HEADER = 34
const FS_TITLE = 52
const FS_PROMPT = 40

# Touch overlay
const TOUCH_LINE = Color(1, 0.94, 0.8, 0.6)
const TOUCH_FILL = Color(1, 0.94, 0.8, 0.10)
const TOUCH_GOLD = Color(0.94, 0.67, 0.2)
const TOUCH_TEAL = Color(0.08, 0.33, 0.3)

static var _shared: Theme
static var _ui_font: Font
static var _text_scale: float = 1.0
static var _high_contrast: bool = false

static func ui_font() -> Font:
	if _ui_font != null:
		return _ui_font
	if FONT_PATH != "" and ResourceLoader.exists(FONT_PATH):
		_ui_font = load(FONT_PATH)
		return _ui_font
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray([
		"Avenir Next",
		"Helvetica Neue",
		"Tamil Sangam MN",
		"Noto Sans Tamil",
		"Tamil MN",
		"Latha",
		"Nirmala UI"
	])
	sf.multichannel_signed_distance_field = false
	_ui_font = sf
	return _ui_font

static func style(bg: Color = DEEP, border: Color = GOLD, radius: int = 12, bw: int = 2, pad_h: int = 16, pad_v: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb

static func shared() -> Theme:
	if _shared == null:
		_shared = build(_text_scale, _high_contrast)
	return _shared

static func apply_settings(tree: SceneTree, large_text: bool, high_contrast: bool):
	var new_scale := 1.15 if large_text else 1.0
	if absf(new_scale - _text_scale) > 0.001 or high_contrast != _high_contrast or _shared == null:
		_text_scale = new_scale
		_high_contrast = high_contrast
		_shared = build(_text_scale, _high_contrast)
		if tree and tree.root:
			tree.root.theme = _shared

static func px(base: int) -> int:
	return int(round(base * _text_scale))

static func build(text_scale: float = 1.0, high_contrast: bool = false) -> Theme:
	var th := Theme.new()
	var font := ui_font()
	th.default_font = font
	th.default_font_size = int(round(FS_BODY * text_scale))

	var panel_bg := Color(0.03, 0.10, 0.09, 0.98) if high_contrast else PANEL_DARK
	var card_bg := Color(0.05, 0.14, 0.12, 0.98) if high_contrast else PANEL_CARD
	var border_col := IVORY if high_contrast else GOLD
	var bw := 3 if high_contrast else 2

	# Label & RichTextLabel
	th.set_color("font_color", "Label", IVORY)
	th.set_font("font", "Label", font)
	th.set_font_size("font_size", "Label", int(round(FS_BODY * text_scale)))
	th.set_color("default_color", "RichTextLabel", IVORY)
	th.set_font("normal_font", "RichTextLabel", font)
	th.set_font_size("normal_font_size", "RichTextLabel", int(round(20 * text_scale)))

	# Panel & PanelContainer
	th.set_stylebox("panel", "Panel", style(panel_bg, border_col, 14, bw))
	th.set_stylebox("panel", "PanelContainer", style(panel_bg, border_col, 14, bw, 18, 14))
	th.set_type_variation("CardPanel", "PanelContainer")
	th.set_stylebox("panel", "CardPanel", style(card_bg, Color(border_col, 0.8), 12, bw, 16, 14))
	th.set_type_variation("SubtlePanel", "PanelContainer")
	th.set_stylebox("panel", "SubtlePanel", style(Color(DEEP, 0.82), BORDER_SUBTLE, 10, 1, 14, 10))
	th.set_type_variation("HeaderPanel", "PanelContainer")
	th.set_stylebox("panel", "HeaderPanel", style(Color(0.045, 0.135, 0.12, 0.98), Color(GOLD, 0.7), 0, 0, 20, 8))

	# Base Button
	th.set_font("font", "Button", font)
	th.set_font_size("font_size", "Button", int(round(FS_BUTTON * text_scale)))
	th.set_color("font_color", "Button", IVORY)
	th.set_color("font_hover_color", "Button", IVORY)
	th.set_color("font_pressed_color", "Button", IVORY)
	th.set_color("font_focus_color", "Button", IVORY)
	th.set_color("font_disabled_color", "Button", Color(IVORY, 0.42))
	th.set_stylebox("normal", "Button", style(TEAL, border_col, 12, bw))
	th.set_stylebox("hover", "Button", style(TEAL.lightened(0.16), IVORY, 12, bw))
	th.set_stylebox("pressed", "Button", style(RED, IVORY, 12, bw))
	th.set_stylebox("disabled", "Button", style(Color(DEEP, 0.72), Color(IVORY, 0.22), 12, 1))
	th.set_stylebox("focus", "Button", style(Color(0, 0, 0, 0), IVORY, 12, 3))

	# Primary AccentButton (Gold)
	th.set_type_variation("AccentButton", "Button")
	th.set_color("font_color", "AccentButton", DEEP)
	th.set_color("font_hover_color", "AccentButton", DEEP)
	th.set_color("font_pressed_color", "AccentButton", IVORY)
	th.set_color("font_focus_color", "AccentButton", DEEP)
	th.set_color("font_disabled_color", "AccentButton", Color(DEEP, 0.55))
	th.set_stylebox("normal", "AccentButton", style(GOLD, IVORY, 12, bw))
	th.set_stylebox("hover", "AccentButton", style(GOLD.lightened(0.15), IVORY, 12, bw))
	th.set_stylebox("pressed", "AccentButton", style(RED, IVORY, 12, bw))
	th.set_stylebox("disabled", "AccentButton", style(Color(GOLD, 0.35), Color(IVORY, 0.25), 12, 1))

	# DangerButton (Earth Red)
	th.set_type_variation("DangerButton", "Button")
	th.set_color("font_color", "DangerButton", IVORY)
	th.set_color("font_hover_color", "DangerButton", IVORY)
	th.set_color("font_pressed_color", "DangerButton", GOLD)
	th.set_color("font_focus_color", "DangerButton", IVORY)
	th.set_stylebox("normal", "DangerButton", style(RED, IVORY, 12, bw))
	th.set_stylebox("hover", "DangerButton", style(RED.lightened(0.15), IVORY, 12, bw))
	th.set_stylebox("pressed", "DangerButton", style(RED.darkened(0.2), GOLD, 12, bw))

	# SubtleButton (Muted dark teal)
	th.set_type_variation("SubtleButton", "Button")
	th.set_font_size("font_size", "SubtleButton", int(round(20 * text_scale)))
	th.set_color("font_color", "SubtleButton", IVORY)
	th.set_color("font_hover_color", "SubtleButton", GOLD)
	th.set_stylebox("normal", "SubtleButton", style(Color(DEEP, 0.9), BORDER_SUBTLE, 10, 1, 14, 8))
	th.set_stylebox("hover", "SubtleButton", style(TEAL, GOLD, 10, 2, 14, 8))
	th.set_stylebox("pressed", "SubtleButton", style(RED, IVORY, 10, 2, 14, 8))

	# LineEdit
	th.set_font("font", "LineEdit", font)
	th.set_font_size("font_size", "LineEdit", int(round(24 * text_scale)))
	th.set_color("font_color", "LineEdit", IVORY)
	th.set_color("font_placeholder_color", "LineEdit", Color(IVORY, 0.45))
	th.set_color("caret_color", "LineEdit", GOLD)
	th.set_stylebox("normal", "LineEdit", style(Color(0.04, 0.12, 0.11, 0.98), Color(GOLD, 0.7), 10, 2, 14, 10))
	th.set_stylebox("focus", "LineEdit", style(Color(0.05, 0.16, 0.14, 1.0), IVORY, 10, 3, 14, 10))

	# ProgressBar
	th.set_stylebox("background", "ProgressBar", style(Color(0, 0, 0, 0.45), Color(GOLD, 0.35), 6, 1, 0, 0))
	th.set_stylebox("fill", "ProgressBar", style(GOLD, GOLD, 6, 0, 0, 0))

	# CheckButton & OptionButton
	th.set_font("font", "CheckButton", font)
	th.set_font_size("font_size", "CheckButton", int(round(20 * text_scale)))
	th.set_color("font_color", "CheckButton", IVORY)
	th.set_color("font_hover_color", "CheckButton", GOLD)
	th.set_color("font_pressed_color", "CheckButton", GOLD)
	th.set_color("font_hover_pressed_color", "CheckButton", IVORY)
	th.set_stylebox("normal", "CheckButton", style(Color(DEEP, 0.85), BORDER_SUBTLE, 10, 1, 14, 8))
	th.set_stylebox("hover", "CheckButton", style(Color(TEAL, 0.6), GOLD, 10, 1, 14, 8))
	th.set_stylebox("pressed", "CheckButton", style(Color(TEAL, 0.85), GOLD, 10, 2, 14, 8))
	th.set_stylebox("hover_pressed", "CheckButton", style(TEAL, IVORY, 10, 2, 14, 8))
	th.set_font("font", "OptionButton", font)
	th.set_font_size("font_size", "OptionButton", int(round(22 * text_scale)))

	# HSlider
	th.set_stylebox("slider", "HSlider", style(Color(0, 0, 0, 0.5), BORDER_SUBTLE, 5, 1, 0, 4))
	th.set_stylebox("grabber_area", "HSlider", style(GOLD, GOLD, 5, 0, 0, 4))
	th.set_stylebox("grabber_area_highlight", "HSlider", style(IVORY, IVORY, 5, 0, 0, 4))

	return th

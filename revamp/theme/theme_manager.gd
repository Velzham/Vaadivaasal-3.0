extends Node
## Autoload "RevampTheme": owns the active palette tokens and builds the
## Godot Theme for revamp screens. One-file palette switch (ART_BIBLE rule).
## Default is Sunrise Crimson (Vi, 21 Dec 2026); old themes stay as alternates.

signal theme_changed(theme_name: String)

const THEME_ORDER: Array[String] = ["Sunrise Crimson", "Navy-Teal Dawn", "Crimson Noir"]

var tokens: VVPaletteTokens = VVPaletteTokens.sunrise_crimson()

func color(token: String) -> Color:
	return tokens.color(token)

func set_theme_by_name(theme_name: String) -> void:
	match theme_name:
		"Navy-Teal Dawn":
			tokens = VVPaletteTokens.navy_teal_dawn()
		"Crimson Noir":
			tokens = VVPaletteTokens.crimson_noir()
		_:
			tokens = VVPaletteTokens.sunrise_crimson()
	theme_changed.emit(tokens.theme_name)

func toggle_theme() -> void:
	# Cycles Sunrise Crimson -> Navy-Teal Dawn -> Crimson Noir -> Sunrise...
	var idx := THEME_ORDER.find(tokens.theme_name)
	set_theme_by_name(THEME_ORDER[(idx + 1) % THEME_ORDER.size()])

var _bold: FontVariation

func bold_font() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = _system_font()
		_bold.variation_embolden = 0.55
	return _bold

func _system_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Futura", "Avenir Next", "Helvetica Neue", "Tamil Sangam MN", "Noto Sans Tamil", "Nirmala UI"])
	return font

func panel_style(bg_token: String, border_token: String, radius: int = 16, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color(bg_token)
	sb.border_color = Color(color(border_token), 0.85)
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	return sb

func build_theme() -> Theme:
	var th := Theme.new()
	var font := _system_font()
	th.default_font = font
	th.default_font_size = 22
	th.set_color("font_color", "Label", color("text"))
	th.set_font("font", "Label", font)
	th.set_color("font_color", "Button", color("text"))
	th.set_color("font_hover_color", "Button", color("text"))
	th.set_color("font_pressed_color", "Button", color("base"))
	th.set_font("font", "Button", font)
	th.set_font_size("font_size", "Button", 24)
	return th

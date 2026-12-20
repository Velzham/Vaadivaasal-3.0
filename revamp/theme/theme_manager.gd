extends Node
## Autoload "RevampTheme": owns the active palette tokens and builds the
## Godot Theme for revamp screens. One-file palette switch (ART_BIBLE rule).

signal theme_changed(theme_name: String)

var tokens: VVPaletteTokens = VVPaletteTokens.navy_teal_dawn()

func color(token: String) -> Color:
	return tokens.color(token)

func set_theme_by_name(theme_name: String) -> void:
	if theme_name == "Crimson Noir":
		tokens = VVPaletteTokens.crimson_noir()
	else:
		tokens = VVPaletteTokens.navy_teal_dawn()
	theme_changed.emit(tokens.theme_name)

func toggle_theme() -> void:
	set_theme_by_name("Crimson Noir" if tokens.theme_name != "Crimson Noir" else "Navy-Teal Dawn")

func panel_style(bg_token: String = "card", border_token: String = "gold", radius: int = 16, border_w: int = 2) -> StyleBoxFlat:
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
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Futura", "Avenir Next", "Helvetica Neue", "Tamil Sangam MN", "Noto Sans Tamil", "Nirmala UI"])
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

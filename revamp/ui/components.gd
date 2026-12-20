class_name RevampUI
extends RefCounted
## Shared UI components for revamp screens. Every colour comes from
## RevampTheme tokens (ART_BIBLE: never hardcode colours).

static func label(text: String, size: int = 22, token: String = "text", bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", RevampTheme.color(token))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if bold:
		l.add_theme_color_override("font_shadow_color", Color(RevampTheme.color("shadow"), 0.55))
		l.add_theme_constant_override("shadow_offset_x", 2)
		l.add_theme_constant_override("shadow_offset_y", 2)
	return l

static func button(text: String, primary: bool = false, min_height: int = 64) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var normal := RevampTheme.panel_style("accent" if primary else "card", "gold" if primary else "secondary", 14, 2)
	var hover := RevampTheme.panel_style("warm" if primary else "card_alt", "gold", 14, 2)
	var pressed := RevampTheme.panel_style("gold", "accent", 14, 2)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", hover)
	b.add_theme_color_override("font_color", RevampTheme.color("on_accent") if primary else RevampTheme.color("text"))
	b.add_theme_color_override("font_hover_color", RevampTheme.color("on_accent") if primary else RevampTheme.color("text"))
	b.add_theme_color_override("font_pressed_color", RevampTheme.color("text"))
	b.add_theme_font_size_override("font_size", 24)
	return b

static func card() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", RevampTheme.panel_style("card", "gold", 18, 2))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p

static func zari_strip() -> HBoxContainer:
	# Gold-only zari accent (ART_BIBLE: no red in the zari).
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for i in 24:
		var cell := ColorRect.new()
		cell.custom_minimum_size = Vector2(18, 6)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.color = RevampTheme.color("gold") if i % 2 == 0 else Color(RevampTheme.color("gold"), 0.35)
		row.add_child(cell)
	return row

static func header(title: String, subtitle: String, on_back: Callable) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	if on_back.is_valid():
		var back := button("← Back", false, 52)
		back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		back.custom_minimum_size = Vector2(140, 52)
		back.pressed.connect(on_back)
		top.add_child(back)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_child(label(title, 44, "text", true))
	if subtitle != "":
		titles.add_child(label(subtitle, 20, "warm"))
	top.add_child(titles)
	box.add_child(top)
	box.add_child(zari_strip())
	return box

static func stat_bar(stat_name: String, value: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new()
	var name_l := label(stat_name, 19, "muted")
	name_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_l)
	var value_l := label(str(value), 19, "gold", true)
	value_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	value_l.custom_minimum_size = Vector2(44, 0)
	value_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_l)
	box.add_child(row)
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 100
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 14)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(RevampTheme.color("secondary"), 0.22)
	bg.set_corner_radius_all(7)
	var fill := StyleBoxFlat.new()
	fill.bg_color = RevampTheme.color("accent") if value < 50 else RevampTheme.color("gold")
	fill.set_corner_radius_all(7)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	box.add_child(bar)
	return box

static func chip(text: String, token: String = "secondary") -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.add_theme_stylebox_override("panel", RevampTheme.panel_style(token, "gold", 999, 1))
	var l := label(text, 18, "on_accent" if token in ["accent", "danger", "crimson"] else "text", true)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	p.add_child(l)
	return p

static func spacer(height: int = 16) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	return c

static func glass_card(alpha: float = 0.88) -> PanelContainer:
	# Bone panel over north-star art, gold zari border (concept cards).
	var p := PanelContainer.new()
	var sb := RevampTheme.panel_style("card", "gold", 18, 2)
	sb.bg_color = Color(sb.bg_color, alpha)
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p

static func dark_panel(alpha: float = 0.82) -> PanelContainer:
	# Blood-black broadcast panel (pause/settings/gameplay concepts).
	var p := PanelContainer.new()
	var sb := RevampTheme.panel_style("text", "gold", 18, 2)
	sb.bg_color = Color(sb.bg_color, alpha)
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p

static func gold_title(text: String, size: int = 52) -> Label:
	var l := label(text, size, "gold", true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

static func nav_button(text: String, primary: bool = false, min_height: int = 72) -> Button:
	var b := button(text, primary, min_height)
	b.add_theme_font_size_override("font_size", 26)
	return b

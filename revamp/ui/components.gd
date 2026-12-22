class_name RevampUI
extends RefCounted
## Shared UI components for revamp screens. Every colour comes from
## RevampTheme tokens (ART_BIBLE: never hardcode colours).
## Text passed to label() and button() is an English key. The Tamil text comes
## from localization/translations.csv through Godot's automatic translation.

static func c(token: String, alpha: float = 1.0) -> Color:
	var col := RevampTheme.color(token)
	return Color(col, col.a * alpha)

static func t(text: String) -> String:
	return TranslationServer.translate(text)

static func sound(kind: String) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	var audio := loop.root.get_node_or_null("Audio")
	if audio:
		audio.play(kind)

static func label(text: String, size: int = 22, token: String = "text", bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", RevampTheme.color(token))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if bold:
		l.add_theme_font_override("font", RevampTheme.bold_font())
	return l

static func line(text: String, size: int = 22, token: String = "text", bold: bool = false) -> Label:
	var l := label(text, size, token, bold)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l

static func icon(id: String, size: int = 28, token: String = "text") -> TextureRect:
	var r := TextureRect.new()
	r.texture = load("res://revamp/ui/icons/%s.svg" % id)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.modulate = RevampTheme.color(token)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func icon_line(id: String, text: String, size: int = 22, token: String = "text", bold: bool = false, icon_token: String = "") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon(id, int(size * 1.15), icon_token if icon_token != "" else token))
	row.add_child(line(text, size, token, bold))
	return row

static func coins(amount: int, size: int = 24, prefix: String = "") -> HBoxContainer:
	return icon_line("coin", prefix + comma(amount), size, "text", true, "gold")

static func comma(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return ("-" if n < 0 else "") + s + out

static func stars(n: int, of: int = 5, size: int = 22) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in of:
		var s := icon("star", size, "gold" if i < n else "text")
		if i >= n:
			s.modulate.a = 0.22
		row.add_child(s)
	return row

static func button(text: String, primary: bool = false, min_height: int = 64, icon_id: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var normal := RevampTheme.panel_style("accent" if primary else "card", "gold", 14, 2)
	var hover := RevampTheme.panel_style("crimson" if primary else "card_alt", "gold", 14, 3)
	var pressed := RevampTheme.panel_style("gold", "accent", 14, 3)
	var off := RevampTheme.panel_style("card", "gold", 14, 1)
	off.bg_color.a = 0.72
	off.border_color.a = 0.35
	for sb in [normal, hover, pressed, off]:
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
	var focus := RevampTheme.panel_style("gold", "ice", 14, 3)
	focus.draw_center = false
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", off)
	b.add_theme_stylebox_override("focus", focus)
	var ink := RevampTheme.color("on_accent" if primary else "text")
	for k in ["font_color", "font_hover_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_focus_color"]:
		b.add_theme_color_override(k, ink)
	b.add_theme_color_override("font_pressed_color", RevampTheme.color("text"))
	b.add_theme_color_override("icon_pressed_color", RevampTheme.color("text"))
	b.add_theme_color_override("font_disabled_color", c("text", 0.62))
	b.add_theme_color_override("icon_disabled_color", c("text", 0.5))
	b.add_theme_font_override("font", RevampTheme.bold_font())
	b.add_theme_font_size_override("font_size", 23)
	if icon_id != "":
		b.icon = load("res://revamp/ui/icons/%s.svg" % icon_id)
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 28)
		b.add_theme_constant_override("h_separation", 10)
	b.pressed.connect(func() -> void: sound("click"))
	return b

static func nav_button(text: String, primary: bool = false, min_height: int = 68, icon_id: String = "") -> Button:
	return button(text, primary, min_height, icon_id)

static func icon_button(icon_id: String, size: int = 60) -> Button:
	var b := button("", false, size, icon_id)
	b.custom_minimum_size = Vector2(size, size)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for k in ["normal", "hover", "pressed", "disabled"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(k)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
	return b

static func card(alpha: float = 0.94) -> PanelContainer:
	return glass_card(alpha)

static func glass_card(alpha: float = 0.93) -> PanelContainer:
	# Bone panel over the live arena, gold zari border (concept cards).
	var p := PanelContainer.new()
	var sb := RevampTheme.panel_style("card", "gold", 16, 2)
	sb.bg_color.a = alpha
	sb.shadow_color = c("text", 0.28)
	sb.shadow_size = 8
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p

static func dark_panel(alpha: float = 0.84) -> PanelContainer:
	# Blood-black broadcast panel (pause, gameplay and result concepts).
	var p := PanelContainer.new()
	var sb := RevampTheme.panel_style("ink", "gold", 16, 2)
	sb.bg_color.a = alpha
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p

static func column(gap: int = 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v

static func row(gap: int = 14) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h

static func fill() -> Control:
	var x := Control.new()
	x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	x.size_flags_vertical = Control.SIZE_EXPAND_FILL
	x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return x

static func zari_strip() -> HBoxContainer:
	# Gold-only zari accent (ART_BIBLE: no red in the zari).
	var r := row(5)
	for i in 28:
		var cell := ColorRect.new()
		cell.custom_minimum_size = Vector2(8, 4)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.color = c("gold") if i % 2 == 0 else c("gold", 0.4)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(cell)
	return r

static func header(title: String, subtitle: String, on_back: Callable, right: Control = null) -> PanelContainer:
	var p := glass_card()
	var top := row(16)
	if on_back.is_valid():
		var back := icon_button("back", 54)
		back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		back.pressed.connect(on_back)
		top.add_child(back)
	var titles := column(0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_child(line(title, 34, "crimson", true))
	if subtitle != "":
		titles.add_child(label(subtitle, 18, "muted"))
	top.add_child(titles)
	if right:
		right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(right)
	p.add_child(top)
	return p

static func stat_bar(stat_name: String, value: int, icon_id: String = "", token: String = "text", of: int = 100, shown: String = "") -> VBoxContainer:
	var box := column(3)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var r := row(8)
	if icon_id != "":
		r.add_child(icon(icon_id, 20, "warm"))
	var name_l := line(stat_name, 18, token)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(name_l)
	r.add_child(line(shown if shown != "" else str(value), 18, token, true))
	box.add_child(r)
	box.add_child(bar(value, of, token))
	return box

static func bar(value: float, of: float = 100.0, token: String = "text") -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = maxf(of, 0.001)
	b.step = 0.0
	b.value = value
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, 10)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = c(token, 0.16)
	bg.set_corner_radius_all(5)
	var f := StyleBoxFlat.new()
	var share := value / maxf(of, 0.001)
	f.bg_color = c("accent") if share < 0.34 else (c("warm") if share < 0.67 else c("gold"))
	f.set_corner_radius_all(5)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", f)
	return b

static func chip(text: String, token: String = "crimson", icon_id: String = "") -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := RevampTheme.panel_style(token, "gold", 20, 1)
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	p.add_theme_stylebox_override("panel", sb)
	var ink := "on_accent" if token in ["accent", "danger", "crimson", "warm", "ink"] else "text"
	if icon_id != "":
		p.add_child(icon_line(icon_id, text, 17, ink, true))
	else:
		p.add_child(line(text, 17, ink, true))
	return p

static func spacer(height: int = 16) -> Control:
	var x := Control.new()
	x.custom_minimum_size = Vector2(0, height)
	return x

static func gold_title(text: String, size: int = 52) -> Label:
	var l := line(text, size, "gold", true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", RevampTheme.color("ink"))
	l.add_theme_constant_override("outline_size", 10)
	return l

static func segments(options: Array, current, on_pick: Callable) -> HBoxContainer:
	# options: [[label, value], ...]
	var r := row(8)
	for o in options:
		var b := button(o[0], o[1] == current, 48)
		b.add_theme_font_size_override("font_size", 19)
		b.pressed.connect(func() -> void: on_pick.call(o[1]))
		r.add_child(b)
	return r

## Every stat of one bull in the order the North Star cards use.
static func bull_stats(b: Dictionary, full: bool = false, token: String = "text") -> VBoxContainer:
	var v := column(6)
	v.add_child(stat_bar("Stamina", int(b.stamina), "heart", token))
	v.add_child(stat_bar("Speed", int(b.speed), "speed", token))
	v.add_child(stat_bar("Strength", int(b.strength), "horns", token))
	if full:
		v.add_child(stat_bar("Intelligence", int(b.arivu), "brain", token))
		v.add_child(stat_bar("Bond", int(b.uravu), "bond", token))
	return v

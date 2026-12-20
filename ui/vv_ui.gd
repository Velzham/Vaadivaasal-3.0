class_name VVUI
extends RefCounted
## Modern Container-based reusable UI component builders using VVTheme.
## Responsive across window sizes and longer Tamil / English strings.

const UYIR_KEYS := ["udal", "iyal", "arivu", "uravu"]
const UYIR_LABELS := {
	"udal": "UYIR_UDAL",
	"iyal": "UYIR_IYAL",
	"arivu": "UYIR_ARIVU",
	"uravu": "UYIR_URAVU"
}

static func make_backdrop(parent: Control) -> Control:
	var bg := ColorRect.new()
	bg.color = VVTheme.CLAY
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)

	var grad_top := ColorRect.new()
	grad_top.color = Color(VVTheme.DEEP, 0.72)
	grad_top.set_anchors_preset(Control.PRESET_FULL_RECT)
	grad_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(grad_top)

	var kolam := KolamFrame.new()
	parent.add_child(kolam)
	return kolam

static func label(text: String, size_px: int = 22, color: Color = VVTheme.IVORY, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", VVTheme.px(size_px))
	l.modulate = color
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func button(text: String, cb: Callable, variant: String = "", min_size: Vector2 = Vector2(0, 48)) -> Button:
	var b := Button.new()
	b.text = text
	if variant != "":
		b.theme_type_variation = variant
	if min_size != Vector2.ZERO:
		b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(func():
		var ml := Engine.get_main_loop() as SceneTree
		var audio := ml.root.get_node_or_null("Audio") if ml else null
		if audio and audio.has_method("play_click"):
			audio.play_click()
		cb.call())
	return b

static func panel(variant: String = "PanelContainer") -> PanelContainer:
	var p := PanelContainer.new()
	if variant != "" and variant != "PanelContainer":
		p.theme_type_variation = variant
	return p

static func header_bar(title_text: String, gs: Node, show_back: bool = true, show_home: bool = true, on_back: Callable = Callable()) -> PanelContainer:
	var bar := panel("HeaderPanel")
	bar.custom_minimum_size = Vector2(0, 62)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	bar.add_child(hbox)

	if show_back:
		var back_btn := button("< " + TranslationServer.translate("BTN_BACK"), func():
			if on_back.is_valid():
				on_back.call()
			else:
				gs.go_back(), "SubtleButton", Vector2(100, 42))
		hbox.add_child(back_btn)

	var title_lbl := label(title_text, 25, VVTheme.GOLD)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hbox.add_child(title_lbl)

	# Player resource pills
	var stats_box := HBoxContainer.new()
	stats_box.add_theme_constant_override("separation", 8)
	hbox.add_child(stats_box)

	var day_pill := _pill("%s %d" % [TranslationServer.translate("STAT_DAY"), gs.day], VVTheme.IVORY)
	var lvl_pill := _pill("Lv %d • %d XP" % [gs.level(), gs.xp], VVTheme.IVORY)
	var rep_pill := _pill("Rep %d" % gs.reputation, VVTheme.GOLD)
	var coin_pill := _pill("%d Coins" % gs.coins, VVTheme.GOLD)
	stats_box.add_child(day_pill)
	stats_box.add_child(lvl_pill)
	stats_box.add_child(rep_pill)
	stats_box.add_child(coin_pill)

	if show_home:
		var home_btn := button(TranslationServer.translate("BTN_HOME"), func(): gs.reset_nav_to("res://revamp/main.tscn"), "SubtleButton", Vector2(96, 42))
		hbox.add_child(home_btn)

	var set_btn := button(TranslationServer.translate("BTN_SETTINGS"), func(): Engine.set_meta("revamp_start", "settings"); gs.reset_nav_to("res://revamp/main.tscn"), "SubtleButton", Vector2(108, 42))
	hbox.add_child(set_btn)

	return bar

static func _pill(txt: String, col: Color) -> PanelContainer:
	var p := panel("SubtlePanel")
	p.add_theme_stylebox_override("panel", VVTheme.style(Color(VVTheme.DEEP, 0.85), VVTheme.BORDER_SUBTLE, 8, 1, 10, 5))
	var l := label(txt, 16, col, HORIZONTAL_ALIGNMENT_CENTER)
	p.add_child(l)
	return p

static func meter_row(title_txt: String, val: float, max_val: float = 100.0, fill_color: Color = VVTheme.GOLD, right_text: String = "", compact: bool = false) -> VBoxContainer:
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2 if compact else 5)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var top := HBoxContainer.new()
	var name_l := label(title_txt, 16 if compact else 20, VVTheme.IVORY)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var val_l := label(right_text if right_text != "" else str(int(round(val))), 16 if compact else 20, fill_color, HORIZONTAL_ALIGNMENT_RIGHT)
	top.add_child(name_l)
	top.add_child(val_l)
	vbox.add_child(top)

	var track := ColorRect.new()
	track.custom_minimum_size = Vector2(0, 8 if compact else 13)
	track.color = Color(0, 0, 0, 0.48)
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(track)

	var fill := ColorRect.new()
	fill.color = fill_color
	fill.anchor_left = 0.0
	fill.anchor_top = 0.0
	fill.anchor_bottom = 1.0
	fill.anchor_right = clampf(val / maxf(1.0, max_val), 0.0, 1.0)
	track.add_child(fill)

	return vbox

static func uyir_meters(u: Dictionary, compact: bool = false, compare_u: Dictionary = {}) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6 if compact else 10)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k in UYIR_KEYS:
		var val := int(u.get(k, 0))
		var right_txt := str(val)
		var bar_col := VVTheme.GOLD
		if not compare_u.is_empty():
			var diff := val - int(compare_u.get(k, 0))
			if diff > 0:
				right_txt = "%d (+%d)" % [val, diff]
				bar_col = VVTheme.SUCCESS
			elif diff < 0:
				right_txt = "%d (%d)" % [val, diff]
				bar_col = VVTheme.RED.lightened(0.2)
		box.add_child(meter_row(TranslationServer.translate(UYIR_LABELS[k]), float(val), 100.0, bar_col, right_txt, compact))
	return box

static func condition_meters(b: Dictionary, compact: bool = false) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6 if compact else 9)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := int(b.get("health", 100))
	var f := int(b.get("hunger", 70))
	var m := int(b.get("mood", 60))
	box.add_child(meter_row(TranslationServer.translate("STAT_HEALTH"), float(h), 100.0, _cond_color(h), "%d%%" % h, compact))
	box.add_child(meter_row(TranslationServer.translate("STAT_FED"), float(f), 100.0, _cond_color(f, VVTheme.GOLD), "%d%%" % f, compact))
	box.add_child(meter_row(TranslationServer.translate("STAT_MOOD"), float(m), 100.0, _cond_color(m, VVTheme.SAND.lightened(0.2)), "%d%%" % m, compact))
	return box

static func _cond_color(v: int, high_col: Color = VVTheme.SUCCESS) -> Color:
	if v < 30:
		return VVTheme.RED.lightened(0.15)
	if v < 60:
		return VVTheme.GOLD
	return high_col

static func bull_card(b: Dictionary, gs: Node, badge_text: String = "", compact: bool = false) -> PanelContainer:
	var card := panel("CardPanel")
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	card.add_child(vbox)

	var head := HBoxContainer.new()
	var nm := label(str(b.get("name", "Kaalai")), 28 if not compact else 24, VVTheme.GOLD)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(nm)
	if badge_text != "":
		head.add_child(_pill(badge_text, VVTheme.GOLD))
	vbox.add_child(head)

	var sub := label("%s • %s • %d yrs" % [b.get("breed", "Kangayam"), b.get("personality", "Balanced"), int(b.get("age_years", 4))], 16, VVTheme.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true)
	vbox.add_child(sub)
	vbox.add_child(uyir_meters(b, compact))
	if not compact:
		var sep := HSeparator.new()
		vbox.add_child(sep)
		vbox.add_child(condition_meters(b, true))
	var val_lbl := label("%s: %d Coins" % [TranslationServer.translate("STAT_VALUE"), gs.price(b)], 18, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_RIGHT)
	vbox.add_child(val_lbl)
	return card

static func empty_state(title_txt: String, desc_txt: String, action_txt: String = "", cb: Callable = Callable()) -> PanelContainer:
	var p := panel("CardPanel")
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	v.add_child(label(title_txt, 26, VVTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER, true))
	v.add_child(label(desc_txt, 19, VVTheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER, true))
	if action_txt != "" and cb.is_valid():
		var b := button(action_txt, cb, "AccentButton", Vector2(220, 48))
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(b)
	return p

static func locked_badge(reasons: Array) -> PanelContainer:
	var p := panel("SubtlePanel")
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	v.add_child(label("LOCKED", 16, VVTheme.RED.lightened(0.25)))
	for r in reasons:
		v.add_child(label("• " + str(r), 16, VVTheme.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))
	return p

static func error_banner(msg: String) -> PanelContainer:
	var p := panel("SubtlePanel")
	p.add_theme_stylebox_override("panel", VVTheme.style(Color(VVTheme.RED, 0.32), VVTheme.RED, 10, 2, 14, 10))
	p.add_child(label(msg, 19, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))
	return p

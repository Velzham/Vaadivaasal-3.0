extends RevampScreen
## தொழுவம்: the home of the animals. Choose one, care for it, end the day.

func _init() -> void:
	shot = "bull"

func build_screen() -> void:
	var g := gs()
	var b: Dictionary = g.bull()
	mouse_filter = Control.MOUSE_FILTER_STOP
	content.add_child(RevampUI.header("தொழுவம்  Tholuvam", RevampUI.t("Day %d. Care for %s.") % [g.day, b.name], back, purse_line()))
	if g.bulls.size() > 1:
		var opts: Array = []
		for x in g.bulls:
			opts.append([x.name, int(x.id)])
		content.add_child(RevampUI.segments(opts, int(g.selected), func(id: int) -> void:
			if Career.run().get("mode", "") == "owner":
				toast("Finish the tournament before you change bulls.", false)
				return
			g.select_bull(id)
			refresh()))
	var holder := side_body(520)
	holder.add_theme_constant_override("separation", 10)
	var c1 := RevampUI.glass_card()
	c1.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	holder.add_child(c1)
	var v := RevampUI.column(6)
	c1.add_child(v)
	var top := RevampUI.row(10)
	var n := RevampUI.line(b.name, 28, "crimson", true)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(n)
	top.add_child(RevampUI.chip(b.temperament, "crimson"))
	v.add_child(top)
	var bars := GridContainer.new()
	bars.columns = 2
	bars.add_theme_constant_override("h_separation", 20)
	v.add_child(bars)
	for s in [["Food", b.hunger, "feed"], ["Health", b.health, "heart"], ["Mood", b.mood, "sun"], ["Bond", b.uravu, "bond"]]:
		bars.add_child(RevampUI.stat_bar(s[0], int(s[1]), s[2]))
	var c2 := RevampUI.glass_card()
	c2.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	holder.add_child(c2)
	var w := RevampUI.column(8)
	c2.add_child(w)
	w.add_child(RevampUI.line(RevampUI.t("Care left today: %d") % g.care_points, 19, "text", true))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	w.add_child(grid)
	var next: String = FirstGift.next_step().get("id", "")
	for a in g.config.care_actions:
		var text: String = RevampUI.t(a.title)
		if int(a.coins) > 0:
			text += "  (%d)" % int(a.coins)
		var btn := RevampUI.button(text, a.id == next, 50, {"feed": "feed", "groom": "check", "rest": "sun", "treat": "heart", "bond": "bond"}.get(a.id, ""))
		btn.tooltip_text = a.desc
		btn.disabled = int(a.care_points) > g.care_points or int(a.coins) > g.coins
		btn.pressed.connect(func() -> void: _care(a.id))
		grid.add_child(btn)
	var foot := RevampUI.row(12)
	holder.add_child(foot)
	var rest := RevampUI.button("Rest until Tomorrow", false, 54, "sun")
	rest.pressed.connect(func() -> void:
		g.next_day()
		refresh()
		toast(RevampUI.t("Day %d. New bulls are in the market.") % g.day))
	foot.add_child(rest)
	var more := RevampUI.button("Bull Details", false, 54, "next")
	more.pressed.connect(func() -> void: nav("bull_profile"))
	foot.add_child(more)

func _care(id: String) -> void:
	var r: Dictionary = gs().perform_care(id, int(gs().selected))
	refresh()
	toast(r.message, r.ok)
	if r.ok:
		RevampUI.sound("care")
		if stage:
			stage.act(str(r.anim))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and stage:
		stage.turn_bull(event.relative.x * 0.01)

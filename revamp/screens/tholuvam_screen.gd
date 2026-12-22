extends RevampScreen
## தொழுவம்: the home of the animals. Choose one, feed it, care for it, help it grow, end the day.

const MILES := {"feed": "Meals", "groom": "Grooming", "bond": "Quiet hours", "train": "Lessons"}
const ICONS := {"graze": "sun", "groom": "check", "rest": "home", "treat": "heart", "bond": "bond"}

func _init() -> void:
	shot = "bull"

func build_screen() -> void:
	var g := gs()
	var b: Dictionary = g.bull()
	mouse_filter = Control.MOUSE_FILTER_STOP
	content.add_child(RevampUI.header("தொழுவம்  Tholuvam", RevampUI.t("Day %d · %s season") % [g.day, Animal.season_name(g.day)], back, purse_line()))
	if g.bulls.size() > 1:
		content.add_child(bull_tabs())
	var body := RevampUI.row(0)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(body)
	var left := RevampUI.column(10)
	left.custom_minimum_size.x = 500
	body.add_child(left)
	body.add_child(RevampUI.fill())
	var right := RevampUI.column(10)
	right.custom_minimum_size.x = 360
	right.alignment = BoxContainer.ALIGNMENT_END
	body.add_child(right)
	left.add_child(_state_card(b))
	left.add_child(_food_card(b) if params.get("food", false) else _care_card(b))
	right.add_child(_growth_card(b))
	var come := RevampUI.button("Call him to you", false, 52, "bell")
	come.disabled = Career.drill_blocked("call") != ""
	come.pressed.connect(func() -> void: nav("call"))
	right.add_child(come)
	var more := RevampUI.button("Life story", false, 52, "scroll")
	more.pressed.connect(func() -> void: nav("bull_profile"))
	right.add_child(more)
	var rest := RevampUI.button("Rest until Tomorrow", false, 52, "sun")
	rest.pressed.connect(func() -> void:
		g.next_day()
		params.erase("food")
		refresh()
		toast(RevampUI.t("Day %d. New animals are in the Sandhai.") % g.day))
	right.add_child(rest)

func _state_card(b: Dictionary) -> PanelContainer:
	var c := RevampUI.glass_card()
	c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var v := RevampUI.column(8)
	c.add_child(v)
	var top := RevampUI.row(10)
	var n := RevampUI.line(b.name, 28, "crimson", true)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(n)
	top.add_child(RevampUI.chip(Animal.STAGE_NAMES[b.stage], "card_alt"))
	top.add_child(RevampUI.chip(b.temperament, "crimson"))
	v.add_child(top)
	var bars := GridContainer.new()
	bars.columns = 2
	bars.add_theme_constant_override("h_separation", 22)
	bars.add_theme_constant_override("v_separation", 6)
	v.add_child(bars)
	for s in [["Food", b.hunger, "feed"], ["Condition", b.health, "heart"], ["Mood", b.mood, "sun"], ["Bond", b.uravu, "bond"], ["Rested", 100 - int(b.fatigue), "home"]]:
		bars.add_child(RevampUI.stat_bar(s[0], int(s[1]), s[2]))
	if Animal.pressure(b) > 0.0:
		v.add_child(RevampUI.label("He is worn out. His inborn nature shows more than his upbringing.", 16, "crimson"))
	return c

func _grid(c: PanelContainer, title: String) -> GridContainer:
	c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var v := RevampUI.column(8)
	c.add_child(v)
	v.add_child(RevampUI.line(title, 19, "text", true))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	return grid

func _care_card(b: Dictionary) -> PanelContainer:
	var g := gs()
	var c := RevampUI.glass_card()
	var grid := _grid(c, "Care")
	var next: String = FirstGift.next_step().get("id", "")
	var eaten := Animal.done_today(b, "meal")
	var fb := RevampUI.button("Fed today" if eaten else "Feed", next == "feed", 50, "feed")
	fb.disabled = eaten
	fb.pressed.connect(func() -> void:
		params["food"] = true
		refresh())
	grid.add_child(fb)
	for a in g.config.care_actions:
		var text: String = RevampUI.t(a.title)
		if int(a.coins) > 0:
			text += "  (%d)" % int(a.coins)
		var btn := RevampUI.button(text, a.id == next, 50, ICONS.get(a.id, ""))
		btn.tooltip_text = a.desc
		btn.disabled = Animal.done_today(b, a.id) or int(a.coins) > g.coins
		btn.pressed.connect(func() -> void: _show(g.perform_care(a.id, int(b.id))))
		grid.add_child(btn)
	return c

func _food_card(b: Dictionary) -> PanelContainer:
	var g := gs()
	var c := RevampUI.glass_card()
	var grid := _grid(c, "Food in the shed")
	for f in g.config.foods:
		var n := int(g.food.get(f.id, 0))
		if n <= 0:
			continue
		var btn := RevampUI.button("%s  ×%d" % [RevampUI.t(f.name), n], false, 50)
		btn.tooltip_text = f.desc
		btn.pressed.connect(func() -> void:
			params.erase("food")
			_show(g.feed(f.id, int(b.id))))
		grid.add_child(btn)
	var buy := RevampUI.button("Buy food", grid.get_child_count() == 0, 50, "market")
	buy.pressed.connect(func() -> void: nav("sandai", {"tab": "food"}))
	grid.add_child(buy)
	var close := RevampUI.button("Back to care", false, 50, "back")
	close.pressed.connect(func() -> void:
		params.erase("food")
		refresh())
	grid.add_child(close)
	return c

func _growth_card(b: Dictionary) -> PanelContainer:
	var g := gs()
	var c := RevampUI.glass_card()
	var v := RevampUI.column(6)
	c.add_child(v)
	var rows := Animal.growth_rows(b)
	if rows.is_empty():
		v.add_child(RevampUI.line("Fully grown", 20, "crimson", true))
		v.add_child(RevampUI.label("What he learned as a calf stays for life.", 17, "muted"))
		return c
	v.add_child(RevampUI.line("Growing up", 20, "crimson", true))
	if Animal.can_grow(b):
		v.add_child(RevampUI.label(RevampUI.t("%s is ready. A calf learns more than a grown bull, so choose your moment.") % b.name if b.stage == "calf" else RevampUI.t("%s is ready to become a mature bull.") % b.name, 17))
		var go := RevampUI.button("Let him grow", true, 52, "star")
		go.pressed.connect(func() -> void: _show(g.grow_bull(int(b.id))))
		v.add_child(go)
		return c
	for r in rows:
		v.add_child(RevampUI.stat_bar(MILES[r[0]], r[1], "", "text", r[2], "%d / %d" % [r[1], r[2]]))
	if not Animal.season_turned(b):
		v.add_child(RevampUI.label(RevampUI.t("He grows after the season turns (day %d).") % ((int(b.stage_season) + 1) * g.config.season_days + 1), 16, "muted"))
	return c

func _show(r: Dictionary) -> void:
	refresh()
	toast(r.message, r.ok)
	if r.ok:
		RevampUI.sound("care")
		if stage and r.has("anim"):
			stage.act(str(r.anim))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and stage:
		stage.turn_bull(event.relative.x * 0.01)

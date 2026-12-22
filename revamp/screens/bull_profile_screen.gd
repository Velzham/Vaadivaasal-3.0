extends RevampScreen
## The life story of one animal, grouped by Uyir. Drag to turn it. Everything comes from the save.

func _init() -> void:
	shot = "bull"

func build_screen() -> void:
	var g := gs()
	var b: Dictionary = g.bull()
	mouse_filter = Control.MOUSE_FILTER_STOP
	content.add_child(RevampUI.header(b.name, "%s · %s · %s" % [RevampUI.t(b.breed), RevampUI.t(b.coat), RevampUI.t(Animal.STAGE_NAMES[b.stage])], back,
		RevampUI.chip(b.temperament, "crimson")))
	if g.bulls.size() > 1:
		content.add_child(bull_tabs())
	var col := scroll_column(side_body(500), 12)
	var uyir := _card(col, "உயிர்  Uyir")
	_group(uyir, "உடல்  Body", [["Strength", b.strength, "horns"], ["Speed", b.speed, "speed"], ["Stamina", b.stamina, "heart"], ["Agility", b.agility, "dodge"]])
	_group(uyir, "இயல்பு  Nature", [["Temper", b.iyal, "fire"], ["Potential", b.pot, "star"]])
	uyir.add_child(RevampUI.label("%s · %s" % [RevampUI.t(b.temperament), RevampUI.t(b.personality)], 17, "muted"))
	_group(uyir, "அறிவு  Mind", [["Intelligence", b.arivu, "brain"], ["Trainability", b.train, "train"]])
	_group(uyir, "உறவு  Bond", [["Bond", b.uravu, "bond"], ["Mood", b.mood, "sun"]])
	var up := _card(col, "Upbringing")
	up.add_child(RevampUI.label("His nature never changes. Upbringing guides it. A calf learns most.", 17, "muted"))
	for st in Animal.STAGES:
		if Animal.STAGES.find(st) > Animal.STAGES.find(b.stage):
			break
		var sum := 0.0
		for k in Animal.ATTRS:
			sum += float(b.up[st].get(k, 0.0))
		up.add_child(RevampUI.stat_bar(Animal.STAGE_NAMES[st], int(round(sum / Animal.ATTRS.size() * 100.0)), "scroll", "text", 100, "%d%%" % int(round(sum / Animal.ATTRS.size() * 100.0))))
	var known := Animal.abilities(b)
	up.add_child(RevampUI.label(RevampUI.t("Learned: %s") % ", ".join(known.map(func(x: String) -> String: return RevampUI.t(x))) if not known.is_empty() else RevampUI.t("No learned ability yet."), 18))
	var life := _card(col, "Career")
	life.add_child(RevampUI.line(RevampUI.t("Arena escapes %d · Times held %d") % [BullData.escapes(b), b.wins], 18))
	life.add_child(RevampUI.line(RevampUI.t("Level %d · Stars %d · In a row %d") % [1 + int(int(b.bull_xp) / float(BullData.XP_PER_LEVEL)), b.stars, int(b.get("streak", 0))], 18))
	if Registry.registered(b):
		life.add_child(RevampUI.icon_line("scroll", "Registered. The result comes after your next bout.", 18))
	if b.titles.is_empty():
		life.add_child(RevampUI.label("No title yet.", 17, "muted"))
	for x in b.titles:
		life.add_child(RevampUI.icon_line("trophy", x, 19, "text", true, "gold"))
	life.add_child(RevampUI.icon_line("coin", RevampUI.t("Market value %s") % RevampUI.comma(g.price(b)), 19, "text", true, "gold"))
	var mem := _card(col, "Memories")
	if b.memories.is_empty():
		mem.add_child(RevampUI.label("The story starts in the Tholuvam.", 17, "muted"))
	for x in b.memories:
		mem.add_child(RevampUI.label("%s · %s" % [RevampUI.t("Day %d") % int(x[0]), RevampUI.t(x[1])], 17))
	var gv := _card(col, "Ornaments")
	var any := false
	for x in Career.GEAR:
		if x["for"] != "bull" or not Career.owned(x.id):
			continue
		any = true
		var on := Career.worn(x.id)
		var gb := RevampUI.button("%s · %s" % [RevampUI.t(x.name), RevampUI.t("Take off" if on else "Wear")], on, 46, x.icon)
		gb.pressed.connect(func() -> void:
			Career.toggle_gear(x.id)
			refresh())
		gv.add_child(gb)
	if not any:
		var shop := RevampUI.button("Ornaments in the Sandhai", false, 46, "market")
		shop.pressed.connect(func() -> void: nav("sandai", {"tab": "gear"}))
		gv.add_child(shop)
	var h := _card(col, "Training and bouts")
	if b.history.is_empty():
		h.add_child(RevampUI.label("Nothing yet.", 17, "muted"))
	for x in b.history:
		h.add_child(RevampUI.label(str(x), 17))

func _card(col: VBoxContainer, title: String) -> VBoxContainer:
	var c := RevampUI.glass_card()
	var v := RevampUI.column(7)
	v.add_child(RevampUI.line(title, 21, "crimson", true))
	c.add_child(v)
	col.add_child(c)
	return v

func _group(v: VBoxContainer, title: String, bars: Array) -> void:
	v.add_child(RevampUI.line(title, 18, "text", true))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 6)
	for s in bars:
		grid.add_child(RevampUI.stat_bar(s[0], int(s[1]), s[2]))
	v.add_child(grid)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and stage:
		stage.turn_bull(event.relative.x * 0.01)

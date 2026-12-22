extends RevampScreen
## வாடிவாசல். Three ways in: Veeran's bout, a tournament, or the registration of a bull.
## The player chooses the arena, never the bull. What an arena still asks is shown on its card.

func _init() -> void:
	shot = "wide"

func build_screen() -> void:
	var mode: String = params.get("mode", "cup" if Tournament.running() else "veeran")
	content.add_child(RevampUI.header("வாடிவாசல்  Vaadivaasal", "களம் உன் தேர்வு. காளை உன் விதி. வெற்றி உன் திறமை.", back, purse_line()))
	content.add_child(RevampUI.segments([["வீரன்  Veeran", "veeran"], ["கோப்பை  Tournament", "cup"], ["என் காளை  My bull", "bull"]], mode, func(m: String) -> void:
		params = {"mode": m}
		refresh()))
	if mode == "bull" and gs().bulls.size() > 1:
		content.add_child(bull_tabs())
	content.add_child(RevampUI.fill())
	if mode == "cup" and Tournament.running():
		content.add_child(table_card())
		var go := primary(RevampUI.t("Play the %s") % RevampUI.t(Tournament.ROUNDS[int(Tournament.cup().round)]), 66, "horns")
		go.pressed.connect(func() -> void: _enter(int(Tournament.cup().arena)))
		content.add_child(go)
		return
	if mode == "cup" and params.get("table", false) and not Tournament.cup().is_empty():
		content.add_child(table_card())
		var all := RevampUI.button("All tournaments", true, 60, "trophy")
		all.pressed.connect(func() -> void:
			params = {"mode": "cup"}
			refresh())
		content.add_child(all)
		return
	var row := RevampUI.row(16)
	content.add_child(row)
	var focus := true
	for i in Arenas.all().size():
		var c := RevampUI.glass_card(0.95)
		var v := RevampUI.column(8)
		c.add_child(v)
		_title(v, Arenas.at(i))
		var stop := ""
		match mode:
			"veeran": stop = _veeran(v, i)
			"cup": stop = _cup(v, i)
			"bull": stop = _bull(v, i)
		var text: String = {"veeran": "Continue" if Career.running_at(i) else "Enter", "cup": "Join", "bull": "பதிவு செய்"}[mode]
		var b: Button = primary(text, 60, "horns") if stop == "" and focus else RevampUI.button(text, stop == "", 60, "horns" if stop == "" else "lock")
		focus = focus and stop != ""
		b.disabled = stop != ""
		b.pressed.connect(func() -> void: _press(mode, i))
		v.add_child(b)
		row.add_child(c)
	if mode == "bull":
		content.add_child(_receipts_line())

func _title(v: VBoxContainer, a: Dictionary) -> void:
	v.add_child(RevampUI.line(a.ta, 26, "crimson", true))
	var r := RevampUI.row(12)
	var n := RevampUI.line(a.name, 20, "text", true)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(n)
	r.add_child(RevampUI.stars(a.stars, 5, 18))
	v.add_child(r)
	var strip := RevampUI.zari_strip()
	strip.add_theme_constant_override("separation", 3)   # three cards fit the window
	v.add_child(strip)

func _needs(v: VBoxContainer, i: int, who: Dictionary = {}) -> void:
	for x in Arenas.needs(i, who):
		v.add_child(RevampUI.stat_bar(x[0], x[1], "check" if x[1] >= x[2] else "lock", "text", x[2], "%d / %d" % [x[1], x[2]]))

func _coins(v: VBoxContainer, text: String, n: int) -> void:
	var r := RevampUI.row(8)
	r.add_child(RevampUI.line(text, 18))
	r.add_child(RevampUI.coins(n, 18))
	v.add_child(r)

func _veeran(v: VBoxContainer, i: int) -> String:
	var g := gs()
	if not Arenas.is_open(i):
		_needs(v, i)
		return "closed"
	var rec := Arenas.record_at(g.career.rec, Arenas.at(i).id)
	v.add_child(RevampUI.line(RevampUI.t("Bouts %d · Won %d") % [rec.m, rec.w], 18))
	_coins(v, "Purse for a win", g.config.round_base_coins + 3 * g.config.round_hold_coins + g.config.round_win_coins + int(Arenas.at(i).purse))
	if Tournament.running():
		v.add_child(RevampUI.label("Finish your tournament first.", 17, "muted"))
		return "cup"
	return ""

func _cup(v: VBoxContainer, i: int) -> String:
	var x := Tournament.rules(i)
	v.add_child(RevampUI.label("8 catchers. 3 rounds. One lost bout ends it.", 17))
	_coins(v, "Entry", int(x.fee))
	_coins(v, "Champion", int(x.prize))
	var why := Tournament.blocked(i)
	if why != "":
		v.add_child(RevampUI.label(why, 17, "muted"))
	return why

func _bull(v: VBoxContainer, i: int) -> String:
	var b: Dictionary = gs().bull()
	if not Arenas.is_open(i, b):
		_needs(v, i, b)
		return "closed"
	var rec := Arenas.record_at(b.rec, Arenas.at(i).id)
	v.add_child(RevampUI.line(RevampUI.t("Contests %d · Escapes %d") % [rec.m, rec.w], 18))
	_coins(v, "Purse for an escape", int(gs().config.bull_purse[i]))
	var why := Registry.blocked(b, i)
	if why != "":
		v.add_child(RevampUI.label(why, 17, "muted"))
	return why

func _receipts_line() -> PanelContainer:
	var c := RevampUI.glass_card()
	var r := RevampUI.row(14)
	c.add_child(r)
	var l := RevampUI.label("Simulated on this computer. No online players. The result comes after your next bout as Veeran.", 17)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.add_child(l)
	var b := RevampUI.button(RevampUI.t("Receipts (%d)") % gs().career.regs.size(), false, 48, "scroll")
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.custom_minimum_size.x = 220
	b.pressed.connect(func() -> void: nav("receipts"))
	r.add_child(b)
	return c

func _press(mode: String, i: int) -> void:
	match mode:
		"veeran": _enter(i)
		"cup":
			var r := Tournament.join(i)
			if r.ok:
				refresh()
			else:
				toast(r.message, false)
		"bull":
			var r := Registry.register(int(gs().selected), i)
			if r.ok:
				RevampUI.sound("confirm")
				nav("receipts")
			else:
				toast(r.message, false)

func _enter(i: int) -> void:
	var r := Career.enter(i)
	if r.ok:
		nav("gameplay")
	else:
		toast(r.message, false)

## The table of the running or last tournament.
static func table_card() -> PanelContainer:
	var c := Tournament.cup()
	var p := RevampUI.dark_panel(0.88)
	var v := RevampUI.column(8)
	p.add_child(v)
	v.add_child(RevampUI.line("%s · %s" % [RevampUI.t(Arenas.at(int(c.arena)).name), RevampUI.t("Tournament")], 24, "gold", true))
	var r := RevampUI.row(26)
	v.add_child(r)
	if c.status == "running":
		for pair in Tournament.pairs():
			var mine: bool = Tournament.ME in pair
			var col := RevampUI.column(2)
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for n in pair:
				col.add_child(RevampUI.line(Tournament.shown(n), 21, "gold" if n == Tournament.ME else "on_accent", mine))
			r.add_child(col)
		v.add_child(RevampUI.label("Hold your bull and you go on. The other catchers are simulated on this computer.", 16, "on_accent"))
	else:
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 34)
		for x in Tournament.standings():
			grid.add_child(RevampUI.line("%s   %s" % [x[0], Tournament.shown(x[1])], 19, "gold" if x[1] == Tournament.ME else "on_accent", x[1] == Tournament.ME))
		r.add_child(grid)
	return p

extends RevampScreen
## The report after every bout, won or lost. Now the bull is known.

func _init() -> void:
	shot = "win"

func build_screen() -> void:
	var rw: Dictionary = gs().last_reward
	var res: Dictionary = rw.contract
	var foe: Dictionary = rw.foe
	var won: bool = res.winner == "veeran"
	shot = "win" if won else "loss"
	shown_bull = foe
	var top := RevampUI.row(18)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(RevampUI.gold_title(_title(rw, won), 50))
	if won:
		top.add_child(RevampUI.stars(rw.get("stars", 0), 3, 38))
	content.add_child(top)
	content.add_child(RevampUI.fill())
	var row := RevampUI.row(14)
	content.add_child(row)
	row.add_child(_bull_card(rw, foe))
	row.add_child(_match_card(rw, res))
	row.add_child(_progress_card(rw))
	var btns := RevampUI.row(14)
	content.add_child(btns)
	_buttons(btns, rw)

func _title(rw: Dictionary, won: bool) -> String:
	if rw.get("cup", false) and int(Tournament.cup().get("place", 0)) == 1:
		return "வாகை!  CHAMPION!"
	return "வாகை!  VAAGAI!" if won else "The bull is free"

func _panel(title: String) -> Array:
	var p := RevampUI.dark_panel(0.88)
	var v := RevampUI.column(5)
	v.add_child(RevampUI.line(title, 18, "gold", true))
	p.add_child(v)
	return [p, v]

func _pair(v: VBoxContainer, k: String, x: String) -> void:
	var r := RevampUI.row(10)
	var l := RevampUI.line(k, 17, "on_accent")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(l)
	r.add_child(RevampUI.line(x, 17, "on_accent", true))
	v.add_child(r)

func _bull_card(rw: Dictionary, foe: Dictionary) -> PanelContainer:
	var c := _panel("The bull you faced")
	var v: VBoxContainer = c[1]
	var r := RevampUI.row(10)
	var n := RevampUI.line(foe.name, 28, "on_accent", true)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(n)
	r.add_child(RevampUI.stars(Opponents.difficulty(foe), 5, 17))
	v.add_child(r)
	v.add_child(RevampUI.label(" · ".join([foe.breed, foe.temperament, foe.personality].map(func(x: String) -> String: return RevampUI.t(x))), 17, "on_accent"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	for s in [["Strength", "strength"], ["Speed", "speed"], ["Stamina", "stamina"], ["Agility", "agility"], ["Intelligence", "arivu"], ["Temper", "iyal"]]:
		grid.add_child(RevampUI.stat_bar(s[0], int(foe[s[1]]), "", "on_accent"))
	v.add_child(grid)
	v.add_child(RevampUI.label(RevampUI.t("Defence: %s") % ", ".join(Opponents.traits(foe).map(func(x: String) -> String: return RevampUI.t(x))), 17, "on_accent"))
	var met: Dictionary = rw.met
	var old := [int(foe.bull_victories) - int(rw.contract.winner == "bull"), int(foe.wins) - int(rw.contract.winner == "veeran")]
	v.add_child(RevampUI.label(RevampUI.t("Record before today: %d escapes, held %d times") % old, 17, "on_accent"))
	if int(met.n) > 1:
		v.add_child(RevampUI.label(RevampUI.t("An old rival. Meeting %d. You held him %d times.") % [met.n, met.held], 17, "gold", true))
	return c[0]

func _match_card(rw: Dictionary, res: Dictionary) -> PanelContainer:
	var c := _panel("The bout")
	var v: VBoxContainer = c[1]
	v.add_child(RevampUI.label(MatchContract.shown(res, "reason"), 18, "on_accent", true))
	_pair(v, "Arena", RevampUI.t(Arenas.at(rw.arena).name))
	for x in [["Grip time", "grip_seconds"], ["Distance", "grip_metres"], ["Jumps survived", "jumps_survived"], ["Failed counters", "failed_counters"]]:
		_pair(v, x[0], MatchContract.shown(res, x[1]))
	return c[0]

func _progress_card(rw: Dictionary) -> PanelContainer:
	var g := gs()
	var c := _panel("Progress")
	var v: VBoxContainer = c[1]
	v.add_child(RevampUI.icon_line("coin", "+" + RevampUI.comma(int(rw.coins) + int(rw.favour)), 25, "on_accent", true, "gold"))
	_pair(v, "Career", RevampUI.t("%d bouts · %d won") % [g.rounds, g.wins])
	_pair(v, "Level", "%d  (+%d XP)" % [rw.level, rw.xp])
	if rw.level_up:
		v.add_child(RevampUI.icon_line("star", RevampUI.t("LEVEL %d") % rw.level, 19, "gold", true))
	for x in rw.opened:
		v.add_child(RevampUI.icon_line("check", RevampUI.t("%s is open to you") % RevampUI.t(x), 19, "gold", true))
	if rw.get("cup", false):
		var cup := Tournament.cup()
		if cup.status == "running":
			v.add_child(RevampUI.icon_line("trophy", RevampUI.t("You reach the %s") % RevampUI.t(Tournament.ROUNDS[int(cup.round)]), 19, "gold", true))
		else:
			v.add_child(RevampUI.icon_line("trophy", RevampUI.t("Tournament place %s") % {1: "1", 2: "2", 3: "3–4", 5: "5–8"}[int(cup.place)], 19, "gold", true))
			_pair(v, "Prize", RevampUI.comma(int(cup.prize)))
	for x in rw.get("regs", []):
		_pair(v, "%s  %s" % [x.no, x.bull], "%s  +%d" % [RevampUI.t("Escaped" if x.result.winner == "bull" else "Held"), int(x.result.coins)])
	var i := int(rw.arena) + 1
	if not rw.get("cup", false) and i < Arenas.all().size() and not Arenas.is_open(i):
		v.add_child(RevampUI.line(RevampUI.t("Way to %s") % RevampUI.t(Arenas.at(i).name), 17, "gold"))
		for x in Arenas.needs(i):
			_pair(v, x[0], "%d / %d" % [x[1], x[2]])
	var won_badges: Array = rw.get("achievements_unlocked", [])
	if won_badges.size() > 3:
		_pair(v, "More badges in your profile", "+%d" % (won_badges.size() - 3))
	for x in won_badges.slice(0, 3):
		v.add_child(RevampUI.icon_line("trophy", str(x.get("title", "")), 18, "gold", true))
	return c[0]

func _buttons(btns: HBoxContainer, rw: Dictionary) -> void:
	var cup_on: bool = Tournament.running()
	var again := primary("Next round" if cup_on else "Next bull", 66, "horns")
	again.pressed.connect(func() -> void:
		if Career.enter(int(rw.arena)).ok:
			nav("gameplay", {"_replace": true}))
	btns.add_child(again)
	var other := RevampUI.button("Arenas", false, 66, "trophy")
	other.pressed.connect(func() -> void: nav("arena_select", {"_replace": true}))
	btns.add_child(other)
	if rw.get("cup", false):
		var table := RevampUI.button("Table", false, 66, "scroll")
		table.pressed.connect(func() -> void: nav("arena_select", {"mode": "cup", "table": true, "_replace": true}))
		btns.add_child(table)
	if not rw.get("regs", []).is_empty():
		var slips := RevampUI.button("Receipts", false, 66, "scroll")
		slips.pressed.connect(func() -> void: nav("receipts", {"_replace": true}))
		btns.add_child(slips)
	var home := RevampUI.button("Home", false, 66, "home")
	home.pressed.connect(func() -> void: nav("home"))
	btns.add_child(home)

extends RevampScreen
## வாடிவாசல்: the player chooses the arena, never the bull. What an arena still asks is shown on its card.

func _init() -> void:
	shot = "wide"

func build_screen() -> void:
	content.add_child(RevampUI.header("வாடிவாசல்  Vaadivaasal", "களம் உன் தேர்வு. காளை உன் விதி. வெற்றி உன் திறமை.", back, purse_line()))
	content.add_child(RevampUI.fill())
	var row := RevampUI.row(16)
	content.add_child(row)
	var best := 0
	for i in Arenas.all().size():
		if Arenas.is_open(i):
			best = i
	for i in Arenas.all().size():
		row.add_child(_card(i, i == best))

func _card(i: int, focus: bool) -> PanelContainer:
	var g := gs()
	var a := Arenas.at(i)
	var open := Arenas.is_open(i)
	var c := RevampUI.glass_card(0.95 if open else 0.86)
	var v := RevampUI.column(8)
	c.add_child(v)
	v.add_child(RevampUI.line(a.ta, 28, "crimson", true))
	var r1 := RevampUI.row(12)
	var n := RevampUI.line(a.name, 20, "text", true)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r1.add_child(n)
	r1.add_child(RevampUI.stars(a.stars, 5, 18))
	v.add_child(r1)
	v.add_child(RevampUI.zari_strip())
	if open:
		var rec := Arenas.record_at(g.career.rec, a.id)
		v.add_child(RevampUI.line(RevampUI.t("Bouts %d · Won %d") % [rec.m, rec.w], 18))
		var purse_row := RevampUI.row(8)
		purse_row.add_child(RevampUI.line("Purse for a win", 18))
		purse_row.add_child(RevampUI.coins(g.config.round_base_coins + 3 * g.config.round_hold_coins + g.config.round_win_coins + int(a.purse), 18))
		v.add_child(purse_row)
	else:
		for x in Arenas.needs(i):
			v.add_child(RevampUI.stat_bar(x[0], x[1], "check" if x[1] >= x[2] else "lock", "text", x[2], "%d / %d" % [x[1], x[2]]))
	var text := "Continue" if Career.running_at(i) else "Enter"
	var go: Button = primary(text, 60, "horns") if open and focus else RevampUI.button(text if open else "Not open yet", open, 60, "horns" if open else "lock")
	go.disabled = not open
	go.pressed.connect(func() -> void:
		var r := Career.enter(i)
		if r.ok:
			nav("gameplay")
		else:
			toast(r.message, false))
	v.add_child(go)
	return c

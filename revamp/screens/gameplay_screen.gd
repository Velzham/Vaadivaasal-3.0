extends RevampScreen
## Before the gate opens: who faces whom, what is at stake and the controls for this mode.

func _init() -> void:
	shot = "wide"

func build_screen() -> void:
	Career.prepare_bout()
	var r := Career.run()
	var a := Career.arena(r.arena)
	var owner_mode: bool = r.mode == "owner"
	var b: Dictionary = gs().match_bull
	shown_bull = b
	content.add_child(RevampUI.header(a.name, RevampUI.t("Bout %d of %d") % [r.bout, a.bouts], back, RevampUI.coins(a.reward, 24)))
	content.add_child(RevampUI.fill())
	var row := RevampUI.row(16)
	content.add_child(row)
	var bull_card := RevampUI.glass_card()
	var bv := RevampUI.column(8)
	bv.add_child(RevampUI.line("Your bull" if owner_mode else "The bull", 18, "muted"))
	bv.add_child(RevampUI.line(b.name, 30, "crimson", true))
	bv.add_child(RevampUI.chip(b.temperament, "crimson"))
	bv.add_child(RevampUI.bull_stats(b))
	bull_card.add_child(bv)
	row.add_child(bull_card)
	var man := RevampUI.glass_card()
	var mv := RevampUI.column(8)
	mv.add_child(RevampUI.line("The catcher" if owner_mode else "You", 18, "muted"))
	mv.add_child(RevampUI.line(Career.rival_name() if owner_mode else str(gs().profile.get("name", "Veeran")), 30, "crimson", true))
	if owner_mode:
		mv.add_child(RevampUI.stat_bar("Skill", int(round(Career.rival_skill() * 100)), "grip"))
	else:
		for s in [["Grip", "grip", "grip"], ["Speed", "speed", "speed"], ["Courage", "courage", "fire"], ["Timing", "timing", "time"]]:
			mv.add_child(RevampUI.stat_bar(s[0], Career.skill(s[1]), s[2]))
	man.add_child(mv)
	row.add_child(man)
	var how := RevampUI.glass_card()
	var hv := RevampUI.column(8)
	hv.add_child(RevampUI.line("Your controls", 18, "muted"))
	for k in RevampGameplayRows.rows(owner_mode):
		var kr := RevampUI.row(10)
		kr.add_child(RevampUI.chip(k[0], "card_alt"))
		var l := RevampUI.label(k[1], 18)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kr.add_child(l)
		hv.add_child(kr)
	how.add_child(hv)
	row.add_child(how)
	var go := primary("Open the Gate", 76, "horns")
	go.pressed.connect(func() -> void: launch_arena.emit("bout"))
	content.add_child(go)

extends RevampScreen
## Before the gate opens. The bull stays unknown: no name, value, temper or record.

func _init() -> void:
	shot = "man"

func build_screen() -> void:
	Career.prepare_bout()
	var a := Arenas.at(Career.run().arena)
	content.add_child(RevampUI.header("%s  %s" % [a.ta, a.name], "One Veeran. One bull. You will know him when it is over.", back))
	content.add_child(RevampUI.fill())
	var row := RevampUI.row(16)
	content.add_child(row)
	var man := RevampUI.glass_card()
	var mv := RevampUI.column(8)
	mv.add_child(RevampUI.line(str(gs().profile.get("name", "Veeran")), 28, "crimson", true))
	for s in [["Grip", "grip", "grip"], ["Speed", "speed", "speed"], ["Courage", "courage", "fire"], ["Timing", "timing", "time"]]:
		mv.add_child(RevampUI.stat_bar(s[0], Career.skill(s[1]), s[2]))
	man.add_child(mv)
	row.add_child(man)
	var how := RevampUI.glass_card()
	var hv := RevampUI.column(8)
	hv.add_child(RevampUI.line("Your controls", 18, "muted"))
	for k in RevampGameplayRows.rows(false):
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

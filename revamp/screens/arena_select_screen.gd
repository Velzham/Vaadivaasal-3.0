extends RevampScreen
## Tournament ladder. Win every bout of one run to be champion and open the next arena.

func _init() -> void:
	shot = "wide"

func build_screen() -> void:
	var mode: String = params.get("mode", str(Career.run().get("mode", "catcher")))
	content.add_child(RevampUI.header("Choose Your Arena", "Win every bout in a row to take the title.", back, purse_line()))
	var sw := RevampUI.glass_card()
	var sv := RevampUI.column(6)
	sv.add_child(RevampUI.segments([["Catch the Bull", "catcher"], ["Send My Bull", "owner"]], mode, func(m: String) -> void:
		params["mode"] = m
		refresh()))
	sv.add_child(RevampUI.label("You face the bull at the gate. Hold the hump through its moves." if mode == "catcher"
		else RevampUI.t("%s faces a catcher. Call the shakes and break for the exit.") % gs().bull().name, 19))
	sw.add_child(sv)
	content.add_child(sw)
	content.add_child(RevampUI.fill())
	var row := RevampUI.row(14)
	content.add_child(row)
	var focus_done := false
	for i in Career.LADDER.size():
		var a: Dictionary = Career.LADDER[i]
		var open := Career.unlocked(i)
		var running := Career.running_at(i, mode)
		var c := RevampUI.glass_card(0.94 if open else 0.8)
		var v := RevampUI.column(7)
		var name_l := RevampUI.label(a.name, 24, "crimson", true)
		name_l.custom_minimum_size.y = 34
		v.add_child(name_l)
		v.add_child(RevampUI.stars(a.stars, 5, 20))
		v.add_child(RevampUI.icon_line("horns", RevampUI.t("%d bouts") % a.bouts, 18))
		var fee := RevampUI.row(8)
		fee.add_child(RevampUI.line("Entry", 18))
		fee.add_child(RevampUI.line("Free", 18, "text", true) if a.fee == 0 else RevampUI.coins(a.fee, 18))
		v.add_child(fee)
		var prize := RevampUI.row(8)
		prize.add_child(RevampUI.line("Prize", 18))
		prize.add_child(RevampUI.coins(a.reward, 18))
		v.add_child(prize)
		if a.id in gs().career.champions:
			v.add_child(RevampUI.chip("Champion", "gold", "trophy"))
		var why := Career.blocked(i, mode)
		if why != "":
			v.add_child(RevampUI.label(why, 17, "muted"))
		var text: String = RevampUI.t("Bout %d of %d") % [Career.run().get("bout", 1), a.bouts] if running else "Enter"
		var go: Button = primary(text, 56, "play" if open else "lock") if why == "" and not focus_done else RevampUI.button(text, why == "", 56, "play" if open else "lock")
		if why == "":
			focus_done = true
		go.disabled = why != ""
		go.pressed.connect(func() -> void:
			var r := Career.enter(i, mode)
			if r.ok:
				nav("gameplay")
			else:
				toast(r.message, false))
		v.add_child(go)
		c.add_child(v)
		row.add_child(c)

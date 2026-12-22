extends RevampScreen
## Registration receipts, newest first. The owner only waits: no release, no spectating, no countdown.

func _init() -> void:
	shot = "bull"

func build_screen() -> void:
	content.add_child(RevampUI.header("பதிவு  Receipts", "Simulated on this computer. No online players.", back))
	var col := scroll_column(side_body(660), 10)
	if gs().career.regs.is_empty():
		var none := RevampUI.glass_card()
		none.add_child(RevampUI.label("No bull is registered yet.", 20))
		col.add_child(none)
	for r in gs().career.regs:
		var c := RevampUI.glass_card()
		var v := RevampUI.column(5)
		c.add_child(v)
		var top := RevampUI.row(12)
		var n := RevampUI.line("%s   %s" % [r.no, r.bull], 23, "crimson", true)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(n)
		var done: bool = r.status == "finished"
		top.add_child(RevampUI.chip(("Escaped" if r.result.winner == "bull" else "Held") if done else "Registered", "warm" if done else "card_alt", "check"))
		v.add_child(top)
		v.add_child(RevampUI.label("%s · %s · %s · %s" % [RevampUI.t(r.breed), RevampUI.t("Owner %s") % r.owner, RevampUI.t(Arenas.at(int(r.arena)).name), RevampUI.t("Day %d") % int(r.day)], 17))
		if done:
			v.add_child(RevampUI.label("%s %s" % [RevampUI.t("Catcher %s.") % r.result.catcher, MatchContract.shown(r.result, "reason")], 17, "text", true))
			v.add_child(RevampUI.label(RevampUI.t("Grip %s · %s · Jumps %s · Failed counters %s") % [MatchContract.shown(r.result, "grip_seconds"), MatchContract.shown(r.result, "grip_metres"), MatchContract.shown(r.result, "jumps_survived"), MatchContract.shown(r.result, "failed_counters")], 17))
			v.add_child(RevampUI.coins(int(r.result.coins), 19, "+"))
		else:
			v.add_child(RevampUI.label("The result comes after your next finished bout as Veeran. Later training does not change this entry.", 17, "muted"))
		col.add_child(c)

extends RevampScreen
## Result of the last bout, straight from GameState.last_reward.

func _init() -> void:
	shot = "win"

func build_screen() -> void:
	var rw: Dictionary = gs().last_reward
	var won: bool = rw.get("won", false)
	var owner_mode: bool = rw.get("mode", "catcher") == "owner"
	shot = "win" if won else "loss"
	shown_bull = gs().match_bull
	var a := Career.arena(rw.get("arena", 0))
	var title := ("CHAMPION!" if rw.get("champion", false) else ("ESCAPED!" if owner_mode else "VAAGAI!")) if won else ("Caught" if owner_mode else "The Bull Escaped")
	content.add_child(RevampUI.gold_title(title, 64))
	var st := RevampUI.stars(rw.get("stars", 0), 3, 46)
	st.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(st)
	content.add_child(RevampUI.fill())
	var p := RevampUI.dark_panel()
	var v := RevampUI.column(10)
	v.add_child(RevampUI.label(str(rw.get("reason", "")), 21, "on_accent"))
	var row := RevampUI.row(30)
	var secs := int(rw.get("duration", 0.0))
	for pair in [["Arena", RevampUI.t(a.name)], ["Bout", "%d / %d" % [rw.get("bout", 1), rw.get("bouts", 1)]], ["Time", "%02d:%02d" % [secs / 60, secs % 60]], ["Best hold", "%.1fs" % float(rw.get("best_hold_secs", 0.0))]]:
		var c := RevampUI.column(0)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_child(RevampUI.line(pair[0], 17, "gold"))
		c.add_child(RevampUI.line(pair[1], 24, "on_accent", true))
		row.add_child(c)
	v.add_child(row)
	v.add_child(RevampUI.zari_strip())
	var gain := RevampUI.row(30)
	gain.add_child(RevampUI.icon_line("coin", "+" + RevampUI.comma(int(rw.get("coins", 0))), 26, "on_accent", true, "gold"))
	gain.add_child(RevampUI.icon_line("star", "+%d XP" % int(rw.get("xp", 0)), 26, "on_accent", true, "gold"))
	if int(rw.get("favour", 0)) > 0:
		gain.add_child(RevampUI.line(RevampUI.t("Crowd favour +%d") % rw.favour, 20, "on_accent"))
	if rw.has("prize"):
		gain.add_child(RevampUI.chip(RevampUI.t("Title prize +%s") % RevampUI.comma(rw.prize), "accent", "trophy"))
	if rw.get("level_up", false):
		gain.add_child(RevampUI.chip(RevampUI.t("LEVEL %d") % rw.level, "warm", "star"))
	v.add_child(gain)
	for x in rw.get("achievements_unlocked", []):
		v.add_child(RevampUI.icon_line("trophy", str(x.get("title", "")), 20, "gold", true))
	p.add_child(v)
	content.add_child(p)
	var btns := RevampUI.row(14)
	content.add_child(btns)
	if not Career.run().is_empty():
		var next := primary(RevampUI.t("Next Bout %d of %d") % [Career.run().bout, Career.arena(Career.run().arena).bouts], 70, "next")
		next.pressed.connect(func() -> void: nav("gameplay", {"_replace": true}))
		btns.add_child(next)
	else:
		var again := primary("Arenas" if won else "Try Again", 70, "horns")
		again.pressed.connect(func() -> void: nav("arena_select", {"_replace": true, "mode": rw.get("mode", "catcher")}))
		btns.add_child(again)
	var shop := RevampUI.button("Sandai Market", false, 70, "market")
	shop.pressed.connect(func() -> void: nav("sandai", {"_replace": true}))
	btns.add_child(shop)
	var home := RevampUI.button("Home", false, 70, "home")
	home.pressed.connect(func() -> void: nav("home"))
	btns.add_child(home)

extends RevampScreen
## The player: skills, career record, champion badges and achievements.

func _init() -> void:
	shot = "man"

func build_screen() -> void:
	var g := gs()
	content.add_child(RevampUI.header(str(g.profile.get("name", "Veeran")), RevampUI.t("%s · Day %d") % [g.profile.get("village", "Alanganallur"), g.day], back,
		RevampUI.chip(RevampUI.t("LEVEL %d") % g.level(), "warm", "star")))
	var col := scroll_column(side_body(640, true), 12)
	var two := RevampUI.row(12)
	col.add_child(two)
	var c1 := RevampUI.glass_card()
	var v := RevampUI.column(8)
	v.add_child(RevampUI.line("Skills", 21, "crimson", true))
	for s in [["Grip", "grip", "grip"], ["Speed", "speed", "speed"], ["Courage", "courage", "fire"], ["Timing", "timing", "time"]]:
		v.add_child(RevampUI.stat_bar(s[0], Career.skill(s[1]), s[2]))
	c1.add_child(v)
	two.add_child(c1)
	var c2 := RevampUI.glass_card()
	var r := RevampUI.column(5)
	r.add_child(RevampUI.line("Career", 21, "crimson", true))
	for p in [["Bouts", g.rounds], ["Bouts won", g.wins], ["Stars", g.career.stars], ["Best streak", g.career.best_streak], ["Bulls owned", g.bulls.size()], ["Best hold", "%.1fs" % float(g.stats.get("best_hold_secs", 0.0))]]:
		var line := RevampUI.row(8)
		var k := RevampUI.line(p[0], 18)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(k)
		line.add_child(RevampUI.line(str(p[1]), 18, "text", true))
		r.add_child(line)
	c2.add_child(r)
	two.add_child(c2)
	var c3 := RevampUI.glass_card()
	var bv := RevampUI.column(5)
	bv.add_child(RevampUI.line("Last bouts", 21, "crimson", true))
	if g.career_history.is_empty():
		bv.add_child(RevampUI.label("No bout yet.", 17, "muted"))
	for x in g.career_history.slice(0, 8):
		bv.add_child(RevampUI.line("%s · %s · %s · %s" % [RevampUI.t("Day %d") % int(x.day), RevampUI.t(str(x.event_name)), x.bull_name, RevampUI.t("Held" if x.won else "Escaped")], 17))
	c3.add_child(bv)
	col.add_child(c3)
	var c4 := RevampUI.glass_card()
	var av := RevampUI.column(8)
	av.add_child(RevampUI.line(RevampUI.t("Badges %d") % g.achievements_unlocked.size(), 21, "crimson", true))
	for d in g.achievement_defs:
		var have: int = mini(g.get_stat_value(d.stat_key), d.target_value)
		var done: bool = g.achievements_unlocked.has(d.id)
		if not done and d.id in g.config.retired_badges:
			continue
		av.add_child(RevampUI.stat_bar(d.title, have, "star" if done else "lock", "text", d.target_value, "Done" if done else "%d / %d" % [have, d.target_value]))
	c4.add_child(av)
	col.add_child(c4)

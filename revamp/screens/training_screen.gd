extends RevampScreen
## Four real drills in the arena. Each spends one energy and raises the stats it names.

func _init() -> void:
	shot = "train"

func build_screen() -> void:
	var g := gs()
	var energy := RevampUI.icon_line("heart", RevampUI.t("Energy %d / %d") % [g.train_points, g.config.daily_train_points], 22, "text", true, "accent")
	content.add_child(RevampUI.header("Train", RevampUI.t("Work with %s. Good form gives a bigger gain.") % g.bull().name, back, energy))
	var out: Dictionary = g.last_train_feedback
	if out.has("drill"):
		content.add_child(_result(out))
		g.last_train_feedback = {}
	content.add_child(RevampUI.fill())
	var row := RevampUI.row(14)
	content.add_child(row)
	var first := true
	for d in Career.DRILLS:
		var c := RevampUI.glass_card()
		var v := RevampUI.column(7)
		v.add_child(RevampUI.icon_line(d.icon, d.name, 23, "crimson", true))
		v.add_child(RevampUI.line(d.raises, 17, "text", true))
		var desc := RevampUI.label(d.desc, 17)
		desc.custom_minimum_size.y = 72
		v.add_child(desc)
		var best := float(g.career.best.get(d.id, 0.0))
		var shown := "–" if best <= 0.0 else ("%.1f%s" % [best, d.unit] if d.unit != "" else "%d / %d" % [int(best), int(d.goal)])
		v.add_child(RevampUI.line(RevampUI.t("Best %s") % shown, 17, "muted"))
		var why := Career.drill_blocked(d.id)
		var go: Button = primary("Start", 56, "play") if first else RevampUI.button("Start", true, 56, "play")
		first = false
		go.disabled = why != ""
		go.pressed.connect(func() -> void:
			Career.begin_drill(d.id)
			launch_arena.emit(d.id))
		v.add_child(go)
		c.add_child(v)
		row.add_child(c)
	var why_any := Career.drill_blocked("care")
	if why_any == "":
		why_any = Career.drill_blocked("sprint")
	if why_any != "":
		var note := RevampUI.glass_card()
		var nr := RevampUI.row(14)
		var l := RevampUI.label(why_any, 20, "crimson", true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nr.add_child(l)
		if int(g.train_points) <= 0:
			var rest := primary("Rest until Tomorrow", 52, "sun")
			rest.size_flags_horizontal = Control.SIZE_SHRINK_END
			rest.pressed.connect(func() -> void:
				g.next_day()
				refresh())
			nr.add_child(rest)
		note.add_child(nr)
		content.add_child(note)

func _result(out: Dictionary) -> PanelContainer:
	var d := Career.drill(out.drill)
	var p := RevampUI.dark_panel()
	var r := RevampUI.row(26)
	r.add_child(RevampUI.icon_line(d.icon, "%s  %d%%" % [RevampUI.t(d.name), int(round(out.score * 100))], 26, "gold", true))
	for x in out.gains:
		r.add_child(RevampUI.line("%s  %d → %d" % [RevampUI.t(x[0]), x[1], x[2]], 20, "on_accent"))
	if out.gains.is_empty():
		r.add_child(RevampUI.line("No gain this time. Stay with the drill longer.", 20, "on_accent"))
	r.add_child(RevampUI.line("+%d XP" % out.xp, 20, "gold", true))
	if out.record:
		r.add_child(RevampUI.chip("New best", "accent", "star"))
	if out.level_up:
		r.add_child(RevampUI.chip(RevampUI.t("LEVEL %d") % out.level, "warm", "trophy"))
	p.add_child(r)
	return p

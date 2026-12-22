extends RevampScreen
## பயிற்சிக்களம்: real lessons with a score. The same lesson teaches less on the same day.

func _init() -> void:
	shot = "train"

func build_screen() -> void:
	var g := gs()
	content.add_child(RevampUI.header("பயிற்சிக்களம்  Training ground", RevampUI.t("Work with %s. A good score teaches more.") % g.bull().name, back,
		RevampUI.chip(Animal.STAGE_NAMES[g.bull().stage], "card_alt")))
	var out: Dictionary = g.last_train_feedback
	if out.has("passed"):
		content.add_child(_result(out))
		g.last_train_feedback = {}
	elif g.bulls.size() > 1:
		content.add_child(bull_tabs())
	var who: String = params.get("who", "bull")
	content.add_child(RevampUI.segments([["காளை  His lessons", "bull"], ["வீரன்  Your lessons", "man"]], who, func(x: String) -> void:
		params = {"who": x}
		refresh()))
	content.add_child(RevampUI.fill())
	var row := RevampUI.row(12)
	content.add_child(row)
	var first := true
	var why := ""
	for d in g.config.lessons:
		if d.who != who:
			continue
		var c := RevampUI.glass_card()
		var v := RevampUI.column(6)
		v.add_child(RevampUI.icon_line(d.icon, d.name, 20, "crimson", true))
		var raises := RevampUI.label(d.raises, 16, "text", true)
		raises.custom_minimum_size.y = 44
		v.add_child(raises)
		var desc := RevampUI.label(d.desc, 16)
		desc.custom_minimum_size.y = 88
		v.add_child(desc)
		var best := float(g.career.best.get(d.id, 0.0))
		var shown := "–" if best <= 0.0 else ("%.1f%s" % [best, d.unit] if d.unit != "" else "%d / %d" % [int(best), int(d.goal)])
		v.add_child(RevampUI.line(RevampUI.t("Best %s") % shown, 16, "muted"))
		v.add_child(RevampUI.line(["New today", "Teaches less today", "Little left today"][mini(Career.times_today(d.id), 2)], 16, "muted"))
		var stop := Career.drill_blocked(d.id)
		if stop != "":
			why = stop
		var go: Button = primary("Start", 54, "play") if first and stop == "" else RevampUI.button("Start", true, 54, "play")
		first = first and stop != ""
		go.disabled = stop != ""
		go.pressed.connect(func() -> void:
			if d.get("stage", false):   # runs on the menu stage, not in the arena
				nav(d.id)
				return
			Career.begin_drill(d.id)
			launch_arena.emit(d.id))
		v.add_child(go)
		c.add_child(v)
		row.add_child(c)
	if why != "":
		var note := RevampUI.button(why, false, 52, "home")
		note.pressed.connect(func() -> void: nav("tholuvam"))
		content.add_child(note)

func _result(out: Dictionary) -> PanelContainer:
	var d := Career.drill(out.drill)
	var p := RevampUI.dark_panel()
	var r := RevampUI.row(22)
	r.add_child(RevampUI.icon_line(d.icon, "%s  %d%%" % [RevampUI.t(d.name), int(round(out.score * 100))], 24, "gold", true))
	r.add_child(RevampUI.chip("Passed" if out.passed else "Not passed", "accent" if out.passed else "ink", "check" if out.passed else "restart"))
	for x in out.gains:
		r.add_child(RevampUI.line("%s  %d → %d" % [RevampUI.t(x[0]), x[1], x[2]], 19, "on_accent"))
	if out.gains.is_empty():
		r.add_child(RevampUI.line("He practised. The change is still too small to see." if out.score > 0.15 else "Nothing learned. Stay with the lesson longer.", 19, "on_accent"))
	if out.record:
		r.add_child(RevampUI.chip("New best", "accent", "star"))
	for x in out.opened:
		r.add_child(RevampUI.chip(RevampUI.t("%s is open to you") % RevampUI.t(x), "warm", "horns"))
	p.add_child(r)
	return p

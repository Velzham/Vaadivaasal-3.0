extends RevampScreen
## Training hub (placeholder drills; skill logic is pillar 3).

func build_screen() -> void:
	var calf: Dictionary = params.get("calf", RevampData.calves(1)[0])
	content.add_child(RevampUI.header("Training", "Grass-field practice for %s and Veeran. Skills grow, personality stays." % calf.name, back))
	var col := scroll_column()
	for drill in RevampData.training_drills():
		var card := RevampUI.card()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		v.add_child(RevampUI.label(drill.name, 30, "text", true))
		v.add_child(RevampUI.label("Raises: %s · %s" % [drill.skill, drill.desc], 20, "muted"))
		var start := RevampUI.button("Start Drill (placeholder)", false, 54)
		start.disabled = true
		v.add_child(start)
		card.add_child(v)
		col.add_child(card)

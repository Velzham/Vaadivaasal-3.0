extends RevampScreen
## Training (Vi, 21 Dec 2026): the MAIN ARENA itself is the training ground
## for bull AND player — same vaadivaasal gate and barricades, morning
## session, not a separate field. Drills launch into the arena scene;
## drill-specific rules/scoring are pillar 2/3.

func _init() -> void:
	northstar = "04-training-grounds"
	use_key_art = true
	northstar_dim = 0.30

func build_screen() -> void:
	var calf: Dictionary = params.get("calf", RevampData.calves(1)[0])
	content.add_child(RevampUI.header("Training — Main Arena", "Morning session in the arena itself: same gate, same barricades. %s and Veeran train together." % calf.name, back))
	var banner := HBoxContainer.new()
	banner.add_child(RevampUI.chip("☀ MORNING SESSION", "warm"))
	banner.add_child(RevampUI.chip("🚪 VAADIVAASAL GATE", "crimson"))
	banner.add_child(RevampUI.chip("🪵 BARRICADES", "warm"))
	content.add_child(banner)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	content.add_child(grid)
	for drill in RevampData.training_drills():
		var card := RevampUI.glass_card()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		v.add_child(RevampUI.label("%s  %s" % [drill.icon, drill.name], 32, "crimson", true))
		v.add_child(RevampUI.label("Trains: %s · Raises: %s" % [drill.who, drill.skill], 20, "warm", true))
		v.add_child(RevampUI.label(drill.desc, 20, "muted"))
		v.add_child(RevampUI.label("⚡ Energy 20 · Best —", 18, "gold", true))
		var start := RevampUI.button("Start Drill in Arena  ▶", true, 56)
		start.pressed.connect(func() -> void: launch_arena.emit("training"))
		v.add_child(start)
		card.add_child(v)
		grid.add_child(card)

extends RevampScreen
## Choose Calf — ONE-TIME first-login cutscene, POV (Vi, 21 Dec 2026):
## you stand in the grass in first person, exactly TWO seeded calves run
## TOWARD you, you tap one, it comes close and joins you, journey begins.
## Returning players never see this screen. Placeholder calf art for now;
## future: small rigged calves exactly like the concept.

const Journey = preload("res://revamp/data/journey_state.gd")

var _field: Control
var _calves: Array[Dictionary] = []
var _t: float = 0.35  # approach progress 0=far, 1=arrived (starts visible)
var _chosen: Dictionary = {}
var _banner: PanelContainer
var _prompt: Label

func _init() -> void:
	northstar = "02-choose-calf-pov"

func build_screen() -> void:
	content.add_child(RevampUI.header("The Grazing Field", "First morning. You stand in the grass — two calves are running to you. Choose one.", back))
	_field = Control.new()
	_field.custom_minimum_size = Vector2(0, 360)
	_field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_field.clip_contents = true
	content.add_child(_field)
	_build_field()
	var pair := RevampData.calves(2)
	_make_calf(pair[0], -1.0)
	_make_calf(pair[1], 1.0)
	_prompt = RevampUI.label("Tap the calf your heart chooses…", 26, "crimson", true)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_prompt)
	_banner = RevampUI.glass_card()
	_banner.visible = false
	content.add_child(_banner)

func _build_field() -> void:
	# Sunrise sky (ice cyan maximum), golden sun, warm grazing field, grass POV.
	var sky := ColorRect.new()
	sky.color = Color(RevampTheme.color("ice"), 0.32)
	sky.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	sky.offset_bottom = 250
	_field.add_child(sky)
	var sun := RevampUI.label("☀", 110, "gold", true)
	sun.position = Vector2(980, 6)
	_field.add_child(sun)
	var horizon := ColorRect.new()
	horizon.color = Color(RevampTheme.color("warm"), 0.55)
	horizon.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	horizon.offset_top = -210
	_field.add_child(horizon)
	var field := ColorRect.new()
	field.color = Color(RevampTheme.color("gold"), 0.45)
	field.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	field.offset_top = -150
	_field.add_child(field)
	var grass := RevampUI.label("🌾 🌾 🌾 🌾 🌾 🌾 🌾 🌾 🌾 🌾 🌾 🌾 🌾 🌾", 44, "warm")
	grass.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	grass.offset_top = -64
	grass.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_field.add_child(grass)

func _make_calf(calf: Dictionary, side: float) -> void:
	var card := RevampUI.glass_card()
	card.custom_minimum_size = Vector2(300, 236)
	card.size = Vector2(300, 236)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var face := RevampUI.label("🐂", 84, "text")
	face.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(face)
	var name_l := RevampUI.label("%s · %s" % [calf.name, calf.temperament], 28, "crimson", true)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_l)
	var sub := RevampUI.label("%s · Stamina %d · Speed %d" % [calf.coat, calf.stamina, calf.speed], 17, "muted")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var sub2 := RevampUI.label("Strength %d · Intelligence %d · Seed %d" % [calf.strength, calf.intelligence, calf.seed], 17, "muted")
	sub2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub2)
	card.add_child(v)
	var tap := Button.new()
	tap.flat = true
	tap.focus_mode = Control.FOCUS_NONE
	tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tap.pressed.connect(func() -> void: _on_choose(calf))
	card.add_child(tap)
	_field.add_child(card)
	_calves.append({"node": card, "calf": calf, "side": side, "face": face})

func _process(delta: float) -> void:
	if _field == null or _field.size.x < 10.0:
		return
	if _chosen.is_empty():
		_t = minf(_t + delta * 0.16, 1.0)  # ~4s run toward camera
	var centre := _field.size * 0.5
	var bob := sin(Time.get_ticks_msec() * 0.006) * 6.0
	for entry in _calves:
		if not _chosen.is_empty():
			continue  # chosen/other handled by tween in _on_choose
		var node: Control = entry.node
		var side: float = entry.side
		var s := lerpf(0.42, 1.02, _t)
		node.pivot_offset = node.size * 0.5
		node.scale = Vector2(s, s)
		var target := Vector2(centre.x + side * lerpf(150.0, 310.0, _t),
			lerpf(150.0, 268.0, _t) + bob * (1.0 if side < 0.0 else -1.0))
		node.position = target - node.size * 0.5

func _on_choose(calf: Dictionary) -> void:
	if not _chosen.is_empty():
		return
	_chosen = calf
	Journey.choose_calf(calf)
	_prompt.text = "%s lifts its head, trots the last steps, and presses against your hand." % calf.name
	var centre := _field.size * 0.5
	for entry in _calves:
		var node: Control = entry.node
		node.pivot_offset = node.size * 0.5
		var tw := create_tween().set_parallel(true)
		if entry.calf.seed == calf.seed:
			# Bond moment: comes close to camera, centre frame.
			tw.tween_property(node, "position", Vector2(centre.x, 300.0) - node.size * 0.5, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(node, "scale", Vector2(1.30, 1.30), 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			# The other calf wanders back to graze.
			tw.tween_property(node, "modulate:a", 0.25, 0.9)
			tw.tween_property(node, "scale", Vector2(0.55, 0.55), 0.9)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.add_child(RevampUI.label("🤲  %s has joined you. Your journey begins." % calf.name, 30, "crimson", true))
	var begin := RevampUI.button("Begin the Journey  →", true, 64)
	begin.pressed.connect(func() -> void: nav("home", {"calf": calf, "_replace": true}))
	v.add_child(begin)
	_banner.add_child(v)
	_banner.visible = true
	_banner.modulate.a = 0.0
	create_tween().tween_property(_banner, "modulate:a", 1.0, 0.6)

extends RevampScreen
## Settings: theme switch proves palette changeable (ART_BIBLE rule).
## Dev reset replays the one-time choose-calf cutscene (testing only).

const Journey = preload("res://revamp/data/journey_state.gd")

func _init() -> void:
	northstar = "09-settings"

func build_screen() -> void:
	content.add_child(RevampUI.header("Settings", "Palette is theme tokens only — switch it live.", back))
	var card := RevampUI.glass_card()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.add_child(RevampUI.label("🎵 Music 70 · 🔊 Sound 85 · 📳 Haptics ON", 22, "text", true))
	v.add_child(RevampUI.label("✨ Quality: High · 🌐 Language: தமிழ் Tamil / English", 22, "text", true))
	v.add_child(RevampUI.label("Active palette: %s" % RevampTheme.tokens.theme_name, 28, "crimson", true))
	var swatches := HBoxContainer.new()
	swatches.add_theme_constant_override("separation", 10)
	for token in ["base", "ice", "secondary", "warm", "gold", "accent", "crimson"]:
		var cell := ColorRect.new()
		cell.custom_minimum_size = Vector2(72, 72)
		cell.color = RevampTheme.color(token)
		swatches.add_child(cell)
	v.add_child(swatches)
	var toggle := RevampUI.button("Switch Palette (Sunrise Crimson ⇄ Navy-Teal Dawn ⇄ Crimson Noir)", true, 68)
	toggle.pressed.connect(func() -> void: RevampTheme.toggle_theme())
	v.add_child(toggle)
	v.add_child(RevampUI.label("Sunrise Crimson is the working palette (Vi, 21 Dec 2026); Navy-Teal Dawn and Crimson Noir are documented alternates.", 18, "muted"))
	var reset := RevampUI.button("Dev: Reset First Run (replay Choose Calf)", false, 60)
	reset.pressed.connect(func() -> void:
		Journey.reset_for_dev()
		nav("splash", {"_replace": true}))
	v.add_child(reset)
	card.add_child(v)
	content.add_child(card)

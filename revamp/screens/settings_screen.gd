extends RevampScreen
## Settings: theme switch proves palette changeable (ART_BIBLE rule).

func build_screen() -> void:
	content.add_child(RevampUI.header("Settings", "Palette is theme tokens only — switch it live.", back))
	var card := RevampUI.card()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.add_child(RevampUI.label("Active palette: %s" % RevampTheme.tokens.theme_name, 28, "gold", true))
	var swatches := HBoxContainer.new()
	swatches.add_theme_constant_override("separation", 10)
	for token in ["base", "secondary", "text", "warm", "accent", "gold"]:
		var cell := ColorRect.new()
		cell.custom_minimum_size = Vector2(72, 72)
		cell.color = RevampTheme.color(token)
		swatches.add_child(cell)
	v.add_child(swatches)
	var toggle := RevampUI.button("Switch Palette (Navy-Teal Dawn ⇄ Crimson Noir)", true, 68)
	toggle.pressed.connect(func() -> void: RevampTheme.toggle_theme())
	v.add_child(toggle)
	v.add_child(RevampUI.label("Crimson Noir is the documented alternate theme in the Art Bible; activating it permanently is Vi's decision.", 18, "muted"))
	card.add_child(v)
	content.add_child(card)

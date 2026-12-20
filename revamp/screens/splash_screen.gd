extends RevampScreen
## Splash / Title — poster composition over key art (ART_BIBLE).

func _init() -> void:
	use_key_art = true
	key_art_dim = 0.22

func build_screen() -> void:
	var top := VBoxContainer.new()
	top.add_theme_constant_override("separation", 2)
	top.add_child(RevampUI.label("வாடிவாசல்", 92, "text", true))
	top.add_child(RevampUI.label("V A A D I V A A S A L", 58, "gold", true))
	top.add_child(RevampUI.label("JALLIKATTU · PONGAL · 3.0", 24, "warm", true))
	content.add_child(top)
	var expand := Control.new()
	expand.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(expand)
	content.add_child(RevampUI.label("My bull, trained by me, escaped everyone today.", 28, "text", true))
	content.add_child(RevampUI.zari_strip())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	content.add_child(row)
	var play := RevampUI.button("▶  Enter the Arena", true, 78)
	play.custom_minimum_size = Vector2(430, 78)
	play.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	play.pressed.connect(func() -> void: nav("home"))
	row.add_child(play)
	var choose := RevampUI.button("Choose Your Calf", false, 78)
	choose.custom_minimum_size = Vector2(360, 78)
	choose.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	choose.pressed.connect(func() -> void: nav("choose_calf"))
	row.add_child(choose)
	content.add_child(RevampUI.label("Velzham Game Studio", 17, "muted"))

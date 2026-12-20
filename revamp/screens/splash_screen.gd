extends RevampScreen
## Splash / Title — poster composition over sunrise key art (ART_BIBLE).
## Placeholder key art (Vi, 21 Dec 2026): player runs BESIDE the bull
## catching the hump, no forehead marking, normal human ears.
## Flow: first run -> grazing POV choose-calf cutscene (one time only);
## returning player -> home directly with their bull and ratings.

const Journey = preload("res://revamp/data/journey_state.gd")

func _init() -> void:
	northstar = "01-splash"
	use_key_art = true
	northstar_dim = 0.05

func build_screen() -> void:
	var first_run: bool = Journey.is_first_run()
	# Title lives in the placeholder key art itself; UI stays out of its way.
	var expand := Control.new()
	expand.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(expand)
	content.add_child(RevampUI.label("My bull, trained by me, escaped everyone today.", 28, "text", true))
	content.add_child(RevampUI.zari_strip())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	content.add_child(row)
	var play := RevampUI.button("▶  Begin — Choose Your Calf" if first_run else "▶  Enter the Arena", true, 78)
	play.custom_minimum_size = Vector2(520, 78)
	play.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	play.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if first_run:
		play.pressed.connect(func() -> void: nav("choose_calf"))
	else:
		var calf: Dictionary = Journey.chosen_calf()
		play.pressed.connect(func() -> void: nav("home", {"calf": calf, "_replace": true}))
	row.add_child(play)
	if not first_run:
		var calf2: Dictionary = Journey.chosen_calf()
		var welcome := RevampUI.label("Welcome back — %s is waiting." % str(calf2.get("name", "your bull")), 22, "text", true)
		welcome.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		welcome.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.add_child(welcome)
	content.add_child(RevampUI.label("Velzham Game Studio", 17, "muted"))

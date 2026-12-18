extends Screen
## Screen Q: How to Play.
## Complete field guide for controls, catching the hump, resisting moves, horn counters, win/loss, and bull care/training.

var active_tab: int = 0
const TABS := ["Controls", "Catching the Hump", "Resisting & Winning", "Bull Care & Career"]

func build():
	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 12)
	_ui_root.add_child(main)

	main.add_child(VVUI.header_bar(tr("HOW_TITLE"), gs, true, true))

	var tab_bar := HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 10)
	main.add_child(tab_bar)
	for i in TABS.size():
		var btn := VVUI.button(TABS[i], func():
			active_tab = i
			rebuild(), "AccentButton" if active_tab == i else "SubtleButton", Vector2(0, 46))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_bar.add_child(btn)

	var card := VVUI.panel("CardPanel")
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(card)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(scroll)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	scroll.add_child(body)

	match active_tab:
		0: _build_controls(body)
		1: _build_catching(body)
		2: _build_resistance(body)
		3: _build_care_career(body)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	main.add_child(footer)
	footer.add_child(VVUI.button("Open Interactive Warm-Up", func():
		gs.nav_context["onboarding_replay"] = true
		gs.go_to("res://screens/onboarding.tscn"), "", Vector2(280, 48)))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(sp)
	footer.add_child(VVUI.button("Enter Pre-Match Arena", func():
		gs.go_to("res://screens/pre_match.tscn"), "AccentButton", Vector2(260, 48)))

func _section(body: VBoxContainer, title_txt: String, desc_txt: String):
	var p := VVUI.panel("SubtlePanel")
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	v.add_child(VVUI.label(title_txt, 21, VVTheme.GOLD))
	v.add_child(VVUI.label(desc_txt, 18, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true))
	body.add_child(p)

func _build_controls(body: VBoxContainer):
	body.add_child(VVUI.label("macOS Keyboard & Mouse Controls", 26, VVTheme.GOLD))
	for pair in [
		["WASD / Arrow Keys", "Move Veeran relative to the broadcast tower camera. Also used to LEAN while holding the hump."],
		["SHIFT (Hold)", "Sprint rapidly across the sand. Creates loud footsteps that alert the bull quickly."],
		["C or CTRL (Hold)", "Sneak slowly and quietly. Ideal for slipping behind the bull's sight cone."],
		["E", "Outside a hold: Dodge roll with brief invulnerability. During a hold: execute HORN NOW counter!"],
		["SPACE (Hold & Tap)", "Hold near the flank/rear to leap and clench the hump. Keep holding between cues, and TAP 2× per resistance move."],
		["P  or  ESC", "Open the Pause menu (Resume, Controls, Settings, Restart, Return Home)."],
		["R", "Quick restart the current arena round."],
		["Touch Controls", "Coming later for mobile touch builds."]
	]:
		var p := VVUI.panel("SubtlePanel")
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		p.add_child(row)
		var k_lbl := VVUI.label(pair[0], 19, VVTheme.GOLD)
		k_lbl.custom_minimum_size = Vector2(230, 0)
		var d_lbl := VVUI.label(pair[1], 18, VVTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true)
		d_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(k_lbl)
		row.add_child(d_lbl)
		body.add_child(p)

func _build_catching(body: VBoxContainer):
	body.add_child(VVUI.label("Approaching & Catching the Hump", 26, VVTheme.GOLD))
	_section(body, "1. Read the Bull's Sight Cone & Awareness",
		"A faint ivory cone on the sand shows where the bull is looking; it turns red as the bull's alert rises (? suspicious, ! locked on). Sprinting makes noise and reveals your position.")
	_section(body, "2. Sneak or Dodge Around Charges",
		"When the bull paws, snorts, or roots the ground (throwing soil clods), a charge is coming. Sidestep or press E to dodge roll through the rush, then close in beside its flank.")
	_section(body, "3. Watch Veeran's Raised Arm (Ready Cue)",
		"Step beside the bull's flank or behind its hips (outside its front horns). When Veeran raises his lead arm toward the hump, you are in the catch zone. Hold SPACE (or steer sideways + SPACE during a charge) to cut in and leap onto the hump!")
	_section(body, "4. Watch Out for Blind-Spot Spins & Hind Kicks",
		"Do not linger behind the hips without grabbing — the bull can kick backward or spin around to hook you.")

func _build_resistance(body: VBoxContainer):
	body.add_child(VVUI.label("Clenching, Leaning, Tapping & Horn Counters", 26, VVTheme.GOLD))
	_section(body, "1. Keep Holding SPACE Between Moves",
		"Once Veeran wraps his arms over the hump, keep SPACE held down. Letting go releases the bull. Your Grip % meter drains slowly and drops sharply if you miss a cue.")
	_section(body, "2. Lean + Tap Twice Per Resistance Move",
		"The bull fights back with bucks, hooks, spins, body shakes, and sudden brakes. Follow the prompt: hold WASD/Arrows in the prompted LEAN direction (LEFT, RIGHT, UP, or DOWN) AND tap SPACE twice while keeping hold!")
	_section(body, "3. HORN NOW Counter (Press E)",
		"After completing 2 taps and holding an accurate lean during a resistance move, 'HORN NOW! Press E' appears briefly (0.74–0.88 s). Pressing E transfers your lead hand onto the horn and restores +22% Grip! Mistiming costs 12% Grip.")
	_section(body, "4. Victory & Defeat Conditions",
		"WIN (Vaagai!): Survive 6 resistance moves with Grip remaining.\nDEFEAT: Your Grip reaches 0% (Thrown!) or the bull runs past the open right exit before you complete the hold.")

func _build_care_career(body: VBoxContainer):
	body.add_child(VVUI.label("Uyir, Bull Care, Training & Career", 26, VVTheme.GOLD))
	_section(body, "Uyir (உயிர்) — The Four Bull Qualities",
		"• உடல் Udal (Body): Charge speed & physical stamina.\n• இயல்பு Iyalbu (Nature): Aggression, rooting & bucking intensity.\n• அறிவு Arivu (Mind): Vision cone, tracking & feints.\n• உறவு Uravu (Bond): Calmness, trust & market prestige.")
	_section(body, "Tholuvam & Training Grounds",
		"Each day gives Care Points and Training Points. Feed (coins), Groom, Rest, Treat, and Bond in Tholuvam to restore Health, Feeding, and Mood and raise Uravu. High Health & Feeding increase Training gains!")
	_section(body, "Sandhai, Festivals & Championships",
		"Trade bulls in Sandhai (up to 5 bulls; you can never sell your last bull). Advance days to catch rotating Festivals, earn Reputation & XP, and climb from Village Ring -> District Festival -> State Championship!")

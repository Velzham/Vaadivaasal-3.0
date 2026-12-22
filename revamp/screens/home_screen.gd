extends RevampScreen
## Home: your animal, the next step and the four places. Profile and settings are small corner buttons.

const PLACES := [["தொழுவம்", "Tholuvam", "tholuvam", "home"], ["பயிற்சிக்களம்", "Training ground", "training", "train"],
	["சந்தை", "Sandhai", "sandai", "market"], ["வாடிவாசல்", "Vaadivaasal", "arena_select", "horns"]]

func _init() -> void:
	shot = "home"

func build_screen() -> void:
	var g := gs()
	var b: Dictionary = g.bull()
	var top := RevampUI.row(12)
	content.add_child(top)
	var bc := RevampUI.glass_card()
	bc.custom_minimum_size.x = 340
	bc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var bv := RevampUI.column(6)
	var name_row := RevampUI.row(10)
	var n := RevampUI.line(b.name, 30, "crimson", true)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(n)
	name_row.add_child(RevampUI.chip(b.temperament, "crimson"))
	bv.add_child(name_row)
	bv.add_child(RevampUI.stat_bar("Food", b.hunger, "feed"))
	bv.add_child(RevampUI.stat_bar("Health", b.health, "heart"))
	bv.add_child(RevampUI.stat_bar("Bond", b.uravu, "bond"))
	bc.add_child(bv)
	top.add_child(bc)
	top.add_child(RevampUI.fill())
	var corner := RevampUI.row(12)
	corner.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(corner)
	corner.add_child(purse())
	for x in [["person", "Career", "profile"], ["gear", "Settings", "settings"]]:
		var ib := RevampUI.icon_button(x[0], 60)
		ib.tooltip_text = x[1]
		ib.pressed.connect(func() -> void: nav(x[2]))
		corner.add_child(ib)
	content.add_child(RevampUI.fill())
	var step := FirstGift.next_step()
	if not step.is_empty():
		var sb := RevampUI.button(step.text, false, 56, "next")
		sb.custom_minimum_size.x = 420
		sb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		sb.pressed.connect(func() -> void: nav(step.screen))
		content.add_child(sb)
	var menu := RevampUI.row(14)
	content.add_child(menu)
	for p in PLACES:
		var text: String = "%s\n%s" % [p[0], p[1]]
		var btn: Button = primary(text, 96, p[3]) if p[2] == "arena_select" else RevampUI.button(text, false, 96, p[3])
		btn.pressed.connect(func() -> void: nav(p[2]))
		menu.add_child(btn)

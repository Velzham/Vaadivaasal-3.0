extends RevampScreen
## The whole game on one page.

func _init() -> void:
	shot = "wide"

func build_screen() -> void:
	content.add_child(RevampUI.header("How to Play", "Raise your animal. Train together. Stand in the three arenas.", back))
	var row := RevampUI.row(16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)
	var blocks := [
		["Catch the Bull", "grip", [["WASD", "Move around the bull"], ["E", "Dodge when it charges"], ["SPACE", "Leap when the gold ring shows. The hold is automatic"], ["BRACE", "His head drops: press SPACE"], ["LEAN", "His head turns: lean into the turn"], ["WIN", "Hold for 15 m, for 30 s or through 3 leaps"], ["LOSE", "He leaves, breaks the grip, you miss 3 leaps, or 3 minutes pass"]]],
		["Your animal", "feed", [["CARE", "Feed, groom and sit with him in the Tholuvam"], ["GROW", "Care and the seasons make a calf a bull"], ["NATURE", "He keeps his nature. Upbringing guides it"], ["CALF", "A calf learns most"]]],
		["Your Career", "trophy", [["TRAIN", "Lessons teach him and you. The first one each day teaches most"], ["ARENA", "You choose the arena. Fate chooses the bull"], ["REPORT", "After the bout you learn who he was"], ["SANDHAI", "Buy animals, food and ornaments"]]],
	]
	for b in blocks:
		var c := RevampUI.glass_card(0.96)
		var v := RevampUI.column(10)
		v.add_child(RevampUI.icon_line(b[1], b[0], 25, "crimson", true, "warm"))
		for k in b[2]:
			var r := RevampUI.row(10)
			r.add_child(RevampUI.chip(k[0], "card_alt"))
			var l := RevampUI.label(k[1], 18)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r.add_child(l)
			v.add_child(r)
		c.add_child(v)
		row.add_child(c)
	var ok := primary("Got It", 60, "check")
	ok.pressed.connect(back)
	content.add_child(ok)

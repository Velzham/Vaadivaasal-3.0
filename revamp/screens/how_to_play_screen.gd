extends RevampScreen
## The whole game on one page.

func _init() -> void:
	shot = "wide"

func build_screen() -> void:
	content.add_child(RevampUI.header("How to Play", "Raise a bull. Train together. Win the four arenas.", back))
	var row := RevampUI.row(16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)
	var blocks := [
		["Catch the Bull", "grip", [["WASD", "Move around the bull"], ["E", "Dodge when it charges"], ["SPACE", "Beside the shoulder: catch the hump and keep holding"], ["TAP", "Tap SPACE twice in every bull move"], ["LEAN", "Steer the way the prompt says"], ["6", "Survive 6 moves to win"]]],
		["Send My Bull", "horns", [["SPACE", "Shake when the needle is in the gold"], ["E", "Break for the exit"], ["WIN", "Your bull wins when it escapes"], ["3 STARS", "Escape before the catcher gets a grip"]]],
		["Your Career", "trophy", [["TRAIN", "Three drills a day raise your bull and you"], ["ARENA", "Win every bout in a run for the title"], ["SANDAI", "Buy, sell and dress your bulls"], ["REST", "A new day refills energy"]]],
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

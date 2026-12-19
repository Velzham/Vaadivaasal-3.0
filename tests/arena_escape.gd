extends SceneTree

var arena
var gs
var opponent
var victories=0
var frame=0

func _process(_dt):
	frame+=1
	if frame==1:
		if OS.get_environment("VV_NO_SAVE")!="1":
			quit(1)
			return false
		gs=root.get_node("GameState")
		opponent=gs.assigned_bull()
		opponent.personality="loyal"
		victories=opponent.bull_victories
		arena=load("res://arena.tscn").instantiate()
		root.add_child(arena)
		arena.ready_to_start=false
	elif arena.result_shown or frame>900:
		var ok=arena.result_shown and arena.brain.charges==0 and arena.outcome=="escaped"
		ok=ok and opponent.bull_victories==victories+1 and gs.career_history[0].bull_id==opponent.id
		print("RESULT escape ", "PASS" if ok else "FAIL")
		quit(0 if ok else 1)
	return false

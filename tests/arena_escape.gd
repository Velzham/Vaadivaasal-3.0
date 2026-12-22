extends SceneTree
# The bull runs out untouched. Started through ArenaMatch.begin(): the older start path no longer records ranked results.

var arena
var gs
var opponent
var results=[]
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
		ArenaMatch.begin(opponent,"village_open",true).finished.connect(func(r):results.append(r))
		arena=load("res://arena.tscn").instantiate();arena.use_duel=false
		root.add_child(arena)
		arena.ready_to_start=false
	elif arena.result_shown or frame>900:
		var ok=arena.result_shown and arena.brain.charges==0 and arena.outcome=="escaped"
		ok=ok and results.size()==1 and results[0].winner=="bull" and results[0].reason=="left_zone"
		ok=ok and gs.career_history.is_empty()   # the arena itself pays and saves nothing
		print("RESULT escape ", "PASS" if ok else "FAIL")
		quit(0 if ok else 1)
	return false

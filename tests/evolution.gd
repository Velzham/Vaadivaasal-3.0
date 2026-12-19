extends SceneTree

func _initialize():
	var failed=false
	for style in ["fierce","loyal","iron","cunning"]:
		var brain=BullBrain.new(BullAI.new(),1.0)
		brain.configure({"id":1,"breed":"Kangayam","appearance":{},"personality":style})
		var player=Vector2(660,270)
		var origin=brain.b
		var ok=true
		for frame in 800:
			brain.tick(1.0/120,player,false)
			if frame==48 and style=="cunning":ok=brain.b==origin
			if frame==230 and style=="iron":ok=brain.st=="assess" and brain.spd==0 and absf(brain.focus)>0
			if brain.escaped:break
		ok=ok and brain.b!=origin and brain.fatigue>0
		if style=="loyal":ok=ok and brain.escaped and brain.charges==0
		brain.end_charge()
		for frame in 300:
			brain.tick(1.0/120,player,false)
			if brain.st!="recover":break
		ok=ok and brain.st=="assess" and brain.spd==0
		print("PASS " if ok else "FAIL ",style)
		failed=failed or not ok
	quit(int(failed))

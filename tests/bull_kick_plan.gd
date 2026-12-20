extends SceneTree
# An off-axis flank approach starts outside both the trigger and impact boxes.
func _initialize():
	var failures=[]
	for side in [-1,1]:
		for scenario in ["hold","withdraw","dodge","down","cooldown"]:
			var ai=BullAI.new({"udal":60,"iyal":60,"arivu":80,"uravu":40})
			ai.rng.seed=42
			var br=BullBrain.new(ai,1.0)
			br.configure({"id":1,"breed":"Kangayam","appearance":{},"personality":"cunning"})
			br.b=Vector2(430,245)
			br.h=0.0
			br.spd=0.0
			br.alert=1.0
			br.go("assess",.65)
			var p=br.b+Vector2(-65,68*side)
			br.seen=p
			if scenario=="cooldown":br.mv.kick_cd=4.0
			var setup=false
			var committed=false
			var contact=false
			var shifted=false
			var heading=0.0
			var start=br.b
			for i in 270:
				br.tick(1.0/120.0,p,scenario=="down")
				if br.st=="kick_setup":
					setup=true
					if scenario=="withdraw":p=Vector2(760,245)
				if br.st=="kick":
					if not committed:
						heading=br.h
						shifted=br.b.distance_to(start)>1.0 and absf(br.h)>.3
					committed=true
					if scenario=="dodge":p=br.b+Vector2(0,160)
					if absf(br.h-heading)>.001:failures.append("retargeted")
					if BullMoves.kick_hits(br,p):contact=true
			var should_plan=scenario in ["hold","withdraw","dodge"]
			var should_kick=scenario in ["hold","dodge"]
			if setup!=should_plan or committed!=should_kick or (should_kick and not shifted) or contact!=(scenario=="hold"):
				failures.append([side,scenario,setup,committed,shifted,contact,br.log])
	print("RESULT ","PASS" if failures.is_empty() else failures)
	quit(0 if failures.is_empty() else 1)

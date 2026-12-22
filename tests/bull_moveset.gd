extends SceneTree
# Checks the bull move data and the overlay hooks. Run: VV_NO_SAVE=1 godot --headless --path . --fixed-fps 120 -s tests/bull_moveset.gd
var fails:=[]
func check(ok:bool,label:String):
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:fails.append(label)
func _initialize():
	BullMoveset.reload()
	check(BullMoveset.errors.is_empty(),"data valid "+"; ".join(BullMoveset.errors))
	check(BullMoveset.moves().size()==14,"fourteen moves")
	for id in BullMoveset.moves():
		check(BullMoveset.tell_time(id,1.0)>0.0 and BullMoveset.tell_time(id,1.0,"hump")>0.0,id+" tell never zero")
		check(BullMoveset.tell_time(id,1.0)<=BullMoveset.tell_time(id,0.0),id+" tell shrinks with skill")
	check(BullMoveset.payoff("hook","dodge_r",1.0)==BullMoveset.payoff("hook","dodge_l",-1.0),"sided payoff mirrors")
	check(BullMoveset.payoff("charge","dodge_r",-1.0)==BullMoveset.payoff("charge","dodge_r",1.0),"unsided payoff does not mirror")
	check(is_nan(BullMoveset.payoff("buck","grab")),"impossible action is NAN")
	check(BullMoveset.timing("hook","hump").windup==.5 and BullMoveset.timing("hook").windup==.13,"hump timing override")
	# Classification in the bull's frame: bull at origin facing +x, its right is +y.
	var br=BullBrain.new(BullAI.new({}),1.0)
	br.b=Vector2.ZERO
	br.h=0.0
	var p=Vector2(200,0)
	check(BullMoveset.classify(br,p,Vector2.ZERO,Vector2(-120,0),false,Vector2.ZERO,false,false)=="approach","approach")
	check(BullMoveset.classify(br,p,Vector2.ZERO,Vector2(120,0),false,Vector2.ZERO,false,false)=="retreat","retreat")
	check(BullMoveset.classify(br,p,Vector2.ZERO,Vector2.ZERO,true,Vector2(0,1),false,false)=="dodge_r","dodge to the bull's right")
	check(BullMoveset.classify(br,p,Vector2.ZERO,Vector2.ZERO,true,Vector2(0,-1),false,false)=="dodge_l","dodge to the bull's left")
	check(BullMoveset.classify(br,p,Vector2.ZERO,Vector2.ZERO,false,Vector2.ZERO,true,false)=="grab","grab")
	check(BullMoveset.classify(br,p,Vector2(0,1),Vector2.ZERO,false,Vector2.ZERO,false,true)=="lean_r","lean right on the hump")
	check(BullMoveset.classify(br,p,Vector2(1,0),Vector2.ZERO,false,Vector2.ZERO,false,true)=="lean_fwd","lean forward on the hump")
	check(BullMoveset.classify(br,p,Vector2.ZERO,Vector2.ZERO,false,Vector2.ZERO,false,false)=="idle","idle")
	print("RESULT ","PASS" if fails.is_empty() else "FAIL")
	quit(0 if fails.is_empty() else 1)

extends "res://tests/bull_engine.gd"

# Same attributes, different styles. Run across the face of a stationary
# bull, cutting in toward its shoulder during a long observation.
func cross_face(style:String, side:float, hz:int, down:bool=false, duration:float=.55)->BullBrain:
	var br=make(KEEN,style,42)
	br.b=Vector2(400,245)
	br.alert=1.0
	br.go("assess",1.5)
	var dt=1.0/hz
	for i in range(roundi(duration*hz)):
		var p=Vector2(645,245)+Vector2(-190,side*155)*i*dt
		br.tick(dt,p,down)
		if not down and br.catchable(p):
			check("early shoulder exposed "+style,false,str(br.b))
			break
	return br

func _initialize():
	for hz in [30,60,120]:
		for style in ["fierce","iron","cunning","balanced"]:
			cross_face(style,1,hz,false,.91)
		var bold=cross_face("fierce",1,hz)
		var iron=cross_face("iron",1,hz)
		var left=cross_face("iron",-1,hz)
		var wary=cross_face("cunning",1,hz)
		check("press versus plant %d Hz"%hz,bold.spd>iron.spd+30 and iron.h>.2,[bold.spd,iron.spd,iron.h])
		check("mirrored cut",absf(left.h+iron.h)<.01)
		check("break away from predicted flank",wary.st=="evade" and wary.h>0 and wary.b.x<395 and wary.b.y<245,[wary.st,wary.h])
		var prone=cross_face("fierce",1,hz,true)
		check("no pressure on downed player",prone.st=="assess" and prone.spd==0)
	# The same cut reaches an unguarded shoulder at 0.90 s.
	var still=make(KEEN,"balanced",42)
	still.b=Vector2(400,245)
	still.go("assess",1.5)
	check("stationary control exposes shoulder",still.catchable(Vector2(645,245)+Vector2(-190,155)*.9))
	quit(int(failed))

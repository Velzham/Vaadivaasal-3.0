class_name BullDummy
extends RefCounted
# Scripted Veeran test dummy for brain-only runs. Not a player engine: it only produces repeatable
# positions, dodges and simulated grip events. It reads the bull's visible position, heading and state.
# Dodge numbers mirror arena.gd (DODGE_V 640, DODGE_T .42, invulnerable .04-.34, cooldown .5).
var p=Vector2(560,245)
var home=Vector2(560,245)
var dodge="left"        # left | right | alt | none (relative to the bull's heading)
var dodge_tti=.30      # s before contact, judged from the bull's visible distance and speed
var approach="hold"     # hold (keep the engage distance, return home) | flank (walk to the bull's flank)
var engage=230.0
var grip_at=-1.0        # time of a simulated grip event, s. -1 = never
var grip_lean=false     # true: counter every resistance move (strong grip). false: never lean (weak grip)
var dash=0.0
var cd=0.0
var down=0.0
var dir=Vector2.ZERO
var flip=1.0
var hits=0
var dodges=0
var gripped=false
var grip_done=false

# Away from the bull, biased to open ground so the dummy does not trap itself in a corner.
func clear_dir(br:BullBrain)->Vector2:
	var away=(p-br.b).normalized()
	var d=away+(Vector2(480,245)-p).normalized()*.9
	if d.length()<.5:d=away.orthogonal()
	return d.normalized()

func inv()->bool:
	var el=.42-dash
	return dash>0.0 and el>=.04 and el<=.34

func step(dt:float,br:BullBrain,time:float)->Vector2:
	var lean=Vector2.ZERO
	dash=maxf(0.0,dash-dt)
	cd=maxf(0.0,cd-dt)
	down=maxf(0.0,down-dt)
	if gripped:
		p=br.b+Vector2(-sin(br.h),cos(br.h))*30.0
		if br.threat>0 and grip_lean:lean=br.threat_vec
		return lean
	if down>0.0:return lean
	if dash>0.0:
		p+=dir*640.0*(dash/.42)*dt
	elif br.st=="charge" and p.distance_to(br.b)-90.0<dodge_tti*maxf(br.spd,60.0) and (p-br.b).dot(br.hv())>0.0 and cd<=0.0 and dodge!="none":
		var hn=br.hv()
		dir=Vector2(-hn.y,hn.x)*(1.0 if dodge=="left" else (-1.0 if dodge=="right" else flip))
		flip=-flip
		dash=.42
		cd=.92
		dodges+=1
	elif br.st=="hook" and p.distance_to(br.b)<150.0 and cd<=0.0:
		# Roll straight back from a horn hook.
		dir=clear_dir(br)
		dash=.42
		cd=.92
	elif not (br.st in ["charge","windup"]):
		var goal=home
		if approach=="flank":goal=br.b-br.hv()*40.0+Vector2(-sin(br.h),cos(br.h))*engage
		elif p.distance_to(br.b)<engage and br.st!="emerge":goal=p+clear_dir(br)*60.0
		if p.distance_to(goal)>12.0:p+=(goal-p).normalized()*200.0*dt
	p=Vector2(clampf(p.x,150.0,810.0),clampf(p.y,30.0,460.0))
	# Horn or body contact while the bull can hurt.
	var rel=p-br.b
	var f=rel.dot(br.hv())
	var l=absf(br.hv().cross(rel))
	if br.gore_open and br.st in ["charge","hook"] and not inv() and f>-60.0 and f<95.0 and l<34.0:
		hits+=1
		down=1.6
		# The arena launches a gored rider clear of the horns.
		p+=br.hv()*150.0+Vector2(-br.hv().y,br.hv().x)*signf(br.hv().cross(rel)+.001)*70.0
		br.on_gore()
		BullMoves.rider_down(br,1.6)
	# Simulated grip event: the controlled test trigger for the bull's escape response.
	if grip_at>=0.0 and time>=grip_at and not grip_done and br.st in ["stalk","assess","display","pivot","rest","recover","search"]:
		grip_done=true
		gripped=true
		br.grip_side=1.0
		br.grab()
	return lean

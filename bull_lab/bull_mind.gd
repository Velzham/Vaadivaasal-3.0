class_name BullMind
extends RefCounted
## One behavioural encounter driven by perception and internal state. No timeline:
## calm -> notice -> orient -> assess -> threaten -> charge or retreat -> brake -> recover -> assess or calm.
## Every exit reads the human's current position and motion, arousal, fatigue and temperament.

signal changed(from:String, to:String)

var P:BullParams
var motor:BullMotor
var rig:BullRig
var state:="calm"
var t_state:=0.0
var clock:=0.0
var arousal:=0.0
var fatigue:=0.0
var threat:=0.0
var history:=[]               # [time, from, to, distance]
var rng:=RandomNumberGenerator.new()
var home:=Vector3.ZERO
var _wander:=Vector3.INF
var _wander_t:=3.0
var _charge_from:=Vector3.ZERO
var _decide_t:=0.0
var _paws:=0
# Perception, kept for the Lab readout
var dist:=99.0
var bearing:=0.0
var closing:=0.0
var seen:=false
var stim:=0.0
var drive:=0.0
var fear:=0.0

func setup(params:BullParams,m:BullMotor,r:BullRig,seed:int=11):
	P=params
	motor=m
	rig=r
	rng.seed=seed
	fatigue=P.fatigue
	home=m.pos

func _go(to:String):
	if to==state:return
	history.append([snappedf(clock,0.01),state,to,snappedf(dist,0.01)])
	changed.emit(state,to)
	state=to
	t_state=0.0
	_decide_t=0.0
	_paws=0

func tick(dt:float,human:Vector3,human_vel:Vector3):
	clock+=dt
	t_state+=dt
	var to=human-motor.pos
	to.y=0.0
	dist=to.length()
	bearing=motor.bearing_to(human)
	var hv=Vector3(human_vel.x,0,human_vel.z)
	closing=-hv.dot(to/maxf(dist,0.01))
	seen=absf(bearing)<P.field_of_view and dist<P.notice_radius
	var prox=clampf(1.0-(dist-P.flight_distance)/maxf(P.threat_radius-P.flight_distance,0.1),0,1)
	stim=0.0
	if seen:stim=prox*(0.55+0.45*clampf(closing/2.0,0,1))+0.35*clampf(closing/2.5,0,1)+0.15*clampf(hv.length()/4.0,0,1)
	var goal=clampf(stim*1.25,0,1)
	arousal=move_toward(arousal,goal,(P.arousal_rise if goal>arousal else P.arousal_fall)*dt)
	var pace=absf(motor.speed)/P.top_speed
	fatigue=clampf(fatigue+P.fatigue_gain*pace*pace*dt*(1.5-P.stamina)-P.fatigue_loss*dt*clampf(1.0-absf(motor.speed)/2.5,0,1),0,1)
	drive=P.aggression*(0.35+0.65*arousal)*(1.0-0.7*fatigue)
	fear=P.caution*(0.45+0.55*prox)*(1.0-0.45*P.aggression)+0.45*fatigue
	motor.fatigue=fatigue
	motor.commit=0.0
	var attention=0.0
	var want_threat=0.0
	match state:
		"calm":
			_wander_t-=dt
			if _wander==Vector3.INF and _wander_t<=0.0:
				_wander=home+Vector3(rng.randf_range(-5,5),0,rng.randf_range(-5,5))
			if _wander!=Vector3.INF:
				motor.face_point(_wander)
				var gap=_wander-motor.pos
				gap.y=0
				motor.cmd_speed=P.walk_speed*0.75 if absf(motor.bearing_to(_wander))<0.8 else 0.0
				if gap.length()<0.8:
					_wander=Vector3.INF
					_wander_t=rng.randf_range(4.0,9.0)
			else:
				motor.cmd_speed=0.0
				motor.cmd_yaw=motor.yaw
			if seen and (stim>0.12 or dist<P.threat_radius):_go("notice")
		"notice":
			# Freeze, head up, ears forward. The body does not move yet.
			motor.cmd_speed=0.0
			motor.cmd_yaw=motor.yaw
			attention=1.0
			arousal=maxf(arousal,0.3)
			if t_state>0.55+0.6*(1.0-P.aggression):_go("orient" if absf(bearing)>0.45 else "assess")
		"orient":
			attention=1.0
			motor.cmd_speed=0.0
			motor.face_point(human)
			if absf(bearing)<0.18:_go("assess")
		"assess":
			attention=1.0
			want_threat=0.2*arousal
			motor.cmd_speed=0.0
			if absf(bearing)>0.55:motor.face_point(human)
			else:motor.cmd_yaw=motor.yaw if absf(bearing)<0.25 else motor.cmd_yaw
			_decide_t+=dt
			var wait=P.patience*(1.0+0.6*P.caution-0.5*P.aggression)
			if _decide_t>wait or dist<P.flight_distance:
				_decide_t=0.0
				if arousal<0.12 and dist>P.threat_radius:_go("recover")
				elif drive>fear and drive>0.28:_go("threaten")
				elif fear>=drive and prox>0.25:_go("retreat")
		"threaten":
			attention=1.0
			want_threat=1.0
			motor.face_point(human)
			# Close in slowly while out of charge range. Paw and snort while standing.
			motor.cmd_speed=P.walk_speed*0.55 if dist>P.charge_radius and absf(bearing)<0.4 else 0.0
			if absf(motor.speed)<0.1 and not rig.busy() and t_state>0.4:
				_paws+=1
				rig.gesture("paw" if _paws%3!=2 else ("snort" if rng.randf()<0.6 else "toss"))
			var ready=t_state>maxf(1.2,3.6-2.4*P.aggression)
			if dist<P.flight_distance*0.8 and fear>drive*1.3:_go("retreat")
			elif ready and not rig.gesture_active("paw") and dist<P.charge_radius and drive>fear*0.8 and absf(bearing)<0.35:
				_charge_from=motor.pos
				_go("charge")
			elif arousal<0.25 and dist>P.threat_radius*1.2:_go("recover")
			elif t_state>9.0:_go("assess")
		"charge":
			attention=1.0
			want_threat=0.8
			motor.commit=1.0
			var lead=human+hv*clampf(dist/7.0,0,1)*0.8
			motor.face_point(lead)
			motor.cmd_speed=P.top_speed
			if dist<2.2 and not rig.gesture_active("hook"):rig.gesture("hook")
			var ahead=motor.forward().dot(to)
			var run=(motor.pos-_charge_from).length()
			if (ahead<-0.6 and dist>1.2) or run>P.charge_radius*2.2 or t_state>5.0:_go("brake")
		"brake":
			attention=0.6
			want_threat=0.3
			motor.cmd_speed=0.0
			motor.cmd_yaw=motor.yaw
			if absf(motor.speed)<0.4:_go("recover")
		"retreat":
			attention=0.85
			motor.cmd_yaw=wrapf(atan2(-to.x,-to.z),-PI,PI)
			motor.cmd_speed=P.trot_speed if absf(wrapf(motor.cmd_yaw-motor.yaw,-PI,PI))<1.0 else P.walk_speed*0.5
			if dist>P.threat_radius*1.4 or t_state>6.0:_go("recover")
		"recover":
			attention=0.5 if seen else 0.0
			motor.cmd_speed=0.0
			motor.cmd_yaw=motor.yaw
			if t_state>0.4 and t_state<0.5 and not rig.busy():rig.gesture("shake")
			if t_state>1.8+3.0*fatigue:
				if seen and dist<P.threat_radius:_go("orient" if absf(bearing)>0.45 else "assess")
				elif arousal<0.2:_go("calm")
	threat=move_toward(threat,want_threat,dt*2.5)
	rig.attention=move_toward(rig.attention,attention,dt*3.0)
	rig.arousal=arousal
	rig.threat=threat
	rig.fatigue=fatigue

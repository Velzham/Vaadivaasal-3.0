class_name BullBrain
extends RefCounted
# Hunting bull. Position, heading and the clip to play. The arena feeds the rider position each tick
# and reads the result. All Uyir weighting comes from BullAI.
# Units: px (arena is 0..840 x 0..490, gate on the left at x<0, open side on the right), seconds, radians.
const EXIT_X=850.0
const RING_X=830.0   # the bull stays inside unless it is escaping
const GATE_X=170.0
const Y_MIN=48.0
const Y_MAX=442.0

var ai:BullAI
var speed_mult=1.0
var b=Vector2(-172,245)
var h=0.0              # heading, 0 = +x
var spd=0.0
var st="emerge"
var t=0.0
var clip="dash"
var cscale=1.0
var cfade=.3
var yaw_bump=0.0       # visual only, radians
var events=[]          # consumed by the arena each tick: "skid", "gore", "dust_burst"
var escaped=false
var calm=false
var hunt_t=0.0
var hunt_limit=16.0
var charges=0
var max_charges=3
var displays=0
var approach_off=0.0
var feints=0
var travelled=0.0
var spin=0.0           # carry: heading drift
var buck_t=0.0
var buck_roll=0.0
var gore_open=false    # true while horns/charge can hurt
var after_skid=true
var turn_dir=1.0
var log={}
var chain=0              # attacks chained without a pause
var chain_next=""
var hook_cd=0.0
# Fight on the hump. A fight event has a telegraph (the bull winds up) and an active window.
# Veeran must lean (stick) along threat_vec during the active window, or the event costs grip.
var ev_kind=""
var ev_t=0.0
var ev_gap=0.0
var threat=0            # 0 none, 1 telegraph, 2 active
var threat_vec=Vector2.ZERO
var lean_ok=0.0
var survived=0          # fight events finished while still holding
var countered=0
const TELE=.5           # OPEN
const ACT=.55           # OPEN
# Awareness. The bull sees inside a cone and hears footsteps inside a noise radius.
var alert=0.0          # 0 unaware .. 1 locked on. Hunts at 0.5 or more.
var known=Vector2(560,245)   # last place it sensed Veeran
var blind_t=0.0        # time Veeran has stood in the blind catch zone
var scan_t=0.0
var cone=1.1           # half angle of vision (rad)
var sight=360.0
const GRAB_RADIUS=186.0 # two 1.86 m Veeran heights at 50 arena units/m
const ZONE_F=Vector2(-115.0,45.0)   # catch zone in the bull's frame (px): hips to shoulder
const ZONE_L=Vector2(26.0,105.0)    # beside the flank
const BLIND=1.0        # rad from the heading: beyond this he is in the blind spot
var root_mode=false     # true while the bull roots: the warning before a charge
var mv={}               # BullMoves state: intimidate, circle, hind-leg kick, toss

var entrance="burst"
var fatigue=0.0
var agility=1.0
var confidence=.5
var reach=1.0
var reaction=.5
var focus=0.0
var leaving=false

func configure(profile:Dictionary):
	# Persistent build and temperament, independent of the mutable display name.
	var build=float({"Pulikulam":.94,"Umblachery":.98}.get(profile.breed,1.04))
	build*=.94+.12*ai.stamina()
	reach=build*(1.05 if profile.appearance.get("horns")=="Broad Crown" else 1.0)
	agility=(.91+.18*ai.cunning())/build
	confidence=clampf(.65*ai.aggression()+.35*ai.stubborn()+.03*minf(profile.get("bull_victories",0),5),0,1)
	reaction=lerpf(.82,.31,ai.cunning())/agility
	entrance={"fierce":"burst","cunning":"hidden","loyal":"run","iron":"stand"}.get(profile.personality,["stand","burst","hidden","run"][int(profile.id)%4])
	t=.24+(.65+reaction if entrance=="hidden" else 0.0)

func _init(a:BullAI,mult:float):
	ai=a
	speed_mult=mult
	BullMoves.start(self)
	var ag=ai.aggression()
	var stb=ai.stubborn()
	hunt_limit=lerpf(14.0,38.0,clampf(ag*.6+stb*.4,0,1))
	max_charges=2+int(round(ag*5.0))
	cone=lerpf(.95,1.25,ag)
	sight=lerpf(320.0,430.0,ai.cunning())

func note(k:String):
	log[k]=log.get(k,0)+1

static func wrap_a(a:float)->float:
	return fposmod(a+PI,TAU)-PI

func face(target:float,rate:float,dt:float):
	rate*=agility*(1.0-.28*fatigue)
	var d=wrap_a(target-h)
	h+=clampf(d,-rate*dt,rate*dt)

func set_clip(c:String,sc:float=1.0,fd:float=.3):
	clip=c
	cscale=sc
	cfade=fd

func go(s:String,dur:float=0.0):
	st=s
	t=dur
	note(s)

func ang_to(p:Vector2)->float:
	return (p-b).angle()

func front_diff(p:Vector2)->float:
	return absf(wrap_a(ang_to(p)-h))

func hv()->Vector2:
	return Vector2(cos(h),sin(h))

var grip_side=1.0
var balance_loss=0.0
var horn_grip=false
var previous_move=""
var earlier_move=""
var last_countered=false

func start_fight():
	# A high grip loads the neck. A loose rider is vulnerable to a stop.
	# Turn away from the held shoulder only when there is room to step.
	var flank=Vector2(-sin(h),cos(h))*grip_side
	var landing=b-flank*90
	var room=landing.y>Y_MIN and landing.y<Y_MAX and landing.x<RING_X
	var pace=clampf(spd/90.0,0,1)
	var fresh=1.0-fatigue
	var scores={
		"stop":pace*(.6+balance_loss),
		"spin":confidence*agility*fresh+(.42 if room else -.4)+(.38 if entrance=="burst" else -.24),
		"buck":(.46 if last_countered and previous_move=="spin" else .0)+fresh*(.62+ai.cunning()*.65)*(.97-.6*balance_loss)+(.22 if entrance=="hidden" else .0),
		"hook":ai.aggression()*.72+(.54 if entrance=="stand" else .0)+(.8 if horn_grip else .0),
		"twist":ai.cunning()*.75+balance_loss*.55+(.35 if not room else .0),
		"shake":fatigue+(.32 if last_countered and earlier_move=="hook" else .0)+ai.stubborn()*.53+(.65 if horn_grip else .0)
	}
	var best=-INF
	for kind in scores:
		if kind==previous_move:continue
		var score=float(scores[kind])-.17*float(log.get("fight_"+kind,0))-(.55 if kind==earlier_move else .0)
		if score>best:
			best=score
			ev_kind=kind
	earlier_move=previous_move
	previous_move=ev_kind
	ev_t=0.0
	lean_ok=0.0
	turn_dir=-grip_side if room else grip_side
	var side=Vector2(-sin(h),cos(h))
	# He is thrown sideways (buck, hook, spin) or forward (sudden stop). Lean into it.
	threat_vec=(hv() if ev_kind=="stop" else side*turn_dir)
	note("fight_"+ev_kind)

func end_fight():
	var ok=lean_ok>=.12
	last_countered=ok
	if ok:
		countered+=1
		events.append("counter_ok")
	else:
		events.append("grip_fail")
	survived+=1
	ev_kind=""
	threat=0
	yaw_bump=0.0
	ev_gap=lerpf(.7,.3,ai.aggression())

func grab():
	go("carry")
	ev_kind=""
	threat=0
	survived=0
	countered=0
	ev_gap=.9
	spin=0.0
	buck_t=0.0
	buck_roll=0.0
	gore_open=false

# Rider let go, was thrown, or the hold failed.
func release():
	blind_t=0.0
	ev_kind=""
	threat=0
	yaw_bump=0.0
	after_skid=false
	leaving=true
	go("recover",.9+fatigue*.45)
	spd=minf(spd,140.0)
	gore_open=false

func start_calm():
	calm=true
	go("calm",3.0)

# Geometry of the catch zone: beside or behind the shoulder, outside the bull's line of sight.
func zone_geometry(p:Vector2)->bool:
	var hh=hv()
	var rel=p-b
	var f=rel.dot(hh)
	var l=absf(rel.x*hh.y-rel.y*hh.x)
	# Behind the hips the player can approach along the centre line.
	# Keep the under-body exclusion beside the shoulders and in front.
	return f>=ZONE_F.x and f<=ZONE_F.y and (l>=ZONE_L.x or f<=-60.0) and l<=ZONE_L.y

func catchable(p:Vector2)->bool:
	if st in ["emerge","brake","calm","carry","kick","toss"]:return false
	var rel=p-b
	var forward=rel.dot(hv())
	var lateral=absf(rel.cross(hv()))
	return rel.length_squared()<=GRAB_RADIUS*GRAB_RADIUS and (lateral>=ZONE_L.x or forward<=-60.0) and front_diff(p)>=BLIND

func sense(dt:float,p:Vector2,noise:float):
	var dp=b.distance_to(p)
	var rate=0.0
	if dp<sight and front_diff(p)<cone:rate=2.2 if dp<200.0 else 1.1
	if dp<noise:rate=maxf(rate,clampf(noise/90.0,.5,3.2))
	if rate>0.0:
		alert=minf(1.0,alert+rate*dt)
		known=p
	else:
		alert=maxf(0.0,alert-.3*dt)

func tick(dt:float,p:Vector2,knocked:bool,noise:float=0.0,lean:Vector2=Vector2.ZERO):
	t-=dt
	var work=.009+.045*absf(spd)/400.0
	if st=="carry":work+=.052
	fatigue=minf(1.0,fatigue+dt*work/(.65+ai.stamina()))
	hook_cd=maxf(0.0,hook_cd-dt)
	gore_open=false
	BullMoves.timers(self,dt)
	if st in ["stalk","display","windup","charge","hook","recover","pivot","search","counter","intimidate","circle","kick","toss"]:hunt_t+=dt
	if st!="carry":sense(dt,p,noise)
	# Never turn a release or missed pass into an attack on a prone rider.
	if (knocked or BullMoves.busy(self)) and st in ["display","windup","stalk","counter","intimidate","assess","pivot","search","circle"]:
		spd=move_toward(spd,0,450*dt)
		b+=hv()*spd*dt
		clamp_inside()
		root_mode=false
		if st!="assess":go("assess",reaction)
		set_clip("weight_shift",1.0,.22)
		return
	# It aims at Veeran only while alert; otherwise at the last place it sensed him.
	var tp=p if (alert>=.5 or st in ["charge","hook"]) else known
	var d=b.distance_to(tp)
	var dp=b.distance_to(p)
	var a=ang_to(tp)
	# Blind-spot reaction: if he lingers in the blind zone without grabbing, the bull spins on him.
	if st!="recover" and not knocked and zone_geometry(p) and catchable(p):blind_t+=dt
	else:blind_t=maxf(0.0,blind_t-dt*2.0)
	var react=reaction*(1.0+.5*fatigue) if alert>=.5 else 1.6
	if blind_t>react and st in ["stalk","display","windup","pivot","search","assess","intimidate"] and not BullMoves.busy(self):
		blind_t=0.0
		alert=1.0
		known=p
		if BullMoves.try_kick(self,p):return
		turn_dir=1.0 if wrap_a(ang_to(p)-h)>0 else -1.0
		go("counter",.5)
		return
	var ag=ai.aggression()
	var cun=ai.cunning()
	match st:
		"emerge":
			# Burst out of the Vaadivaasal.
			h=0.0
			if t>0:
				set_clip("load")
				return
			spd=455.0 if entrance in ["hidden","run"] else 420.0
			b.x+=spd*dt
			set_clip("dash",spd*.02/7.4,.12)
			if b.x>=GATE_X:
				if entrance=="run":return begin_escape()
				go("brake",spd/520.0)
				events.append("skid")
		"brake":
			spd=move_toward(spd,0.0,520.0*dt)
			b.x+=spd*dt
			set_clip("sudden_brake",1.0,.1)
			if t<=0:
				go("assess",reaction)
		"assess":
			# Freeze, look for Veeran.
			spd=0.0
			focus=clampf(wrap_a(a-h),-.62,.62)
			set_clip("alert_scan",1.0+fatigue*.28,.3)
			if t<=0 and not knocked and not BullMoves.busy(self) and dp<105*reach and front_diff(p)<.85:return begin_hook()
			if t<=0 and (entrance!="stand" or dp<230 or t < -3.0):
				focus=0.0
				go("stalk")
		"search":
			if hunt_t>hunt_limit:return begin_escape()
			if alert>=.5:
				go("stalk")
				return
			if b.distance_to(known)>45.0:
				face(ang_to(known),1.5,dt)
				spd=move_toward(spd,70.0,220.0*dt)
				b+=hv()*spd*dt
				set_clip("walk",maxf(spd,30.0)/55.0,.3)
				clamp_inside()
			else:
				# At the last known spot: look left and right.
				spd=move_toward(spd,0.0,300.0*dt)
				scan_t+=dt
				h+=cos(scan_t*1.7)*1.1*dt
				set_clip("alert_scan",1.0,.3)
		"counter":
			# Spin on a rider in the blind zone, then hook or stalk.
			spd=move_toward(spd,0.0,500.0*dt)
			set_clip("pivot_left" if turn_dir<0 else "pivot_right",1.9,.1)
			face(ang_to(p),6.0,dt)
			if t<=0:
				if dp<150.0 and front_diff(p)<1.3:
					hook_cd=0.0
					return begin_hook()
				go("stalk")
		"stalk":
			if hunt_t>hunt_limit or charges>=max_charges:
				return begin_escape()
			if alert<.5:
				scan_t=0.0
				go("search")
				return
			var spd_t=lerpf(95.0,205.0,ag)
			var resting=BullMoves.busy(self)
			if resting:spd_t=BullMoves.hold_speed(self,d,spd_t)
			var aim=a+approach_off
			var diff=absf(wrap_a(aim-h))
			if not knocked and not resting and dp<124*reach and diff>.78 and diff<1.5 and hook_cd<=0:
				begin_hook()
				turn_dir=signf(wrap_a(ang_to(p)-h))
				return
			if diff>1.25:
				# Too far off: turn on the spot first.
				if BullMoves.try_kick(self,p):return
				turn_dir=1.0 if wrap_a(aim-h)>0 else -1.0
				go("pivot",.9)
				return
			face(aim,1.9+1.7*ag,dt)
			spd=move_toward(spd,spd_t*(1.0-diff*.35),260.0*dt*agility*(1-.4*fatigue))
			b+=hv()*spd*dt
			if spd>105.0:set_clip("trot",spd/150.0,.25)
			else:set_clip("walk",maxf(spd,30.0)/55.0,.3)
			clamp_inside()
			if dp<85.0 and front_diff(p)<.9 and hook_cd<=0 and not resting:
				return begin_hook()
			if d<150.0 and hook_cd>0 and diff<.6 and charges<max_charges and not resting:
				feints=1
				go("windup",.2)
				return
			if d<250.0+90.0*ag and diff<.6 and not resting:
				approach_off=0.0
				if BullMoves.prelude(self,p,d):return
				enter_display("root_ground" if ai.rng.randf()<root_chance() else "")
		"display":
			spd=move_toward(spd,0.0,300.0*dt)
			b+=hv()*spd*dt
			face(a,(.8 if root_mode else 2.0+1.0*ag),dt)
			if dp<95.0*reach and front_diff(p)<.9 and hook_cd<=0:
				return begin_hook()
			if t<=0:
				root_mode=false
				displays+=1
				# Cunning bulls wait through one more display before they commit.
				if displays<2 and ai.rng.randf()<cun*.45:
					enter_display()
				else:
					displays=0
					go("windup",lerpf(.48,.26,ag))
		"windup":
			spd=0.0
			set_clip("load",1.0,.25)
			if t>.12:face(a,5.0,dt)
			if t<=0:
				if feints<1 and ai.rng.randf()<cun*.4:
					# Feint: do not commit. Come back at an angle.
					feints+=1
					approach_off=(1.0 if ai.rng.randf()<.5 else -1.0)*(.7+.5*cun)
					go("stalk")
				else:
					feints=0
					charges+=1
					travelled=0.0
					go("charge",2.3)
					events.append("dust_burst")
		"charge":
			var cs=(310.0+26.0*charges+50.0*ag)*speed_mult
			spd=move_toward(spd,cs,1100.0*dt*agility*(1-.4*fatigue))
			# Curving charge: it keeps steering toward the rider, less when it is nearly on him (committed).
			var commit=clampf(d/170.0,.3,1.0)
			face(a,(1.1+1.3*ag+.6*cun)*commit,dt)
			var step=spd*dt
			b+=hv()*step
			travelled+=step
			gore_open=true
			set_clip("dash",spd*.02/7.4,.12)
			if b.y<Y_MIN or b.y>Y_MAX or b.x>=RING_X:
				clamp_inside()
				end_charge()
			elif travelled>680.0 or t<=0:
				end_charge()
		"hook":
			# Horn hook: short lunge and a sweep of the head.
			var lunge=t>.3
			spd=70.0 if lunge else 0.0
			b+=hv()*spd*dt
			face(ang_to(p),3.5,dt)
			gore_open=t<.42 and t>.1
			yaw_bump=(.5*sin(PI*(1.0-t/.55)))*turn_dir
			set_clip("horn_sweep",1.0,.1)
			if t<=0:
				yaw_bump=0.0
				after_skid=false
				chain+=1
				go("recover",.65)
		"recover":
			# Regain footing before choosing another approach.
			spd=move_toward(spd,0.0,700.0*dt)
			b+=hv()*spd*dt
			clamp_inside()
			if (after_skid or leaving) and t>.5:
				set_clip("sudden_brake",1.3,.1)
			else:
				set_clip("pivot_left" if turn_dir<0 else "pivot_right",1.8,.12)
				face(a,4.2,dt)
			if t<=0:
				if knocked or BullMoves.busy(self):
					leaving=false
					go("assess",reaction)
					return
				if leaving:
					leaving=false
					if fatigue>.55 or entrance=="run":return begin_escape()
					return enter_display("head_toss")
				if after_skid:
					after_skid=false
					chain=0
					go("assess",reaction+.35*fatigue)
					return
				after_skid=true
				if chain<2 and charges<max_charges and ai.rng.randf()<.2+.65*ag:
					chain+=1
					if dp<175.0 and front_diff(p)<1.2:
						return begin_hook()
					feints=1
					displays=0
					go("windup",.22)
				else:
					chain=0
					go("stalk")
		"pivot":
			spd=move_toward(spd,0.0,300.0*dt)
			set_clip("pivot_left" if turn_dir<0 else "pivot_right",1.4,.15)
			face(a+approach_off,2.4,dt)
			if t<=0 or absf(wrap_a(a+approach_off-h))<.35:
				go("stalk")
		"escape":
			var target=Vector2(EXIT_X+60.0,clampf(b.y,110.0,380.0))
			face((target-b).angle(),1.6,dt)
			var cs=330.0*speed_mult
			spd=move_toward(spd,cs,600.0*dt)
			b+=hv()*spd*dt
			gore_open=spd>200.0
			if t>0:set_clip("escape_break",1.0,.15)
			else:set_clip("dash",spd*.02/7.4,.15)
			if b.y<Y_MIN or b.y>Y_MAX:b.y=clampf(b.y,Y_MIN,Y_MAX)
			if b.x>=EXIT_X:
				escaped=true
		"carry":
			# Rider on the hump. The bull runs for the open side and fights: buck, hook back, spin, sudden stop.
			spin+=dt
			var ag2=ai.aggression()
			if ev_kind=="":
				ev_gap-=dt
				# Load the shoulders on contact and bleed off charge momentum.
				var braking=1100.0 if spd>110.0 else 200.0
				spd=move_toward(spd,75.0*speed_mult,braking*dt)
				var weave=sin(spin*1.7)*.55
				if hunt_t>hunt_limit:
					face((Vector2(EXIT_X+60.0,clampf(b.y,110.0,380.0))-b).angle()+weave*.5,1.2,dt)
				else:
					face(h+weave if b.x<620.0 else (Vector2(380.0,245.0)-b).angle(),1.0,dt)
				set_clip("carry",.6,.16)
				if ev_gap<=0.0:
					start_fight()
			else:
				ev_t+=dt
				var act=ev_t>=TELE and ev_t<TELE+ACT
				threat=2 if act else (1 if ev_t<TELE else 0)
				if act and lean.length()>.3 and lean.normalized().dot(threat_vec)>.55:lean_ok+=dt
				match ev_kind:
					"shake","twist":
						spd=move_toward(spd,24.0,300.0*dt)
						var phase=clampf(ev_t/(TELE+ACT),0,1)
						yaw_bump=sin(phase*PI)*sin(phase*TAU*(3 if ev_kind=="shake" else 1))*.48*turn_dir
						var action="body_shake" if ev_kind=="shake" else "body_twist"
						set_clip(action,clip_len.call(action)/(TELE+ACT) if clip_len.is_valid() else 1.0,.12)
					"buck":
						spd=move_toward(spd,55.0*speed_mult,300.0*dt)
						set_clip("buck",1.0,.1)
					"hook":
						spd=move_toward(spd,40.0*speed_mult,300.0*dt)
						yaw_bump=.55*sin(PI*clampf((ev_t-TELE*.5)/(ACT+TELE*.5),0,1))*turn_dir
						set_clip("horn_sweep",1.1,.1)
					"spin":
						spd=move_toward(spd,45.0*speed_mult,300.0*dt)
						if ev_t>=TELE*.6:
							# Load the supporting diagonal before swinging the hindquarters.
							var drive=smoothstep(TELE*.6,TELE+.08,ev_t)*(1.0-smoothstep(TELE+ACT-.15,TELE+ACT,ev_t))
							h+=turn_dir*4.25*agility*drive*dt
							spd=move_toward(spd,0.0,530.0*drive*dt)
						set_clip("buck",1.2,.1)
					"stop":
						spd=move_toward(spd,0.0,(900.0 if ev_t>=TELE else 150.0)*dt)
						set_clip("sudden_brake",1.0,.1)
				if ev_t>=TELE+ACT:
					end_fight()
			b+=hv()*spd*dt
			if b.y<Y_MIN or b.y>Y_MAX:
				b.y=clampf(b.y,Y_MIN,Y_MAX)
				h=wrap_a(-h)
			if b.x>=EXIT_X:
				escaped=true
		"calm":
			spd=move_toward(spd,0.0,300.0*dt)
			b+=hv()*spd*dt
			set_clip("weight_shift",1.0,.4)
		_:
			BullMoves.tick(self,dt,p)

var clip_len=Callable()
func root_chance()->float:
	return clampf(.5+.4*ai.aggression()+.1*ai.stubborn(),0,.97)

func enter_display(force:String=""):
	var c=force if force!="" else ai.pick_display()
	root_mode=(c=="root_ground")
	var l=clip_len.call(c) if clip_len.is_valid() else 1.5
	if root_mode:
		# Held long enough to read: 1.15 s (fierce) to 1.4 s (calm).
		var dur=lerpf(1.4,1.15,ai.aggression())
		go("display",dur)
		set_clip(c,clampf(l/dur,.5,1.6),.2)
		return
	var sc=clampf(l/1.0,1.0,2.0)
	go("display",minf(l/sc,1.0))
	set_clip(c,sc,.3)

# Horns or body connected with the rider.
func on_gore():
	if st=="charge":BullMoves.begin_toss(self)

func begin_hook():
	turn_dir=1.0 if ai.rng.randf()<.5 else -1.0
	hook_cd=lerpf(1.8,.9,ai.aggression())
	go("hook",.55)

func end_charge():
	after_skid=true
	turn_dir=1.0 if ai.rng.randf()<.5 else -1.0
	events.append("skid")
	go("recover",.95+fatigue*.65)

func begin_escape():
	go("escape",.5)

func clamp_inside():
	b.y=clampf(b.y,Y_MIN,Y_MAX)
	b.x=minf(b.x,RING_X)
	b.x=maxf(b.x,GATE_X-40.0) if st!="emerge" else b.x

class_name BullBrain
extends RefCounted
# Hunting bull. Position, heading and the clip to play. The arena feeds the rider position each tick
# and reads the result. All Uyir weighting comes from BullAI.
# Units: px (arena is 0..840 x 0..490, gate on the left at x<0, open side on the right), seconds, radians.
const EXIT_X=850.0
const RING_X=830.0   # the bull stays inside unless it is escaping
const GATE_X=170.0
const STOP_X=340.0   # where the bull comes to rest after bursting out
const Y_MIN=48.0   # bull play width z -3.94..3.94 m; rails/stands remodelled wide around it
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
var evade_heading=0.0
var evade_cd=0.0
var step_dir=Vector2.ZERO
var step_velocity=Vector2.ZERO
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
var hook_tell:=.18      # seconds of hook lunge before the horns are live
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
const LEAD=.35          # s: the head shows the move before the body starts it
const HOLD_MOVES=["buck","rear","spin"]   # the only moves against a rider: brace, brace, lean into the turn
const THROW_END={"throw_spin":.9,"throw_scoop":.95}
var duel:Duel            # the fight before the catch. Without it (brain tests) the older hunt below runs.
var struggle:Struggle    # the hold in the arena. Without it (brain tests) the older hold moves run.
var only_move=""        # a lesson asks for one move
var braced=false        # the rider pressed brace in time. Set by the arena.
var braces_by_press=false
var wrong_t=0.0         # s of lean the wrong way
var flee=false          # leave the ring when the throw is over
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
# Bull Engine state. Persistent values come from BullProfile; the rest lives for one encounter.
var tune:BullTuning=BullTuning.shared()
var profile={}
var omega=0.0          # angular velocity, rad/s
var acc_now=0.0        # last linear acceleration, px/s2
var stamina=1.0        # short-term reserve, 1 fresh .. 0 spent
var stress=0.0
var balance=1.0
var mass=420.0
var power=1.0
var endurance=.5
var adapt=.5
var grit=.5
var pref={}            # learned action values L_a, bounded by tune.pref_max
var model={"dodge":0.0,"repeat":0.0,"engage":260.0,"grip":0.0,"grips":0,"n":0}   # observed rider habits
var act="approach"
var act_t=0.0
var think_t=0.0
var charge_cd=0.0
var idle_t=0.0         # hunting time since the last attack: the urge to commit grows with it
var gait="walk"
var gait_t=0.0
var cruise=0.0            # px/s last commanded by drive()
var looks=0            # observe or assess choices since the last attack
var last_dodge=0.0
var rider=Vector2(560,245)
var seen=Vector2.INF
var sensed=false
var guard_t=0.0
var guard_cd=0.0
var see_t=0.0
var rider_v=Vector2.ZERO   # perceived from sensed positions only
var scores={}          # diagnostics: last utility scores
var last_pick=""       # diagnostics: last option chosen by decide(), react_blind() or start_fight()
var tactics:=BullTactics.new()
var pinned:Dictionary=MatchRules.load_config().pinned
var falls_here:=0      # knockdowns in a row of a rider who did not walk away
var let_be:=""         # "back_off" or "escape", taken when the present move ends
var holding:=HoldTactics.new()   # run, buck or fight while held
var player_action:="idle"  # set by the arena each tick, read through the tactics reaction delay
var _cur_move:=""
var last_react=""
var react_age=0.0
var after_display="windup"
var style={}             # temperament weights from BullTuning.styles
var force_feint=false
var hit_flag=false
var fight_noted=false
var _faced=false
var fatigue=0.0
var agility=1.0
var confidence=.5
var reach=1.0
var reaction=.5
var focus=0.0
var leaving=false

func configure(rec:Dictionary):
	# Persistent build and temperament, independent of the mutable display name.
	var build=float({"Pulikulam":.94,"Umblachery":.98}.get(rec.breed,1.04))
	build*=.94+.12*ai.stamina()
	reach=build*(1.05 if rec.appearance.get("horns")=="Broad Crown" else 1.0)
	agility=(.91+.18*ai.cunning())/build
	confidence=clampf(.65*ai.aggression()+.35*ai.stubborn()+.03*minf(rec.get("bull_victories",0),5),0,1)
	reaction=lerpf(.82,.31,ai.cunning())/agility
	style=tune.styles.get(rec.personality,{})
	entrance={"fierce":"burst","cunning":"hidden","loyal":"run","iron":"stand"}.get(rec.personality,["stand","burst","hidden","run"][int(rec.id)%4])
	t=.24+(.65+reaction if entrance=="hidden" else 0.0)
	# The arena passes Uyir through BullAI. Fill the record so the profile matches.
	var full=rec.duplicate()
	for k in ai.uyir:full[k]=ai.uyir[k]
	profile=BullProfile.from_record(full)
	mass=profile.udal.mass
	power=.8+.4*profile.udal.strength
	endurance=profile.udal.endurance
	adapt=profile.arivu.adaptability
	grit=profile.iyalbu.courage
	pref=profile.arivu.pref.duplicate()
	tactics.setup(ai.uyir,ai.rng.randi())
	holding.setup(full,tactics.rng)
	model.dodge=float(profile.arivu.model.get("dodge",0.0))
	model.grip=float(profile.arivu.model.get("grip",0.0))

# --- Locomotion. Speed changes only through drive(), heading only through face().
# One place chooses walk, trot or gallop from speed. Gait bands overlap and a gait holds for a minimum
# time, so clips do not flicker at a threshold. Playback rate follows ground speed.
func gait_for(v:float)->String:
	if v>tune.gallop_speed*(1.0 if gait!="dash" else tune.gait_band)/tune.px_per_m:return "dash"
	if v>tune.trot_speed*(1.0 if gait=="walk" else tune.gait_band)/tune.px_per_m:return "trot"
	return "walk"

func gait_fits(g:String,v:float)->bool:
	if g=="walk":return v<=tune.walk_max
	if g=="trot":return v>=tune.trot_min and v<=tune.trot_max
	return v>=tune.gallop_min

func move_clip():
	var v=spd/tune.px_per_m
	# Choose the gait for the speed the bull is working toward, so a speed that wavers across a gait limit
	# does not keep changing the stride. Fall back to the present speed when that stride cannot match it.
	var c=cruise/tune.px_per_m
	var want=gait_for(c)
	# Slowing to a stop: keep the present stride and slow it. Do not step down through every gait.
	if c<=v*.6:want=gait
	if not gait_fits(want,v):want=gait_for(v)
	# The hold stops flicker. It never keeps a clip outside the speed range its stride can match.
	if want!=gait and (gait_t>=tune.gait_hold or not gait_fits(gait,v)):
		gait=want
		gait_t=0.0
	if v<tune.stand_speed and c<tune.stand_speed:set_clip("breathe",1.0,.35)
	elif gait=="dash":set_clip("dash",spd*.02/7.4,.2)
	elif gait=="trot":set_clip("trot",maxf(spd,60.0)/150.0,.25)
	else:set_clip("walk",maxf(spd,30.0)/55.0,.3)

# A standing clip slides while the body still travels. Above the slip speed, keep striding and shed speed
# through the gaits. Below it, play the standing clip.
func still_clip(c:String,sc:float=1.0,fd:float=.3):
	if spd>tune.stride_min*tune.px_per_m:move_clip()
	else:set_clip(c,sc,fd)

func tired()->float:
	return clampf(.6*fatigue+.5*(1.0-stamina),0,1)

func momentum()->float:
	return mass*absf(spd)/tune.px_per_m   # kg m/s

# Distance along a direction to the nearest rail. The far side stays open while escaping or carrying.
func ray_wall(o:Vector2,dir:Vector2,open_east:bool)->float:
	var best=INF
	if dir.y>.001:best=minf(best,(Y_MAX-o.y)/dir.y)
	elif dir.y<-.001:best=minf(best,(Y_MIN-o.y)/dir.y)
	if dir.x>.001 and not open_east:best=minf(best,(RING_X-o.x)/dir.x)
	elif dir.x<-.001:best=minf(best,(GATE_X-40.0-o.x)/dir.x)
	return maxf(best,0.0)

func wall_dist()->float:
	return ray_wall(b,hv(),st in ["escape","emerge","carry"])

func drive(target:float,dt:float):
	var tr=tired()
	cruise=target
	target=minf(target,tune.v_max*speed_mult*(1.0-tune.fatigue_speed*tr))
	# Braking distance d = v2 / (2 a): never carry more speed than the bull can shed before the rail.
	if st!="emerge":target=minf(target,sqrt(2.0*tune.brake*maxf(0.0,wall_dist()-tune.wall_margin)))
	var up=tune.accel*power*(1.0-tune.fatigue_accel*tr)*(.5+.5*balance)
	if st=="carry":up*=mass/(mass+70.0)
	var old=spd
	spd=minf(target,spd+up*dt) if spd<target else maxf(target,spd-tune.brake*dt)
	acc_now=(spd-old)/dt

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

# Visible warning before an attack, from data/bull_moveset.json: shorter for an aggressive bull, never below the floor.
# skill<0 uses the bull's aggression; skill=0 gives the full tell of a calm bull.
func tell(id:String,scale:float=1.0,skill:float=-1.0)->float:
	if skill<0.0:skill=ai.aggression() if ai!=null else .5
	return BullMoveset.tell_time(id,skill,"foot",scale)

func face(target:float,rate:float,dt:float):
	# Planted turns at low speed. At pace the turn radius is r = v2 / a_lat, so the rate is a_lat / v.
	rate*=agility*(1.0-tune.fatigue_turn*tired())
	var cap=minf(rate,minf(tune.pivot_rate*agility,tune.a_lat*agility*(.6+.4*balance)/maxf(absf(spd),1.0)))
	var d=wrap_a(target-h)
	# Start unloading the outside legs while there is still room to stop turning.
	if st in ["pivot","evade","counter","assess","rest","escape"]:
		cap=minf(cap,sqrt(2.0*tune.ang_accel*absf(d)))
	omega=clampf(move_toward(omega,clampf(d/dt,-cap,cap),tune.ang_accel*dt),-cap,cap)
	var step=omega*dt
	if absf(step)>=absf(d) and signf(step)==signf(d):
		h=wrap_a(h+d)
		omega=0.0
	else:
		h=wrap_a(h+step)
	_faced=true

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
var counter_lean=.12      # s of correct lean that counters a move. The arena sets it from data/match_rules.json

func start_fight():
	# A high grip loads the neck. A loose rider is vulnerable to a stop.
	# Turn away from the held shoulder only when there is room to step.
	var flank=Vector2(-sin(h),cos(h))*grip_side
	var landing=b-flank*90
	var room=landing.y>Y_MIN and landing.y<Y_MAX and landing.x<RING_X
	var pace=clampf(spd/90.0,0,1)
	var fresh=1.0-fatigue
	if not fight_noted:
		fight_noted=true
		model.grip=lerpf(model.grip,grip_side,lr())
		model.grips+=1
	var scores={
		"stop":pace*(.6+balance_loss),
		"spin":confidence*agility*fresh+(.42 if room else -.4)+(.38 if entrance=="burst" else -.24),
		"buck":(.46 if last_countered and previous_move=="spin" else .0)+fresh*(.62+ai.cunning()*.65)*(.97-.6*balance_loss)+(.22 if entrance=="hidden" else .0),
		"rear":fresh*(.58+ai.stubborn()*.5+(.25 if pace<.5 else .0))*(.97-.5*balance_loss),
		"hook":ai.aggression()*.72+(.54 if entrance=="stand" else .0)+(.8 if horn_grip else .0),
		"twist":ai.cunning()*.75+balance_loss*.55+(.35 if not room else .0),
		"shake":fatigue+(.32 if last_countered and earlier_move=="hook" else .0)+ai.stubborn()*.53+(.65 if horn_grip else .0)
	}
	for k in scores.keys():
		if not k in HOLD_MOVES or (only_move!="" and k!=only_move):scores.erase(k)
	if scores.size()>1:scores.erase(previous_move)
	var best=-INF
	var aim=0.0
	if tactics.enabled():
		# Anticipation: expected payoff against the rider's predicted lean, with traits, mood and repetition.
		var sides={}
		for k in scores:sides[k]=[1.0,-1.0] if room else [grip_side]
		var fit={}
		for k in scores:
			fit[k]=.38*float(scores[k])+.35*float(pref.get("f_"+k,0.0))+holding.fit(k)*lerpf(1.0,float(holding.cfg.clever_habit),tactics.traits.intelligent)
		if spd<40 and fit.has("stop"):fit.stop-=.65
		var pick=tactics.pick("hump",scores.keys(),sides,fit)
		ev_kind=pick.id
		aim=pick.side
	else:
		for kind in scores:
			if kind==previous_move and scores.size()>1:continue
			var score=float(scores[kind])-.17*float(log.get("fight_"+kind,0))-(.55 if kind==earlier_move else .0)+2.0*float(pref.get("f_"+kind,0.0))
			if score>best:
				best=score
				ev_kind=kind
	earlier_move=previous_move
	previous_move=ev_kind
	self.scores=scores
	last_pick=ev_kind
	ev_t=-LEAD
	lean_ok=0.0
	wrong_t=0.0
	braced=false
	turn_dir=aim if aim!=0.0 else (-grip_side if room else grip_side)
	var side=Vector2(-sin(h),cos(h))
	# He is thrown sideways (buck, hook, spin), forward (sudden stop) or back (rear). Lean into it.
	threat_vec=(hv() if ev_kind in ["stop","rear"] else side*turn_dir)
	note("fight_"+ev_kind)

func end_fight():
	var ok=lean_ok>=counter_lean and wrong_t<counter_lean
	if braces_by_press and ev_kind in ["buck","rear"]:ok=braced
	last_countered=ok
	# The rider's counter is visible to the bull: it learns which resistance worked.
	learn("f_"+ev_kind,-.5 if ok else .8)
	confidence=clampf(confidence+(-.04 if ok else .05),0,1)
	if ok:
		tactics.event("counter")
		countered+=1
		holding.countered()
		events.append("counter_ok")
	else:
		events.append("grip_fail")
	survived+=1
	ev_kind=""
	threat=0
	yaw_bump=0.0
	ev_gap=holding.gap()

func grab():
	tactics.event("grab")
	if last_react!="":learn(last_react,-1.0)
	last_react=""
	if st=="charge":learn("charge",-.4)
	stress=minf(1.0,stress+.3)
	fight_noted=false
	go("carry")
	ev_kind=""
	threat=0
	survived=0
	countered=0
	holding.begin(0.0,hunt_t>hunt_limit)
	ev_gap=.45 if holding.now=="buck" else .9
	spin=0.0
	buck_t=0.0
	buck_roll=0.0
	gore_open=false

# The bull throws him. The rider stays on until the arena lets go of him, then the bull finishes the move.
func start_throw(kind:String,side:float):
	ev_kind=kind
	ev_t=-LEAD
	threat=2
	turn_dir=side          # spin: toward the rider, so he is on the inside of the whip
	yaw_bump=0.0
	note(kind)

func throw_tick(dt:float):
	ev_t+=dt
	if ev_kind=="throw_spin":
		if ev_t<0.0:drive(30.0,dt)
		else:
			drive(maxf(spd-200.0*dt,20.0),dt)
			var swing=sin(PI*clampf(ev_t/.7,0,1))
			omega=turn_dir*5.6*swing
			h=wrap_a(h+omega*dt)
			_faced=true
			set_clip("buck",1.15,.1)
	else:
		# Scoop: back off him, drop the head under him, then lift with the neck and forelegs.
		if ev_t<.1:
			spd=move_toward(spd,-95.0,520.0*dt)
			set_clip("carry",-.8,.1)
		else:
			spd=move_toward(spd,55.0 if ev_t>.3 else 0.0,600.0*dt)
			set_clip("rear",1.25,.14)
	if ev_t>=THROW_END[ev_kind]:
		var go_on:bool=flee
		release()
		if go_on:
			flee=false
			begin_escape()

# Rider let go, was thrown, or the hold failed.
func release():
	blind_t=0.0
	ev_kind=""
	threat=0
	yaw_bump=0.0
	after_skid=false
	leaving=true
	go("recover",.9+fatigue*.45)
	gore_open=false

# He is off and on the sand. The bull runs on, wheels round and comes for him, then stands over him until he is up.
const LOOM_GAP=195.0
var loom_t=0.0
func loom():
	release()
	leaving=false
	loom_t=0.0
	chain=0
	go("loom",9.0)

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
	if st in ["emerge","brake","calm","carry","kick","toss","loom"]:return false
	var rel=p-b
	var forward=rel.dot(hv())
	var lateral=absf(rel.cross(hv()))
	return rel.length_squared()<=GRAB_RADIUS*GRAB_RADIUS and (lateral>=ZONE_L.x or forward<=-60.0) and front_diff(p)>=BLIND

func sense(dt:float,p:Vector2,noise:float):
	var dp=b.distance_to(p)
	var rate=0.0
	if dp<sight and front_diff(p)<cone:rate=2.2 if dp<200.0 else 1.1
	if dp<noise:rate=maxf(rate,clampf(noise/90.0,.5,3.2))
	# Peripheral movement can draw attention before the shoulder is reachable.
	if dp<GRAB_RADIUS+100.0 and front_diff(p)<1.95:rate=maxf(rate,1.8)
	sensed=rate>0.0
	if sensed:
		alert=minf(1.0,alert+rate*dt)
		known=p
	else:
		alert=maxf(0.0,alert-.3*dt)

# Project relative motion over the time needed to plant and turn. Only
# interrupt uncommitted actions. Late cuts can still beat a loaded attack.
func read_approach():
	if not sensed or alert<.5 or guard_cd>0.0 or stamina<.2:return
	if st not in ["assess","stalk","display","intimidate","rest","search"]:return
	var rel=known-b
	var horizon=clampf(reaction+.12,.4,.78)
	var future=rel+(rider_v-hv()*spd)*horizon
	var closing=-rider_v.dot(rel.normalized())
	var crossing=absf(rider_v.cross(rel.normalized()))
	if maxf(closing,crossing)<55.0:return
	if minf(rel.length(),future.length())>GRAB_RADIUS+45.0:return
	var flank=absf(hv().angle_to(future))>.55 or crossing>70.0
	if not flank and closing<85.0:return
	if st=="rest" and rel.length()>GRAB_RADIUS:return
	root_mode=false
	after_display="windup"
	focus=0.0
	approach_off=0.0
	guard_cd=1.25+.5*tired()
	# Yield diagonally while tracking the cut. Turning away here exposes the hump.
	if sty("scout",0.0)>0 and evade_cd<=0.0 and flank and absf(spd)<35:
		var retreat=(-hv()-future.normalized()).normalized()
		if retreat!=Vector2.ZERO and ray_wall(b,retreat,false)>65:
			start_step(retreat)
			return
	guard_t=.38
	think_t=0.0
	if st!="stalk":go("stalk")

# Choose a short arc away from a rider tracking the flank. Predict only
# during preparation. The kick itself cannot steer after its warning.
func plan_kick(p:Vector2)->bool:
	if mv.kick_cd>0.0 or BullMoves.busy(self) or stamina<.24 or balance<.48:return false
	if alert<.45 or absf(spd)>115.0 or hunt_t>hunt_limit:return false
	var past=p-b
	if past.dot(hv())> -24.0 or past.length()<54.0 or past.length()> -BullMoves.KICK_BOX_F.x:return false
	var lead=rider_v.limit_length(95.0)*(0.12+0.18*ai.cunning())
	var predicted=p+lead
	var rel=predicted-b
	if rel.length()> -BullMoves.KICK_BOX_F.x or rel.dot(hv())> -15.0:return false
	var offset=wrap_a(rel.angle()+PI-h)
	if absf(offset)>1.16 or wall_dist()<tune.wall_margin+15.0:return false
	# Leave the target on the chosen hoof's side of the centre line.
	var side=signf(hv().cross(rel))
	mv.kick_heading=wrap_a(h+offset+side*minf(absf(offset),0.13))
	mv.kick_ready=0.0
	turn_dir=signf(offset)
	root_mode=false
	blind_t=0.0
	last_pick="kick_setup"
	go("kick_setup",1.05)
	return true

func prepare_kick(dt:float,p:Vector2):
	var remaining=absf(wrap_a(mv.kick_heading-h))
	var behind=(p-b).dot(hv())
	if t<=0.0 or behind>0.0 or b.distance_to(p)>164.0:
		mv.kick_cd=maxf(mv.kick_cd,.85)
		go("stalk")
		return
	face(mv.kick_heading,2.25,dt)
	drive(34.0 if remaining>.18 and b.distance_to(p)<103.0 else 0.0,dt)
	b+=hv()*spd*dt
	clamp_inside()
	still_clip("weight_shift",1.0,.14)
	if remaining<.06 and absf(spd)<3.0 and absf(omega)<.15:
		mv.kick_ready+=dt
		if mv.kick_ready>=.18:
			if BullMoves.rear_zone(self,p):
				last_pick="kick"
				note("act_kick")
				if BullMoves.try_kick(self,p):return
			mv.kick_cd=maxf(mv.kick_cd,.85)
			go("stalk")

func tick(dt:float,p:Vector2,knocked:bool,noise:float=0.0,lean:Vector2=Vector2.ZERO):
	if duel!=null and st not in Duel.LEAVE:
		duel.tick(self,dt,p,knocked)
		return
	t-=dt
	var work=.009+.045*absf(spd)/400.0
	if st=="carry":work+=.052
	fatigue=minf(1.0,fatigue+dt*work/(.65+ai.stamina()))
	evade_cd=maxf(0.0,evade_cd-dt)
	hook_cd=maxf(0.0,hook_cd-dt)
	charge_cd=maxf(0.0,charge_cd-dt)
	gait_t+=dt
	gore_open=false
	rider=p
	if not _faced:omega=move_toward(omega,0.0,tune.ang_accel*dt)
	_faced=false
	# Energy: movement intensity, acceleration, turning and struggle spend stamina. Rest restores it.
	var inten=absf(spd)/tune.v_max
	var spend=tune.e_move*inten*inten+tune.e_accel*maxf(acc_now,0.0)/tune.accel*(.3+.7*inten)+tune.e_turn*absf(omega)*absf(spd)/tune.a_lat
	if st=="carry":spend+=tune.e_struggle*(1.6 if ev_kind!="" else 1.0)
	var resting=inten<tune.rest_intensity and st!="carry"
	stamina=clampf(stamina-dt*spend/(.6+.8*endurance)+(dt*tune.e_recover*(.5+endurance)*(1.0-.5*fatigue) if resting else 0.0),0,1)
	if resting:fatigue=maxf(0.0,fatigue-tune.fatigue_decay*(tune.rest_bonus if st=="rest" else 1.0)*dt)
	balance=clampf(balance+dt*(.45-1.4*smoothstep(.75,1.0,absf(omega)*absf(spd)/(tune.a_lat*agility))),.2,1.0)
	acc_now=0.0
	stress=clampf(stress+dt*((tune.stress_gain if b.distance_to(p)<GRAB_RADIUS and front_diff(p)>=BLIND else 0.0)+(.25 if st=="carry" else 0.0)-tune.stress_decay),0,1)
	if last_react!="":
		react_age+=dt
		if react_age>3.0:
			learn(last_react,.5)   # the rider was driven off without a grip
			last_react=""
	guard_t=maxf(0.0,guard_t-dt)
	guard_cd=maxf(0.0,guard_cd-dt)
	if st!="carry":sense(dt,p,noise)
	else:sensed=false
	see_t+=dt
	var sampled=see_t>=tune.decision_dt
	if sampled:
		# Smooth finite differences and cap the lead from sudden dodge impulses.
		if sensed and seen!=Vector2.INF:
			var v=(known-seen)/see_t
			rider_v=rider_v.lerp(v.limit_length(300.0),1.0-exp(-see_t/.085))
		else:rider_v=Vector2.ZERO
		seen=known if sensed else Vector2.INF
		see_t=0.0
		for k in pref:pref[k]*=1.0-tune.memory_decay*tune.decision_dt
	BullMoves.timers(self,dt)
	tactics.observe(dt,player_action,fatigue,p)
	var cur:String=BullMoveset.current(self).id
	if cur!=_cur_move:
		if _cur_move!="":tactics.attack_ends()
		if cur!="":
			tactics.attack_begins("hump" if st=="carry" else "foot")
			tactics.used(cur)
		_cur_move=cur
	if st in BullMoves.STRIKES or st in ["stalk","display","windup","charge","hook","recover","pivot","search","counter","kick_setup","intimidate","circle","kick","toss","rest","evade"]:
		hunt_t+=dt
		idle_t+=dt
	if sampled and not knocked and not BullMoves.busy(self):read_approach()
	# Never turn a release or missed pass into an attack on a prone rider.
	if (knocked or BullMoves.busy(self)) and st in ["display","windup","stalk","counter","kick_setup","intimidate","assess","pivot","search","circle","evade"]:
		drive(0.0,dt)
		b+=hv()*spd*dt
		clamp_inside()
		root_mode=false
		if st!="assess":go("assess",reaction)
		set_clip("weight_shift",1.0,.22)
		return
	if st in BullMoves.STRIKES:
		BullMoves.strike_tick(self,dt)
		return
	# It aims at Veeran only while alert; otherwise at the last place it sensed him.
	var tp=p if (alert>=.5 or st in ["charge","hook"]) else known
	var d=b.distance_to(tp)
	var dp=b.distance_to(p)
	var a=ang_to(tp)
	# A deliberate setup can start beyond the narrow catch box.
	if st in ["stalk","assess","pivot","search","circle"] and not knocked:
		if dp<=-BullMoves.KICK_BOX_F.x and (p-b).dot(hv())< -24.0 and alert>=.45:
			mv.flank_time+=dt
			if mv.flank_time>=reaction*.42 and plan_kick(p):return
		else:mv.flank_time=0.0
	else:mv.flank_time=0.0
	# Blind-spot reaction: if he lingers in the blind zone without grabbing, the bull spins on him.
	if st!="recover" and not knocked and zone_geometry(p) and catchable(p):blind_t+=dt
	else:blind_t=maxf(0.0,blind_t-dt*2.0)
	var react=reaction*(1.0+.5*fatigue) if alert>=.5 else 1.6
	if blind_t>react and st in ["stalk","display","windup","pivot","search","assess","intimidate"] and not BullMoves.busy(self):
		blind_t=0.0
		alert=1.0
		known=p
		return react_blind(p)
	var ag=ai.aggression()
	var cun=ai.cunning()
	if let_be!="" and st in ["stalk","assess","rest","search","display","windup","pivot","circle"]:
		if let_be=="escape":begin_escape()
		else:go("back_off",6.0)
		note("pinned_"+let_be)
		let_be=""
	match st:
		"emerge":
			# Burst out of the Vaadivaasal.
			h=0.0
			if t>0:
				set_clip("load")
				return
			drive(455.0 if entrance in ["hidden","run"] else 420.0,dt)
			b.x+=spd*dt
			set_clip("dash",spd*.02/7.4,.12)
			# Begin braking early enough to stop at the approved mark: d = v2 / (2 a).
			if b.x>=(GATE_X if entrance=="run" and duel==null else maxf(40.0,STOP_X-spd*spd/(2.0*tune.brake))):
				if entrance=="run" and duel==null:return begin_escape()
				go("brake",spd/tune.brake)
				events.append("skid")
		"brake":
			drive(0.0,dt)
			b.x+=spd*dt
			still_clip("sudden_brake",1.0,.1)
			if t<=0:
				go("assess",reaction)
		"assess":
			# Give ground under a direct approach before committing the horns.
			if t<=0 and alert>.5 and dp<128 and front_diff(known)<.68 and evade_cd<=0 and spd<20 and stamina>.2:
				if ai.aggression()<.55 and rider_v.dot(hv())< -45 and ray_wall(b,-hv(),false)>65:
					return begin_evade(known)
			drive(0.0,dt)
			b+=hv()*spd*dt
			clamp_inside()
			focus=clampf(wrap_a(a-h),-.62,.62)
			still_clip("alert_scan",1.0+fatigue*.28,.3)
			if t<=0 and not knocked and not BullMoves.busy(self):
				var close=BullMoves.options(self,p)
				if not close.is_empty() and (not close.has("short_rush") or charge_cd>0.0 or model.repeat>.35):
					return commit(close.keys()[0],p)
				if dp<105*reach and front_diff(p)<.85 and hook_cd<=0:return begin_hook()
			if t<=0 and (entrance!="stand" or alert>=.5 or t < -.65):
				focus=0.0
				go("stalk")
		"search":
			# A bull that has lost the rider and had enough walks out.
			if hunt_t>hunt_limit:return begin_escape()
			if alert>=.5:
				go("stalk")
				return
			if b.distance_to(known)>45.0:
				face(ang_to(known),1.5,dt)
				drive(70.0,dt)
				b+=hv()*spd*dt
				move_clip()
				clamp_inside()
			else:
				# At the last known spot: look left and right.
				drive(0.0,dt)
				b+=hv()*spd*dt
				scan_t+=dt
				focus=cos(scan_t*1.7)*.55
				if scan_t>.55:
					face(h+1.0,1.35,dt)
					set_clip("pivot_right",1.1,.2)
				clamp_inside()
				set_clip("alert_scan",1.0,.3)
		"kick_setup":
			prepare_kick(dt,p)
		"counter":
			# Step through the counter to bring the shoulders around.
			drive(38.0*smoothstep(.2,1.2,front_diff(p)),dt)
			b+=hv()*spd*dt
			clamp_inside()
			set_clip("pivot_left" if turn_dir<0 else "pivot_right",1.9,.1)
			face(ang_to(p),6.0,dt)
			if t<=0:
				if dp<150.0 and front_diff(p)<1.3:
					hook_cd=0.0
					return begin_hook()
				go("stalk")
		"stalk":
			# Owner decision: hard limits are safety stops only. The utility model decides when the bull leaves.
			if (hunt_t>hunt_limit*tune.safety_factor and tired()>.92 and hunt_t>hunt_limit*1.7) or charges>=max_charges*tune.safety_factor:
				note("safety_stop")
				return begin_escape()
			if alert<.5:
				scan_t=0.0
				go("search")
				return
			var waiting=BullMoves.busy(self)
			# Decide at 10 Hz. Movement below runs every physics tick.
			think_t-=dt
			act_t+=dt
			if guard_t<=0 and think_t<=0.0 and not knocked and not waiting:
				think_t=tune.decision_dt
				var pt=BullPerf.t0()
				var pick=decide(p,d,dp,a)
				BullPerf.add("brain.decide",pt)
				if commit(pick,p):return
			var spd_t=lerpf(95.0,205.0,ag)
			if act=="pursue":spd_t=lerpf(230.0,320.0,ag)*speed_mult
			if waiting:spd_t=BullMoves.hold_speed(self,d,spd_t)
			# Lead the crossing line, with a shorter prediction near contact.
			var lead=clampf(d/500.0,.1,.45)*sty("lead",.65)
			var aim=ang_to(known+rider_v*lead)+approach_off
			approach_off=move_toward(approach_off,0.0,dt*1.35)
			var diff=absf(wrap_a(aim-h))
			face(aim,4.2 if guard_t>0 else 1.9+1.7*ag,dt)
			# Hold a stand-off inside charge range instead of walking onto the rider.
			if act=="approach":spd_t*=clampf((d-tune.standoff-sty("spacing",25.0))/80.0,0,1)
			if guard_t>0:spd_t=sty("press_speed",85.0)*(1.0-.4*tired())
			var stride=spd_t*maxf(0.0,1.0-diff*.35)
			if not waiting:stride=maxf(stride,36.0*smoothstep(.55,1.5,diff))
			drive(stride,dt)
			b+=hv()*spd*dt
			move_clip()
			clamp_inside()
		"rest":
			# Recover: stand, breathe and keep watching. Duration grows with tiredness.
			drive(0.0,dt)
			b+=hv()*spd*dt
			clamp_inside()
			face(a,1.5,dt)
			set_clip("weight_shift",1.0+.3*fatigue,.3)
			if not knocked and not BullMoves.busy(self) and dp<105*reach and front_diff(p)<.9 and hook_cd<=0:return begin_hook()
			if t<=0:
				act="approach"
				go("stalk")
		"evade":
			if step_dir!=Vector2.ZERO:
				# Load, step and settle without turning the back on close pressure.
				var phase=clampf((.66-t)/.66,0,1)
				var weight=smoothstep(.12,.46,phase)*(1.0-smoothstep(.53,.91,phase))
				if sensed:face(ang_to(known+rider_v*.18),2.8,dt)
				step_velocity=step_dir*(74.0*weight)
				drive(0.0,dt)
				b+=(hv()*spd+step_velocity)*dt
				clamp_inside()
				set_clip("walk",.7+.45*weight,.16)
				if t<=0:go("assess",reaction)
				return
			var push=smoothstep(.08,.32,.84-t)
			face(evade_heading,2.8,dt)
			drive(lerpf(52.0,225.0*(1.0-.35*tired()),push),dt)
			b+=hv()*spd*dt
			clamp_inside()
			move_clip()
			if t<=0 or (t<.45 and wall_dist()<50.0):
				if hv().x>.55 and dp>135 and (hunt_t>hunt_limit*.45 or tired()>.5):
					return begin_escape()
				think_t=0.0
				go("stalk")
		"display":
			drive(0.0,dt)
			b+=hv()*spd*dt
			clamp_inside()
			if clip not in ["paw_ground","scrape_ground","restless_step"]:face(a,(.8 if root_mode else 2.0+1.0*ag),dt)
			if dp<95.0*reach and front_diff(p)<.9 and hook_cd<=0:
				if BullMoves.options(self,p).has("horn_lift"):return commit("horn_lift",p)
				return begin_hook()
			if t<=0 and after_display=="stalk":
				root_mode=false
				after_display="windup"
				go("stalk")
			elif t<=0:
				root_mode=false
				displays+=1
				# Cunning bulls wait through one more display before they commit.
				if displays<2 and ai.rng.randf()<cun*.45:
					enter_display()
				else:
					displays=0
					if BullMoves.options(self,p).has("short_rush") and (charges>0 or ai.cunning()>.65):
						return commit("short_rush",p)
					go("windup",tell("charge"))
		"windup":
			drive(0.0,dt)
			b+=hv()*spd*dt
			clamp_inside()
			still_clip("load",1.0,.25)
			if t>.12:face(a,5.0,dt)
			if t<=0:
				if force_feint:
					# Feint: do not commit. Come back at an angle, on the side the rider tends to dodge to.
					force_feint=false
					feints+=1
					var fs=signf(model.dodge) if absf(model.dodge)>.3 else (1.0 if ai.rng.randf()<.5 else -1.0)
					approach_off=fs*(.7+.5*cun)
					# A feint that makes the rider move was worth it.
					learn("feint",.6 if rider_v.length()>120.0 else -.2)
					act="approach"
					go("stalk")
				else:
					feints=0
					charges+=1
					travelled=0.0
					hit_flag=false
					idle_t=0.0
					looks=0
					model.engage=lerpf(model.engage,dp,lr())
					go("charge",2.8)
					events.append("dust_burst")
		"charge":
			# Repeated rushes no longer raise the target indefinitely as reserves fall.
			var cs=(310.0+26.0*mini(charges,3)+50.0*ag)*speed_mult
			cs*=1.0-.16*tired()
			drive(cs,dt)
			# Curving charge: it keeps steering toward the rider, less when it is nearly on him (committed).
			# Learned habit: shift the line toward the side this rider keeps dodging to. Bounded, so a changed habit beats it.
			var committed=clampf(d/170.0,.3,1.0)
			# Steer at the delayed view of the rider: a sidestep inside one reaction time beats the horns.
			# Prediction is allowed: the learned habit leads the line toward the side he usually steps to.
			var sp=tactics.seen_p if tactics.seen_p!=Vector2.INF else tp
			a=ang_to(sp+Vector2(-sin(h),cos(h))*model.dodge*model.repeat*tune.aim_bias_max)
			face(a,(1.1+1.3*ag+.6*cun)*committed,dt)
			var step=spd*dt
			b+=hv()*step
			travelled+=step
			gore_open=true
			set_clip("dash",spd*.02/7.4,.12)
			if b.y<Y_MIN or b.y>Y_MAX or b.x>=RING_X:
				clamp_inside()
				end_charge()
			elif travelled>680.0 or t<=0 or (travelled>60.0 and wall_dist()<50.0):
				end_charge()
			elif (p-b).dot(hv())<-70.0:
				# Past him: momentum carries the bull on. It must brake and turn before it can come again.
				end_charge()
		"hook":
			# Horn hook: short lunge and a sweep of the head.
			var lunge=t>.3
			drive(70.0 if lunge else 0.0,dt)
			b+=hv()*spd*dt
			face(ang_to(p),3.5,dt)
			# The horns are live after the hook tell and stop .1 s before the move ends.
			gore_open=t<.55-hook_tell and t>.1
			yaw_bump=(.5*sin(PI*(1.0-t/.55)))*turn_dir
			set_clip("horn_sweep",1.0,.1)
			if t<=0:
				yaw_bump=0.0
				after_skid=false
				chain+=1
				if not hit_flag:learn("hook",-.3)
				go("recover",.65)
		"recover":
			# Regain footing before choosing another approach.
			drive(0.0,dt)
			b+=hv()*spd*dt
			clamp_inside()
			# A missed charge is not over until the bull has shed its speed.
			if after_skid and t<=0 and spd>60.0:t=.05
			if (after_skid or leaving) and (t>.5 or spd>60.0):
				still_clip("sudden_brake",1.3,.1)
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
					if fatigue>.82 and entrance=="run":return begin_escape()
					return enter_display("head_toss")
				if after_skid:
					after_skid=false
					chain=0
					go("assess",reaction+.35*fatigue)
					return
				after_skid=true
				if chain<2 and charges<max_charges and stamina>tune.charge_min_stamina and wants_chain(p,dp):
					chain+=1
					if dp<175.0 and front_diff(p)<1.2:
						return begin_hook()
					feints=1
					displays=0
					go("windup",tell("charge",BullMoveset.tell_scale("chain_s")))
				else:
					chain=0
					go("stalk")
		"pivot":
			var arc=absf(wrap_a(a+approach_off-h))
			drive(48.0*smoothstep(.32,1.45,arc),dt)
			b+=hv()*spd*dt
			clamp_inside()
			set_clip("pivot_left" if turn_dir<0 else "pivot_right",1.4,.15)
			face(a+approach_off,2.4,dt)
			if t<=0 or absf(wrap_a(a+approach_off-h))<.35:
				go("stalk")
		"escape":
			var target=Vector2(tune.exit_x+60.0,clampf(b.y,110.0,380.0))
			face((target-b).angle(),1.6,dt)
			var cs=330.0*speed_mult
			drive(cs,dt)
			b+=hv()*spd*dt
			gore_open=spd>200.0
			if t>0:still_clip("escape_break",1.0,.15)
			else:set_clip("dash",spd*.02/7.4,.15)
			if b.y<Y_MIN or b.y>Y_MAX:b.y=clampf(b.y,Y_MIN,Y_MAX)
			if b.x>=tune.exit_x:
				escaped=true
		"carry":
			# Rider on the hump. The bull runs for the open side and fights: buck, hook back, spin, sudden stop.
			spin+=dt
			if struggle!=null:
				struggle.bull_tick(self,dt)
				if b.x>=tune.exit_x:escaped=true
				return
			if ev_kind.begins_with("throw"):
				throw_tick(dt)
			elif ev_kind=="":
				ev_gap-=dt
				holding.judge(dt,balance_loss,hunt_t>hunt_limit)
				match holding.now:
					"run":
						# Drag the rider down the lane. Stamina and build set the real speed.
						drive(holding.pace()*(1.0-.28*tired())*speed_mult,dt)
						var weave=sin(spin*1.7)*.55
						if holding.to_exit:
							face((Vector2(tune.exit_x+60.0,clampf(b.y,110.0,380.0))-b).angle()+weave*.4,1.6,dt)
						else:
							# Weave along the lane. Near a side rail, come back to the middle instead of stalling against it.
							var run=Vector2(1.0 if cos(h)>=0 else -1.0,(245.0-b.y)/150.0).angle()
							var rail=smoothstep(60.0,130.0,absf(b.y-245.0))
							var back=Vector2(380.0,245.0)
							if b.x>620.0:face((back-b).angle(),lerpf(1.0,1.9,rail),dt)
							elif b.x<150.0 and cos(h)<0:face((back-b).angle(),1.9,dt)
							else:face(lerp_angle(h+weave,run+weave*.4,rail),lerpf(1.0,1.9,rail),dt)
					"buck":
						# Gather on the spot for the next leap. Keep the open side of the ring ahead.
						drive(holding.pace()*speed_mult,dt)
						face((Vector2(400.0,245.0)-b).angle() if b.distance_to(Vector2(400,245))>170.0 else h+sin(spin*2.3)*.5,1.2,dt)
					"fight":
						# Tight circle: the quarters swing round and shove at the rider.
						drive(holding.pace()*speed_mult,dt)
						face(h+holding.turn*.9,1.15,dt)
				set_clip("carry",clampf(spd/125.0,.65,1.65),.16)
				if ev_gap<=0.0:
					start_fight()
			else:
				ev_t+=dt
				var act=ev_t>=TELE and ev_t<TELE+ACT
				threat=2 if act else (1 if ev_t<TELE else 0)
				if lean.length()>.3 and ev_t>-LEAD+.15:
					if lean.normalized().dot(threat_vec)>.55:lean_ok+=dt
					elif lean.normalized().dot(threat_vec)<-.55:wrong_t+=dt
				var share=float(holding.tactic().move_pace)
				if ev_t<0.0:
					# The tell: only the head moves. The body keeps its stride.
					drive(holding.pace()*speed_mult,dt)
				else:
					match ev_kind:
						"shake","twist":
							drive(85.0*share*speed_mult,dt)
							var phase=clampf(ev_t/(TELE+ACT),0,1)
							yaw_bump=sin(phase*PI)*sin(phase*TAU*(3 if ev_kind=="shake" else 1))*.48*turn_dir
							var action="body_shake" if ev_kind=="shake" else "body_twist"
							set_clip(action,clip_len.call(action)/(TELE+ACT) if clip_len.is_valid() else 1.0,.12)
						"buck":
							drive(105.0*share*speed_mult,dt)
							set_clip("buck",1.0,.1)
						"rear":
							# Stop, sink on the hocks, then lift the forehand over planted hind feet.
							drive(0.0,dt)
							set_clip("rear",1.0,.1)
						"hook":
							drive(80.0*share*speed_mult,dt)
							yaw_bump=.55*sin(PI*clampf((ev_t-TELE*.5)/(ACT+TELE*.5),0,1))*turn_dir
							set_clip("horn_hook_left" if turn_dir<0 else "horn_hook_right",1.14,.1)  # fresh defensive clip, 1.2s over TELE+ACT
						"spin":
							# Plant before peak rotation and step out as the diagonal unloads.
							var swing=smoothstep(TELE*.6,TELE+.08,ev_t)*(1.0-smoothstep(TELE+ACT-.15,TELE+ACT,ev_t))
							drive(45.0*speed_mult*(1.0-smoothstep(.0,.55,swing)),dt)
							omega=turn_dir*minf(4.25*agility,tune.a_lat/maxf(spd,1.0))*swing
							h=wrap_a(h+omega*dt)
							_faced=true
							set_clip("buck",1.2,.1)
						"stop":
							drive(0.0 if ev_t>=TELE else maxf(spd-150.0*dt,0.0),dt)
							set_clip("sudden_brake",1.0,.1)
				if ev_t>=TELE+ACT:
					end_fight()
			b+=hv()*spd*dt
			if b.y<Y_MIN or b.y>Y_MAX:
				# Slide along the rail and steer off it. No mirrored heading.
				b.y=clampf(b.y,Y_MIN,Y_MAX)
				face(0.0 if absf(h)<PI/2 else PI,3.0,dt)
			if b.x>=tune.exit_x:
				escaped=true
		"loom":
			loom_t+=dt
			var gap=b.distance_to(p)
			if loom_t<.95:drive(move_toward(spd,230.0,900.0*dt),dt)      # he runs clear, then wheels round
			else:
				face(ang_to(p),5.2,dt)
				var facing=front_diff(p)
				drive((70.0 if facing>1.1 else clampf((gap-LOOM_GAP)*2.4,0.0,215.0))*speed_mult,dt)
			b+=hv()*spd*dt
			clamp_inside()
			move_clip()
			if not knocked and not BullMoves.busy(self):
				known=p
				alert=1.0
				go("assess",reaction*.6)
		"back_off":
			# Walk off toward the middle of the ring, then turn and look at him again.
			var room=float(pinned.back_off_metres)*tune.px_per_m
			face((p+(Vector2(420,245)-p).normalized()*room*1.15-b).angle(),2.4,dt)
			drive(125.0*speed_mult,dt)
			b+=hv()*spd*dt
			move_clip()
			clamp_inside()
			if dp>=room or t<=0:go("assess",reaction+.8)
		"calm":
			drive(0.0,dt)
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
	note("gore")
	tactics.event("hit")
	hit_flag=true
	learn("charge" if st=="charge" else "hook",1.0)
	confidence=minf(1.0,confidence+.08)
	stress=maxf(0.0,stress-.2)
	charge_cd=tune.charge_gap*sty("gap")*(1.0+tune.charge_gap_tired*tired())
	if st=="charge":BullMoves.begin_toss(self)

func begin_hook():
	turn_dir=1.0 if ai.rng.randf()<.5 else -1.0
	hook_tell=minf(tell("hook"),.35)
	hook_cd=lerpf(1.8,.9,ai.aggression())
	hit_flag=false
	idle_t*=.5
	go("hook",.55)

func end_charge():
	# A miss. The bull saw which side the rider ended on and remembers it.
	note("miss")
	tactics.event("miss")
	var side=signf(hv().cross(rider-b))
	if side!=0.0 and b.distance_to(rider)<260.0:
		model.repeat=lerpf(model.repeat,1.0 if side==last_dodge else (.5 if last_dodge==0.0 else 0.0),lr())
		model.dodge=lerpf(model.dodge,side,lr())
		last_dodge=side
		model.n+=1
	learn("charge",-.6)
	confidence=maxf(0.0,confidence-.03)
	charge_cd=tune.charge_gap*sty("gap")*(1.0+tune.charge_gap_tired*tired())
	after_skid=true
	turn_dir=1.0 if ai.rng.randf()<.5 else -1.0
	events.append("skid")
	go("recover",.95+fatigue*.65)

# A rider who stays where he fell is no fight. Give him room, and in the end leave him.
func rider_fell(stayed:bool):
	falls_here=falls_here+1 if stayed else 1
	if falls_here>=int(pinned.leave_falls):let_be="escape"
	elif falls_here>=int(pinned.back_off_falls):let_be="back_off"
	else:let_be=""

func begin_escape():
	go("escape",.5)

func clamp_inside():
	b.y=clampf(b.y,Y_MIN,Y_MAX)
	b.x=minf(b.x,RING_X)
	b.x=maxf(b.x,GATE_X-40.0) if st!="emerge" else b.x

# --- Decision model. U_a = sum(w_i f_i) - C_a - R_a + L_a, plus hysteresis and a small minimum variation.
# Temperament weight from the bull's style. Missing entries leave the shared model unchanged.
func sty(k:String,d:float=1.0)->float:
	return float(style.get(k,d))

func trait_v(k:String)->float:
	match k:
		"iyal":return ai.aggression()
		"arivu":return ai.cunning()
		"grit":return grit
		"conf":return confidence
	return .5

func utility(a:String,f:Array)->float:
	var def:Dictionary=tune.actions.get(a,{})
	var temper=.5
	for k in def.get("temper",{}):temper+=float(def.temper[k])*(trait_v(k)-.5)
	var u=tune.w_effect*clampf(f[0],0,1)+tune.w_feasible*clampf(f[1],0,1)+tune.w_temper*clampf(temper,0,1)+tune.w_physio*clampf(f[2],0,1)
	u-=float(def.get("cost",0.0))*(.5+tired())+.3*clampf(f[3],0,1)
	u+=float(pref.get(a,0.0))+float(style.get("bias",{}).get(a,0.0))
	if a==act and act_t>=0.0:u+=tune.hysteresis*sty("commit")
	u+=ai.rng.randf()*(tune.min_variation+.05*(1.0-ai.cunning()))
	scores[a]=snappedf(u,.001)
	return u

# Feasible actions and their features [effect, feasibility, physiological fit, environmental risk], each 0..1.
func decide(p:Vector2,d:float,dp:float,a:float)->String:
	scores.clear()
	var ag=ai.aggression()
	var diff=absf(wrap_a(a+approach_off-h))
	var fd=front_diff(p)
	var tr=tired()
	var away=rider_v.dot((p-b).normalized()) if dp>1.0 else 0.0
	var miss=clampf(float(log.get("miss",0))-float(log.get("gore",0)),0,3)/3.0
	# Patience is temperament: a bold bull commits within seconds, a calm bull watches first.
	var urge=clampf(idle_t/(lerpf(tune.patience_calm,tune.patience_bold,ag)*sty("patience")),0,1)
	var wait=sty("wait",.5)
	var bored=.15*looks
	var in_range=d<250.0+90.0*ag and diff<.6
	var o=BullMoves.options(self,p)
	# A closing flank is pressure to leave, especially after a failed defence.
	if evade_cd<=0 and dp<185 and fd>.75 and alert>=.5 and stamina>.18:
		var pressure=clampf(-away/180.0,0,1)
		var space=ray_wall(b,Vector2.from_angle(open_arc(p)),false)
		if space>105 and (pressure>.15 or dp<110):
			o["evade"]=[.55+.3*pressure+.2*(1.0-ag)+.12*miss,space/180.0,stamina,0.0]
	o["approach"]=[clampf((d-200.0)/300.0,0,1)*.6+.1+.2*float(not in_range),1.0,1.0-.3*tr,0.0]
	if d>260.0 and stamina>.4:o["pursue"]=[clampf((d-260.0)/260.0,0,1)*.7+clampf(away/200.0,0,.3),1.0-diff/PI,stamina,0.0]
	o["observe"]=[.2+.35*float(d>380.0)+.3*tr+.25*float(looks==0)-.3*urge-bored,1.0,1.0,clampf(1.0-dp/160.0,0,1)]
	if diff>1.0:o["pivot"]=[clampf(diff/PI+.45,0,1),1.0,1.0,0.0]
	if in_range and charge_cd<=0.0 and stamina>tune.charge_min_stamina and balance>.5:
		# Room to stop beyond the rider: braking distance from charge speed.
		var need=pow(310.0*speed_mult,2)/(2.0*tune.brake)
		var room=ray_wall(p,(p-b).normalized(),false) if dp>1.0 else need
		o["charge"]=[clampf(1.0-absf(d-240.0)/260.0,0,1)*(1.0-clampf(rider_v.length()/400.0,0,.4))*(1.0-wait+wait*urge),1.0-diff/.6*.5,stamina*(1.0-.5*tr),clampf(1.0-room/need,0,1)]
		o["feint"]=[.25+.45*model.repeat+.2*miss-.2*feints,1.0,stamina,0.0]
	if in_range and displays<1:o["assess"]=[.3+.25*float(model.n<2)+.2*stress-.2*urge-bored,1.0,1.0,clampf(1.0-dp/140.0,0,1)]
	if mv.circ_cd<=0.0 and d>150.0 and d<420.0 and stamina>.35 and (charges>=1 or (sty("scout",0.0)>0.0 and looks>=1)):o["circle"]=[.3+.45*miss+.15*model.repeat,1.0,stamina,0.0]
	if hook_cd<=0.0 and ((dp<124.0*reach and fd>.78 and fd<1.5) or (dp<85.0 and fd<.9)):o["hook"]=[1.0-dp/(124.0*reach)*.4,1.0-fd/1.5*.5,1.0-.4*tr,0.0]
	if stamina<minf(.95,tune.rest_target*sty("thrift")) or fatigue>.45/sty("thrift"):o["recover"]=[clampf(tr*tr*1.2+(1.0-stamina)*.7,0,1),1.0,1.0,clampf(1.0-dp/200.0,0,1)]
	var spent=maxf(hunt_t/(hunt_limit*1.8),float(charges)/(max_charges*1.6))/sty("stay")
	if hunt_t>3.0:o["disengage"]=[clampf(spent*spent*.8+tr*.3+stress*(1.0-grit)*.4-confidence*.15,0,1),1.0,maxf(tr,spent),0.0]
	var best="approach"
	var bu=-INF
	var tac=foot_tactics(o.keys(),p)
	for k in o:
		# Commitment window: keep the current movement action for a minimum time.
		if act_t<tune.min_commit and k in ["approach","pursue"] and k!=act:continue
		var u=utility(k,o[k])
		if tac.has(k):
			u+=tac[k]
			scores[k]=snappedf(u,.001)
		# No inertia for hovering in charge range: the bull has to settle on something.
		if in_range and k=="approach" and act=="approach":u-=tune.hysteresis
		if u>bu:
			bu=u
			best=k
	return best

# Start the chosen action. Returns true when the bull left the stalk state.
func commit(pick:String,p:Vector2)->bool:
	last_pick=pick
	if pick!=act or not (pick in ["approach","pursue"]):note("act_"+pick)
	if pick in BullMoves.STRIKES:
		BullMoves.begin_strike(self,pick,p)
		return true
	match pick:
		"approach","pursue":
			if pick!=act:
				act=pick
				act_t=0.0
			return false
		"evade":
			begin_evade(p)
		"observe":
			looks+=1
			go("assess",reaction+.6)
		"assess":
			looks+=1
			displays=1
			after_display="stalk"
			enter_display()
		"charge":
			approach_off=0.0
			after_display="windup"
			displays=0
			if BullMoves.mv_intimidate(self):return true
			enter_display("root_ground" if ai.rng.randf()<root_chance() else "")
		"feint":
			force_feint=true
			charge_cd=maxf(charge_cd,.8)
			go("windup",tell("feint"))
		"circle":
			BullMoves.begin_circle(self,p)
		"hook":
			begin_hook()
			turn_dir=signf(wrap_a(ang_to(p)-h))
		"pivot":
			if plan_kick(p):return true
			turn_dir=1.0 if wrap_a(ang_to(p)+approach_off-h)>0 else -1.0
			go("pivot",.9)
		"recover":
			go("rest",lerpf(tune.rest_min,tune.rest_max,tired()))
		"disengage":
			begin_escape()
	return true

# A rider lingers at the blind flank. Choose kick, spin-and-hook or step away by the same scoring.
# Sample reachable arcs once on commitment. Keep the line through the blind spot.
func open_arc(p:Vector2)->float:
	var away=(b-p).normalized()
	var best=-INF
	var heading=h
	for offset in [-1.12,-.55,0.0,.55,1.12]:
		var dir=Vector2.from_angle(h+offset)
		var room=minf(ray_wall(b,dir,false),220.0)
		var score=room+100.0*dir.dot(away)+dir.dot(hv())*absf(spd)*.35
		if score>best:
			best=score
			heading=h+offset
	return heading

func start_step(retreat:Vector2):
	evade_cd=1.6+.6*tired()
	step_dir=retreat
	step_velocity=Vector2.ZERO
	stamina=maxf(0,stamina-.035)
	go("evade",.66)

func begin_evade(p:Vector2):
	evade_heading=open_arc(p)
	evade_cd=1.6+.6*tired()
	step_dir=Vector2.ZERO
	step_velocity=Vector2.ZERO
	if absf(spd)<20 and b.distance_to(p)<128:
		var side=Vector2(-sin(h),cos(h))
		var retreat=-hv() if front_diff(p)<.68 else side*signf((b-p).dot(side))
		if retreat!=Vector2.ZERO and ray_wall(b,retreat,false)>65:
			start_step(retreat)
			return
	go("evade",.84)

func react_blind(p:Vector2):
	var o={"counter":[.55+.25*confidence,1.0,1.0-.4*tired(),0.0],
		"evade":[.3+.4*stress+.3*clampf(float(model.grips)/3.0,0,1),clampf(wall_dist()/200.0,0,1),1.0,0.0]}
	if not BullMoves.busy(self) and mv.kick_cd<=0.0 and BullMoves.rear_zone(self,p):o["kick"]=[.8,1.0,1.0-.4*tired(),0.0]
	if evade_cd>0.0:o.erase("evade")
	var best="counter"
	var bu=-INF
	var tac=foot_tactics(o.keys(),p)
	for k in o:
		var u=utility(k,o[k])
		if tac.has(k):
			u+=tac[k]
			scores[k]=snappedf(u,.001)
		if u>bu:
			bu=u
			best=k
	last_react=best
	last_pick=best
	react_age=0.0
	note("act_"+best)
	if best=="kick" and plan_kick(p):return
	if best=="evade":
		begin_evade(p)
		return
	turn_dir=1.0 if wrap_a(ang_to(p)-h)>0 else -1.0
	go("counter",.5)

# --- Learning. Bounded EWMA updates from outcomes the bull can observe.
func lr()->float:
	return tune.learn_rate*(.5+adapt)*sty("adapt")

func learn(a:String,reward:float):
	var v=float(pref.get(a,0.0))
	pref[a]=clampf(v+lr()*(clampf(reward,-1,1)*tune.pref_max-v),-tune.pref_max,tune.pref_max)

# Versioned simulation state for replay or future network sync. Not persisted.
func snapshot()->Dictionary:
	return {"v":1,"b":b,"h":h,"spd":spd,"omega":omega,"st":st,"t":t,"act":act,"stamina":stamina,"fatigue":fatigue,
		"stress":stress,"balance":balance,"confidence":confidence,"charges":charges,"hunt_t":hunt_t,"rng":ai.rng.state,
		"pref":pref.duplicate(),"model":model.duplicate()}

# --- Fight AI hooks (bull_tactics.gd). Option names in decide() and react_blind() map onto the move data.
const FOOT_MOVES={"horn_lift":"horn_lift","shoulder_check":"shoulder_check","short_rush":"short_rush","charge":"charge","feint":"feint","circle":"circle","hook":"hook","kick":"kick","counter":"hook"}

# Tactical score for each available attack option, scaled by weights.foot_blend. Movement options get none.
func foot_tactics(options:Array,p:Vector2)->Dictionary:
	if not tactics.enabled():return {}
	var ids=[]
	var sides={}
	var side=1.0 if wrap_a(ang_to(p)-h)>=0.0 else -1.0
	for k in options:
		if FOOT_MOVES.has(k) and not FOOT_MOVES[k] in ids:
			ids.append(FOOT_MOVES[k])
			# On foot the side is set by where the player stands.
			sides[FOOT_MOVES[k]]=[side]
	if ids.is_empty():return {}
	tactics.pick("foot",ids,sides)
	var w=float(tactics.T.get("weights",{}).get("foot_blend",.8))
	var out={}
	for r in tactics.last.rows:
		for k in options:
			if FOOT_MOVES.get(k,"")==r.id:out[k]=w*r.total
	return out

# After a charge: press on only when a follow-up scores well against what the player is expected to do.
func wants_chain(p:Vector2,dp:float)->bool:
	if not tactics.enabled():return ai.rng.randf()<(.2+.65*ai.aggression())*(1.0-tired())
	var ids=["charge"]
	if dp<175.0 and front_diff(p)<1.2:ids.append("hook")
	var side=1.0 if wrap_a(ang_to(p)-h)>=0.0 else -1.0
	var pick=tactics.pick("foot",ids,{"hook":[side]})
	return pick.total>float(tactics.T.get("chain_threshold",.25))

func predicted()->Dictionary:
	return tactics.predict("hump" if st=="carry" else "foot")

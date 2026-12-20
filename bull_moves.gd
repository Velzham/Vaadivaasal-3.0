class_name BullMoves
extends RefCounted
# Additional displays, movement and attacks for the arena brain.
#   intimidate  posture, snort, paw. A long readable lock-on before a charge.
#   circle      pure-pursuit orbit around Veeran, then a marked charge.
#   kick        hind-leg kick at a rider who lingers behind the hips. Telegraphed, dodgeable.
#   toss        head toss after the horns connect (the arena launches the rider).
# State lives in brain.mv. BullRig layers the three strike poses over live foot placement.
# Units follow bull_brain.gd: px (50 px = 1 m), seconds, radians.
const STATES=["intimidate","circle","kick","toss"]
const CIRCLE_R=235.0        # the pursuit path cuts inside this (about 190 px); closing in opens a flank catch
const CIRCLE_SWEEP=4.4      # radians, about 250 degrees
const CIRCLE_MAX=6.0
const KICK_SCALE=.8         # kick_hind at 0.8x: tell 0.0-0.47 s, hoof out 0.47-0.63 s, 1.3 s total
const KICK_LEN=1.04
const KICK_ACTIVE=Vector2(.47,.63)
const KICK_BOX_F=Vector2(-120.0,-35.0)   # behind the hips, in the bull's frame
const KICK_BOX_L=36.0
const KICK_CD=3.5
const TOSS_LEN=1.25         # head_toss is 1.21 s
const GRACE=.7              # no new attack until the rider has been on his feet this long
# clip, seconds, start fade. Scale is clip length / seconds.
const INTIMIDATE=[["head_lower_raise",.85],["snort",.7],["paw_ground",1.1]]

static func start(b):
	b.mv={"strike_cd":0.0,"cooldowns":{},"side_speed":0.0,"flank_time":0.0,"kick_heading":0.0,"kick_ready":0.0,"recovery":0.0,"kick_cd":0.0,"circ_cd":0.0,"intim_cd":0.0,"et":0.0,"total":0.0,
		"ang":0.0,"sweep":0.0,"dir":1.0,"step":-1,"told":false,"hit":false}

static func timers(b,dt:float):
	for id in b.mv.cooldowns:b.mv.cooldowns[id]=maxf(0.0,b.mv.cooldowns[id]-dt)
	for k in ["strike_cd","recovery","kick_cd","circ_cd","intim_cd"]:b.mv[k]=maxf(0.0,b.mv[k]-dt)

# True while the rider is down or still getting his feet. The bull walks but does not attack.
static func busy(b)->bool:
	return b.mv.recovery>0.0

static func hold_speed(b,d:float,spd_t:float)->float:
	return 0.0 if d<240.0 else spd_t*.5

# Arena call when the rider is thrown or kicked. down = seconds until he stands.
static func rider_down(b,down:float):
	b.mv.recovery=down+GRACE

static func rear_zone(b,p:Vector2)->bool:
	var rel=p-b.b
	var f=rel.dot(b.hv())
	var l=absf(rel.cross(b.hv()))
	return f<-50.0 and l<KICK_BOX_L and rel.length()<=-KICK_BOX_F.x

# Hoof is out and the rider stands in the box behind the hips.
static func kick_hits(b,p:Vector2)->bool:
	if b.st!="kick" or not b.mv.hit:return false
	var rel=p-b.b
	var f=rel.dot(b.hv())
	# Strike on the committed side. Reach peaks with the extension at 0.55 s.
	var side=b.hv().cross(rel)*b.turn_dir
	var extension=1.0-smoothstep(.018,.085,absf(b.mv.et-.55))
	var reach=lerpf(83.0,-KICK_BOX_F.x,extension)
	return f>=-reach and f<=KICK_BOX_F.y and side>=-13.0 and side<=KICK_BOX_L

# Called from the blind-spot reaction. Returns true if a kick started.
static func try_kick(b,p:Vector2)->bool:
	if busy(b) or b.mv.kick_cd>0.0 or not rear_zone(b,p):return false
	b.mv.et=0.0
	b.mv.told=false
	b.mv.hit=false
	b.turn_dir=1.0 if b.hv().cross(p-b.b)>0 else -1.0
	b.set_clip("kick_hind",KICK_SCALE,.12)
	b.go("kick",KICK_LEN/KICK_SCALE)
	return true

# Called from stalk where a plain display would start. Returns true if another move began.
static func prelude(b,p:Vector2,d:float)->bool:
	if busy(b):return false
	var ag=b.ai.aggression()
	var cun=b.ai.cunning()
	var r=b.ai.rng.randf()
	# Circling needs one charge already behind it, so the first pass stays readable.
	var circle_p=(.08+.45*cun) if b.charges>=1 and b.mv.circ_cd<=0.0 else 0.0
	var intim_p=(.15+.35*ag) if b.mv.intim_cd<=0.0 else 0.0
	if r<circle_p:
		begin_circle(b,p)
		return true
	if r<circle_p+intim_p:
		begin_intimidate(b)
		return true
	return false

# Chosen with the charge: a bold bull postures first when the cooldown allows.
static func mv_intimidate(b)->bool:
	if busy(b) or b.mv.intim_cd>0.0 or b.ai.rng.randf()>=.15+.35*b.ai.aggression():return false
	begin_intimidate(b)
	return true

static func begin_intimidate(b):
	var total=0.0
	for s in INTIMIDATE:total+=s[1]
	b.mv.et=0.0
	b.mv.total=total
	b.mv.step=0
	b.mv.intim_cd=9.0
	b.root_mode=false
	var first=INTIMIDATE[0]
	b.set_clip(first[0],(b.clip_len.call(first[0]) if b.clip_len.is_valid() else 1.4)/first[1],.2)
	b.go("intimidate",total)

static func begin_circle(b,p:Vector2):
	var rel=b.b-p
	b.mv.ang=atan2(rel.y,rel.x)
	b.mv.sweep=0.0
	b.mv.dir=1.0 if b.ai.rng.randf()<.5 else -1.0
	b.mv.circ_cd=14.0
	b.move_clip()
	b.go("circle",CIRCLE_MAX)

# Horns connected. Brake and toss the head. The arena launches the rider.
static func begin_toss(b):
	b.chain=2
	b.hook_cd=maxf(b.hook_cd,1.2)
	b.go("toss",TOSS_LEN)
	b.events.append("toss_hit")

static func tick(b,dt:float,p:Vector2):
	var ag=b.ai.aggression()
	var hh=b.hv()
	match b.st:
		"intimidate":
			b.mv.et+=dt
			b.drive(0.0,dt)
			b.b+=hh*b.spd*dt
			if b.mv.et<1.55:b.face(b.ang_to(p),2.6,dt)
			var acc=0.0
			var idx=INTIMIDATE.size()-1
			for i in INTIMIDATE.size():
				acc+=INTIMIDATE[i][1]
				if b.mv.et<acc:
					idx=i
					break
			if idx!=b.mv.step:
				b.mv.step=idx
				var name=INTIMIDATE[idx][0]
				var l=b.clip_len.call(name) if b.clip_len.is_valid() else 1.4
				b.set_clip(name,l/INTIMIDATE[idx][1],.2)
			if b.b.distance_to(p)<95.0 and b.front_diff(p)<.9 and b.hook_cd<=0.0:
				return b.begin_hook()
			if b.t<=0.0:
				b.displays=0
				b.go("windup",b.tell("charge"))
		"circle":
			var rel=b.b-p
			var th=atan2(rel.y,rel.x)
			b.mv.sweep+=maxf(0.0,BullBrain.wrap_a(th-b.mv.ang)*b.mv.dir)
			b.mv.ang=th
			var lead=th+b.mv.dir*.5
			var tgt=p+Vector2(cos(lead),sin(lead))*CIRCLE_R
			tgt=Vector2(clampf(tgt.x,BullBrain.GATE_X,BullBrain.RING_X-40.0),clampf(tgt.y,BullBrain.Y_MIN+20.0,BullBrain.Y_MAX-20.0))
			b.face((tgt-b.b).angle(),3.6,dt)
			b.drive(lerpf(190.0,260.0,ag)*b.speed_mult,dt)
			b.b+=hh*b.spd*dt
			b.clamp_inside()
			b.move_clip()
			if rel.length()>CIRCLE_R*1.9:
				b.go("stalk")
			elif b.mv.sweep>=CIRCLE_SWEEP or b.t<=0.0:
				b.feints=1
				# After a circle the bull resets its whole stance: full tell, whatever its aggression.
				b.go("windup",b.tell("charge",BullMoveset.tell_scale("circle_s"),0.0))
		"kick":
			b.mv.et+=dt
			b.drive(0.0,dt)
			b.b+=hh*b.spd*dt
			b.clamp_inside()
			b.set_clip("kick_hind",KICK_SCALE,.12)
			if not b.mv.told:
				b.mv.told=true
				b.events.append("kick_tell")
			var open=b.mv.et>=KICK_ACTIVE.x and b.mv.et<=KICK_ACTIVE.y
			if open and not b.mv.hit:b.events.append("kick_hit")
			b.mv.hit=open
			if b.t<=0.0:
				b.mv.kick_cd=KICK_CD
				b.hook_cd=maxf(b.hook_cd,1.0)
				b.mv.hit=false
				b.go("stalk")
		"toss":
			b.drive(0.0,dt)
			b.b+=hh*b.spd*dt
			b.clamp_inside()
			b.set_clip("head_toss",1.0,.08)
			if b.t<=0.0:
				b.after_skid=true
				b.go("recover",.5)

# Close attacks run on the same clock for AI, collision and pose sampling.
const STRIKES=["horn_lift","shoulder_check","short_rush"]

static func options(b,p:Vector2)->Dictionary:
	var result={}
	if busy(b) or b.mv.strike_cd>0.0 or b.hook_cd>0.0 or b.alert<.5 or b.balance<.48:return result
	var rel=p-b.b
	var f=rel.dot(b.hv())
	var l=absf(rel.cross(b.hv()))
	var fit=1.0-b.tired()
	for id in STRIKES:
		var m=BullMoveset.move(id)
		if b.stamina<m.stamina+.16 or b.mv.cooldowns.get(id,0.0)>0.0:continue
		if rel.length()>m.reach*BullMoveset.PX_PER_M:continue
		match id:
			"horn_lift":
				if f>=42 and b.front_diff(p)<deg_to_rad(m.angle) and b.spd<95 and b.wall_dist()>50:
					result[id]=[.95,1.0,fit,0.0]
			"shoulder_check":
				var side=b.hv().orthogonal()*signf(rel.cross(b.hv()))
				if f>=-8 and f<=36 and l>=25 and l<=50 and b.spd<62 and b.ray_wall(b.b,side,false)>48:
					result[id]=[1.0,1.0,fit,0.0]
			"short_rush":
				if f>=100 and b.front_diff(p)<deg_to_rad(m.angle) and b.wall_dist()>190 and b.spd<155:
					result[id]=[.83+.16*b.ai.aggression(),.95,fit,0.0]
	return result

static func begin_strike(b,id:String,p:Vector2):
	var timing=BullMoveset.timing(id)
	b.mv.et=0.0
	b.mv.warn=b.tell(id)
	b.mv.end_hit=b.mv.warn+timing.active
	b.mv.total=b.mv.end_hit+timing.recovery
	b.mv.hit=false
	b.mv.lateral=0.0
	b.mv.side_speed=0.0
	b.root_mode=false
	b.mv.cooldowns[id]=BullMoveset.move(id).cooldown
	b.mv.strike_cd=b.mv.total+1.1
	b.turn_dir=1.0 if b.hv().cross(p-b.b)>=0.0 else -1.0
	b.hit_flag=false
	b.idle_t=0.0
	b.last_pick=id
	b.stamina=maxf(0.0,b.stamina-BullMoveset.move(id).stamina)
	b.go(id,b.mv.total)
	b.set_clip("load",1.0,.12)

static func strike_tick(b,dt:float):
	b.mv.et+=dt
	var elapsed=float(b.mv.et)
	var open=elapsed>=b.mv.warn and elapsed<b.mv.end_hit
	if open and not b.mv.hit:b.events.append("strike_push")
	b.mv.hit=open
	var target=0.0
	if b.st=="shoulder_check":
		# A short lateral step. The line is locked from the first warning.
		var u=smoothstep(b.mv.warn-.09,b.mv.end_hit,elapsed)
		var shift=17.0*u*b.turn_dir
		var side=Vector2(-b.hv().y,b.hv().x)
		b.b+=side*(shift-b.mv.lateral)
		b.mv.side_speed=(shift-b.mv.lateral)/dt
		b.mv.lateral=shift
	elif b.st=="short_rush":
		if elapsed>=b.mv.warn-.11 and elapsed<b.mv.end_hit-.16:target=225.0
	elif elapsed>=b.mv.warn-.13 and elapsed<b.mv.end_hit-.05:
		target=73.0
	b.drive(target,dt)
	b.b+=b.hv()*b.spd*dt
	b.clamp_inside()
	b.still_clip("load",1.0,.1)
	if b.t<=0.0:
		if not b.hit_flag:
			b.learn(b.st,-.35)
			b.tactics.event("miss")
		b.mv.hit=false
		b.hook_cd=maxf(.8,b.hook_cd)
		b.go("assess",b.reaction*.65)

static func strike_hits(b,p:Vector2,horn_contact:bool)->bool:
	if not b.st in STRIKES or not b.mv.hit or b.hit_flag or busy(b):return false
	if b.st!="shoulder_check":return horn_contact
	var rel=p-b.b
	var along=rel.dot(b.hv())
	var lateral=b.hv().cross(rel)*b.turn_dir
	return along>=-8 and along<=36 and lateral>=0 and lateral<=36.0

class_name BullMoves
extends RefCounted
# Four extra bull behaviours, kept out of bull_brain.gd so the brain only needs small hooks.
#   intimidate  posture, snort, paw. A long readable lock-on before a charge.
#   circle      pure-pursuit orbit around Veeran, then a marked charge.
#   kick        hind-leg kick at a rider who lingers behind the hips. Telegraphed, dodgeable.
#   toss        head toss after the horns connect (the arena launches the rider).
# State lives in brain.mv (a Dictionary). Every clip already exists in bull/clips_trellis.glb.
# Units follow bull_brain.gd: px (50 px = 1 m), seconds, radians.
const STATES=["intimidate","circle","kick","toss"]
const CIRCLE_R=235.0        # the pursuit path cuts inside this (about 190 px); closing in opens a flank catch
const CIRCLE_SWEEP=4.4      # radians, about 250 degrees
const CIRCLE_MAX=6.0
const KICK_SCALE=.8         # kick_hind at 0.8x: tell 0.0-0.41 s, hoof out 0.41-0.63 s, 1.3 s total
const KICK_LEN=1.04
const KICK_ACTIVE=Vector2(.41,.63)
const KICK_BOX_F=Vector2(-175.0,-35.0)   # behind the hips, in the bull's frame
const KICK_BOX_L=55.0
const KICK_CD=3.5
const TOSS_LEN=1.25         # head_toss is 1.21 s
const GRACE=.7              # no new attack until the rider has been on his feet this long
# clip, seconds, start fade. Scale is clip length / seconds.
const INTIMIDATE=[["head_lower_raise",.85],["snort",.7],["paw_ground",1.1]]

static func start(b):
	b.mv={"recovery":0.0,"kick_cd":0.0,"circ_cd":0.0,"intim_cd":0.0,"et":0.0,"total":0.0,
		"ang":0.0,"sweep":0.0,"dir":1.0,"step":-1,"told":false,"hit":false}

static func timers(b,dt:float):
	for k in ["recovery","kick_cd","circ_cd","intim_cd"]:b.mv[k]=maxf(0.0,b.mv[k]-dt)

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
	return f<-50.0 and l<60.0 and rel.length()<160.0

# Hoof is out and the rider stands in the box behind the hips.
static func kick_hits(b,p:Vector2)->bool:
	if b.st!="kick" or not b.mv.hit:return false
	var rel=p-b.b
	var f=rel.dot(b.hv())
	var l=absf(rel.cross(b.hv()))
	return f>=KICK_BOX_F.x and f<=KICK_BOX_F.y and l<=KICK_BOX_L

# Called from the blind-spot reaction. Returns true if a kick started.
static func try_kick(b,p:Vector2)->bool:
	if busy(b) or b.mv.kick_cd>0.0 or not rear_zone(b,p):return false
	b.mv.et=0.0
	b.mv.told=false
	b.mv.hit=false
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
			b.face(b.ang_to(p),2.6,dt)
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

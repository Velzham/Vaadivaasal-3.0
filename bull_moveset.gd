class_name BullMoveset
extends RefCounted
# Data for the bull's fighting moves, read from res://data/bull_moveset.json.
# Edit the JSON to tune timings, reach, payoffs and tells. No code change needed.
# Units: seconds, metres, degrees. Payoff is from the bull's side, -1..1. null = not possible in that phase.

const PATH="res://data/bull_moveset.json"
const FIELDS=["phase","sided","windup","active","recovery","reach","angle","stamina","tell","tell_clips","beats","loses_to","chains_into"]
const PX_PER_M=50.0

static var _data:Dictionary={}
static var errors:PackedStringArray=[]

static func data()->Dictionary:
	if _data.is_empty():reload()
	return _data

static func reload():
	errors.clear()
	var text=FileAccess.get_file_as_string(PATH)
	var parsed=JSON.parse_string(text) if text!="" else null
	if not parsed is Dictionary:
		errors.append("cannot read "+PATH)
		_data={"moves":{},"payoff":{},"player_actions":[],"phase_actions":{},"tell":{"min_s":.18,"skill_scale_min":.6}}
		return
	_data=parsed
	validate()
	for e in errors:push_warning("BullMoveset: "+e)

static func moves()->Dictionary:return data().get("moves",{})
static func move(id:String)->Dictionary:return moves().get(id,{})
static func actions()->Array:return data().get("player_actions",[])
static func phase_actions(phase:String)->Array:return data().get("phase_actions",{}).get(phase,[])

# Timing for the phase the move runs in: a "hump" block overrides the foot values.
static func timing(id:String,phase:String="foot")->Dictionary:
	var m=move(id)
	var o:Dictionary=m.get(phase,{}) if m.get(phase) is Dictionary else {}
	return {"windup":float(o.get("windup",m.get("windup",0.0))),"active":float(o.get("active",m.get("active",0.0))),
		"recovery":float(o.get("recovery",m.get("recovery",0.0)))}

# Sided moves are stored aimed at the bull's right. Mirror the player's action for a move aimed left.
static func mirror(action:String)->String:
	return {"dodge_l":"dodge_r","dodge_r":"dodge_l","lean_l":"lean_r","lean_r":"lean_l"}.get(action,action)

# Payoff for the bull of move id against one player action. side = +1 aimed right, -1 aimed left.
# Returns NAN when the action is impossible in that phase.
static func payoff(id:String,action:String,side:float=1.0)->float:
	var row:Dictionary=data().get("payoff",{}).get(id,{})
	var a=mirror(action) if side<0.0 and bool(move(id).get("sided",false)) else action
	var v=row.get(a)
	return NAN if v==null else float(v)

# Visible tell length. Shrinks with skill 0..1, never below the floor and never zero.
static func tell_time(id:String,skill:float,phase:String="foot",scale:float=1.0)->float:
	var t=data().get("tell",{})
	var diff=float(t.get("difficulty",{}).get(str(data().get("tactics",{}).get("difficulty","normal")),1.0))
	var w=timing(id,phase).windup*lerpf(1.0,float(t.get("skill_scale_min",.6)),clampf(skill,0,1))*diff*scale
	return maxf(w,maxf(float(t.get("min_s",.18)),.05))

# Context scale for a tell, from the tell block (circle_s, chain_s).
static func tell_scale(key:String)->float:
	return float(data().get("tell",{}).get(key,1.0))

static func validate():
	var acts:Array=_data.get("player_actions",[])
	var mv:Dictionary=_data.get("moves",{})
	var pay:Dictionary=_data.get("payoff",{})
	for id in BullMoves.STRIKES:
		if float(mv.get(id,{}).get("cooldown",0))<=0.0:errors.append("%s: missing strike or cooldown"%id)
	var floor_s=float(_data.get("tell",{}).get("min_s",0.0))
	if floor_s<=0.0:errors.append("tell.min_s must be above zero")
	for id in mv:
		var m:Dictionary=mv[id]
		for f in FIELDS:
			if not m.has(f):errors.append("%s: missing %s"%[id,f])
		for k in ["windup","active","recovery"]:
			if float(m.get(k,0.0))<0.0:errors.append("%s: negative %s"%[id,k])
		if float(m.get("windup",0.0))<=0.0:errors.append("%s: windup must be above zero (every move needs a tell)"%id)
		if str(m.get("tell","")).strip_edges()=="":errors.append("%s: empty tell"%id)
		for p in m.get("phase",[]):
			if not _data.get("phase_actions",{}).has(p):errors.append("%s: unknown phase %s"%[id,p])
		for k in ["beats","loses_to"]:
			for a in m.get(k,[]):
				if not a in acts:errors.append("%s: %s lists unknown action %s"%[id,k,a])
		for c in m.get("chains_into",[]):
			if not mv.has(c):errors.append("%s: chains into unknown move %s"%[id,c])
		if not pay.has(id):
			errors.append("%s: no payoff row"%id)
			continue
		var row:Dictionary=pay[id]
		for p in m.get("phase",[]):
			for a in _data.get("phase_actions",{}).get(p,[]):
				if row.get(a)==null:errors.append("%s: payoff missing for %s"%[id,a])
				elif absf(float(row[a]))>1.0:errors.append("%s: payoff %s out of -1..1"%[id,a])
		# beats / loses_to must agree with the payoff sign.
		for a in m.get("beats",[]):
			if row.get(a)!=null and float(row[a])<=0.0:errors.append("%s: beats %s but payoff is %.2f"%[id,a,float(row[a])])
		for a in m.get("loses_to",[]):
			if row.get(a)!=null and float(row[a])>=0.0:errors.append("%s: loses to %s but payoff is %.2f"%[id,a,float(row[a])])

# ------------------------------------------------------------------ reading the live fight

# Which of the moves the brain is running now, its phase and its aimed side. Empty id = moving or watching.
static func current(brain)->Dictionary:
	if brain==null:return {"id":"","part":"","side":1.0,"t":0.0}
	var st:String=brain.st
	var side=float(brain.turn_dir) if absf(brain.turn_dir)>0.0 else 1.0
	if st in BullMoves.STRIKES:
		var part="windup" if brain.mv.et<brain.mv.warn else "active" if brain.mv.hit else "recovery"
		return {"id":st,"part":part,"side":side,"t":brain.mv.et}
	match st:
		"display","intimidate":
			if brain.after_display=="windup" or st=="intimidate":return {"id":"charge","part":"windup","side":side,"t":0.0}
		"windup":return {"id":"feint" if brain.force_feint else "charge","part":"windup","side":side,"t":brain.t}
		"charge":return {"id":"charge","part":"active","side":side,"t":brain.t}
		"toss":return {"id":"charge","part":"hit","side":side,"t":brain.t}
		"hook":
			var part="windup" if brain.t>.42 else ("active" if brain.t>.1 else "recovery")
			return {"id":"hook","part":part,"side":side,"t":brain.t}
		"counter":return {"id":"hook","part":"windup","side":side,"t":brain.t}
		"kick":
			var et=float(brain.mv.get("et",0.0))
			var part="windup" if et<BullMoves.KICK_ACTIVE.x else ("active" if et<=BullMoves.KICK_ACTIVE.y else "recovery")
			# The kick is aimed at the player's side of the hips.
			return {"id":"kick","part":part,"side":side,"t":et}
		"circle":return {"id":"circle","part":"active","side":float(brain.mv.get("dir",1.0)),"t":brain.t}
		"recover":
			if brain.after_skid or brain.leaving:return {"id":"charge","part":"recovery","side":side,"t":brain.t}
			return {"id":"hook","part":"recovery","side":side,"t":brain.t}
		"carry":
			if brain.ev_kind!="":
				var e=float(brain.ev_t)
				var part="windup" if e<BullBrain.TELE else ("active" if e<BullBrain.TELE+BullBrain.ACT else "recovery")
				return {"id":brain.ev_kind,"part":part,"side":side,"t":e}
	return {"id":"","part":"","side":side,"t":0.0}

# What the player is doing now, in the bull's frame. Right = Vector2(-sin h, cos h), the bull's right side.
# move: input direction (arena px space), vel: player velocity px/s, dashing: dodge active, dash_dir: dodge direction,
# grabbing: grab key held or a catch in progress.
static func classify(brain,p:Vector2,move:Vector2,vel:Vector2,dashing:bool,dash_dir:Vector2,grabbing:bool,on_hump:bool)->String:
	if brain==null:return "idle"
	var fwd=brain.hv()
	var right=Vector2(-fwd.y,fwd.x)
	if on_hump:
		if move.length()<.3:return "idle"
		var m=move.normalized()
		var side=m.dot(right)
		var ahead=m.dot(fwd)
		if absf(side)>=absf(ahead):return "lean_r" if side>0.0 else "lean_l"
		return "lean_fwd" if ahead>0.0 else "idle"
	if dashing:return "dodge_r" if dash_dir.dot(right)>0.0 else "dodge_l"
	if grabbing:return "grab"
	var to_bull=brain.b-p
	if to_bull.length()<1.0 or vel.length()<30.0:return "idle"
	var closing=vel.dot(to_bull.normalized())
	if closing>40.0:return "approach"
	if closing<-40.0:return "retreat"
	return "idle"

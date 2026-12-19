# Scripted Veeran dummy in the real arena. Same seed, bull, start and inputs give comparable runs.
# VV_NO_SAVE=1 godot --path . --fixed-fps 30 [--write-movie out.avi] -s tests/bull_review.gd
# Env: STYLE=fierce|cunning|loyal|iron|balanced, UYIR=udal,iyal,arivu,uravu, SEED, SECONDS,
#      DODGE=left|right|alt|none, DODGE_TTI=seconds before contact, HOME=x,y, GRIP=1 (grab from the flank when catchable), OUT=path prefix.
extends SceneTree

var a
var gs
var tick=0
var style=OS.get_environment("STYLE")
var seed_v=int(OS.get_environment("SEED")) if OS.get_environment("SEED")!="" else 42
var seconds=float(OS.get_environment("SECONDS")) if OS.get_environment("SECONDS")!="" else 30.0
var dodge=OS.get_environment("DODGE") if OS.get_environment("DODGE")!="" else "left"
var dodge_tti=float(OS.get_environment("DODGE_TTI")) if OS.get_environment("DODGE_TTI")!="" else .30
var want_grip=OS.get_environment("GRIP")=="1"
var out=OS.get_environment("OUT")
var home=Vector2(560,245)
var flip=1.0
var rows=PackedStringArray()
var m={"charges":0,"hits":0,"dodges":0,"max_spd":0.0,"max_acc":0.0,"max_dec":0.0,"max_turn_fast":0.0,"max_lat":0.0,"max_jump":0.0,"states":{},"charge_t":[],"first_third_spd":0.0,"last_third_spd":0.0}
var prev={}
var prev_st=""
var done=false

func _initialize():
	if OS.get_environment("VV_NO_SAVE")!="1":
		push_error("Set VV_NO_SAVE=1")
		quit(1)
		return
	if OS.get_environment("HOME_POS")!="":
		var hp=OS.get_environment("HOME_POS").split(",")
		home=Vector2(float(hp[0]),float(hp[1]))
	physics_frame.connect(step)

func setup():
	gs=root.get_node("GameState")
	var bull=gs.assigned_bull()
	if style!="":bull.personality=style
	if OS.get_environment("UYIR")!="":
		var u=OS.get_environment("UYIR").split(",")
		for i in 4:bull[["udal","iyal","arivu","uravu"][i]]=int(u[i])
	a=load("res://arena.tscn").instantiate()
	root.add_child(a)

func step():
	if done:return
	tick+=1
	if tick==1:
		setup()
		return
	if tick==3:
		a.ai.rng.seed=seed_v
		a.ready_to_start=false
		return
	var br=a.brain
	if br==null:return
	var dt=1.0/120.0
	var t=tick*dt
	var p:Vector2=a.p
	var b:Vector2=br.b
	var dir=Vector2.ZERO
	var down=a.fall_t>0 or a.getup_t>0
	if not a.caught and not down:
		if br.st=="charge" and p.distance_to(b)-90.0<dodge_tti*maxf(br.spd,60.0) and (p-b).dot(br.hv())>0.0 and a.cooldown<=0 and dodge!="none":
			var hn=br.hv()
			var nn=Vector2(-hn.y,hn.x)
			var side=1.0 if dodge=="left" else (-1.0 if dodge=="right" else flip)
			dir=nn*side
			a.touch.dash_req=true
			flip=-flip
			m.dodges+=1
		elif want_grip and br.catchable(p):
			a.touch.grip=true
		elif p.distance_to(home)>30.0 and not (br.st in ["charge","windup"]):
			dir=(home-p).normalized()
	if a.caught:
		a.touch.grip=br.ev_kind=="" or (br.ev_t>.17 and br.ev_t<.36) or br.ev_t>.55
		dir=br.threat_vec if br.threat>0 else Vector2.ZERO
	a.touch.move=BroadcastCam.world_to_screen(dir) if dir!=Vector2.ZERO else Vector2.ZERO
	# Measurements from observable motion only.
	if prev.has("b") and br.st!="emerge" or prev.has("b") and br.t<=0:
		var v=(b-prev.b)/dt
		var acc=(br.spd-prev.spd)/dt
		var turn=absf(BullBrain.wrap_a(br.h-prev.h))/dt
		m.max_spd=maxf(m.max_spd,br.spd)
		m.max_acc=maxf(m.max_acc,acc)
		m.max_dec=maxf(m.max_dec,-acc)
		m.max_jump=maxf(m.max_jump,(b-prev.b).length())
		if br.spd>200.0:
			m.max_turn_fast=maxf(m.max_turn_fast,turn)
			m.max_lat=maxf(m.max_lat,turn*br.spd)
		if t<seconds/3.0:m.first_third_spd=maxf(m.first_third_spd,br.spd)
		elif t>seconds*2.0/3.0:m.last_third_spd=maxf(m.last_third_spd,br.spd)
	if br.st!=prev_st:
		m.states[br.st]=m.states.get(br.st,0)+1
		if br.st=="charge":
			m.charges+=1
			m.charge_t.append(snappedf(t,.01))
		if br.st=="toss" or (br.st=="recover" and prev_st=="hook" and down):m.hits+=1
		prev_st=br.st
	prev={"b":b,"spd":br.spd,"h":br.h}
	if tick%4==0:
		rows.append("%.3f,%.1f,%.1f,%.3f,%.1f,%s,%.1f,%.1f,%.3f,%.3f" % [t,b.x,b.y,br.h,br.spd,br.st,p.x,p.y,br.fatigue,br.get("stamina") if br.get("stamina")!=null else -1.0])
	if t>=seconds or a.result_shown:
		finish(br,t)

func finish(br,t:float):
	done=true
	m["seconds"]=snappedf(t,.01)
	m["outcome"]=a.outcome
	m["fatigue"]=snappedf(br.fatigue,.001)
	m["style"]=style
	m["seed"]=seed_v
	m["dodge"]=dodge
	m["units"]="px, 50 px = 1 m"
	for k in ["max_spd","max_acc","max_dec","max_turn_fast","max_lat","max_jump","first_third_spd","last_third_spd"]:m[k]=snappedf(m[k],.01)
	if br.get("pref")!=null:m["pref"]=br.pref
	if br.get("model")!=null:m["model"]=br.model
	print("REVIEW ",JSON.stringify(m))
	if out!="":
		var f=FileAccess.open(out+".csv",FileAccess.WRITE)
		f.store_line("t,bx,by,h,spd,st,px,py,fatigue,stamina")
		for r in rows:f.store_line(r)
		f.close()
		f=FileAccess.open(out+".json",FileAccess.WRITE)
		f.store_string(JSON.stringify(m,"  "))
		f.close()
	quit()

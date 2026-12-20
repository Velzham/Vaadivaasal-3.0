# Scripted Veeran dummy in the real arena. Same seed, bull, start and inputs give comparable runs.
# VV_NO_SAVE=1 godot --path . --fixed-fps 30 [--write-movie out.avi] -s tests/bull_review.gd
# Env: STYLE=fierce|cunning|loyal|iron|balanced, UYIR=udal,iyal,arivu,uravu, SEED, SECONDS,
#      DODGE=left|right|alt|none, DODGE_TTI=seconds before contact, HOME=x,y, GRIP=1 (catch attempt as the charge passes), LEAN_DELAY=s (rider reaction in the grip fight), OUT=path prefix.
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
var prev_st2=""
var done=false
var catching=false
var catch_side=Vector2.ZERO
var lean_delay=float(OS.get_environment("LEAN_DELAY")) if OS.get_environment("LEAN_DELAY")!="" else 0.0
var min_stamina=1.0
# Hoof contact, gait and capture diagnostics.
const HOOVES=["fN_hoof","fF_hoof","hN_hoof","hF_hoof"]
var hoof_prev={}
var hoof_now={}
var hoof_frame=-1
var body_prev=Vector3.INF
var hoof_s=[]            # [hoof index, height, horizontal speed m/s, bucket]
var gait=""
var gait_t=0.0
var gait_min=INF
var gait_changes=0
var gait_where=""
var brakes=[]            # [v0 m/s, measured m, v2/2a m]
var brake_v0=0.0
var brake_from=Vector2.ZERO
var no_draw=0
var forced=0
var frames=0
var low_fps=0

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
	a.bull_skel.skeleton_updated.connect(hooves)
	# Capture only: macOS stops drawing a covered or off-Space window, and Movie Maker then repeats the
	# stale frame while the simulation continues. Force the draw so the recording does not depend on
	# window visibility. The window is not raised, so the user's desktop is left alone.
	process_frame.connect(func():
		frames+=1
		if not DisplayServer.window_can_draw():
			no_draw+=1
			if OS.has_feature("movie"):
				RenderingServer.force_draw(false)
				forced+=1
		if Engine.get_frames_per_second()<5.0:low_fps+=1)

func bucket(br)->String:
	if br.st in ["pivot","counter"]:return "pivot"
	if br.st=="carry":return "carry"
	if br.st in ["recover","brake","toss"] and br.spd>20.0:return "brake"
	if br.spd>240.0:return "gallop"
	if br.spd>105.0:return "trot"
	if br.spd>20.0:return "walk"
	return "stand"

# Final joint positions after IK. Horizontal hoof travel while the hoof is on the sand is sliding.
func hooves():
	if a==null or a.brain==null or done or not a.bull.visible:return
	var sk=a.bull_skel
	var dt=get_root().get_process_delta_time()
	# The skeleton can update more than once per frame. Sample the last update of the previous frame.
	if dt<=0.0 or hoof_frame==frames:
		for i in 4:hoof_now[i]=sk.global_transform*sk.get_bone_global_pose(sk.find_bone(HOOVES[i])).origin
		return
	hoof_frame=frames
	var bk=bucket(a.brain)
	# Body travel this frame, to tell a hoof that swings forward under the body from one that is planted.
	var body:Vector3=a.bull.global_position
	var bd=(body-body_prev) if body_prev!=Vector3.INF else Vector3.ZERO
	body_prev=body
	var fwd=Vector3(a.hvw.x,0,a.hvw.z)
	for i in 4:
		if hoof_now.has(i) and hoof_prev.has(i):
			var d=hoof_now[i]-hoof_prev[i]
			hoof_s.append([i,hoof_now[i].y,Vector2(d.x,d.z).length()/dt,bk,absf(d.y)/dt,a.brain.st,("lock" if ("planted" in a.emph and a.emph.planted[i]) else ("step" if a.emph.plant_weight>0 else "free")),a.brain.spd*.02,(d-bd).dot(fwd)/dt])
		if hoof_now.has(i):hoof_prev[i]=hoof_now[i]
		hoof_now[i]=sk.global_transform*sk.get_bone_global_pose(sk.find_bone(HOOVES[i])).origin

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
		if want_grip and (catching or (br.st=="charge" and p.distance_to(b)<90.0+.26*br.spd)):
			# Catch attempt, as in tests/round_catch.gd: step off the line and hold the grab as the bull passes.
			if not catching:
				catching=true
				catch_side=br.hv().orthogonal()*(1.0 if (p-b).dot(br.hv().orthogonal())>=0.0 else -1.0)
			dir=catch_side
			a.touch.grip=true
			if br.st!="charge":
				catching=false
				a.touch.grip=false
		elif br.st=="charge" and p.distance_to(b)-90.0<dodge_tti*maxf(br.spd,60.0) and (p-b).dot(br.hv())>0.0 and a.cooldown<=0 and dodge!="none":
			var hn=br.hv()
			var nn=Vector2(-hn.y,hn.x)
			var side=1.0 if dodge=="left" else (-1.0 if dodge=="right" else flip)
			dir=nn*side
			a.touch.dash_req=true
			flip=-flip
			m.dodges+=1
		elif p.distance_to(home)>30.0 and not (br.st in ["charge","windup"]):
			dir=(home-p).normalized()
	if a.caught:
		catching=false
		a.touch.grip=br.ev_kind=="" or (br.ev_t>.17 and br.ev_t<.36) or br.ev_t>.55
		# Rider skill: lean only after a reaction delay from the start of the telegraph.
		dir=br.threat_vec if br.threat>0 and br.ev_t>=lean_delay else Vector2.ZERO
		min_stamina=minf(min_stamina,a.stamina)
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
	# Gait clip dwell: short dwell means flicker between gaits.
	var g=br.clip if br.clip in ["walk","trot","dash"] else ""
	gait_t+=dt
	if g!=gait:
		if gait!="" and g!="":
			if gait_t<gait_min:
				gait_min=gait_t
				gait_where="%s>%s in %s at %.2f s" % [gait,g,br.st,t]
			gait_changes+=1
		gait=g
		gait_t=0.0
	# Braking episodes after a charge: measured stopping distance against v2 / (2 a).
	if br.st=="recover" and prev_st2=="charge":
		brake_v0=br.spd
		brake_from=b
	if brake_v0>0.0 and br.spd<=1.0:
		brakes.append([snappedf(brake_v0/50.0,.01),snappedf(b.distance_to(brake_from)/50.0,.01),snappedf(brake_v0*brake_v0/(2.0*425.0)/50.0,.01)])
		brake_v0=0.0
	prev_st2=br.st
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
	# Stance phase: the hoof is within 2.5 cm of its ground level (5th percentile height) and is not rising
	# or falling faster than 0.35 m/s. Everything else is swing. Stance travel is sliding; swing travel is stride.
	var hs=[[],[],[],[]]
	for r in hoof_s:hs[r[0]].append(r[1])
	var low=[0.0,0.0,0.0,0.0]
	for i in 4:
		hs[i].sort()
		if hs[i].size()>0:low[i]=hs[i][int(hs[i].size()*.05)]
	m["hoof_ground_m"]=low.map(func(x):return snappedf(x,.001))
	var by={}
	var by_st={}
	var swing=[]
	var low_only=[]
	var low_moving=[]
	for r in hoof_s:
		var is_low=r[1]<=low[r[0]]+.025 and r[4]<.35
		if is_low:
			low_only.append(r[2])
			if not (r[3] in ["stand","carry"]):low_moving.append(r[2])
		# Stance: on the sand and not swinging forward under the body. A low hoof that travels forward
		# faster than the body is the start or end of a stride, not a slide.
		if is_low and r[8]<.3:
			for key in [r[3],"all","moving" if not (r[3] in ["stand","carry"]) else "still"]:
				if not by.has(key):by[key]=[]
				by[key].append(r[2])
			for key in [r[5],r[5]+"/"+r[6]]:
				if not by_st.has(key):by_st[key]=[]
				by_st[key].append(r[2])
		else:swing.append(r[2])
	var stat=func(v:Array):
		v.sort()
		var sum=0.0
		for x in v:sum+=x
		return {"n":v.size(),"mean":snappedf(sum/maxi(v.size(),1),.001),"p95":snappedf(v[int(v.size()*.95)] if v.size()>0 else 0.0,.001)}
	var slide={}
	for k in by:slide[k]=stat.call(by[k])
	m["hoof_slide_mps"]=slide
	var sst={}
	for k in by_st:sst[k]=stat.call(by_st[k])
	m["stance_slide_by_state"]=sst
	m["swing_mps"]=stat.call(swing)
	m["low_hoof_any_motion_mps"]={"all":stat.call(low_only),"moving":stat.call(low_moving)}
	m["gait_changes"]=gait_changes
	m["gait_min_dwell"]=snappedf(gait_min,.01) if gait_min<INF else -1.0
	m["gait_where"]=gait_where
	m["brakes"]=brakes
	m["capture"]={"frames":frames,"no_draw":no_draw,"forced_draws":forced,"low_fps":low_fps}
	m["lean_delay"]=lean_delay
	m["min_grip_stamina"]=snappedf(min_stamina,.01)
	m["grips"]=a.grips
	m["survived"]=a.best_events
	m["knockdowns"]=a.knockdowns
	m["acts"]={}
	for k in br.log:
		if k.begins_with("act_") or k in ["miss","gore","safety_stop"]:m.acts[k]=br.log[k]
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
	quit(0 if frames>0 else 1)

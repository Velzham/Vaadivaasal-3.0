extends SceneTree
# Readability and pacing of the bull on foot against a scripted player who circles at 3.5-6 m, steps in
# and out and sidesteps charges. Reports attacks per minute, gaps, warning times, non-attack behaviour and
# time in each state. PROFILE=bold|cunning|calm sets the bull's Uyir. SECONDS sets the length (default 60).
# Run: VV_NO_SAVE=1 PROFILE=bold godot --headless --path . --fixed-fps 120 -s tests/bull_pacing.gd
const PROFILES={
	"bold":{"personality":"fierce","udal":75,"iyal":90,"arivu":40,"uravu":30},
	"cunning":{"personality":"cunning","udal":60,"iyal":55,"arivu":90,"uravu":40},
	"calm":{"personality":"iron","udal":70,"iyal":30,"arivu":55,"uravu":80}}
const ATTACKS=["charge","hook","kick"]+BullMoves.STRIKES
const CALM=["assess","display","intimidate","rest","evade","search","circle","pivot","calm"]
var a
var n=0
var t=0.0
# Sidestep distance: a careful player waits for the bull to commit (default 2.5 m).
var dodge_px=50.0*(float(OS.get_environment("DODGE_M")) if OS.get_environment("DODGE_M")!="" else 2.5)
var limit=float(OS.get_environment("SECONDS")) if OS.get_environment("SECONDS")!="" else 60.0
var rng=RandomNumberGenerator.new()
var orbit=1.0
var goal_r=230.0
var last_st=""
var st_t={}
var starts=[]            # [time, attack]
var tells=[]             # [attack, seconds of visible warning before the hit window]
var calm_entries={}
var windup_t=0.0
var hook_t0=-1.0
var dodged=false
var hits=0
var clear_t=0.0
var clear_dir=Vector2.ZERO
var hit_log=[]
var launched=false
var charge_d=0.0
var charge_dodged=false

func _initialize():
	a=load("res://arena.tscn").instantiate();a.use_duel=false
	root.add_child(a)
	rng.seed=int(OS.get_environment("SEED")) if OS.get_environment("SEED")!="" else 3

func _physics_process(dt):
	n+=1
	if n==1:
		# Apply the profile before the round starts: BullAI holds Uyir, the bull record holds personality.
		var pr=PROFILES.get(OS.get_environment("PROFILE"),{})
		var bull=root.get_node("GameState").assigned_bull()
		for k in pr:
			if k=="personality":bull[k]=pr[k]
			else:a.ai.uyir[k]=pr[k]
		a.ai.rng.seed=int(OS.get_environment("SEED")) if OS.get_environment("SEED")!="" else 3
		a.ready_to_start=false
		return false
	var br=a.brain
	if br==null or a.caught:return false
	if t==0.0:
		# Measure the fight, not the exit: keep the bull in the ring for the whole run.
		br.hunt_limit=9999.0
		br.max_charges=999
		print("uyir ",a.ai.uyir," traits ",br.tactics.traits)
	t+=dt
	var st:String=br.st
	st_t[st]=st_t.get(st,0.0)+dt
	if st!=last_st:
		if st in ATTACKS:starts.append([snapped(t,.01),st])
		if st=="charge":
			charge_d=a.p.distance_to(br.b)
			charge_dodged=false
		if st in CALM:calm_entries[st]=calm_entries.get(st,0)+1
		if st=="charge" and last_st=="windup":tells.append(["charge",windup_t])
		if st=="hook":hook_t0=t
		if st=="windup":windup_t=0.0
		dodged=false
		last_st=st
	if st=="windup":windup_t+=dt
	if st=="hook" and hook_t0>=0.0 and br.gore_open:
		tells.append(["hook",t-hook_t0])
		hook_t0=-1.0
	if st in BullMoves.STRIKES and br.mv.hit and br.mv.et<br.mv.warn+dt:tells.append([st,br.mv.et])
	if st=="kick" and br.mv.get("hit",false) and br.mv.et<BullMoves.KICK_ACTIVE.x+.01:tells.append(["kick",br.mv.et])
	if a.launch_t>0 and not launched:
		hits+=1
		if hit_log.size()<8:hit_log.append({"t":snapped(t,.01),"kind":a.launch_kind,"charge_start_m":snapped(charge_d/50.0,.1),"dodged":charge_dodged})
	launched=a.launch_t>0
	drive_player(br,dt)
	if t>=limit:quit()
	return false

# A careful player: keeps a working distance, circles, steps in and out, sidesteps a close charge.
func drive_player(br,dt):
	var p:Vector2=a.p
	var to=p-br.b
	var d=to.length()
	if rng.randf()<dt/2.5:orbit=-orbit
	if rng.randf()<dt/3.0:goal_r=rng.randf_range(175.0,300.0)
	var tang=Vector2(-to.y,to.x).normalized()*orbit
	var radial=to.normalized()*clampf((goal_r-d)/60.0,-1,1)
	var v=(tang*.6+radial).normalized()*150.0
	# A short rush is a small charge: the hint tells the player to sidestep it too.
	if br.st in ["charge","short_rush"] and d<dodge_px and not dodged and (p-br.b).dot(br.hv())>0.0:
		dodged=true
		charge_dodged=true
		var side=Vector2(-br.hv().y,br.hv().x)
		clear_dir=side*(1.0 if side.dot(to)>=0.0 else -1.0)
		# MIX=1: a player who varies his dodge side at random.
		if OS.get_environment("MIX")=="1" and rng.randf()<.5:clear_dir=-clear_dir
		p+=clear_dir*95.0
		clear_t=.8
	# After a sidestep keep moving off the charge line instead of drifting back into it.
	if clear_t>0.0:
		clear_t-=dt
		v=clear_dir*200.0
	p+=v*dt
	p=Vector2(clampf(p.x,BullBrain.GATE_X+40.0,780.0),clampf(p.y,BullBrain.Y_MIN+20.0,BullBrain.Y_MAX-20.0))
	a.vel=v
	a.walked+=v.length()*dt*.02   # he walks: the pinned rule must not see him as motionless
	a.p=p

func _finalize():
	var mins=maxf(t/60.0,.01)
	var gaps=[]
	for i in range(1,starts.size()):gaps.append(starts[i][0]-starts[i-1][0])
	gaps.sort()
	var attack_time=0.0
	for s in ATTACKS:attack_time+=st_t.get(s,0.0)
	attack_time+=st_t.get("windup",0.0)+st_t.get("toss",0.0)
	var tell_min={}
	for e in tells:tell_min[e[0]]=minf(tell_min.get(e[0],99.0),e[1])
	var counts={}
	for s in starts:counts[s[1]]=counts.get(s[1],0)+1
	var r={"profile":OS.get_environment("PROFILE"),"seconds":snapped(t,.1),"attacks_per_min":snapped(starts.size()/mins,.1),"attacks":counts,
		"gap_min":snapped(gaps[0],.01) if gaps.size()>0 else -1.0,"gap_median":snapped(gaps[gaps.size()/2],.01) if gaps.size()>0 else -1.0,
		"attack_share":snapped(attack_time/maxf(t,.01),.01),"tell_min":tell_min,"calm_behaviour":calm_entries,"hits":hits,"hit_log":hit_log,
		"state_seconds":st_t}
	for k in r.state_seconds:r.state_seconds[k]=snapped(r.state_seconds[k],.1)
	print("PACING ",JSON.stringify(r))
	# Phase B gates: every attack warns for at least the data floor, the bull spends most of its time not
	# attacking, does something other than attack between attacks, and a dodge in the timing window works.
	var floor_s=float(BullMoveset.data().get("tell",{}).get("min_s",.2))
	var ok=true
	for k in tell_min:ok=ok and tell_min[k]>=floor_s-.01
	var calm_n=0
	for k in calm_entries:calm_n+=calm_entries[k]
	ok=ok and r.attack_share<=.35 and r.gap_min>=2.0 and calm_n>=starts.size() and starts.size()>=2
	if OS.get_environment("DODGE_M") in ["","2.5"] and OS.get_environment("MIX")!="1":ok=ok and hits<=maxi(1,starts.size()/3)
	print("RESULT ","PASS" if ok else "FAIL")
	# Runs from _finalize or at the time limit, so this sets the process exit code.
	quit(0 if ok else 1)

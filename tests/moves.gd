extends SceneTree
# Headless checks for the four bull moves. MODE=toss|kick|kick_dodge|circle|intimidate|natural
# Run: VV_NO_SAVE=1 MODE=toss godot --headless --path . --fixed-fps 120 -s tests/moves.gd
var a
var n=0
var mode=OS.get_environment("MODE")
var seed_v=int(OS.get_environment("SEED") if OS.get_environment("SEED")!="" else "7")
var t=0.0
var started=false
var marks={}
var peak=0.0
var seq=[]
var last_st=""
var fails=[]
func check(name:String,ok:bool,info:String=""):
	print(("PASS " if ok else "FAIL ")+name+" "+info)
	if not ok:fails.append(name)
func _initialize():
	a=load("res://arena.tscn").instantiate();a.use_duel=false
	root.add_child(a)
var tail=float(OS.get_environment("TAIL") if OS.get_environment("TAIL")!="" else "0")
var ending=-1.0
func finish():
	if ending>=0:return
	print("RESULT ",mode," ","FAIL" if fails.size() else "PASS"," frames ",n)
	ending=t+tail
	if tail<=0:quit(1 if fails.size() else 0)
func _physics_process(dt):
	n+=1
	if n==1:
		a.ai.rng.seed=seed_v
		a.ready_to_start=false
		return false
	var br=a.brain
	if br==null:return false
	t+=dt
	if br.st!=last_st:
		seq.append([snapped(t,.01),br.st])
		last_st=br.st
	if ending>=0:
		if t>=ending:quit(1 if fails.size() else 0)
		return false
	if mode in ["toss","kick"] and a.aaa_moves:measure_flight(br)
	match mode:
		"toss":run_toss(br)
		"kick","kick_dodge":run_kick(br)
		"circle":run_circle(br)
		"intimidate":run_intim(br)
		"natural":run_natural(br)
		"power":run_power(br)
	if n>9000:
		check("finished in time",false)
		finish()
	return false
func hv_of(br):return Vector2(cos(br.h),sin(br.h))
func run_toss(br):
	if not started and br.st=="charge":
		started=true
		a.p=br.b+hv_of(br)*130.0
		a.vel=Vector2.ZERO
		marks.start_p=a.p
	if not started:return
	peak=maxf(peak,a.air_h)
	if a.launch_t>0 and not marks.has("launch"):
		marks.launch=t
		marks.kind=a.launch_kind
	if marks.has("launch") and a.fall_t<=0 and a.getup_t<=0 and not marks.has("stand"):
		marks.stand=t
		check("launched by a toss",marks.kind=="toss")
		check("peak height >= 1.8 m",peak>=1.8,"%.2f"%peak)
		check("carried along the charge line",a.p.distance_to(marks.start_p)>120.0,"%.0f px"%a.p.distance_to(marks.start_p))
		check("down time 1.6 to 3.0 s",t-marks.launch>=1.6 and t-marks.launch<=3.0,"%.2f"%(t-marks.launch))
	if marks.has("stand") and br.st in ["windup","charge","hook","kick"]+BullMoves.STRIKES and not marks.has("attack"):
		marks.attack=t
		var gap=t-marks.stand
		if a.aaa_moves:check("full flight sampled",flight_done)
		check("grace >= 0.7 s before next attack",gap>=.7,"%.2f s"%gap)
		print("SEQ ",seq)
		finish()
	if marks.has("stand") and t-marks.stand>12.0:
		check("bull attacks again",false,str(seq))
		finish()
func run_kick(br):
	if not started and br.st=="stalk" and t>1.0:
		started=true
		br.b=Vector2(500,245)
		br.h=0.0
		br.alert=1.0
		br.charges=0
		a.p=br.b-Vector2(90,0)
		a.vel=Vector2.ZERO
		marks.t0=t
	if not started:return
	if br.st=="kick" and not marks.has("kick"):
		marks.kick=t
		print("kick started after ",snapped(t-marks.t0,.01)," s in the rear zone")
	if marks.has("kick") and mode=="kick_dodge" and not marks.has("dodged") and t-marks.kick>.25:
		marks.dodged=true
		a.p=br.b-Vector2(90,0)+Vector2(0,85)
	if a.launch_t>0 and not marks.has("hit"):
		marks.hit=t
		check("kick launches him backward",a.launch_kind=="kick" and a.launch_to.x<a.launch_from.x)
		check("hoof out >= 0.4 s after kick start",marks.has("kick") and t-marks.kick>=.4,"%.2f"%(t-marks.kick if marks.has("kick") else -1.0))
		check("not in dodge mode",mode=="kick")
	if marks.has("kick") and br.st!="kick" and not marks.has("end"):
		marks.end=t
		if mode=="kick_dodge":check("sidestep avoids the kick",not marks.has("hit"))
		else:check("kick lands on a rider who stays",marks.has("hit"))
		check("kick cooldown set",br.mv.kick_cd>3.0,"%.1f"%br.mv.kick_cd)
		if mode=="kick_dodge" or not a.aaa_moves:finish()
	if mode=="kick" and flight_done:finish()
	if not marks.has("kick") and t-marks.t0>4.0:
		check("rear rider is kicked",false,"no kick in 4 s: "+str(seq))
		finish()
func run_circle(br):
	if not started and br.st=="stalk" and t>1.0:
		started=true
		br.charges=1
		a.p=Vector2(560,245)
		a.vel=Vector2.ZERO
		BullMoves.begin_circle(br,a.p)
		marks.t0=t
		marks.dmin=9999.0
		marks.dmax=0.0
	if not started:return
	if br.st=="circle" and t-marks.t0>1.5:
		var d=br.b.distance_to(a.p)
		marks.dmin=minf(marks.dmin,d)
		marks.dmax=maxf(marks.dmax,d)
	if br.st=="windup" and not marks.has("wind"):
		marks.wind=t
		check("swept >= 4.4 rad",br.mv.sweep>=4.4,"%.2f"%br.mv.sweep)
		check("orbit radius 150 to 300 px",marks.dmin>=150.0 and marks.dmax<=300.0,"%.0f..%.0f"%[marks.dmin,marks.dmax])
		check("circle lasted 2 to 6 s",t-marks.t0>=2.0 and t-marks.t0<=6.0,"%.1f"%(t-marks.t0))
	if br.st=="charge" and marks.has("wind"):
		check("windup before charge >= 0.5 s",t-marks.wind>=.5,"%.2f"%(t-marks.wind))
		print("SEQ ",seq)
		finish()
func run_intim(br):
	if not started and br.st=="stalk" and t>1.0:
		started=true
		a.p=Vector2(560,245)
		br.b=Vector2(250,245)
		br.h=0.0
		BullMoves.begin_intimidate(br)
		marks.t0=t
	if not started:return
	if br.st=="intimidate":
		if seq.size()==0 or seq[seq.size()-1][1]!="clip:"+br.clip:seq.append([snapped(t-marks.t0,.01),"clip:"+br.clip])
	if br.st=="windup" and not marks.has("wind"):
		marks.wind=t
		var clips=[]
		for s in seq:
			var c=str(s[1]).substr(5)
			if str(s[1]).begins_with("clip:") and (clips.is_empty() or clips[clips.size()-1]!=c):clips.append(c)
		check("posture, snort, paw in order",clips==["head_lower_raise","snort","paw_ground"],str(clips))
		check("lasted 2.5 to 2.8 s",t-marks.t0>=2.5 and t-marks.t0<=2.8,"%.2f"%(t-marks.t0))
		check("stood still",absf(br.b.x-250.0)<2.0,str(br.b))
	if br.st=="charge" and marks.has("wind"):
		check("windup >= 0.3 s",t-marks.wind>=.3,"%.2f"%(t-marks.wind))
		finish()
func run_natural(br):
	# Idle rider, many seeds: moves appear, nothing crashes, the round ends.
	if a.outcome!="" or t>150.0:
		print("LOG ",br.log)
		var ok=a.outcome!="" and fails.is_empty()
		print("RESULT natural ","PASS" if ok else "FAIL"," frames ",n," outcome ",a.outcome)
		quit(0 if ok else 1)

var pw={}
func run_power(br):
	# Power charge builds in the windup, release fires at the charge start, ghosts trail the charge, a gore powers up.
	var pwr=a.power
	if br.st=="windup":pw.charge_peak=maxf(pw.get("charge_peak",0.0),pwr.charge)
	if br.st=="charge" and not pw.has("rel"):
		pw.rel=true
		check("power charge built in the windup",pw.get("charge_peak",0.0)>.5,"%.2f"%pw.get("charge_peak",0.0))
		check("release shockwave started",pwr.wave>=0.0,"%.2f"%pwr.wave)
		a.p=br.b+Vector2(cos(br.h),sin(br.h))*130.0
		a.vel=Vector2.ZERO
	if br.st=="charge":
		var live=0
		for g in pwr.ghosts:
			if g.visible:live+=1
		pw.ghosts=maxi(pw.get("ghosts",0),live)
	if a.launch_t>0 and not pw.has("gore"):
		pw.gore=true
		check("gore powers the bull up",pwr.level==1 and pwr.flare>.5,"level %d flare %.2f"%[pwr.level,pwr.flare])
		check("sweep band running",pwr.sweep>=0.0)
		check("iso cut and banner on gore",a.rig.cut_t>0.0 and a.banner_t>0.0)
		check("slow motion on gore",Engine.time_scale<1.0)
		print("bake avg us ",pwr.bake_us/maxi(pwr.bake_n,1)," n ",pwr.bake_n)
		check("after-image ghosts were shown",pw.get("ghosts",0)>=3,"%d ghosts"%pw.get("ghosts",0))
		pw.t0=t
	if pw.has("gore") and t-pw.t0>4.0:
		check("slow motion ended",Engine.time_scale==1.0)
		check("idle glow stays at level 1",absf(pwr.aura.get_shader_parameter("intensity")-.16)<.2)
		finish()

# Baseline is measured in 120 Hz wall ticks, including the original slow-motion interval.
var contact=-1
var land=-1
var rise=-1
var flight_done=false
var min_y=INF
var margin=INF
var cameras=[]
func measure_flight(br):
	if flight_done:return
	if contact<0:
		if a.launch_t<=0:return
		contact=n
		for width in [1280,1560]:
			var vp=SubViewport.new()
			vp.size=Vector2i(width,720)
			vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
			root.add_child(vp)
			var cam=Camera3D.new()
			vp.add_child(cam)
			cam.keep_aspect=Camera3D.KEEP_WIDTH
			cameras.append(cam)
	var gore=mode=="toss"
	var f=a.flight
	min_y=minf(min_y,minf(f.point(0).y,f.point(1).y))
	if land<0:
		for cam in cameras:
			cam.global_transform=a.camera.global_transform
			cam.fov=a.camera.fov
			var size=cam.get_viewport().get_visible_rect().size
			for i in 6:
				var pt=f.point(i)
				var uv=cam.unproject_position(pt)/size
				if cam.is_position_behind(pt):margin=-1.0
				margin=minf(margin,minf(minf(uv.x,uv.y),minf(1-uv.x,1-uv.y)))
		if a.launch_t<=0:
			land=n
			var target=Vector3(4.510112,0,0) if gore else Vector3(-3.2,0,0)   # toss re-baselined for the accelerating charge (was 4.407694)
			check("flight ticks",absi(land-contact-(151 if gore else 91))<=2,str(land-contact))
			check("game landing",a.world(a.p).distance_to(target)<=.3,str(a.world(a.p)))
			var pelvis=f.point(0)
			pelvis.y=0
			check("pelvis landing",pelvis.distance_to(target)<=.3,str(pelvis))
			check("16:9 and 19.5:9 all six landmarks",margin>=.05,str(margin))
	if rise<0 and a.getup_t>0:rise=n
	if rise>=0 and a.getup_t<=0:
		check("head and pelvis above sand",min_y>=0,str(min_y))
		check("lie ticks",absi(rise-land-(35 if gore else 59))<=6,str(rise-land))
		check("actionable by baseline",n-contact<=(270 if gore else 234),str(n-contact))
		check("grace remaining",br.mv.recovery>=(.95458 if gore else .69999),str(br.mv.recovery))
		flight_done=true

extends SceneTree
# Every fall needs a visible cause: the bull touching him after a tell, or a throw. Plays BOUTS natural bouts
# with a player who makes mistakes, and lists every fall. Run: VV_NO_SAVE=1 godot --headless --fixed-fps 120 -s tests/fall_audit.gd
var fails:=[]

func _initialize():run.call_deferred()

func run():
	var bouts:=int(OS.get_environment("BOUTS")) if OS.get_environment("BOUTS")!="" else 20
	var total:=0
	var causes:={}
	var first:=int(OS.get_environment("FIRST")) if OS.get_environment("FIRST")!="" else 1
	for n in range(first,first+bouts):
		var got:=[]
		var m:=ArenaMatch.begin({"id":n,"udal":40+n*7%55,"iyal":45+n*11%50,"arivu":35+n*13%60,"uravu":20+n*5%60},"village_open",false)
		m.finished.connect(func(r):got.append(r))
		var a=load("res://arena.tscn").instantiate();root.add_child(a)
		await process_frame
		a.ready_to_start=false;a.ai.rng.seed=n
		var rng:=RandomNumberGenerator.new();rng.seed=n*977
		var careful:=n%4          # 0 walks into the bull, 1..3 better and better
		var t:=0.0;var down_before:=false;var seen:=0;var answer:=true;var move:=""
		var last_fall_t:=0.0
		while got.is_empty() and t<120.0:
			await physics_frame
			t+=1.0/120.0
			if not is_instance_valid(a):break
			var br=a.brain
			if br==null:continue
			# A new fall must come with a new entry in the log.
			var down:bool=a.fall_t>last_fall_t+.05
			last_fall_t=a.fall_t
			if down:
				total+=1
				if a.fight.falls.size()<=seen:fails.append("bout %d: fall without a cause at %.1f s, bull %s"%[n,t,br.st])
				else:
					var f:Dictionary=a.fight.falls[seen]
					causes[f.cause]=int(causes.get(f.cause,0))+1
					print("bout %2d  %6.1f s  %-16s gap %5.2f m  %s"%[n,t,f.cause,f.gap,f.part])
					if not str(f.cause).begins_with("throw") and float(f.gap)>.12:fails.append("bout %d: no contact, %s"%[n,f])
				seen=a.fight.falls.size()
			if a.round_done():continue
			var hv:Vector2=br.hv()
			var side:Vector2=Vector2(-hv.y,hv.x)*(1.0 if (a.p-br.b).dot(Vector2(-hv.y,hv.x))>=0 else -1.0)
			a.touch.move=Vector2.ZERO;a.touch.grip=false
			if a.caught:
				if br.ev_kind=="":move=""
				elif move=="":
					move=br.ev_kind
					answer=rng.randf()<.2+.2*careful
				if br.ev_kind in ["buck","rear"] and answer and br.ev_t>0.0:a.grip_press()
				if br.ev_kind=="spin" and answer and br.ev_t>0.0:a.touch.move=BroadcastCam.world_to_screen(br.threat_vec)
				continue
			if a.fall_t>0 or a.getup_t>0:continue
			var goal:Vector2=br.b+side*(45.0 if careful>0 else 0.0)+hv*(-20.0 if careful>0 else 90.0)
			if careful>0 and br.st in ["windup","charge","short_rush","horn_lift","shoulder_check"] and (a.p-br.b).dot(hv)>0:
				goal=a.p+side*130.0
			if careful==0 and int(t/9.0)%2==1:goal=br.b-hv*90.0       # loiter behind the hips
			var way:Vector2=goal-a.p
			if way.length()>10:a.touch.move=BroadcastCam.world_to_screen(way.normalized())
			if br.catchable(a.p) or (careful==0 and a.p.distance_to(br.b)<120 and rng.randf()<.01):a.grip_press()
		if is_instance_valid(a):a.queue_free()
		await process_frame
		await process_frame
		print("  bout %d: %s after %.0f s"%[n,got[0].reason if got.size()>0 else "not finished",t])
	print("FALLS %d  %s"%[total,causes])
	for f in fails:print("FAIL ",f)
	print("RESULT fall_audit ","PASS" if fails.is_empty() else "FAIL")
	quit(0 if fails.is_empty() else 1)

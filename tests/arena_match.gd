extends SceneTree
# Win rules and the match interface. First the referee alone, then real matches in the arena.
# Run: VV_NO_SAVE=1 godot --headless --path . --fixed-fps 120 -s tests/arena_match.gd
# CASE=name runs one arena case.  BALANCE=n plays n natural matches with the AI catcher and prints how they end.
var fails:=[]
var got:=[]
var lines:=[]
const KEYS=["winner","reason","grip_seconds","grip_metres","jumps_survived","failed_counters"]
func check(name:String,ok:bool,info:=""):
	print(("PASS " if ok else "FAIL ")+name+("  | "+info if info!="" else ""))
	if not ok:fails.append(name)

func _initialize():run.call_deferred()

func run():
	if OS.get_environment("BALANCE")!="":
		await balance(int(OS.get_environment("BALANCE")))
		return
	if OS.get_environment("CASE")=="":referee()
	for c in ["grip_metres","grip_seconds","jumps","left_zone","left_zone_held","grip_broken","failed_counters","let_go"]:
		if OS.get_environment("CASE") in ["",c]:await arena_case(c)
	print("RESULT arena_match ","PASS" if fails.is_empty() else "FAIL")
	quit(0 if fails.is_empty() else 1)

func held(r:MatchRules,secs:float,speed:float):
	for i in int(secs*100):r.grip_tick(.01,speed*.01)

func referee():
	var r:=MatchRules.new()
	r.grip_started();held(r,14.9,1.0);check("14.9 m is not a win",not r.over());held(r,.2,1.0);check("15 m wins",r.winner=="veeran" and r.reason=="grip_metres")
	r=MatchRules.new();r.grip_started();held(r,29.9,0.1);check("29.9 s is not a win",not r.over());held(r,.2,0.1);check("30 s wins",r.reason=="grip_seconds")
	r=MatchRules.new();r.grip_started();held(r,2,1.0)
	for k in ["shake","twist","hook","spin","stop"]:
		r.move_ended(k,true);r.move_ended(k,false)
	check("ordinary moves count as neither",r.jumps==0 and r.failed_counters==0)
	r.move_ended("buck",true);r.move_ended("rear",true);check("2 jumps are not a win",not r.over());r.move_ended("buck",true);check("3 jumps win",r.reason=="jumps" and r.result().jumps_survived==3)
	r=MatchRules.new();r.grip_started();held(r,2,1.0);r.move_ended("buck",false);r.move_ended("rear",false);r.grip_started();check("failed counters stay after a new grip",r.failed_counters==2 and not r.over());r.move_ended("buck",false);check("3 failed counters lose",r.winner=="bull" and r.reason=="failed_counters")
	r=MatchRules.new();r.grip_started();held(r,.5,1.0);r.grip_broken();check("a grip that never set is not a loss",not r.over());held(r,1.0,1.0);r.grip_broken();check("a broken set grip loses",r.reason=="grip_broken")
	r=MatchRules.new();r.left_zone();check("leaving the zone wins for the bull",r.winner=="bull" and r.reason=="left_zone");r.grip_started();held(r,40,1.0);check("the first decision stands",r.reason=="left_zone")

# The real arena with the real bull. The case only steers the bull or the rider.
func arena_case(c:String):
	got.clear()
	var gs=root.get_node("GameState")
	var before:=[gs.coins,gs.xp,gs.wins,gs.rounds]
	var profile:={"id":77,"name":"SECRETNAME","udal":60,"iyal":60,"arivu":60,"uravu":40}
	var m:=ArenaMatch.begin(profile,"village_open",c!="left_zone")
	m.finished.connect(func(r):got.append(r))
	var a=load("res://arena.tscn").instantiate();root.add_child(a)
	await process_frame
	a.ready_to_start=false;a.ai.rng.seed=5
	var want:="left_zone" if c.begins_with("left_zone") else ("grip_metres" if c=="let_go" else c)
	var t:=0.0;var named:=false;var placed:=false;var let:=false;var seen_escape:=false
	while got.is_empty() and t<75.0:
		await physics_frame
		t+=1.0/120.0
		if not is_instance_valid(a):break
		for l in a.find_children("*","Label",true,false):named=named or "SECRETNAME" in l.text
		var br=a.brain
		if br==null:continue
		seen_escape=seen_escape or (a.outcome=="escaped" and br.st=="escape")
		if a.round_done():continue
		if not placed and br.st not in ["emerge","brake"]:
			placed=true
			br.b=Vector2(120,245);br.h=0.0;br.spd=0.0
			if c=="left_zone":br.begin_escape()
			else:
				br.go("stalk");a.p=br.b+Vector2(-20,60)
		if c=="left_zone":
			a.p=Vector2(60,60);continue
		a.touch.grip=placed
		if not a.caught:
			if let or not placed:continue
			br.b=Vector2(120,245) if a.grips==0 else br.b
			a.p=br.b+br.hv()*-20+br.hv().orthogonal()*-60
			continue
		# A capable rider: he leans and taps on time. Single cases change one thing.
		a.touch.move=BroadcastCam.world_to_screen(br.threat_vec) if br.threat>0 else Vector2.ZERO
		if br.ev_kind!="":a.taps=a.taps_per_move
		match c:
			"grip_metres":
				br.ev_gap=1.0
			"grip_seconds":
				br.b=Vector2(420,245);a.b=br.b;a.grip_from=br.b;br.spd=0.0;br.ev_gap=1.0;a.stamina=1.0
			"jumps","failed_counters":
				br.b=Vector2(420,245);a.grip_from=br.b
				if br.ev_kind!="" and br.ev_t<.03:
					br.ev_kind="rear" if a.rules.jumps+a.rules.failed_counters==1 else "buck";br.previous_move=br.ev_kind
				if c=="failed_counters":
					a.touch.move=Vector2.ZERO;a.taps=0;a.stamina=1.0
			"left_zone_held":
				if br.b.x<700:
					br.b.x=800;a.b=br.b;a.grip_from=br.b
				br.h=0.0;br.ev_gap=1.0
			"grip_broken":
				br.ev_gap=1.0
				if a.rules.established():a.stamina=0.0
			"let_go":
				br.ev_gap=1.0
				if a.grips==1 and a.rules.grip_metres>5.0:
					a.touch.grip=false;a.grip_grace=0.0
	var r:Dictionary=got[0] if got.size()>0 else {}
	check(c+": ends by "+want,r.get("reason","")==want,"%.1f s %s"%[t,r])
	if c=="let_go":check("let_go: the new grip started from zero",a.grips==2 or not is_instance_valid(a),str(r))
	check(c+": right winner",r.get("winner","")==("bull" if want in ["left_zone","grip_broken","failed_counters"] else "veeran"))
	check(c+": output has exactly the six fields",r.keys()==KEYS)
	if c!="left_zone" and want in ["left_zone","grip_broken","failed_counters"]:check(c+": then the bull runs out",seen_escape)
	check(c+": name hidden",not named)
	check(c+": no reward or save by the arena",before==[gs.coins,gs.xp,gs.wins,gs.rounds])
	check(c+": learning stored only when ranked",profile.has("engine")==(c!="left_zone"))
	check(c+": match closed",ArenaMatch.current==null and ArenaMatch.last_result==r)
	if is_instance_valid(a):a.queue_free()
	await process_frame
	await process_frame

func balance(n:int):
	var ends:={}
	for k in n:
		got.clear()
		var skill:float=[.3,.6,.9][k%3]
		var m:=ArenaMatch.begin({"id":k,"udal":40+k*7%50,"iyal":30+k*13%60,"arivu":30+k*17%60},"village_open",false)
		m.finished.connect(func(r):got.append(r))
		var a=load("res://arena.tscn").instantiate();root.add_child(a)
		await process_frame
		a.ready_to_start=false;a.ai.rng.seed=k+1
		var bot=load("res://revamp/arena/bout_modes.gd").new();bot.setup(a,"catcher","");bot.skill=skill;bot.rng.seed=k*7+3
		var t:=0.0
		while got.is_empty() and t<150.0:
			await physics_frame
			t+=1.0/120.0
			if a.brain==null or a.round_done():continue
			var o:Dictionary=bot.pilot(1.0/120.0)
			a.touch.move=BroadcastCam.world_to_screen(o.move);a.touch.grip=o.grip;a.touch.sprint=o.sprint
			if o.dodge:a.dodge_buf=.15
		var r:Dictionary=got[0] if got.size()>0 else {"reason":"TIMEOUT"}
		print("BOUT skill %.1f grips %d t %.0f %s"%[skill,a.grips,t,r])
		var key:="%.1f "%skill+str(r.reason);ends[key]=ends.get(key,0)+1
		bot.free();a.queue_free()
		await process_frame
	print("BALANCE ",ends);quit(0)

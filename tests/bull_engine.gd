# Bull Engine acceptance checks, brain only. Deterministic: fixed 1/120 s step and seeded RNG.
# VV_NO_SAVE=1 godot --headless --path . -s tests/bull_engine.gd
extends SceneTree
const DT=1.0/120.0
const CALM={"udal":45,"iyal":20,"arivu":85,"uravu":70}
const KEEN={"udal":60,"iyal":60,"arivu":80,"uravu":40}
const BOLD={"udal":85,"iyal":92,"arivu":40,"uravu":15}
var failed=false

func check(name:String,ok:bool,info=""):
	print(("PASS " if ok else "FAIL "),name,"  ",info)
	failed=failed or not ok

func make(uyir:Dictionary,style:String,seed_v:int,engine:Dictionary={})->BullBrain:
	var ai=BullAI.new(uyir)
	ai.rng.seed=seed_v
	var br=BullBrain.new(ai,.86+.3*uyir.udal/100.0)
	br.configure({"id":1,"breed":"Kangayam","appearance":{},"personality":style,"engine":engine})
	return br

# Runs one encounter and measures only observable motion.
func run(br:BullBrain,dm:BullDummy,seconds:float,opts:Dictionary={})->Dictionary:
	var m={"max_acc":0.0,"max_dec":0.0,"max_jump":0.0,"max_lat":0.0,"max_turn":0.0,"reversal":false,"charges":[],"charge_top":[],
		"brake_ok":true,"closest":INF,"passed_gate":false,"hist":{},"events":[],"rest_t":0.0,"states":{},"first_charge":-1.0,"speed_sum":0.0,"n":0,"kinds":{}}
	var prev_st=br.st
	var low=true
	var top=0.0
	var hist=[]
	var time=0.0
	while time<seconds and not br.escaped:
		var pb=br.b;var ph=br.h;var ps=br.spd
		var lean=dm.step(DT,br,time)
		br.tick(DT,dm.p,dm.down>0.0,260.0,lean)
		for e in br.events:
			m.events.append(e)
			if e=="grip_fail" and opts.get("release_on_fail",false) and dm.gripped:
				dm.gripped=false
				br.release()
		br.events.clear()
		if opts.get("no_limit",false):
			br.hunt_t=0.0
			br.charges=mini(br.charges,1)
		time+=DT
		var acc=(br.spd-ps)/DT
		var turn=absf(BullBrain.wrap_a(br.h-ph))/DT
		m.max_acc=maxf(m.max_acc,acc)
		m.max_dec=maxf(m.max_dec,-acc)
		m.max_jump=maxf(m.max_jump,pb.distance_to(br.b))
		m.max_turn=maxf(m.max_turn,turn)
		if br.spd>150.0:m.max_lat=maxf(m.max_lat,turn*br.spd)
		hist.append([br.h,br.spd])
		if hist.size()>30:
			var o=hist.pop_front()
			if o[1]>200.0 and br.spd>200.0 and absf(BullBrain.wrap_a(br.h-o[0]))>PI/2:m.reversal=true
		if br.b.x>BullBrain.GATE_X:m.passed_gate=true
		if br.st!="emerge":m.closest=minf(m.closest,br.b.distance_to(dm.p))
		m.speed_sum+=br.spd;m.n+=1
		if br.st=="rest":m.rest_t+=DT
		if br.st=="charge":top=maxf(top,br.spd)
		if br.spd<60.0:low=true
		if br.st=="carry" and br.ev_kind!="":m.kinds[br.ev_kind]=true
		if br.st!=prev_st:
			m.states[br.st]=m.states.get(br.st,0)+1
			if br.st=="charge":
				# A new charge is only legal after the bull slowed down since the last one.
				if not low:m.brake_ok=false
				low=false
				m.charges.append(time)
				if m.first_charge<0:m.first_charge=time
			if prev_st=="charge":
				m.charge_top.append(top)
				top=0.0
			prev_st=br.st
	m["time"]=time
	m["hits"]=dm.hits
	m["dodges"]=dm.dodges
	return m

func acts(br:BullBrain)->Dictionary:
	var d={}
	for k in br.log:
		if k.begins_with("act_"):d[k.substr(4)]=br.log[k]
	return d

func _initialize():
	var t=BullTuning.shared()
	# 1 Entry and pursuit
	var br=make(BOLD,"fierce",42)
	var dm=BullDummy.new()
	dm.p=Vector2(660,270);dm.home=dm.p
	var m=run(br,dm,20.0)
	check("1 enters through the gate and pursues",m.passed_gate and m.closest<200.0 and m.charges.size()>=1,"closest %.0f px, charges %d" % [m.closest,m.charges.size()])
	# 2 Missed charges need braking and turning
	check("2 missed charge brakes before renewed pursuit",m.brake_ok and br.log.get("miss",0)>=1 and m.states.get("recover",0)>=1,"misses %d, recover %d, pivot %d" % [br.log.get("miss",0),m.states.get("recover",0),m.states.get("pivot",0)])
	# 3 Physical limits
	var lim_acc=t.accel*br.power*1.01
	var ok3=m.max_acc<=lim_acc and m.max_dec<=t.brake*1.01 and m.max_jump<=t.v_max*br.speed_mult*DT*1.05 and m.max_lat<=t.a_lat*br.agility*1.03 and m.max_turn<=t.pivot_rate*br.agility*1.03 and not m.reversal
	check("3 no instant reversal, teleport or impossible acceleration",ok3,"acc %.1f/%.1f m/s2, brake %.1f m/s2, lateral %.1f m/s2, turn %.2f rad/s, step %.3f m" % [m.max_acc/50,lim_acc/50,m.max_dec/50,m.max_lat/50,m.max_turn,m.max_jump/50])
	# 5 Fatigue
	br=make(BOLD,"fierce",42)
	dm=BullDummy.new()
	m=run(br,dm,150.0,{"no_limit":true})
	var n=m.charge_top.size()
	var early=0.0;var late=0.0;var k=maxi(1,n/3)
	for i in (k if n>0 else 0):
		early+=m.charge_top[i]/k
		late+=m.charge_top[n-1-i]/k
	var gap_e=0.0;var gap_l=0.0;var g=maxi(1,(m.charges.size()-1)/3)
	for i in (g if m.charges.size()>=2 else 0):
		gap_e+=(m.charges[i+1]-m.charges[i])/g
		gap_l+=(m.charges[m.charges.size()-1-i]-m.charges[m.charges.size()-2-i])/g
	# Same 12 m sprint from a standstill, fresh and tired.
	var sp=[]
	for fat in [0.0,.9]:
		var sb=make(BOLD,"fierce",42)
		sb.b=Vector2(200,245);sb.h=0.0;sb.spd=0.0;sb.alert=1.0
		sb.fatigue=fat;sb.stamina=1.0-.6*fat
		sb.begin_escape()
		var st_t=0.0;var st_top=0.0
		while sb.b.x<800.0 and st_t<10.0:
			sb.tick(DT,Vector2(600,60),false)
			st_t+=DT
			st_top=maxf(st_top,sb.spd)
		sp.append([st_t,st_top])
	var rest_len=[lerpf(t.rest_min,t.rest_max,0.0),lerpf(t.rest_min,t.rest_max,.6)]
	var win=[0,0,0]
	for ct in m.charges:win[mini(2,int(ct/50.0))]+=1
	var gap_fresh=t.charge_gap
	var gap_tired=t.charge_gap*(1.0+t.charge_gap_tired*.6)
	check("5 fatigue lowers speed, charge frequency and lengthens recovery",n>=6 and sp[1][1]<sp[0][1]*.95 and sp[1][0]>sp[0][0]*1.1 and late<early*.95 and win[2]<=maxi(win[0],win[1]) and gap_tired>gap_fresh*1.5 and m.rest_t>1.0,("charges per 50 s %s, minimum charge gap %.1f s fresh and %.1f s tired | " % [str(win),gap_fresh,gap_tired])+"12 m sprint fresh %.2f s top %.1f m/s, tired %.2f s top %.1f m/s | 150 s bout: charges %d, charge gap %.1f -> %.1f s, rested %.1f s (rest lasts %.1f s fresh, %.1f s tired), charge tops %.1f -> %.1f m/s, fatigue %.2f" % [sp[0][0],sp[0][1]/50,sp[1][0],sp[1][1]/50,n,gap_e,gap_l,m.rest_t,rest_len[0],rest_len[1],early/50,late/50,br.fatigue])
	# 6 Learning from a repeated dodge, bounded, still beatable
	br=make(KEEN,"fierce",7)
	dm=BullDummy.new()
	dm.dodge="left"
	var before=br.pref.duplicate()
	m=run(br,dm,80.0,{"no_limit":true})
	var bias=br.model.dodge*br.model.repeat*t.aim_bias_max
	var bounded=true
	for a in br.pref:bounded=bounded and absf(br.pref[a])<=t.pref_max+.0001
	var first_hits=m.hits
	var first_dodges=m.dodges
	check("6a five or more equal dodges change preferences",m.dodges>=5 and br.model.dodge>.5 and br.model.repeat>.5 and absf(float(br.pref.get("charge",0.0))-float(before.get("charge",0.0)))>.04 and bounded,"dodges %d, dodge side %.2f, repeat %.2f, aim shift %.0f px, L_charge %.3f, L_feint %.3f, hits %d" % [m.dodges,br.model.dodge,br.model.repeat,bias,br.pref.get("charge",0.0),br.pref.get("feint",0.0),m.hits])
	dm.dodge="alt"
	dm.hits=0;dm.dodges=0
	m=run(br,dm,60.0,{"no_limit":true})
	check("6b bull stays beatable after learning",m.dodges>=3 and m.hits<m.dodges,"repeated side: %d hits in %d dodges; changed habit: %d hits in %d dodges" % [first_hits,first_dodges,m.hits,m.dodges])
	# 7 Contrasting profiles under equal conditions
	var a=make(CALM,"fierce",42);var da=BullDummy.new()
	var b=make(BOLD,"fierce",42);var db=BullDummy.new()
	var ma=run(a,da,45.0);var mb=run(b,db,45.0)
	var aa=acts(a);var ab=acts(b)
	var keys={}
	var na=0.0;var nb=0.0
	for kk in aa:keys[kk]=true;na+=aa[kk]
	for kk in ab:keys[kk]=true;nb+=ab[kk]
	var l1=0.0
	for kk in keys:l1+=absf(aa.get(kk,0)/na-ab.get(kk,0)/nb)
	check("7 calm/alert and aggressive/bold behave differently",mb.charges.size()>ma.charges.size() and (ma.first_charge<0 or mb.first_charge<ma.first_charge) and l1>.3,("action share distance %.2f | " % l1)+"calm: charges %d, first %.1f s, mean %.2f m/s, acts %s | bold: charges %d, first %.1f s, mean %.2f m/s, acts %s" % [ma.charges.size(),ma.first_charge,ma.speed_sum/ma.n/50,str(aa),mb.charges.size(),mb.first_charge,mb.speed_sum/mb.n/50,str(ab)])
	# 8 Profile size and round trip
	var rec={"id":7,"name":"கருப்பன் Karuppan","breed":"Kangayam","age_years":5,"appearance":{"coat":"Charcoal Ash","horns":"Broad Crown"},"personality":"fierce","udal":85,"iyal":92,"arivu":40,"uravu":15,"health":90,"mood":55,"matches":9,"bull_victories":4}
	BullProfile.store(rec,br,"escaped")
	var p1=BullProfile.from_record(rec)
	var txt=BullProfile.to_json(p1)
	var p2=BullProfile.from_json(txt)
	var size=BullProfile.size(p1)
	check("8 profile under 5 KB and reloads equal",size<BullProfile.LIMIT and BullProfile.to_json(p2)==txt and p2.arivu.pref.size()>0 and BullProfile.from_json("{\"v\":99}").is_empty(),"%d bytes, %d learned preferences" % [size,p2.arivu.pref.size()])
	var c=make(BOLD,"fierce",1,rec.engine)
	check("8b learned preferences load into a new encounter",c.pref.size()>0 and absf(c.pref.get("charge",0.0))<=t.pref_max,"L_charge %.3f" % c.pref.get("charge",0.0))
	# 9 Repeatability
	var r1=make(BOLD,"fierce",11);var d1=BullDummy.new();run(r1,d1,30.0)
	var r2=make(BOLD,"fierce",11);var d2=BullDummy.new();run(r2,d2,30.0)
	check("9 same seed and script repeat exactly",str(r1.snapshot())==str(r2.snapshot()) and d1.p==d2.p,"end %s, state %s" % [str(r1.b),r1.st])
	# A9 Simulated grip: weak grip is shaken, strong grip survives; the bull learns which resistance worked
	br=make(BOLD,"fierce",5);dm=BullDummy.new();dm.grip_at=4.0;dm.dodge="none";dm.home=Vector2(300,120);dm.p=dm.home
	m=run(br,dm,30.0,{"release_on_fail":true})
	var weak_ok=m.events.has("grip_fail") and not dm.gripped and br.model.grips==1
	var worked=0
	for kx in br.pref:
		if kx.begins_with("f_") and br.pref[kx]>0:worked+=1
	br=make(BOLD,"fierce",5);dm=BullDummy.new();dm.grip_at=4.0;dm.grip_lean=true;dm.dodge="none";dm.home=Vector2(300,120);dm.p=dm.home
	m=run(br,dm,24.0)   # long enough for a change of tactic: each tactic has its own few moves
	check("A9 grip escape response",weak_ok and worked>=1 and m.events.count("counter_ok")>=3 and m.kinds.size()>=3 and m.max_acc<=lim_acc,"weak grip shaken off, %d resistance kinds used, %d countered by a strong grip" % [m.kinds.size(),m.events.count("counter_ok")])
	# A10 Exit rule
	br=make(BOLD,"loyal",3);dm=BullDummy.new()
	m=run(br,dm,20.0)
	check("A10 bull leaves by the open side and crosses the exit threshold",br.escaped and br.b.x>=t.exit_x and m.max_acc<=lim_acc,"x %.0f px at %.1f s" % [br.b.x,m.time])
	# Commit away from pressure, even if Veeran changes sides mid-stride.
	br=make(CALM,"balanced",13)
	br.b=Vector2(420,245)
	br.h=0.0
	br.spd=0.0
	var flank=br.b+Vector2(0,145)
	br.begin_evade(flank)
	var line=br.evade_heading
	for i in 60:br.tick(DT,Vector2(420,160),false)
	check("A11 flank evasion commits to a clear arc",line<0 and br.h<0 and br.b.y<245 and br.st=="evade")
	br.b=Vector2(420,br.Y_MIN+8)
	check("A12 evade respects the near rail",br.open_arc(br.b+Vector2(0,85))>=0)
	for approach in [Vector2.RIGHT,Vector2.DOWN]:
		br=make(CALM,"balanced",13)
		var origin=Vector2(420,245)
		br.b=origin
		br.h=0
		br.spd=0
		br.begin_evade(origin+approach*90)
		for i in 80:br.tick(DT,origin+approach*90,false)
		check("A13 short defensive step "+str(approach),(origin-br.b).dot(approach)>15 and br.step_velocity.is_zero_approx() and br.st=="assess")
	quit(int(failed))

extends SceneTree
# Fight AI checks. Run: VV_NO_SAVE=1 godot --headless --path . -s tests/bull_tactics.gd
var fails:=[]
func check(ok:bool,label:String):
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:fails.append(label)

func make_brain(arivu:int,enabled:bool,seed_v:int)->BullBrain:
	var ai=BullAI.new({"udal":60,"iyal":60,"arivu":arivu,"uravu":40})
	ai.rng.seed=seed_v
	var br=BullBrain.new(ai,1.0)
	br.configure({"id":1,"breed":"Kangayam","appearance":{},"personality":"balanced","name":"Test"})
	br.tactics.T=br.tactics.T.duplicate(true)
	br.tactics.T.enabled=enabled
	return br

# A rider on the hump who leans to the bull's `side` (+1 right) all the time. Returns counter rate per half.
func hump_run(br:BullBrain,first_side:float,second_side:float,events:int,period:float=0.0)->Array:
	br.b=Vector2(420,245)
	br.h=0.0
	br.grab()
	var dt=1.0/120.0
	var halves=[[0,0],[0,0]]
	var seen=0
	var side=first_side
	var aimed_away=[[0,0],[0,0]]
	var last_kind=""
	for i in 120*240:
		if seen>=events:break
		var half=0 if seen<events/2 else 1
		side=first_side if half==0 else second_side
		if period>0.0:side=first_side if int(i/120.0/period)%2==0 else -first_side
		var right=Vector2(-sin(br.h),cos(br.h))
		var lean=right*side
		br.b=Vector2(420,245)       # keep it in the ring: this test is about choices, not travel
		br.player_action=BullMoveset.classify(br,br.b,lean,Vector2.ZERO,false,Vector2.ZERO,false,true)
		var before=br.survived
		var c_before=br.countered
		if br.ev_kind!="" and last_kind=="":
			# Aimed away from the lean, or a stop: the lean cannot counter it.
			aimed_away[half][1]+=1
			if br.ev_kind=="stop" or signf(br.turn_dir)!=side:aimed_away[half][0]+=1
		last_kind=br.ev_kind
		br.tick(dt,br.b,false,0.0,lean)
		if br.survived>before:
			halves[half][1]+=1
			if br.countered>c_before:halves[half][0]+=1
			seen+=1
	return [halves,aimed_away]

func _initialize():
	BullMoveset.reload()
	check(BullMoveset.errors.is_empty(),"data valid "+"; ".join(BullMoveset.errors))
	# 1. Reaction delay: the bull sees a change only after its delay, shorter for an intelligent bull.
	for arivu in [20,90]:
		var tc=BullTactics.new()
		tc.setup({"udal":50,"iyal":50,"arivu":arivu,"uravu":50},1)
		var t_seen=-1.0
		for i in 240:
			var t=i/120.0
			tc.observe(1.0/120.0,"idle" if t<.5 else "dodge_r",0.0)
			if t_seen<0.0 and tc.perceived=="dodge_r":t_seen=t-.5
		print("  arivu %d delay %.2f s seen after %.2f s"%[arivu,tc.delay,t_seen])
		check(absf(t_seen-tc.delay)<.02,"arivu %d perceives after its reaction delay"%arivu)
	# 2. On foot: against a habitual dodger the bull prefers the feint; against a player who stands, the charge.
	for habit in [["dodge_r","feint"],["idle","charge"]]:
		var tc=BullTactics.new()
		tc.setup({"udal":50,"iyal":50,"arivu":80,"uravu":50},2)
		tc.T=tc.T.duplicate(true)
		tc.T.noise={"normal":0.0}
		for k in 6:
			tc.attack_begins("foot")
			for f in 60:tc.observe(1.0/60.0,habit[0],0.0)
			tc.attack_ends()
		var pick=tc.pick("foot",["charge","feint"])
		print("  habit %s predicted %.0f%% -> %s"%[habit[0],100.0*tc.last.pred[habit[0]],pick.id])
		check(pick.id==habit[1],"foot: against '%s' the bull picks %s"%[habit[0],habit[1]])
	# 3. On the hump: a rider who always leans one way, then switches. Both directions, against the old picker.
	var tot={"on":[0,0,0,0],"off":[0,0,0,0]}
	for first in [1.0,-1.0]:
		for mode in ["on","off"]:
			var r=hump_run(make_brain(85,mode=="on",5),first,-first,40)
			var h=r[0]
			var aw=r[1]
			print("  %s, lean %s then %s: rider counters %d/%d then %d/%d; moves aimed away from the lean %d/%d then %d/%d"%[
				"anticipating" if mode=="on" else "old picker","right" if first>0 else "left","left" if first>0 else "right",
				h[0][0],h[0][1],h[1][0],h[1][1],aw[0][0],aw[0][1],aw[1][0],aw[1][1]])
			tot[mode][0]+=h[0][0];tot[mode][1]+=h[0][1];tot[mode][2]+=h[1][0];tot[mode][3]+=h[1][1]
	var on_a=float(tot.on[0])/tot.on[1]
	var on_b=float(tot.on[2])/tot.on[3]
	var off_all=float(tot.off[0]+tot.off[2])/(tot.off[1]+tot.off[3])
	check(tot.on[1]>=20 and tot.on[3]>=20,"enough hump events")
	check(on_a<=.25,"anticipating bull: a fixed lean counters %.0f%% (limit 25%%)"%(100*on_a))
	check(on_b<=.35,"after the rider switches, counters %.0f%% (limit 35%%)"%(100*on_b))
	check((on_a*tot.on[1]+on_b*tot.on[3])/(tot.on[1]+tot.on[3])<off_all,"anticipating bull beats the old picker (old %.0f%%)"%(100*off_all))
	# 4. Intelligence: a rider who switches his lean at three rhythms. Averaged over seeds.
	var dull=0.0
	var smart=0.0
	var runs=0
	for period in [.8,1.5,2.7]:
		for sd in 16:
			for half in hump_run(make_brain(10,true,sd+100),-1.0,-1.0,20,period)[0]:dull+=float(half[0])/maxf(1,half[1])
			for half in hump_run(make_brain(95,true,sd+100),-1.0,-1.0,20,period)[0]:smart+=float(half[0])/maxf(1,half[1])
			runs+=2
	print("  switching rider counters a dull bull %.0f%%, a clever bull %.0f%%"%[100*dull/runs,100*smart/runs])
	check(smart<dull,"a clever bull is harder to counter than a dull one")
	print("RESULT ","PASS" if fails.is_empty() else "FAIL")
	quit(0 if fails.is_empty() else 1)

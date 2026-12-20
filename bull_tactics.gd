class_name BullTactics
extends RefCounted
# Fight AI for the ten moves. The bull sees the player late (reaction delay from intelligence), predicts
# his next action from what he did against earlier attacks, and picks the move with the best expected
# payoff, shaped by bold / cunning / intelligent traits, mood (rage, tiredness), recent use and noise.
# Tuning lives in data/bull_moveset.json under "tactics". Ideas from fighting-game CPUs: frame data and
# payoff tables (Tekken), reading player habits (Killer Instinct Shadows), visible enrage and tired states
# (Monster Hunter).

var T:Dictionary
var traits:={"bold":.5,"cunning":.5,"intelligent":.5}
var rng:=RandomNumberGenerator.new()
var clock:=0.0
var delay:=.3
var rage:=0.0
var tired:=0.0
var _seen:Array=[]                 # [time, action] in observation order
var _pos:Array=[]                  # [time, player position] for the delayed view
var seen_p:=Vector2.INF            # player position as the bull sees it now (delayed)
var perceived:="idle"              # player action as the bull sees it now (delayed)
var responses:={"foot":{},"hump":{}}   # decayed counts of the player's answer to an attack
var _used:={}                      # move -> decayed recent use
var _resp:={}                      # action -> seconds during the current attack
var _resp_phase:=""
var last:={}                       # diagnostics of the last pick

func setup(uyir:Dictionary,seed_v:int=-1):
	T=BullMoveset.data().get("tactics",{})
	for k in traits:
		var w:Dictionary=T.get("traits",{}).get(k,{})
		var sum=0.0
		var v=0.0
		for stat in w:
			v+=float(w[stat])*float(uyir.get(stat,50))/100.0
			sum+=absf(float(w[stat]))
		traits[k]=clampf(v/sum,0,1) if sum>0.0 else .5
	var r:Dictionary=T.get("reaction_s",{"slow":.45,"fast":.12})
	delay=lerpf(float(r.slow),float(r.fast),traits.intelligent)
	if seed_v>=0:rng.seed=seed_v
	else:rng.randomize()

func enabled()->bool:return bool(T.get("enabled",true))

# ------------------------------------------------------------------ perception

# Called every tick with the player's true action. The bull only acts on what it saw `delay` seconds ago.
func observe(dt:float,action:String,fatigue:float,p:Vector2=Vector2.INF):
	clock+=dt
	# The bull steers at where it last saw the player, one reaction time ago, not at the live input.
	if p!=Vector2.INF:
		_pos.append([clock,p])
		while _pos.size()>1 and _pos[1][0]<=clock-delay:_pos.pop_front()
		seen_p=_pos[0][1]
	if _seen.is_empty() or _seen.back()[1]!=action:_seen.append([clock,action])
	while _seen.size()>1 and _seen[1][0]<=clock-delay:_seen.pop_front()
	if _seen[0][0]<=clock-delay:perceived=_seen[0][1]
	var rg:Dictionary=T.get("rage",{})
	rage=clampf(rage-float(rg.get("decay_per_s",.04))*dt,0,1)
	tired=fatigue
	var hl=float(T.get("repeat_half_life_s",8.0))
	for k in _used:_used[k]*=pow(.5,dt/hl)
	if _resp_phase!="" and perceived!="idle":_resp[perceived]=_resp.get(perceived,0.0)+dt

func event(kind:String):
	rage=clampf(rage+float(T.get("rage",{}).get("per_"+kind,0.0)),0,1)

# An attack starts: collect what the player does until it ends.
func attack_begins(phase:String):
	_resp_phase=phase
	_resp.clear()

# The attack is over: store the player's dominant answer (idle when he did nothing).
func attack_ends():
	if _resp_phase=="":return
	var best="idle"
	var bt=.06
	for a in _resp:
		if _resp[a]>bt:
			bt=_resp[a]
			best=a
	var hl=float(T.get("memory_half_life_s",30.0))
	var book:Dictionary=responses[_resp_phase]
	# Recency: older answers fade with a half-life, so a changed habit wins.
	var k=pow(.5,(clock-float(book.get("_t",clock)))/hl)
	for a in book.keys():
		if a!="_t":book[a]*=k
	book[best]=float(book.get(best,0.0))+1.0
	book["_t"]=clock
	_resp_phase=""

# Probability of each player action in this phase: earlier answers, plus what he is doing now, plus a flat prior.
func predict(phase:String)->Dictionary:
	var acts=BullMoveset.phase_actions(phase)
	var book:Dictionary=responses.get(phase,{})
	var pw=float(T.get("prior_weight",1.0))/maxf(1.0,acts.size())
	var out={}
	var sum=0.0
	for a in acts:
		var v=pw+float(book.get(a,0.0) if a!="_t" else 0.0)+(float(T.get("now_weight",.6)) if a==perceived else 0.0)
		out[a]=v
		sum+=v
	for a in out:out[a]/=sum
	return out

# ------------------------------------------------------------------ choice

# Score one move aimed at side (+1 right, -1 left) against the predicted player action.
func score(id:String,side:float,phase:String,pred:Dictionary)->Dictionary:
	var W:Dictionary=T.get("weights",{})
	var tr:Dictionary=T.get("trust",{"low":.4,"high":1.4})
	var ev=0.0
	var mass=0.0
	for a in pred:
		var v=BullMoveset.payoff(id,a,side)
		if is_nan(v):continue
		ev+=pred[a]*v
		mass+=pred[a]
	ev=ev/mass if mass>0.0 else 0.0
	var trust=lerpf(float(tr.low),float(tr.high),traits.intelligent)
	var persona=0.0
	for k in T.get("persona",{}).get(id,{}):persona+=float(T.persona[id][k])*(traits[k]-.5)*2.0
	var mood=0.0
	var md:Dictionary=T.get("mood",{}).get(id,{})
	mood+=float(md.get("rage",0.0))*rage+float(md.get("tired",0.0))*tired
	var rep=float(_used.get(id,0.0))
	var cost=float(BullMoveset.move(id).get("stamina",0.0))*(.4+tired)
	var noise=(rng.randf()*2.0-1.0)*float(T.get("noise",{}).get(str(T.get("difficulty","normal")),.22))*(1.0-.5*traits.intelligent)
	var total=float(W.get("payoff",1.0))*trust*ev+float(W.get("persona",.35))*persona+float(W.get("mood",.3))*mood \
		-float(W.get("repeat",.35))*rep-float(W.get("stamina",.4))*cost+noise
	return {"id":id,"side":side,"ev":ev,"persona":persona,"mood":mood,"repeat":rep,"cost":cost,"noise":noise,"total":total}

# Pick among candidates. sides: move -> allowed sides (sided moves may try both).
func pick(phase:String,candidates:Array,sides:Dictionary={},fit:Dictionary={})->Dictionary:
	var pred=predict(phase)
	var best={}
	var rows=[]
	for id in candidates:
		var options:Array=sides.get(id,[1.0,-1.0] if bool(BullMoveset.move(id).get("sided",false)) else [1.0])
		var top={}
		for s in options:
			var r=score(id,s,phase,pred)
			r.total+=float(fit.get(id,0.0))
			if top.is_empty() or r.total>top.total:top=r
		rows.append(top)
		if best.is_empty() or top.total>best.total:best=top
	last={"phase":phase,"pred":pred,"rows":rows,"chosen":best.get("id",""),"side":best.get("side",1.0),"perceived":perceived,"delay":delay}
	return best

func used(id:String):
	_used[id]=float(_used.get(id,0.0))+1.0

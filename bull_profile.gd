class_name BullProfile
extends RefCounted
# Compact persistent bull profile, version 1. Four Uyir pillars plus identity and history summaries.
# Built from the existing bull record (0-100 Uyir). Only learned and non-derivable values are stored back,
# under record["engine"]. Encounter state (stamina, stress, position) is never stored here.
const VERSION=1
const LIMIT=5120

static func f(v)->float:
	return clampf(float(v)/100.0,0,1)

static func from_record(r:Dictionary)->Dictionary:
	var e:Dictionary=r.get("engine",{})
	var udal=f(r.get("udal",45));var iyal=f(r.get("iyal",45));var arivu=f(r.get("arivu",45));var uravu=f(r.get("uravu",40))
	var matches=int(r.get("matches",0))
	var age=int(r.get("age_years",4))
	var grit=clampf((1.0-uravu)*.6+iyal*.4,0,1)
	var dev=clampf(.55+.15*minf(age,6)/2.0-.08*maxf(age-7,0),.5,1.0)
	var p={
		"v":VERSION,
		"id":int(r.get("id",1)),"name":str(r.get("name","Kaalai")),"breed":str(r.get("breed","Kangayam")),
		"look":r.get("appearance",{}).duplicate(),
		"personality":str(r.get("personality","balanced")),
		"udal":{"age":age,"mass":round(BullTuning.shared().mass_base*(.85+.3*udal)*dev),"strength":udal,
			"agility":clampf(.4+.35*arivu+.25*udal,0,1),"endurance":clampf(udal*.8+f(r.get("health",100))*.2,0,1),"development":dev},
		"iyalbu":{"temperament":iyal,"alertness":arivu,"courage":grit,
			"confidence":clampf(.65*iyal+.35*grit+.03*minf(int(r.get("bull_victories",0)),5),0,1)},
		"arivu":{"experience":clampf(matches/20.0,0,1),"adaptability":clampf(.25+.75*arivu,0,1),
			"pref":e.get("pref",{}).duplicate(),"model":e.get("model",{}).duplicate()},
		"uravu":{"bond":uravu,"trust":clampf(uravu*.7+f(r.get("mood",60))*.3,0,1),"familiarity":clampf(matches/12.0,0,1)},
		"history":{"arena":e.get("arena",{"n":0,"escaped":0,"held":0,"gores":0,"charges":0}).duplicate(),
			"training":e.get("training",{"n":0}).duplicate()}}
	return p

# Text form for storage and future online exchange. Rounded to keep it small.
static func to_json(p:Dictionary)->String:
	return JSON.stringify(_round(p))

static func from_json(s:String)->Dictionary:
	var p=JSON.parse_string(s)
	if typeof(p)!=TYPE_DICTIONARY or int(p.get("v",0))>VERSION or int(p.get("v",0))<1:return {}
	for pillar in ["udal","iyalbu","arivu","uravu","history"]:
		if typeof(p.get(pillar))!=TYPE_DICTIONARY:return {}
	p.v=int(p.v);p.id=int(p.id)
	for k in p.arivu.pref:p.arivu.pref[k]=clampf(float(p.arivu.pref[k]),-BullTuning.shared().pref_max,BullTuning.shared().pref_max)
	return p

static func size(p:Dictionary)->int:
	return to_json(p).to_utf8_buffer().size()

static func _round(v):
	if typeof(v)==TYPE_FLOAT:
		var r=snappedf(v,.001)
		return int(r) if r==floorf(r) else r
	if typeof(v)==TYPE_DICTIONARY:
		var d={}
		for k in v:d[k]=_round(v[k])
		return d
	return v

# Fold what the bull learned in one encounter back into its record. Bounded and decayed.
static func store(r:Dictionary,brain,outcome:String):
	var t=BullTuning.shared()
	var e:Dictionary=r.get("engine",{})
	var old:Dictionary=e.get("pref",{})
	var pref={}
	for k in brain.pref:
		var v=lerpf(float(old.get(k,0.0)),float(brain.pref[k]),t.carry_over)
		if absf(v)>=.005:pref[k]=snappedf(clampf(v,-t.pref_max,t.pref_max),.001)
	var a:Dictionary=e.get("arena",{"n":0,"escaped":0,"held":0,"gores":0,"charges":0})
	a.n=int(a.n)+1
	a.escaped=int(a.escaped)+int(outcome=="escaped")
	a.held=int(a.held)+int(outcome=="won")
	a.gores=int(a.gores)+int(brain.log.get("gore",0))
	a.charges=int(a.charges)+int(brain.charges)
	r["engine"]={"v":VERSION,"pref":pref,"arena":a,"training":e.get("training",{"n":0}),
		"model":{"dodge":snappedf(brain.model.dodge*t.carry_over,.001),"grip":snappedf(brain.model.grip*t.carry_over,.001)}}

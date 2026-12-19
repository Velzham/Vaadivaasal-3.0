extends "res://tests/bull_engine.gd"
# Personality measurement. Same seeds and the same rider for every bull. Brain level, no rendering.
# Env: SEEDS (default 12), SECONDS (60), SAME_UYIR=1 gives every style the same body and mind (60,60,60,60),
# OUT=path writes the table as JSON. Exit code 1 when two engaging styles cannot be told apart.
const STYLES={
	"fierce":{"udal":55,"iyal":90,"arivu":45,"uravu":20},
	"cunning":{"udal":55,"iyal":45,"arivu":90,"uravu":40},
	"loyal":{"udal":50,"iyal":35,"arivu":45,"uravu":90},
	"iron":{"udal":92,"iyal":55,"arivu":45,"uravu":35},
	"balanced":{"udal":60,"iyal":60,"arivu":60,"uravu":60}}
const KEYS=["first_charge_s","charges","watch","feints","circles","rests","rest_s","pursuits","bout_s","hit_rate","mean_speed","learned"]

func one(uyir:Dictionary,style:String,sd:int,dodge:String,seconds:float)->Dictionary:
	var br=make(uyir,style,sd)
	var dm=BullDummy.new()
	dm.dodge=dodge
	var m=run(br,dm,seconds)
	var l=br.log
	var learned=0.0
	for k in br.pref:learned=maxf(learned,absf(br.pref[k]))
	return {"first_charge_s":m.first_charge if m.first_charge>=0 else seconds,"charges":float(m.charges.size()),
		"watch":float(l.get("act_observe",0)+l.get("act_assess",0)),"feints":float(l.get("act_feint",0)),"circles":float(l.get("act_circle",0)),
		"rests":float(l.get("act_recover",0)),"rest_s":m.rest_t,"pursuits":float(l.get("act_pursue",0)),
		"bout_s":float(m.n)*DT,"hit_rate":float(m.hits)/maxf(1.0,float(m.hits+m.dodges)),"mean_speed":m.speed_sum/maxf(1.0,m.n)/50.0,"learned":learned}

func _initialize():
	var seeds=int(OS.get_environment("SEEDS")) if OS.get_environment("SEEDS")!="" else 12
	var seconds=float(OS.get_environment("SECONDS")) if OS.get_environment("SECONDS")!="" else 60.0
	var same=OS.get_environment("SAME_UYIR")=="1"
	var table={}
	for style in STYLES:
		var rows=[]
		for sd in range(1,seeds+1):
			for dodge in ["left","alt"]:
				rows.append(one(STYLES.balanced if same else STYLES[style],style,sd,dodge,seconds))
		var stat={}
		for k in KEYS:
			var sum=0.0
			for r in rows:sum+=r[k]
			var mean=sum/rows.size()
			var v=0.0
			for r in rows:v+=pow(r[k]-mean,2)
			stat[k]=[snappedf(mean,.01),snappedf(sqrt(v/rows.size()),.01)]
		table[style]=stat
		var line="%-9s" % style
		for k in KEYS:line+=" | %s %.2f±%.2f" % [k,stat[k][0],stat[k][1]]
		print(line)
	# Two styles are distinct on a metric when their means differ by more than the pooled spread.
	var names=STYLES.keys()
	var weakest=INF
	for i in names.size():
		for j in range(i+1,names.size()):
			var clear=[]
			for k in KEYS:
				var a=table[names[i]][k];var b=table[names[j]][k]
				var pooled=sqrt((a[1]*a[1]+b[1]*b[1])/2.0)
				if absf(a[0]-b[0])>maxf(pooled,.05):clear.append(k)
			print("PAIR %s / %s: %d of %d measures differ by more than one spread: %s" % [names[i],names[j],clear.size(),KEYS.size(),", ".join(clear)])
			weakest=minf(weakest,clear.size())
	print("RESULT personality weakest pair differs on %d measures (%s)" % [weakest,"PASS" if weakest>=3 else "FAIL"])
	if OS.get_environment("OUT")!="":
		var f=FileAccess.open(OS.get_environment("OUT"),FileAccess.WRITE)
		f.store_string(JSON.stringify(table,"  "))
	quit(0 if weakest>=3 else 1)

extends Node
# Persistent game state: bulls, coins, experience, reputation, day. Saved as JSON after every change.
const SAVE_PATH="user://save.json"
const TIERS=[
	{"level":1,"name":"Village ring"},
	{"level":3,"name":"District festival"},
	{"level":5,"name":"State championship"}]
signal changed
var coins=600
var xp=0
var reputation=0
var day=1
var care_points=3
var train_points=3
var rounds=0
var wins=0
var selected=0
var bulls=[]
var market=[]
var next_id=1
var last_reward={}

func _ready():
	get_tree().root.theme=VVTheme.shared()
	if not load_game():new_game()
	if OS.has_environment("VV_TEST_BULLS") and bulls.size()<4:add_test_bulls()

# Test aid, enabled by env VV_TEST_BULLS. Not saved to disk until the next normal save.
func add_test_bulls():
	for tb in [make_bull("Test Calm",{"udal":35,"iyal":15,"arivu":30,"uravu":90}),make_bull("Test Fierce",{"udal":90,"iyal":95,"arivu":40,"uravu":10}),make_bull("Test Cunning",{"udal":60,"iyal":50,"arivu":95,"uravu":45})]:
		tb["test"]=true
		bulls.append(tb)

func new_game():
	coins=600;xp=0;reputation=0;day=1;care_points=3;train_points=3;rounds=0;wins=0;selected=0;next_id=1
	bulls=[make_bull("Karuppan",{"udal":45,"iyal":50,"arivu":40,"uravu":40})]
	selected=bulls[0].id
	roll_market()
	save()

func make_bull(bull_name:String,u:Dictionary)->Dictionary:
	var b={"id":next_id,"name":bull_name,"health":100,"hunger":70,"mood":60}
	next_id+=1
	for k in u:b[k]=u[k]
	return b

const NAMES=["Kaalai","Sengodan","Veeran","Kombu","Mayil","Rudran","Karuppan","Thangam","Pottu","Sivappu","Vellai","Ayyanar"]
func roll_market():
	market=[]
	var rng=RandomNumberGenerator.new()
	rng.seed=day*7919+level()*104729
	var pool=NAMES.duplicate()
	for i in 4:
		var base=30+level()*6
		var pick=rng.randi()%pool.size()
		market.append({"name":pool.pop_at(pick),
			"udal":clampi(base+rng.randi_range(-10,25),10,100),
			"iyal":clampi(base+rng.randi_range(-15,30),10,100),
			"arivu":clampi(base+rng.randi_range(-15,25),10,100),
			"uravu":clampi(15+rng.randi_range(0,25),5,100)})

func level()->int:
	return 1+int(xp/100)

func tier_name()->String:
	var n=TIERS[0].name
	for t in TIERS:
		if level()>=t.level:n=t.name
	return n

func bull(id:int=-1)->Dictionary:
	if id==-1:id=selected
	for b in bulls:
		if b.id==id:return b
	return bulls[0] if bulls.size()>0 else {}

func uyir(id:int=-1)->Dictionary:
	var b=bull(id)
	if b.is_empty():return {"udal":50,"iyal":50,"arivu":50,"uravu":50}
	return {"udal":b.udal,"iyal":b.iyal,"arivu":b.arivu,"uravu":b.uravu}

func price(b:Dictionary)->int:
	return int((b.udal+b.iyal+b.arivu+b.uravu)*2.2)+60

# Difficulty derived from Uyir and the rank of the ring. Gameplay timings stay fixed.
func charge_speed_mult(u:Dictionary)->float:
	return (.86+.30*u.udal/100.0)*(1.0+.03*(level()-1))
func lane_track_mult(u:Dictionary)->float:
	return .8+.5*u.arivu/100.0

func record_round(won:bool,holds:int,passes:int):
	rounds+=1
	var xp_gain=10+holds*12+(20 if won else 0)
	var coin_gain=15+holds*25+(60 if won else 0)
	var rep_gain=(5 if won else 0)+holds
	var before=level()
	xp+=xp_gain;coins+=coin_gain;reputation+=rep_gain
	if won:wins+=1
	var b=bull()
	if not b.is_empty():
		b.hunger=maxi(0,b.hunger-15);b.mood=clampi(b.mood+(-6 if won else 8),0,100)
	last_reward={"xp":xp_gain,"coins":coin_gain,"rep":rep_gain,"level_up":level()>before,"level":level()}
	save()

func next_day():
	day+=1;care_points=3;train_points=3
	for b in bulls:
		b.hunger=maxi(0,b.hunger-25)
		b.health=clampi(b.health+(8 if b.hunger>30 else -10),0,100)
		b.mood=clampi(b.mood+(2 if b.hunger>30 else -8),0,100)
	roll_market()
	save()

func to_dict()->Dictionary:
	return {"coins":coins,"xp":xp,"reputation":reputation,"day":day,"care_points":care_points,"train_points":train_points,"rounds":rounds,"wins":wins,"selected":selected,"bulls":bulls.filter(func(x):return not x.get("test",false)),"market":market,"next_id":next_id}

func save():
	if OS.has_environment("VV_NO_SAVE"):
		changed.emit()
		return
	var f=FileAccess.open(SAVE_PATH,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify(to_dict()))
	changed.emit()

func load_game()->bool:
	if not FileAccess.file_exists(SAVE_PATH):return false
	var d=JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(d)!=TYPE_DICTIONARY or not d.has("bulls") or d.bulls.is_empty():return false
	for k in ["coins","xp","reputation","day","care_points","train_points","rounds","wins","selected","next_id"]:
		if d.has(k):set(k,int(d[k]))
	bulls=[]
	for b in d.bulls:
		var nb={}
		for k in b:nb[k]=(int(b[k]) if typeof(b[k])==TYPE_FLOAT else b[k])
		bulls.append(nb)
	market=[]
	for b in d.get("market",[]):
		var nb={}
		for k in b:nb[k]=(int(b[k]) if typeof(b[k])==TYPE_FLOAT else b[k])
		market.append(nb)
	if market.is_empty():roll_market()
	return true

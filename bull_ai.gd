class_name BullAI
extends RefCounted
# Chooses bull behaviours from Uyir attributes (0-100 each).
# udal = body (stamina, strength), iyal = nature (aggression), arivu = intellect (feints), uravu = bond (calm).
var uyir={"udal":50,"iyal":50,"arivu":50,"uravu":50}
var last=""
var rng=RandomNumberGenerator.new()

func _init(a:Dictionary={}):
	for k in a:uyir[k]=a[k]
	rng.randomize()

func aggression()->float:return uyir.iyal/100.0
func stubborn()->float:return clampf((100.0-uyir.uravu)/100.0*.6+uyir.iyal/100.0*.4,0,1)
func cunning()->float:return uyir.arivu/100.0
func stamina()->float:return uyir.udal/100.0

func _weighted(table:Dictionary)->String:
	var total=0.0
	for k in table:total+=pow(table[k],2.0)*(0.25 if k==last else 1.0)
	var r=rng.randf()*total
	for k in table:
		r-=pow(table[k],2.0)*(0.25 if k==last else 1.0)
		if r<=0:
			last=k
			return k
	return table.keys()[0]

# Pre-charge display while the lane is locking: aggression paws and sweeps, stubbornness grounds and roots,
# intellect stares and assesses, everyone snorts or tosses now and then.
func pick_display()->String:
	var a=aggression();var s=stubborn();var c=cunning()
	return _weighted({
		"paw_ground":.6+3.2*a,
		"scrape_ground":.2+1.5*a,
		"head_lower_raise":.4+3.0*s,
		"root_ground":.2+2.2*s*a,
		"snort":1.0+a,
		"head_toss":.8+1.4*a,
		"horn_sweep":.3+2.0*a,
		"alert_scan":.6+3.0*c,
		"restless_step":.4+(1.0-stamina()),
		"stomp":.3+1.6*a,
		"rear":.15+1.2*a*s})

# Rest-state: what the bull does after a pass.
func pick_after(won:bool)->String:
	if won:return "weight_shift" if stamina()<.55 else "snort"
	return _weighted({"head_toss":1.0+aggression(),"snort":1.0,"horn_sweep":.3+aggression()})

# Chance that the bull bucks while carrying a rider. Higher aggression and body, less bond.
func buck_chance()->float:
	return clampf(.1+.6*aggression()+.2*stamina()-.2*(uyir.uravu/100.0),0,.9)

# --- Manoeuvres. Uyir sets how often each fires. Each returns a chance in 0..1 per event or per second.
# Sudden turn (jink) mid-charge: cunning and bodily agility.
func jink_chance()->float:return clampf(.05+.5*cunning()+.15*stamina(),0,.8)
# Pivot to face the rider at the start of the lock-on: aggressive or cunning bulls turn on the spot.
func pivot_chance()->float:return clampf(.1+.45*aggression()+.3*cunning(),0,.85)
# Skid at the end of an unheld charge: heavy, fast bulls skid more.
func skid_chance()->float:return clampf(.3+.6*stamina(),0,.9)
# Back-up after the rider misses: stubborn, aggressive bulls.
func backup_chance()->float:return clampf(.1+.5*stubborn(),0,.8)
# Escape run after a clean hold: strong, wary bulls break away.
func escape_chance()->float:return clampf(.2+.6*stamina()*(1.0-uyir.uravu/150.0),0,.9)

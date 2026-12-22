class_name HoldTactics
extends RefCounted
# What the bull tries while a rider holds the hump. Three tactics, all numbers in data/match_rules.json under "hold".
#   run    drags the rider along the lane, sometimes for the open side
#   buck   bucks and rears early and often
#   fight  turns, spins and swings his body in a small area
# Every bull mixes all three. Temperament sets how often. When a spell does not loosen the grip he trusts that
# tactic less and picks again. The player is never told which tactic or type it is.
var cfg:Dictionary=MatchRules.load_config().hold
var nature:Dictionary=cfg.temperaments.Balanced
var weights:={}
var now:="run"
var to_exit:=false
var turn:=1.0          # side of the tight circle in a fight
var spell:=0.0
var pace_f:=.5
var grip_at:=0.0       # rider's grip loss when the spell began
var log:=[]            # diagnostics
var rng:RandomNumberGenerator

func setup(rec:Dictionary,r:RandomNumberGenerator):
	rng=r
	var kind:String=str(rec.get("temperament",""))
	if not cfg.temperaments.has(kind):
		kind={"Fierce Charger":"Feisty","Clever Tactician":"Cunning","Steady Partner":"Calm","Iron Hump":"Proud"}.get(BullData.derive_personality(rec),"Balanced")
	nature=cfg.temperaments[kind]

func begin(grip_loss:float,urge_out:bool):
	weights={"run":float(nature.run),"buck":float(nature.buck),"fight":float(nature.fight)}
	log.clear()
	_pick(grip_loss,urge_out)

func tactic()->Dictionary:
	return cfg.tactics[now]

func between(pair:Array)->float:
	return lerpf(float(pair[0]),float(pair[1]),rng.randf())

func gap()->float:
	return between(tactic().gap)

func pace()->float:
	return lerpf(float(tactic().pace[0]),float(tactic().pace[1]),pace_f)

func fit(move:String)->float:
	return float(tactic().fit.get(move,0.0))

# Call between two moves. grip_loss: 0 firm, 1 gone.
func judge(dt:float,grip_loss:float,urge_out:bool):
	spell-=dt
	if spell>0.0:return
	if grip_loss-grip_at<float(cfg.works_if_grip_lost):
		weights[now]*=lerpf(float(cfg.failed_tactic_weight),1.0,clampf((float(nature.patience)-.7)*.5,0,1))
	_pick(grip_loss,urge_out)

# The rider answered a move well: he has pulled the head round, away from the open side.
func countered():
	to_exit=false
	turn=-turn

func _pick(grip_loss:float,urge_out:bool):
	var sum:=0.0
	for k in weights:sum+=weights[k]
	var r:=rng.randf()*sum
	for k in weights:
		now=k
		r-=weights[k]
		if r<=0.0:break
	spell=between(tactic().spell)*float(nature.patience)
	pace_f=rng.randf()
	grip_at=grip_loss
	to_exit=now=="run" and (urge_out or rng.randf()<float(cfg.exit_chance))
	turn=1.0 if rng.randf()<.5 else -1.0
	log.append(now)

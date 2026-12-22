class_name MatchRules
extends RefCounted
# The referee. It decides who wins and why, and it knows nothing about the scene.
# Every number comes from data/match_rules.json.
#
# VEERAN wins with one valid hump grip that lasts 15 m of bull travel, or 30 s, or 3 power moves that he counters.
# BULL wins when it leaves the legal zone, breaks an established grip, or Veeran fails 3 power-move counters.
# Power moves are the buck and the rear. All other resistance moves count as neither.
# The bull also wins when the bout time runs out (time_up). An established hold may finish first: the last hold.
# He wins too when the player leaves a ranked bout (quit).
# If the rider lets go himself, the grip starts again from zero. His failed counters stay.
const PATH:="res://data/match_rules.json"
const VEERAN:="veeran"
const BULL:="bull"

var cfg:Dictionary=load_config()
var winner:=""
var reason:=""            # grip_metres, grip_seconds, jumps, left_zone, grip_broken, failed_counters, time_up, quit
var elapsed:=0.0          # bout time
var last_hold:=false      # time is up, but an established grip goes on
var grip_seconds:=0.0     # the current grip
var grip_metres:=0.0
var jumps:=0
var failed_counters:=0    # the whole match
var best_progress:=0.0    # of the best grip
var best:={"grip_seconds":0.0,"grip_metres":0.0,"jumps_survived":0}

static func load_config()->Dictionary:
	var d=JSON.parse_string(FileAccess.get_file_as_string(PATH))
	assert(d is Dictionary,"match_rules.json is not valid")
	return d

func num(key:String)->float:
	return float(cfg[key])

func over()->bool:
	return winner!=""

func established()->bool:
	return grip_seconds>=num("grip_established_seconds")

func grip_started():
	grip_seconds=0.0
	grip_metres=0.0
	jumps=0

# Call each tick while both hands are on the bull. metres = bull travel in this tick.
func grip_tick(dt:float,metres:float):
	if over():return
	grip_seconds+=dt
	grip_metres+=metres
	_keep_best()
	if grip_metres>=num("win_grip_metres"):_end(VEERAN,"grip_metres")
	elif grip_seconds>=num("win_grip_seconds"):_end(VEERAN,"grip_seconds")

# Call when a resistance move ends and the rider is still on.
func move_ended(kind:String,countered:bool):
	if over() or not kind in cfg.power_moves:return
	if countered:
		jumps+=1
		_keep_best()
		if jumps>=int(cfg.win_jumps):_end(VEERAN,"jumps")
	else:
		failed_counters+=1
		if failed_counters>=int(cfg.lose_failed_counters):_end(BULL,"failed_counters")

# The bull threw the rider off.
func grip_broken():
	if established():_end(BULL,"grip_broken")

# Call each tick of the bout. held = both hands are on the bull now.
func clock(dt:float,held:=false):
	if over():return
	elapsed+=dt
	if elapsed<num("bout_seconds"):return
	last_hold=held and established()
	if not last_hold:_end(BULL,"time_up")

func time_left()->float:
	return maxf(0.0,num("bout_seconds")-elapsed)

func quit():
	_end(BULL,"quit")

func left_zone():
	_end(BULL,"left_zone")

# 0 to 1: how near Veeran is to a win, by his best route.
func progress()->float:
	return clampf(maxf(maxf(grip_metres/num("win_grip_metres"),grip_seconds/num("win_grip_seconds")),jumps/num("win_jumps")),0,1)

func result()->Dictionary:
	return {"winner":winner,"reason":reason,"grip_seconds":snappedf(best.grip_seconds,.01),"grip_metres":snappedf(best.grip_metres,.01),
		"jumps_survived":int(best.jumps_survived),"failed_counters":failed_counters}

func _keep_best():
	best.grip_seconds=maxf(best.grip_seconds,grip_seconds)
	best.grip_metres=maxf(best.grip_metres,grip_metres)
	best.jumps_survived=maxi(best.jumps_survived,jumps)
	best_progress=maxf(best_progress,progress())

func _end(who:String,why:String):
	if over():return
	winner=who
	reason=why

class_name BullPerf
extends RefCounted
# Opt-in section timer for the bull engine. Off unless VV_PROFILE=1. Cost when off: one bool test per section.
static var on:=OS.get_environment("VV_PROFILE")=="1"
static var acc:={}       # section -> [total usec, calls, max usec]

static func t0()->int:
	return Time.get_ticks_usec() if on else 0

static func add(section:String,start:int):
	if not on:return
	var us=Time.get_ticks_usec()-start
	var r=acc.get(section)
	if r==null:
		acc[section]=[us,1,us]
		return
	r[0]+=us
	r[1]+=1
	if us>r[2]:r[2]=us

static func report()->Dictionary:
	var out={}
	for k in acc:out[k]={"mean_us":float(acc[k][0])/acc[k][1],"max_us":acc[k][2],"calls":acc[k][1],"total_ms":acc[k][0]/1000.0}
	return out

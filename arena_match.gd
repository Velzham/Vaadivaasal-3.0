class_name ArenaMatch
extends RefCounted
# The one door into an arena match.
#
#   var m := ArenaMatch.begin(bull_profile, "village_open", true)
#   m.finished.connect(my_function)      # my_function(result: Dictionary)
#   m.open(get_tree())                   # loads the arena
#
# in:   bull_profile  bull record, the same shape as GameState.bulls[i]. Missing keys get average values.
#       arena_id      EventDef id in data/events, for example "village_open"
#       ranked        true: the bull keeps what it learned (written to bull_profile.engine). false: friendly match
# out:  winner            "veeran" or "bull"
#       reason            "grip_metres", "grip_seconds", "jumps", "left_zone", "grip_broken", "failed_counters",
#                         "time_up" (the bout time ran out), "quit" (the player left a ranked bout)
#       grip_seconds      longest single grip
#       grip_metres       bull travel during the longest single grip
#       jumps_survived    most bucks and rears countered in one grip
#       failed_counters   power-move counters failed in the whole match
#
# The arena pays no reward and saves nothing for a match from begin(). The caller does that with the result.
# The result comes once, when the match is over and the bull has run out, just before the arena closes.
# The scene change frees the caller's screen. Connect an autoload, or read ArenaMatch.last_result in the next screen.
# A ranked match cannot be restarted. If the player leaves it, or closes the game, that is a loss with reason "quit".
# A friendly match can be restarted or left. Then there is no result.
signal finished(result:Dictionary)

const DEFAULTS:={"id":0,"name":"","breed":"Kangayam","personality":"balanced","udal":50,"iyal":50,"arivu":50,"uravu":40,
	"speed":50,"strength":50,"health":100,"mood":60,"age_years":4,"matches":0,"bull_victories":0,"appearance":{}}

static var current:ArenaMatch            # the match that the next arena scene plays. null: the arena reads GameState
static var last_result:Dictionary={}

var bull_profile:Dictionary              # the caller's own record, not a copy
var arena_id:=""
var ranked:=true
var return_screen:="home"                # revamp screen that opens after the match
var result:Dictionary={}

static func begin(profile:Dictionary,arena:String,is_ranked:bool)->ArenaMatch:
	var m:=ArenaMatch.new()
	m.bull_profile=profile
	m.arena_id=arena
	m.ranked=is_ranked
	current=m
	last_result={}
	return m

func open(tree:SceneTree):
	tree.change_scene_to_file("res://arena.tscn")

# The record that the arena plays with.
func bull()->Dictionary:
	var b:=bull_profile.duplicate(true)
	b.merge(DEFAULTS)
	return b

func finish(r:Dictionary):
	if not result.is_empty():return
	result=r
	last_result=r
	if current==self:current=null
	finished.emit(r)

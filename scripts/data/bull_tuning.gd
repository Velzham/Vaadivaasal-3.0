class_name BullTuning
extends Resource
## Bull Engine coefficients. EXPERIMENTAL: every value is a provisional tuning value, not verified cattle
## biomechanics. Units follow bull_brain.gd: px (50 px = 1 m), seconds, radians. Edit data/bull_tuning.tres.

@export_group("Locomotion")
@export var px_per_m:=50.0
@export var v_max:=450.0            ## 9.0 m/s gallop ceiling before fatigue
@export var trot_speed:=105.0       ## gait thresholds used for clip choice
@export var gallop_speed:=240.0
@export var gait_band:=.85          ## a gait is kept down to this share of its entry speed
@export var gait_hold:=.45          ## s a gait is held before it may change
@export var walk_max:=2.2           ## m/s the walk stride can match (clip pace limit)
@export var trot_min:=1.1
@export var trot_max:=4.25
@export var gallop_min:=1.1
@export var stand_speed:=.15        ## m/s below which a bull with no drive stands instead of marching in place
@export var stride_min:=1.1         ## m/s above which a braking bull keeps striding instead of standing
@export var accel:=350.0            ## 7.0 m/s2 drive, a = dv/dt
@export var brake:=425.0            ## 8.5 m/s2, braking distance d = v2 / (2 a)
@export var a_lat:=350.0            ## 7.0 m/s2, minimum turn radius r = v2 / a_lat
@export var pivot_rate:=4.4         ## rad/s planted turn at low speed
@export var ang_accel:=26.0         ## rad/s2
@export var wall_margin:=18.0       ## px kept clear when braking for a rail
@export var mass_base:=420.0        ## kg, momentum p = m v

@export_group("Energy and fatigue")
@export var e_move:=.200            ## stamina per second at full gallop
@export var e_accel:=.050
@export var e_turn:=.030
@export var e_struggle:=.050
@export var e_recover:=.075         ## stamina per second at rest
@export var rest_intensity:=.30     ## below this fraction of v_max the bull recovers
@export var fatigue_decay:=.003     ## accumulated fatigue lost per second at rest
@export var fatigue_speed:=.38      ## share of top speed lost when fully tired
@export var fatigue_accel:=.45
@export var fatigue_turn:=.28
@export var charge_min_stamina:=.30
@export var charge_gap:=2.2         ## s between charges when fresh; grows with tiredness
@export var charge_gap_tired:=4.0   ## extra gap factor when fully tired
@export var rest_target:=.72        ## below this stamina the bull considers a rest
@export var rest_min:=1.2           ## s, recovery duration when fresh
@export var rest_max:=4.5           ## s, recovery duration when fully tired
@export var rest_bonus:=8.0         ## fatigue decays this much faster during a deliberate rest

@export_group("Decision")
@export var decision_dt:=.1         ## 10 Hz, separate from the 120 Hz movement step
@export var w_effect:=.42
@export var w_feasible:=.18
@export var w_temper:=.16
@export var w_physio:=.14
@export var hysteresis:=.08
@export var min_variation:=.03
@export var min_commit:=.6
@export var patience_calm:=7.0      ## s of hunting before a calm bull is fully ready to charge
@export var patience_bold:=1.5
@export var standoff:=170.0         ## px the bull keeps while it weighs a charge
## cost C_a, base value, temperament weights (iyal = nature, arivu = alertness, grit = courage, conf = confidence)
@export var actions:={
	"approach":{"cost":.04,"temper":{"iyal":.2}},
	"pursue":{"cost":.12,"temper":{"iyal":.5,"conf":.3}},
	"observe":{"cost":.0,"temper":{"iyal":-.5,"arivu":.3}},
	"assess":{"cost":.02,"temper":{"arivu":.4,"grit":.3}},
	"circle":{"cost":.10,"temper":{"arivu":.7}},
	"feint":{"cost":.08,"temper":{"arivu":.8,"iyal":.1}},
	"charge":{"cost":.20,"temper":{"iyal":.8,"conf":.4,"grit":.2}},
	"hook":{"cost":.06,"temper":{"iyal":.6}},
	"pivot":{"cost":.03,"temper":{}},
	"recover":{"cost":.0,"temper":{"iyal":-.3}},
	"disengage":{"cost":.0,"temper":{"grit":-.6,"iyal":-.3,"conf":-.3}},
	"kick":{"cost":.10,"temper":{"iyal":.5}},
	"counter":{"cost":.06,"temper":{"iyal":.3,"conf":.3}},
	"evade":{"cost":.05,"temper":{"iyal":-.5,"arivu":.4}}}

@export_group("Temperament")
## One decision model serves every bull. A temperament is a set of weights on that model, never a script.
## bias: utility offset per action. patience: scale on the time before it is ready to commit.
## wait: how far that readiness gates a charge (0 charges at once, 1 waits for the moment).
## commit: scale on staying with a choice. thrift: scale on the stamina at which it rests.
## gap: scale on the pause between charges. stay: scale on how much hunting it accepts before it leaves.
## adapt: scale on learning rate. scout: may circle to study the rider before its first charge.
@export var styles:={
	"fierce":{"press_speed":190.0,"lead":.8,"spacing":8.0,
		"bias":{"charge":.10,"pursue":.10,"observe":-.10,"assess":-.06,"feint":-.08,"recover":-.12,"disengage":-.04},
		"patience":.5,"wait":.2,"commit":1.6,"thrift":.6,"gap":.7,"stay":.85,"adapt":.6},
	"cunning":{"press_speed":110.0,"lead":1.0,"spacing":48.0,
		"bias":{"feint":.12,"circle":.10,"observe":.08,"assess":.05,"charge":-.06,"evade":.06},
		"patience":1.6,"wait":.9,"commit":.7,"thrift":1.1,"gap":1.2,"stay":1.0,"adapt":1.35,"scout":1.0},
	"loyal":{"bias":{"disengage":.14,"observe":.06,"charge":-.10,"pursue":-.10,"evade":.08},
		"patience":1.5,"wait":.8,"commit":.8,"thrift":1.2,"gap":1.5,"stay":.5,"adapt":1.0},
	"iron":{"press_speed":38.0,"lead":.45,"spacing":32.0,
		"bias":{"charge":.04,"recover":.12,"counter":.08,"observe":.04,"feint":-.12,"evade":-.10,"disengage":-.12,"circle":-.06},
		"patience":1.0,"wait":.5,"commit":1.3,"thrift":1.3,"gap":1.3,"stay":1.8,"adapt":.8},
	"balanced":{}}

@export_group("Learning")
@export var learn_rate:=.30         ## EWMA rate, scaled by adaptability
@export var pref_max:=.25           ## bound on any learned preference L_a
@export var memory_decay:=.004      ## share of a preference lost per second
@export var carry_over:=.5          ## share of encounter learning kept in the profile
@export var aim_bias_max:=85.0      ## px the charge line shifts toward the rider's habitual dodge side
@export var stress_gain:=.5
@export var stress_decay:=.08

@export_group("Arena rule (needs owner approval)")
@export var exit_x:=850.0           ## crossing this without a qualifying hold ends the bout for the bull
@export var exit_rule:="bull_wins_without_hold"
@export var safety_factor:=1.75      ## hard stop at this multiple of the bull's own time and charge limits

static var _shared:BullTuning
static func shared()->BullTuning:
	if _shared==null:
		_shared=load("res://data/bull_tuning.tres") if ResourceLoader.exists("res://data/bull_tuning.tres") else BullTuning.new()
	return _shared

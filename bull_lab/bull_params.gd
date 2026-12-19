class_name BullParams
extends Resource
## Every tunable value of the M1 bull. World units: metres, seconds, radians.
## The Bull Lab builds its sliders from this list. Edit data/bull_m1.tres or use the Lab.

@export_group("Gait selection")
@export_range(0.5, 3.0, 0.05) var trot_up := 1.9        ## m/s: walk becomes trot above this
@export_range(0.3, 3.0, 0.05) var trot_down := 1.45     ## m/s: trot becomes walk below this
@export_range(2.5, 7.0, 0.05) var gallop_up := 4.4      ## m/s: trot becomes gallop above this
@export_range(2.0, 7.0, 0.05) var gallop_down := 3.7    ## m/s: gallop becomes trot below this
@export_range(0.1, 1.5, 0.05) var gait_blend := 0.45    ## s to move the footfall pattern to a new gait
@export_range(0.02, 0.5, 0.01) var step_start := 0.12   ## m/s body speed below which the legs stop stepping

@export_group("Stride")
@export_range(0.6, 2.0, 0.01) var walk_period_slow := 1.38   ## s per stride at 0.5 m/s
@export_range(0.5, 1.6, 0.01) var walk_period_fast := 1.02   ## s per stride at 1.9 m/s
@export_range(0.4, 1.2, 0.01) var trot_period_slow := 0.80   ## s at 1.5 m/s
@export_range(0.3, 1.0, 0.01) var trot_period_fast := 0.62   ## s at 4.5 m/s
@export_range(0.3, 0.8, 0.01) var gallop_period_slow := 0.52 ## s at 3.5 m/s (reference canter 0.43 to 0.50)
@export_range(0.25, 0.7, 0.01) var gallop_period_fast := 0.38 ## s at 9 m/s (reference gallop 0.33 to 0.40)
@export_range(0.4, 0.85, 0.01) var duty_walk := 0.68         ## part of a stride each hoof is planted
@export_range(0.25, 0.7, 0.01) var duty_trot := 0.46
@export_range(0.2, 0.6, 0.01) var duty_gallop := 0.40         ## at 4 m/s
@export_range(0.15, 0.6, 0.01) var duty_gallop_fast := 0.28    ## at 9 m/s: stance shortens with speed
@export_range(0.0, 0.3, 0.005) var lift_walk := 0.075        ## m hoof clearance
@export_range(0.0, 0.4, 0.005) var lift_trot := 0.13
@export_range(0.0, 0.5, 0.005) var lift_gallop := 0.20
@export_range(0.0, 1.5, 0.05) var hind_lift_scale := 0.8     ## hind clearance relative to fore
@export_range(0.0, 2.0, 0.05) var carpus_fold := 1.25        ## rad fore knee fold at mid swing, at full speed
@export_range(0.0, 1.5, 0.05) var hind_fold := 0.55          ## rad extra stifle and hock fold at mid swing (C16515: hind 110 to 150 deg)
@export_range(0.0, 1.5, 0.05) var pastern_curl := 0.9        ## rad hoof curl at mid swing
@export_range(0.0, 1.5, 0.05) var stride_lead := 1.0         ## 1 = stance centred under the girdle
@export_range(0.0, 0.3, 0.005) var brake_reach := 0.045      ## m of extra forward plant per m/s2 of braking
@export_range(0.1, 0.8, 0.01) var max_reach := 0.42          ## m a planted hoof may trail its girdle before a forced step
@export_range(0.02, 0.3, 0.005) var settle_error := 0.09     ## m standing hoof error that triggers a squaring step
@export_range(0.2, 1.0, 0.01) var settle_step_time := 0.42   ## s per standing step

@export_group("Reference curves")
@export_file("*.json") var gallop_curves := "res://data/gait_curves/gallop_C16515.json"  ## RTMPose AP-10K, tools/motion
@export_range(0.0, 1.0, 0.05) var curve_weight := 1.0        ## 0 = hand-tuned shapes, 1 = measured shapes
@export_range(0.0, 2.0, 0.05) var curve_bob_gain := 1.0
@export_range(-0.5, 0.5, 0.01) var curve_phase := -0.13      ## cycles: reference phase 0 is hoof-most-forward, rig phase 0 is touchdown. Calibrated by re-measuring the Lab with RTMPose.      ## scale of measured shoulder and hip rise and fall

@export_group("Body")
@export_range(0.5, 10.0, 0.1) var body_freq := 3.2           ## Hz body spring: lower = heavier
@export_range(0.2, 1.5, 0.05) var body_damp := 0.75
@export_range(0.0, 0.08, 0.002) var bob_walk := 0.016        ## m vault rise at walk mid-stance
@export_range(0.0, 0.1, 0.002) var bob_trot := 0.03          ## m compression at trot mid-stance
@export_range(0.0, 0.2, 0.002) var bob_gallop := 0.07        ## m compression per girdle at gallop
@export_range(0.0, 0.08, 0.002) var sway_walk := 0.022       ## m trunk shift toward the supporting side
@export_range(0.0, 0.1, 0.002) var roll_walk := 0.035        ## rad trunk roll at walk
@export_range(0.0, 0.05, 0.001) var accel_pitch := 0.010     ## rad per m/s2: squat on drive, dip on braking
@export_range(0.0, 0.6, 0.01) var turn_lean := 0.35          ## share of the centripetal lean angle
@export_range(0.0, 0.4, 0.01) var spine_bend := 0.16         ## rad spine bend per rad/s of turning
@export_range(0.0, 0.2, 0.005) var spine_flex_gallop := 0.06 ## rad spine flex and extend per gallop stride
@export_range(0.0, 0.6, 0.01) var scapula_follow := 0.32     ## share of fore leg swing taken by the shoulder blade
@export_range(0.0, 0.1, 0.002) var drop_brace := 0.05
@export_range(0.0, 0.3, 0.005) var gallop_crouch := 0.13       ## m the hindquarters lower at gallop        ## m the trunk sinks in a hard brake

@export_group("Head and gaze")
@export_range(0.5, 12.0, 0.1) var gaze_freq := 4.5           ## Hz head spring
@export_range(0.0, 0.5, 0.01) var gaze_refix := 0.13         ## rad error before the head re-fixates
@export_range(0.1, 2.0, 0.05) var gaze_hold := 0.55          ## s minimum hold between fixations
@export_range(0.2, 1.8, 0.05) var gaze_yaw_limit := 1.25     ## rad neck and head yaw
@export_range(0.1, 1.0, 0.05) var gaze_pitch_limit := 0.6
@export_range(0.0, 1.0, 0.05) var head_stabilise := 0.7      ## share of trunk pitch the neck cancels
@export_range(0.0, 0.2, 0.005) var nod_walk := 0.05          ## rad head nod per walk step
@export_range(0.0, 0.3, 0.005) var neck_pump_gallop := 0.09  ## rad neck swing per gallop stride
@export_range(0.0, 0.6, 0.01) var gallop_head_low := 0.22   ## rad neck stretched forward and down at gallop
@export_range(0.0, 1.0, 0.01) var threat_head_low := 0.55    ## rad head drop in the threat posture
@export_range(0.0, 0.4, 0.01) var alert_head_up := 0.16      ## rad head rise when alert
@export_range(0.0, 0.5, 0.01) var turn_lead := 0.22          ## rad the head leads into a turn per rad/s

@export_group("Living idle")
@export_range(0.1, 1.0, 0.01) var breath_rest := 0.30        ## Hz at rest (18 per minute)
@export_range(0.3, 2.0, 0.05) var breath_max := 1.15         ## Hz when blown
@export_range(0.0, 1.0, 0.05) var breath_depth := 0.65       ## flank shape weight
@export_range(0.0, 0.06, 0.002) var sway_idle := 0.02        ## m slow weight shift over the hooves
@export_range(2.0, 20.0, 0.5) var sway_period := 7.0         ## s
@export_range(0.5, 10.0, 0.1) var ear_flick_every := 2.6     ## s mean between ear flicks
@export_range(0.0, 1.0, 0.02) var ear_attend := 0.6          ## rad ear turn toward the attended target
@export_range(0.0, 1.0, 0.02) var tail_swish := 0.32         ## rad idle swish
@export_range(1.0, 20.0, 0.5) var tail_flick_every := 5.5    ## s mean between fly flicks
@export_range(1.0, 15.0, 0.5) var tail_freq := 4.0           ## Hz tail spring
@export_range(1.0, 20.0, 0.5) var look_every := 4.5          ## s mean between idle glances
@export_range(2.0, 30.0, 0.5) var restep_every := 9.0        ## s mean between idle weight steps
@export_range(0.0, 1.0, 0.05) var dewlap_swing := 0.6        ## dewlap inertia

@export_group("Motor")
@export_range(1.0, 12.0, 0.1) var accel := 6.5               ## m/s2 peak drive (Phase A 6.8 to 8.2)
@export_range(1.0, 14.0, 0.1) var brake := 8.5               ## m/s2 (Phase A 8.5)
@export_range(1.0, 12.0, 0.1) var lateral := 6.5             ## m/s2 turning grip
@export_range(0.5, 5.0, 0.05) var pivot_rate := 2.1          ## rad/s turn on the spot
@export_range(2.0, 40.0, 0.5) var turn_accel := 10.0         ## rad/s2
@export_range(3.0, 12.0, 0.1) var top_speed := 8.6           ## m/s
@export_range(0.3, 2.0, 0.05) var walk_speed := 1.2
@export_range(1.5, 4.5, 0.05) var trot_speed := 2.9
@export_range(0.5, 3.0, 0.05) var back_speed := 0.7

@export_group("Temperament")
@export_range(0.0, 1.0, 0.01) var aggression := 0.7
@export_range(0.0, 1.0, 0.01) var caution := 0.35
@export_range(0.5, 10.0, 0.1) var patience := 2.6            ## s of assessment before a decision
@export_range(0.0, 1.0, 0.01) var stamina := 0.7
@export_range(0.0, 1.0, 0.01) var fatigue := 0.0             ## start value

@export_group("Perception")
@export_range(3.0, 40.0, 0.5) var notice_radius := 15.0      ## m
@export_range(2.0, 25.0, 0.5) var threat_radius := 9.0       ## m inside which the human is a threat
@export_range(2.0, 20.0, 0.5) var charge_radius := 7.5       ## m from which a charge may start
@export_range(1.0, 10.0, 0.5) var flight_distance := 3.5     ## m: closer than this always forces a decision
@export_range(1.5, 3.2, 0.05) var field_of_view := 2.8       ## rad half angle. Cattle see almost all round.
@export_range(0.1, 3.0, 0.05) var arousal_rise := 0.55       ## per s at the threat radius
@export_range(0.02, 1.0, 0.01) var arousal_fall := 0.10      ## per s when nothing threatens
@export_range(0.0, 1.0, 0.05) var charge_commit := 0.65      ## turn authority lost at full charge speed
@export_range(0.0, 0.3, 0.005) var fatigue_gain := 0.05      ## per s of full gallop
@export_range(0.0, 0.3, 0.005) var fatigue_loss := 0.035     ## per s of rest

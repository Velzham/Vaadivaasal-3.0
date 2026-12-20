class_name BullMotionSpec
extends Resource
## Director specification for synthesizing natural bull motion between source poses.

@export var action_type: String = "idle"
@export var duration: float = 2.0
@export var energy: float = 0.65          ## 0..1 muscle impulse & amplitude
@export var speed: float = 1.0            ## 0.25..2.0 action pacing multiplier
@export var anticipation: float = 0.35    ## 0..1 pre-impulse counter-weight & coil
@export var follow_through: float = 0.45  ## 0..1 inertial overshoot & secondary lag
@export var recovery: float = 0.50        ## 0..1 return/settle cushioning
@export var body_compression: float = 0.35 ## 0..1 girdle drop / crouch / impact flex
@export var weight_transfer: float = 0.55 ## 0..1 COM shift onto supporting hooves before lift
@export var loop: bool = false
@export var fps: int = 30
@export var root_motion_mode: String = "in_place_plus_meta" ## "in_place_plus_meta" | "baked_com"

@export var start_pose: BullPose
@export var end_pose: BullPose
@export var intermediate_poses: Array[Dictionary] = [] ## [{ "phase": float in (0,1), "pose": BullPose }]

func duplicate_spec() -> BullMotionSpec:
	var s := BullMotionSpec.new()
	s.action_type = action_type
	s.duration = duration
	s.energy = energy
	s.speed = speed
	s.anticipation = anticipation
	s.follow_through = follow_through
	s.recovery = recovery
	s.body_compression = body_compression
	s.weight_transfer = weight_transfer
	s.loop = loop
	s.fps = fps
	s.root_motion_mode = root_motion_mode
	s.start_pose = start_pose.duplicate_pose() if start_pose else null
	s.end_pose = end_pose.duplicate_pose() if end_pose else null
	for item in intermediate_poses:
		var p: BullPose = item.get("pose")
		s.intermediate_poses.append({
			"phase": float(item.get("phase", 0.5)),
			"pose": p.duplicate_pose() if p else null,
		})
	return s

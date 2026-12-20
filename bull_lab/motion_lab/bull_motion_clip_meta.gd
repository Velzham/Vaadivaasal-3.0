class_name BullMotionClipMeta
extends Resource
## Compact metadata saved alongside exported Godot Animation clips.
## Enables M2 arena adapter integration without embedding Lab-only authoring state.

@export var clip_id: String = ""
@export var rig_version: String = "Stride03_v1_62bones"
@export var breed: String = "Kangayam"
@export var action_type: String = "idle"
@export var duration: float = 0.0
@export var fps: int = 30
@export var loop: bool = false
@export var contact_phases: Dictionary = {} ## "LF"/"RF"/"LH"/"RH" -> Array of [start_t, end_t]
@export var root_motion_delta: Vector3 = Vector3.ZERO
@export var root_yaw_delta: float = 0.0
@export var root_motion_mode: String = "in_place_plus_meta"
@export var applicable_speed_range: Vector2 = Vector2(0.0, 0.5) ## m/s min..max
@export var transition_info: Dictionary = {} ## entry_posture, exit_posture, blend_in_s, blend_out_s, interruptible_after_s
@export var director_params: Dictionary = {}
@export var validation_summary: Dictionary = {}
@export var animation_resource_path: String = ""
@export var source_start_pose_name: String = ""
@export var source_end_pose_name: String = ""

func to_dict() -> Dictionary:
	return {
		"clip_id": clip_id,
		"rig_version": rig_version,
		"breed": breed,
		"action_type": action_type,
		"duration": duration,
		"fps": fps,
		"loop": loop,
		"contact_phases": contact_phases,
		"root_motion_delta": [root_motion_delta.x, root_motion_delta.y, root_motion_delta.z],
		"root_yaw_delta": root_yaw_delta,
		"root_motion_mode": root_motion_mode,
		"applicable_speed_range": [applicable_speed_range.x, applicable_speed_range.y],
		"transition_info": transition_info,
		"director_params": director_params,
		"validation_summary": validation_summary,
		"animation_resource_path": animation_resource_path,
		"source_start_pose_name": source_start_pose_name,
		"source_end_pose_name": source_end_pose_name,
	}

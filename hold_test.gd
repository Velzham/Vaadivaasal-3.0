extends Node
## Opens straight into the hold. No menus, no lessons, nothing is saved. R starts it again.
func _ready():
	OS.set_environment("VV_NO_SAVE","1")
	ArenaPractice.hold_only=true
	get_tree().change_scene_to_file.call_deferred("res://arena.tscn")

class_name Screen
extends Control
# Base for menu screens: clears and rebuilds the UI after every action. Subclasses implement build().
var gs
var note=""

func _ready():
	gs=get_node("/root/GameState")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	rebuild()

func rebuild():
	for c in get_children():c.queue_free()
	UI.backdrop(self)
	build()
	if note!="":
		var n=UI.label(self,note,Vector2(0,632),26,UI.IVORY,1280,HORIZONTAL_ALIGNMENT_CENTER)
		n.modulate=UI.GOLD

func go(scene:String):
	get_tree().change_scene_to_file("res://"+scene+".tscn")

func build():pass

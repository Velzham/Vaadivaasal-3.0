class_name TouchUI
extends Control
# Landscape touch controls: left stick moves, HOLD grips, DODGE sidesteps. Multi-touch safe.
const STICK_C=Vector2(190,540)
const STICK_R=110.0
const HOLD_C=Vector2(1120,520)
const HOLD_R=96.0
const DODGE_C=Vector2(950,600)
const DODGE_R=66.0
const SPRINT_C=Vector2(1150,360)
const SPRINT_R=62.0
var move=Vector2.ZERO
signal grab_pressed
var tapping=false
var grip=false
const SNEAK_C=Vector2(965,390)
var sneak=false
var _sneak_id=-1
var sprint=false
var dodge_ready=true
var horn_mode=false
var _sprint_id=-1
var prompt=false
var dash_req=false
var _stick_id=-1
var _hold_id=-1
var _dodge_id=-1
var _knob=Vector2.ZERO

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _input(e):
	if e is InputEventScreenTouch:
		var pos=_to_view(e.position)
		if e.pressed:
			if _stick_id==-1 and pos.distance_to(STICK_C)<STICK_R*1.7:
				_stick_id=e.index;_set_stick(pos)
			elif _hold_id==-1 and pos.distance_to(HOLD_C)<HOLD_R*1.25:
				_hold_id=e.index;grip=true;grab_pressed.emit()
			elif _sneak_id==-1 and pos.distance_to(SNEAK_C)<70:
				_sneak_id=e.index;sneak=true
			elif _sprint_id==-1 and pos.distance_to(SPRINT_C)<SPRINT_R*1.3:
				_sprint_id=e.index;sprint=true
			elif _dodge_id==-1 and pos.distance_to(DODGE_C)<DODGE_R*1.3:
				_dodge_id=e.index;dash_req=true
		else:
			if e.index==_stick_id:_stick_id=-1;move=Vector2.ZERO;_knob=Vector2.ZERO
			if e.index==_hold_id:_hold_id=-1;grip=false
			if e.index==_dodge_id:_dodge_id=-1
			if e.index==_sneak_id:_sneak_id=-1;sneak=false
			if e.index==_sprint_id:_sprint_id=-1;sprint=false
		queue_redraw()
	elif e is InputEventScreenDrag and e.index==_stick_id:
		_set_stick(_to_view(e.position));queue_redraw()

func _to_view(p:Vector2)->Vector2:
	return get_viewport().get_canvas_transform().affine_inverse()*p

func _set_stick(pos:Vector2):
	var d=(pos-STICK_C).limit_length(STICK_R)
	_knob=d
	move=d/STICK_R if d.length()>STICK_R*.18 else Vector2.ZERO

func take_dash()->bool:
	var r=dash_req
	dash_req=false
	return r

func _draw():
	var a=.34
	draw_circle(STICK_C,STICK_R,VVTheme.TOUCH_FILL)
	draw_arc(STICK_C,STICK_R,0,TAU,48,Color(VVTheme.TOUCH_LINE,a),3.0)
	draw_circle(STICK_C+_knob,46,Color(VVTheme.IVORY,.45 if _stick_id!=-1 else .28))
	var pulse=.5+.5*sin(Time.get_ticks_msec()*.012)
	draw_circle(HOLD_C,HOLD_R,Color(VVTheme.TOUCH_GOLD,.55 if grip else (.5 if prompt else .28)))
	if prompt:draw_arc(HOLD_C,HOLD_R+6,0,TAU,48,Color(VVTheme.TOUCH_GOLD,.8),4.0)
	draw_arc(HOLD_C,HOLD_R,0,TAU,48,VVTheme.TOUCH_LINE,3.0)
	draw_circle(DODGE_C,DODGE_R,Color(VVTheme.TOUCH_GOLD if horn_mode and dodge_ready else VVTheme.TOUCH_TEAL,.55 if _dodge_id!=-1 else (.35 if dodge_ready else .12)))
	draw_arc(DODGE_C,DODGE_R,0,TAU,48,VVTheme.TOUCH_LINE,3.0)
	draw_circle(SPRINT_C,SPRINT_R,Color(VVTheme.TOUCH_TEAL,.6 if sprint else .35))
	draw_arc(SPRINT_C,SPRINT_R,0,TAU,48,VVTheme.TOUCH_LINE,3.0)
	var f=ThemeDB.fallback_font
	draw_circle(SNEAK_C,56,Color(VVTheme.TOUCH_TEAL,.68 if sneak else .35))
	draw_arc(SNEAK_C,56,0,TAU,48,VVTheme.TOUCH_LINE,3.0)
	draw_string(f,SNEAK_C+Vector2(-52,8),"SNEAK",HORIZONTAL_ALIGNMENT_CENTER,104,22,VVTheme.IVORY)
	draw_string(f,SPRINT_C+Vector2(-52,8),"SPRINT",HORIZONTAL_ALIGNMENT_CENTER,104,22,VVTheme.IVORY)
	draw_string(f,HOLD_C+Vector2(-52,9),("BRACE" if tapping else ("GRAB" if prompt else "HOLD")),HORIZONTAL_ALIGNMENT_CENTER,104,26,VVTheme.IVORY)
	draw_string(f,DODGE_C+Vector2(-52,8),("STEP OFF" if horn_mode else "DODGE"),HORIZONTAL_ALIGNMENT_CENTER,104,22,VVTheme.IVORY)

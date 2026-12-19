class_name BullMotor
extends RefCounted
## Body travel of the bull. Same physical model as Phase A (bull_brain.gd), in metres:
## speed changes only by bounded drive and braking, heading only by a turn rate that is limited by
## lateral grip at pace (omega <= a_lat / v) and by the planted pivot rate at low speed.

var P:BullParams
var pos:=Vector3.ZERO
var yaw:=0.0              # rad, 0 faces +Z, + turns left
var speed:=0.0            # m/s along the heading, negative backs up
var omega:=0.0            # rad/s
var accel:=Vector3.ZERO   # world m/s2, for the rig
var velocity:=Vector3.ZERO
var fatigue:=0.0

# Commands
var cmd_speed:=0.0
var cmd_yaw:=0.0
var commit:=0.0           # 0..1, reduces turn authority (a committed charge)
var ground:Callable=func(_x:float,_z:float)->float:return 0.0

func forward()->Vector3:
	return Vector3(sin(yaw),0,cos(yaw))

func face_point(p:Vector3):
	cmd_yaw=atan2(p.x-pos.x,p.z-pos.z)

func bearing_to(p:Vector3)->float:
	return wrapf(atan2(p.x-pos.x,p.z-pos.z)-yaw,-PI,PI)

func step(dt:float):
	if dt<=0.0:return
	var top=P.top_speed*(1.0-0.35*fatigue)
	var want=clampf(cmd_speed,-P.back_speed,top)
	var dv=want-speed
	var drive=P.accel*clampf(1.15-absf(speed)/top,0.25,1.0)*(1.0-0.3*fatigue)
	var lim=drive if (dv>0.0)==(speed>=0.0) else P.brake
	if absf(want)<absf(speed) and signf(want)==signf(speed):lim=P.brake
	var new_speed=speed+clampf(dv,-lim*dt,lim*dt)
	var err=wrapf(cmd_yaw-yaw,-PI,PI)
	var v=absf(new_speed)
	var max_w=minf(P.pivot_rate,P.lateral/maxf(v,0.1))*(1.0-commit*P.charge_commit*clampf(v/top,0,1))
	# Turning at speed costs speed: a bull cannot hold full pace through a tight turn.
	var want_w=clampf(err*3.2,-max_w,max_w)
	omega=move_toward(omega,want_w,P.turn_accel*dt)
	yaw=wrapf(yaw+omega*dt,-PI,PI)
	var old_v=velocity
	speed=new_speed
	velocity=forward()*speed
	pos+=velocity*dt
	pos.y=ground.call(pos.x,pos.z)
	accel=(velocity-old_v)/dt

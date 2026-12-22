extends SceneTree
# Catch pose with both rigs, played by the real arena. Palms stay on the hump, elbows and wrists stay human.
# Run: SIDE=1 (or -1) VV_NO_SAVE=1 godot --headless --path . --fixed-fps 30 -s tests/rig_catch.gd
# Stills: add OUT=/abs/dir and drop --headless.
var a
var side:=-1 if OS.get_environment("SIDE")=="-1" else 1
var out:=OS.get_environment("OUT")
var frame:=0
var count:=0
var palm:=0.0
var elbow:=Vector2(180,0)
var wrist:=0.0
var facing:=1.0
var hips:=Vector2(9,0)
var knee:=Vector2(180,0)
var settled:=-1
var cam:Camera3D
var shots:={56:"far",60:"grip",70:"hands",80:"front",112:"shake",160:"twist"}
func _initialize():
	a=load("res://arena.tscn").instantiate();root.add_child(a)
func _process(_dt):
	frame+=1
	if frame==1:
		a.ready_to_start=false;a.rules.cfg.merge({"win_grip_metres":1e6,"win_grip_seconds":1e6,"win_jumps":99,"lose_failed_counters":99,"legal_zone_exit_metres":99.0},true);a.ai.rng.seed=42;a.hand_ik.get_skeleton().skeleton_updated.connect(measure);return false
	var br=a.brain
	if br==null:return false
	if a.caught:a.taps=a.taps_per_move;a.stamina=1
	if frame==4:
		br.b=Vector2(420,245);br.h=0;br.alert=1;br.go("stalk");a.p=br.b+Vector2(-20,60*side);a.touch.grip=true
	if frame>=48 and (frame-48)%48==0:
		br.ev_kind=["buck","shake","twist"][mini(2,(frame-48)/48)];br.ev_t=0;br.turn_dir=1
	if out!="" and frame>30:view()
	if out!="" and shots.has(frame):
		still(shots[frame])
	if frame==190:
		var ok:bool=count>200 and palm<.02 and elbow.x>15 and elbow.y<145 and wrist<60 and facing>.3
		print("CATCH side ",side," samples ",count,", palm error ",snapped(palm,.0001)," m, elbow ",elbow,", wrist ",snapped(wrist,.1),", palm to hump ",snapped(facing,.01),", hip height ",hips.snapped(Vector2.ONE*.01),", knee bend ",knee.snapped(Vector2.ONE));print("RESULT ","PASS" if ok else "FAIL");quit(0 if ok else 1)
	return false
func still(n:String):
	# A covered window does not draw by itself.
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png("%s/catch_%s_%s.png"%[out,n,"left" if side<0 else "right"])
func view():
	if cam==null:
		cam=Camera3D.new();root.add_child(cam);cam.fov=36
		for c in a.find_children("*","CanvasLayer",true,false):c.visible=false
	cam.current=true
	var sk:Skeleton3D=a.bull_skel;var h:Vector3=sk.global_transform*sk.get_bone_global_pose(a.hump_bone).origin;var d:Vector3=a.veeran.global_position-h;d.y=0;d=d.normalized()
	var w:=d*1.5+d.cross(Vector3.UP)*2.3*side;cam.global_position=h+w+Vector3(0,.95,0);cam.look_at(h+d*.35+Vector3(0,-.4,0))
	if frame<58:cam.global_position=h-d*1.6+Vector3(0,1.3,0)+d.cross(Vector3.UP)*side*.5;cam.look_at(h+Vector3(0,.0,0))
	if frame in range(72,84):cam.global_position=h+d*1.0-d.cross(Vector3.UP)*side*3.0+Vector3(0,-.2,0);cam.look_at(h+d*.45+Vector3(0,-.6,0))
	if frame in range(63,72):cam.global_position=h+d*.75+d.cross(Vector3.UP)*1.15*side+Vector3(0,.35,0);cam.look_at(h+d*.12+Vector3(0,.02,0))
func measure():
	if not a.caught or a.grip_w<.999:return
	# The hands land on the hump first. Measure from 0.2 s after full grip.
	if settled<0:settled=frame
	if frame<settled+6:return
	var sk:Skeleton3D=a.hand_ik.get_skeleton()
	if a.brain.ev_kind=="":
		var hy:float=(sk.global_transform*sk.get_bone_global_pose(sk.find_bone("pelvis")).origin).y;hips=Vector2(minf(hips.x,hy),maxf(hips.y,hy))
		for z in ["_l","_r"]:
			var o:=[];for q in ["thigh","calf","foot"]:o.append(sk.get_bone_global_pose(sk.find_bone(q+z)).origin)
			var bend:=rad_to_deg((o[1]-o[0]).angle_to(o[2]-o[1]));knee=Vector2(minf(knee.x,bend),maxf(knee.y,bend))
	for arm in a.hand_ik.arms:
		var s:=sk.get_bone_global_pose(arm.a).origin;var e:=sk.get_bone_global_pose(arm.b).origin;var h:=sk.get_bone_global_pose(arm.c).origin
		palm=maxf(palm,(sk.global_transform*(sk.get_bone_global_pose(arm.c)*arm.palm)).distance_to(arm.t.global_position));var b:=rad_to_deg((e-s).angle_to(h-e));elbow=Vector2(minf(elbow.x,b),maxf(elbow.y,b))
		# Hug: the back of each hand must point away from the hump.
		if arm.palm!=Vector3.ZERO:
			var back:Vector3=(sk.global_basis*(sk.get_bone_global_pose(arm.c).basis.orthonormalized()*arm.wrist_rest.orthonormalized().inverse())*Vector3(1.0 if arm.suffix=="_l" else -1.0,0,0)).normalized()
			var out_dir:Vector3=(sk.global_transform*(sk.get_bone_global_pose(arm.c)*arm.palm)-(a.hand_ik.hump*Vector3(0,0,.03)));out_dir.y=0
			facing=minf(facing,back.dot(out_dir.normalized()))
		wrist=maxf(wrist,rad_to_deg((h-e).angle_to(a.hand_ik.knuckle(sk,arm)-h)));count+=1

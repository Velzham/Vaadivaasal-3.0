extends SceneTree
# One still per extreme pose, with the game skin. Windowed: VV_NO_SAVE=1 WHO=bull|player VV_OUT=/abs/dir godot --path . --script res://tools/capture_rig.gd
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
var sk:Skeleton3D
var cam:Camera3D
var out:=OS.get_environment("VV_OUT")

func rot(bone:String,axis:Vector3,deg:float):
	var i:=sk.find_bone(bone);var p:=sk.get_bone_global_pose(i);p.basis=Basis(axis,deg_to_rad(deg))*p.basis;sk.set_bone_global_pose(i,p)
func chain(bones:Array,axis:Vector3,deg:float):
	for b in bones:rot(b,axis,deg/bones.size())
func leg(p:String,a:Array):
	var n:=["scap","hum","rad","can","pas","hoof"] if p[0]=="f" else ["fem","tib","mt","pas","hoof"]
	for i in a.size():rot(p+"_"+n[i],X,a[i])
const SP:=["spine1","spine1b","spine2","spine2b","chest","chestb"]
const TL:=["tail1","tail2","tail3","tail4","tail5","tail6"]
func neck(p:float,y:=0.0,r:=0.0):
	for b in [["neck1",.4],["neck2",.33],["head",.27]]:rot(b[0],Y,y*b[1]);rot(b[0],X,p*b[1]);rot(b[0],Z,r*b[1])

func bull_pose(n:String):
	match n:
		"gallop":
			chain(SP,X,-10);neck(10);chain(TL,X,-70);leg("fN",[-12,-38,6,2,-10]);leg("fF",[-8,-28,2,18,10]);leg("hN",[42,-12,8,35,20]);leg("hF",[34,-8,10,30,10])
		"gallop_gathered":
			chain(SP,X,16);neck(-6);chain(TL,X,-60);leg("fN",[8,10,-35,105,50,20]);leg("fF",[10,22,-10,70,40,15]);leg("hN",[-48,40,-22,20,10]);leg("hF",[-38,34,-22,25,10])
		"rear":
			rot("com",X,-42);neck(34);chain(TL,X,20);leg("hN",[14,34,-6]);leg("hF",[22,24,-4]);leg("fN",[-6,-18,-20,95,40,20]);leg("fF",[-4,-10,-14,75,35,15])
		"hind_kick":
			rot("com",X,16);neck(-24);chain(TL,X,-80);leg("hN",[72,-38,34,30,20]);leg("hF",[60,-30,30,25,15]);leg("fN",[-4,-22,6]);leg("fF",[-2,-18,4])
		"horn_hook":
			chain(SP,Y,14);neck(52);neck(-8,48,32);chain(TL,Z,25);leg("fN",[-6,-20,4]);leg("fF",[6,8,4]);leg("hN",[10]);leg("hF",[-8,4]);rot("dew1",Z,16);rot("dew2",Z,14)
		"head_toss":
			neck(-55);chain(SP,X,-8);rot("dew1",X,-12)

const BK:=["spine_01","spine_02","spine_03"]
const NK:=["neck_01","Head"]
func seq(rows:Array):
	for r in rows:
		if r[0] is Array:chain(r[0],r[1],r[2])
		else:rot(r[0],r[1],r[2])
# +X tips the body forward and swings a hanging limb back.
func player_pose(n:String):
	match n:
		"sprint":
			seq([["pelvis",X,12],[BK,X,10],[NK,X,-16],[BK,Y,18],["thigh_l",X,-88],["calf_l",X,95],["foot_l",X,-8],["thigh_r",X,26],["calf_r",X,28],["foot_r",X,32],["ball_r",X,-38],["upperarm_r",X,-58],["lowerarm_r",X,-92],["upperarm_l",X,62],["lowerarm_l",X,-88]]);fist(34)
		"dodge":
			seq([["pelvis",Z,-14],[BK,Z,-26],[BK,Y,-32],[BK,X,16],[NK,Z,18],["thigh_l",Z,42],["thigh_l",X,-34],["calf_l",X,58],["thigh_r",Z,-20],["thigh_r",X,-48],["calf_r",X,86],["foot_l",X,-14],["foot_r",X,-30],["upperarm_l",Z,72],["lowerarm_l",Y,-40],["upperarm_r",Z,-48],["lowerarm_r",X,-70]]);fist(-18)
		"fall":
			seq([["pelvis",X,-62],[BK,X,28],[NK,X,34],["thigh_l",X,-52],["calf_l",X,72],["thigh_r",X,-20],["calf_r",X,34],["thigh_r",Z,-16],["upperarm_l",X,55],["upperarm_l",Z,34],["lowerarm_l",X,-22],["upperarm_r",X,62],["upperarm_r",Z,-40],["lowerarm_r",X,-30]]);fist(-20)
		"open":
			seq([["upperarm_l",X,-50],["lowerarm_l",X,-60],["upperarm_r",X,-50],["lowerarm_r",X,-60]]);for s in ["_l","_r"]:PlayerDigits.pose(sk,s,Vector3(-14,-12,-6)-sk.get_meta("relax",Vector3.ZERO),-14,1.0)
		"fist":
			seq([["upperarm_l",X,-50],["lowerarm_l",X,-60],["upperarm_r",X,-50],["lowerarm_r",X,-60]]);for s in ["_l","_r"]:PlayerDigits.pose(sk,s,Vector3(80,98,66)-sk.get_meta("relax",Vector3.ZERO),46,1.0)
		"reach":
			for s in [["_l",1],["_r",-1]]:seq([["clavicle"+s[0],Z,s[1]*22],["upperarm"+s[0],Z,s[1]*128],["lowerarm"+s[0],Z,s[1]*22]])
			fist(-24)
func fist(d:float):
	for s in ["_l","_r"]:PlayerDigits.pose(sk,s,Vector3(d,d,d*.6),d*.4,1.0)

func _initialize():run.call_deferred()
func stage():
	var we:=WorldEnvironment.new();var e:=Environment.new();e.background_mode=Environment.BG_COLOR;e.background_color=Color("a9a39a");e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("fff1dc");e.ambient_light_energy=1.5 if OS.get_environment("VV_PLAYER")=="old" else .75;we.environment=e;root.add_child(we)
	for d in [[Vector3(-38,60,0),1.0,true],[Vector3(-15,150,0),.5,false]]:
		var l:=DirectionalLight3D.new();l.rotation_degrees=d[0];l.light_energy=d[1];l.shadow_enabled=d[2];root.add_child(l)
	var f:=MeshInstance3D.new();var pm:=PlaneMesh.new();pm.size=Vector2(60,60);var m:=StandardMaterial3D.new();m.albedo_color=Color("6f5236");m.roughness=1;pm.material=m;f.mesh=pm;root.add_child(f)
	cam=Camera3D.new();cam.fov=32;root.add_child(cam)
func bounds()->AABB:
	var b:=AABB();var first:=true
	for i in sk.get_bone_count():
		var n:=sk.get_bone_name(i)
		if n.begins_with("ctl") or n.begins_with("IK") or n.begins_with("Cannon") or n=="root":continue
		var p:=sk.global_transform*sk.get_bone_global_pose(i).origin
		if n=="head":p+=Vector3.UP*.45
		if first:b=AABB(p,Vector3.ZERO);first=false
		else:b=b.expand(p)
	return b
func snap(name:String,dir:Vector3,feet:Array,sole:float,pad:float):
	# Lower the model so its lowest foot touches the sand.
	var low:=INF
	for x in feet:low=minf(low,(sk.global_transform*sk.get_bone_global_pose(sk.find_bone(x)).origin).y)
	var top:Node3D=sk.get_parent()
	while top.get_parent()!=root:top=top.get_parent()
	top.position.y-=low-sole
	await process_frame
	var b:=bounds();var c:=b.get_center();var r:=maxf(b.size.y*.5,maxf(b.size.x,b.size.z)*.34)+pad
	cam.position=c+dir.normalized()*r/tan(deg_to_rad(cam.fov*.5));cam.look_at(c)
	for i in 4:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+"/"+name+".png");print("SAVED ",name)
func run():
	stage();var skin=load("res://revamp/skin/character_skin.gd")
	if OS.get_environment("WHO")!="player":
		for n in ["gallop","gallop_gathered","rear","hind_kick","horn_hook","head_toss"]:
			var b:Node3D=load("res://rigs/bull_rig.glb").instantiate();root.add_child(b);b.scale=Vector3.ONE*1.49;skin.apply_bull(b);sk=b.find_child("Skeleton3D",true,false);sk.reset_bone_poses();bull_pose(n)
			await snap("bull_"+n,Vector3(1,.22,.42),["fN_hoof","fF_hoof","hN_hoof","hF_hoof"],0.1,.3);b.queue_free();await process_frame
	if OS.get_environment("WHO")!="bull":
		for n in ["sprint","dodge","fall","reach","open","fist"]:
			var m:Node3D=load(PlayerV3.path()).instantiate();root.add_child(m);skin.apply_player(m);sk=m.find_child("Skeleton3D",true,false);sk.reset_bone_poses();player_pose(n)
			await snap("player_"+n,Vector3(1,.18,.8) if n!="reach" else Vector3(.5,.1,1),["ball_l","ball_r","foot_l","foot_r","pelvis"],.03 if n!="fall" else .14,.3)
			if n=="open" or n=="fist":
				await near_view("player_%s_hand"%n,"middle_01_l",Vector3(-.75,.35,.8),.34);await near_view("player_%s_hand_back"%n,"middle_01_r",Vector3(-.9,.3,.5),.34)
			if n=="reach" or n=="sprint":
				await snap("player_%s_back"%n,Vector3(.8,.2,-1),["ball_l","ball_r"],.03,.3)
				await near_view("player_%s_shoulder"%n,"upperarm_l",Vector3(.9,.25,.8) if n=="sprint" else Vector3(.5,0,-1),.62)
				await near_view("player_%s_hand"%n,"hand_l",Vector3(.7,.1,1),.5)
			m.queue_free();await process_frame
	quit()
func near_view(name:String,bone:String,dir:Vector3,size:float):
	var c:=(sk.global_transform*sk.get_bone_global_pose(sk.find_bone(bone))).origin
	cam.position=c+dir.normalized()*size/tan(deg_to_rad(cam.fov*.5))*.5;cam.look_at(c)
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+"/"+name+".png")

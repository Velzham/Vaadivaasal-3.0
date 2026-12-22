extends SceneTree
# Camera checks: screen-relative controls, iso cut side, tower stays fixed, lens zoom range.
var fails=[]
func check(name:String,ok:bool,info:String=""):
	print(("PASS " if ok else "FAIL ")+name+" "+info)
	if not ok:fails.append(name)
var ran=false
func _process(_dt):
	if ran:return false
	ran=true
	run()
	return false
func run():
	var f=BroadcastCam.forward2()
	var up=BroadcastCam.screen_to_world(Vector2(0,-1))
	var right=BroadcastCam.screen_to_world(Vector2(1,0))
	check("screen up is away from the tower",up.dot(f)>.99,str(up))
	check("screen right is perpendicular and clockwise",absf(right.dot(f))<.01 and right.cross(up)<0 or right.dot(Vector2(-f.y,f.x))>.99,str(right))
	for v in [Vector2(1,0),Vector2(0,1),Vector2(-.6,.8)]:
		var back=BroadcastCam.world_to_screen(BroadcastCam.screen_to_world(v))
		check("round trip "+str(v),back.distance_to(v)<.001)
	check("input length kept",BroadcastCam.screen_to_world(Vector2(.6,.8)).length()>.999)
	var cam=Camera3D.new()
	root.add_child(cam)
	var rig=BroadcastCam.new(cam)
	for hv in [Vector3(1,0,0),Vector3(-1,0,0),Vector3(0,0,1),Vector3(.7,0,-.7)]:
		rig.cut(Vector3(0,0,0),Vector3(1,0,0),hv,1.0)
		check("iso cut stays on the tower side for heading "+str(hv),rig.cut_pos.z*signf(BroadcastCam.TOWER.z)>=-0.6 or absf(hv.z)>.9,str(rig.cut_pos))
	var s={"b":Vector3(-5,0,0),"p":Vector3(-1,0,0),"hv":Vector3.RIGHT,"st":"windup","caught":false,"air":0.0,"spd":0.0,"started":true}
	for i in 240:rig.update(1.0/120.0,s)
	var tight=rig.fov
	s.st="stalk"
	s.b=Vector3(-8,0,-3)
	for i in 600:rig.update(1.0/120.0,s)
	check("lens zooms in on windup and out on stalk",tight<rig.fov-3.0,"%.1f vs %.1f"%[tight,rig.fov])
	check("tower position fixed",cam.position.is_equal_approx(BroadcastCam.TOWER))
	s.caught=true
	s.p=s.b+Vector3(.6,0,0)
	for i in 600:rig.update(1.0/120.0,s)
	check("hold is the tightest shot",rig.fov<tight,"%.1f"%rig.fov)
	# The bull must not hide the player in the hold, and the lean keys must stay true.
	for w in [Vector3(-.7,0,0),Vector3(-.5,0,.5),Vector3(-.5,0,-.5)]:
		s.p=s.b+w
		rig.update(1.0/120.0,s)
		var l=cam.global_transform.affine_inverse()*(s.p+Vector3.UP)
		check("crane shot shows the far-side player "+str(w),rig.shot=="crane" and absf(l.x/-l.z)<.3 and cam.position.y>5 and cam.global_transform.basis.x.dot(Vector3(0,0,-1))>.9,rig.shot)
	s.p=s.b+Vector3(.6,0,0)
	rig.update(1.0/120.0,s)
	check("near-side hold keeps the tower",rig.shot=="hold",rig.shot)
	# Both actors stay in frame in every shot except an escape.
	var asp=16.0/9.0
	var worst=0.0
	for st in ["windup","charge","stalk","display","hook","recover"]:
		for pair in [[Vector3(-6,0,-2),Vector3(7,0,3)],[Vector3(8,0,3),Vector3(-5,0,-3)],[Vector3(0,0,0),Vector3(1.2,0,0)]]:
			var q={"b":pair[0],"p":pair[1],"hv":(pair[1]-pair[0]).normalized(),"st":st,"caught":false,"air":0.0,"spd":6.0,"started":true}
			for i in 600:rig.update(1.0/120.0,q)
			for pt in [pair[0]+Vector3(0,1,0),pair[1]+Vector3(0,1,0)]:
				var l=cam.global_transform.affine_inverse()*pt
				var sx=absf(l.x/-l.z)/tan(deg_to_rad(cam.fov*.5))
				var sy=absf(l.y/-l.z)/tan(deg_to_rad(cam.fov*.5))*asp
				worst=maxf(worst,maxf(sx,sy))
	check("both actors inside the frame in every shot",worst<=1.0,"worst %.2f of half frame"%worst)
	var edge=Vector3(7,0,4.8)
	rig.cut(edge,edge+Vector3.RIGHT,Vector3.RIGHT,1.5)
	check("rail cut keeps working distance",rig.cut_pos.distance_to(edge)>7 and absf(rig.cut_pos.z)<Gallery.RAIL_Z)
	rig.punch=4.0
	s.merge({"b":edge,"p":edge+Vector3.RIGHT,"caught":false,"air":2.0,"st":"toss"},true)
	rig.update(1.0/120.0,s)
	check("impact fits hooves and airborne rider",cam.fov+.01>=BroadcastCam.fit_fov(cam.position,rig.cut_look,[edge,s.p+Vector3.UP*3.85],root.get_visible_rect().size.aspect()))
	var far={"b":Vector3(12,0,0),"p":Vector3(-6,0,0),"hv":Vector3.RIGHT,"st":"escape","caught":false,"air":0.0,"spd":8.0,"started":true}
	for i in 600:rig.update(1.0/120.0,far)
	check("escape follows the bull alone",rig.fov<45.0,"%.1f"%rig.fov)
	print("RESULT cam ","FAIL" if fails.size() else "PASS")
	quit(1 if fails.size() else 0)

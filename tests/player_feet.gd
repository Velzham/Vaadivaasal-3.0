extends SceneTree
# Player run: the planted foot must not slide, turns take time, and a dodge plays one roll only.
# Run: VV_NO_SAVE=1 godot --headless --path . --fixed-fps 120 -s tests/player_feet.gd
const SPEEDS=[[1.0,.1],[2.0,.1],[3.5,.1],[5.0,.15],[5.8,.15],[7.0,.25],[8.4,.25]]   # m/s, median slip limit m/s
var a;var fails:=0;var bones:=[];var slip:=[];var signed:=[];var rows:=[];var prev:=[];var on:=false;var head_min:=9.0;var watch:=false
func check(ok:bool,label:String):
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:fails+=1
func _initialize():
	a=load("res://arena.tscn").instantiate();root.add_child(a)
	await process_frame
	a.ready_to_start=false
	var sk:Skeleton3D=a.hand_ik.get_skeleton()
	for n in ["ball_l","ball_r","Head"]:
		var k:=sk.find_bone(n)
		bones.append(k if k>=0 else sk.find_bone(n.to_lower()))
	sk.skeleton_updated.connect(func():
		var q:=[]
		for k in bones:q.append((sk.global_transform*sk.get_bone_global_pose(k)).origin)
		if watch:head_min=minf(head_min,q[2].y)
		if on and not prev.is_empty():
			var j:=0 if q[0].y<q[1].y else 1
			var v:Vector3=(q[j]-prev[j])*120.0
			rows.append([j,q[j].y,v.x,Vector2(v.x,v.z).length()])
		prev=q)
	for s in SPEEDS:
		a.p=Vector2(60,250);a.run_mult=s[0]*50.0/a.RUN_V
		await go(Vector2.RIGHT,.7)
		rows.clear();signed.clear();slip.clear();prev.clear();on=true
		await go(Vector2.RIGHT,minf(2.2,(820.0-a.p.x)/(s[0]*50.0)-.05))
		on=false
		var low:=[9.0,9.0]
		for r in rows:low[r[0]]=minf(low[r[0]],r[1])
		for r in rows:
			if r[1]<low[r[0]]+.02:
				signed.append(r[2]);slip.append(r[3])
		slip.sort();signed.sort()
		var m:float=slip[slip.size()/2] if slip.size()>7 else 99.0
		check(m<=s[1],"%.1f m/s: median slip of the planted foot %.2f (limit %.2f, %d frames, along the run %.2f)"%[s[0],m,s[1],slip.size(),signed[signed.size()/2] if signed.size() else 0.0])
	var rate:float=a.man_tree.get("parameters/loco/speed/scale")
	check(rate<=1.3,"sprint playback %.2fx (limit 1.3), stride %.2fx"%[rate,a.run_pose.stride])
	a.run_mult=1.0;a.p=Vector2(200,250)
	await go(Vector2.RIGHT,.8)
	var y:float=a.veeran.rotation.y;var ticks:=0
	while absf(wrapf(a.veeran.rotation.y-y,-PI,PI))<2.6 and ticks<120:
		await go(Vector2.LEFT,1.0/120.0);ticks+=1
	check(ticks>=18 and ticks<=60,"a half turn takes %.2f s"%(ticks/120.0))
	await go(Vector2.LEFT,.5)
	a.dodge_buf=.15
	await go(Vector2.LEFT,.1)
	await go(Vector2.LEFT,a.dash)
	head_min=9.0;watch=true
	await go(Vector2.LEFT,.35)
	watch=false
	check(head_min>1.0,"after the dodge he stays on his feet, lowest head %.2f m"%head_min)
	a.trip(1.0)
	await go(Vector2.LEFT,.15)
	check(a.run_pose.amount>.5,"a trip shows, amount %.2f"%a.run_pose.amount)
	await go(Vector2.LEFT,1.2)
	check(a.run_pose.amount<.02 and a.vel.length()>.9*a.RUN_V,"he recovers and runs again")
	a.p=Vector2(300,250);a.launch_rider("kick")
	await go(Vector2.ZERO,a.launch_t+.25)
	var lying:float=prev[2].y
	check(lying<.5,"after a kick he lies on the ground, head at %.2f m"%lying)
	await go(Vector2.ZERO,2.0)
	check(prev[2].y>1.2,"then he stands up again")
	print("RESULT player_feet ","PASS" if fails==0 else "FAIL");quit(1 if fails else 0)
func go(dir:Vector2,secs:float):
	for i in maxi(1,int(secs*120)):
		a.touch.move=BroadcastCam.world_to_screen(dir)
		if a.brain:a.brain.b=Vector2(60,30);a.b=a.brain.b;a.brain.st="calm";a.brain.spd=0
		await physics_frame

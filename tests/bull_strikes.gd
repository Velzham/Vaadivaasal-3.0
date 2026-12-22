extends SceneTree
# Exercise contacts through arena collision, at four physics ticks per pose.
# VV_NO_SAVE=1 godot --headless --fixed-fps 30 -s tests/bull_strikes.gd
var failures=[]
var output=OS.get_environment("CAPTURE_DIR")

func _initialize():
	run.call_deferred()

func run():
	for id in BullMoves.STRIKES:
		for side in ([-1,1] if id=="shoulder_check" else [1]):
			for evade in [false,true]:
				if output!="" and (evade or side<0):continue
				await trial(id,side,evade)
	print("RESULT ","PASS" if failures.is_empty() else failures)
	quit(0 if failures.is_empty() else 1)

func trial(id:String,side:int,evade:bool):
	var a=load("res://arena.tscn").instantiate();a.use_duel=false
	root.add_child(a)
	a.set_physics_process(false)
	await process_frame
	a.ready_to_start=false
	a.started=true
	a.ai.rng.seed=7
	a.begin_emerge()
	a.overlay.visible=false
	var br=a.brain
	br.b=Vector2(320,230)
	br.h=0.0
	br.spd=0.0
	br.alert=1.0
	br.go("stalk")
	a.b=br.b
	var offset={"horn_lift":Vector2(83,0),"shoulder_check":Vector2(14,45*side),"short_rush":Vector2(180,0)}[id]
	a.p=a.b+offset
	br.seen=a.p
	if not BullMoves.options(br,a.p).has(id):failures.append(id+" unavailable")
	# Place the camera across the line of the check to show both feet.
	var cam=Camera3D.new()
	a.add_child(cam)
	cam.current=true
	cam.fov=36
	var started=false
	var impact=-1.0
	var cleared=false
	var frames=0
	var finish=0
	for i in 110:
		if i==10:
			br.go("assess",0.0)
			br.charge_cd=.8
			started=true
			finish=i+ceili((br.tell(id)+BullMoveset.move(id).active+BullMoveset.move(id).recovery)*30)+5
		for k in 4:
			if started:
				if evade and br.st==id and br.mv.et>br.mv.warn-.08 and not cleared:
					a.p+=Vector2(0,100*side)
					cleared=true
				a._physics_body(1.0/120.0)
				if i==10 and br.st!=id:failures.append(id+" selection")
				if a.knockdowns>0 and impact<0.0:impact=br.mv.et
			else:a.draw_game(Vector2.ZERO)
		Engine.time_scale=1.0
		await process_frame
		if br.st=="shoulder_check":
			var inv=a.bull_skel.global_transform.affine_inverse()
			for leg in [0,2]:
				var width=(inv*a.bull_rig.foot[leg]).x-(inv*a.bull_rig.foot[leg+1]).x
				if width<.06:failures.append("check crossed hooves")
		var focus=a.world(a.b.lerp(a.p,.4))+Vector3.UP*1.05
		cam.global_position=focus+(Vector3(5.2,1.65,1.8) if id=="shoulder_check" else Vector3(-1.6,1.1,5.6))
		cam.look_at(focus)
		if output!="":
			await RenderingServer.frame_post_draw
			var file=output+"/"+id+"%03d.png"%i
			if root.get_texture().get_image().save_png(file)!=OK:failures.append(file)
		frames+=1
		if started and i>=finish:break
	print(id," side ",side," dodge ",evade," impact ",impact," frames ",frames," hits ",a.knockdowns)
	if a.knockdowns!=(0 if evade else 1):failures.append(id+" contact")
	if impact>=0 and (impact<br.mv.warn or impact>br.mv.end_hit):failures.append(id+" timing")
	if br.st==id or br.mv.cooldowns[id]<=0:failures.append(id+" recovery")
	if id=="shoulder_check" and not evade and (a.launch_to.y-a.launch_from.y)*side<50:failures.append("wrong shoulder")
	a.queue_free()
	await process_frame

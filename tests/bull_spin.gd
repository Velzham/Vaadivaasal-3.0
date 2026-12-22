extends SceneTree
# VV_NO_SAVE=1 godot --headless --fixed-fps 30 -s tests/bull_spin.gd
# Exercise the arena's real 120 Hz root updates between rendered poses.
func _initialize():
	run.call_deferred()

func run():
	var arena=load("res://arena.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	arena.set_physics_process(false)
	arena.ready_to_start=false
	arena.begin_emerge()
	arena.horn_bone=arena.bull_skel.find_bone("horn_R")
	arena.side_lock=1
	var brain=arena.brain
	brain.b=Vector2(420,245)
	arena.b=brain.b
	arena.p=brain.b+Vector2(110,25)
	brain.spd=0
	brain.h=0
	brain.alert=0.8
	var rig=arena.bull_rig
	var sk=arena.bull_skel
	var joints=[]
	for bone in ["fN_hoof","fF_hoof","hN_hoof","hF_hoof","fN_rad","fN_can","fN_pas","fF_rad","fF_can","fF_pas"]:
		joints.append(sk.find_bone(bone))
	var bad=0
	# Godot restores pre-modifier bone poses after sending them to rendering.
	var poses=[]
	sk.skeleton_updated.connect(func():
		poses.clear()
		for id in joints:poses.append(sk.get_bone_global_pose(id)))
	var width=INF
	var peak=[0.0,0.0]
	# The free pivot. The hold spins on the move: tests/struggle.gd and tests/arena_rig.gd.
	for mounted in [false]:
		for direction in [-1,1]:
			arena.caught=mounted
			brain.st="carry" if mounted else "pivot"
			brain.ev_kind="spin" if mounted else ""
			brain.clip="buck" if mounted else "walk"
			brain.turn_dir=direction
			var moved=[false,false,false,false]
			for frame in 40:
				var t=frame/30.0
				brain.ev_t=t
				var rate=4.25*smoothstep(.3,.58,t)*(1.0-smoothstep(.9,1.05,t))
				for tick in 4:
					brain.h+=direction*rate/120.0
					arena.draw_game(Vector2.ZERO)
				await sk.skeleton_updated
				await process_frame
				if rate<1.0:continue
				if not rig.active or rig.planted.count(true)<2:bad+=1
				for side in 2:
					var i=4+side*3
					var radius=poses[i+1].origin-poses[i].origin
					var cannon=poses[i+2].origin-poses[i+1].origin
					peak[side]=maxf(peak[side],rad_to_deg(radius.angle_to(cannon)))
				for j in 4:
					if not rig.planted[j]:moved[j]=true
					var pose=poses[j]
					if not pose.is_finite():bad+=1
					if j%2==0:
						var other=poses[j+1]
						width=minf(width,(pose.origin.x-other.origin.x)*rig._s)
			if false in moved:bad+=1
	print("Spin support or motion failures ",bad,", minimum hoof spacing ",width)
	print("Peak front knee flexion in degrees ",peak)
	# Allow a compact step, reject the full running fold during a pivot.
	var ok=bad==0 and width>0.06 and peak.max()<60.0
	print("RESULT ","PASS" if ok else "FAIL")
	quit(0 if ok else 1)

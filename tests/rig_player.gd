extends SceneTree
# Player rig checks: skeleton unchanged, skin weights, fingers and toes follow their bones, feet flat, clips play.
# Run: VV_NO_SAVE=1 godot --headless --path . --fixed-fps 60 -s tests/rig_player.gd
var fails:=[]
var sk:Skeleton3D
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	print("PASS " if ok else "FAIL ",label)
	if not ok:fails.append(label)
func run():
	var n=load("res://rigs/player_rig.glb").instantiate();var o=load("res://Veeran.glb").instantiate();root.add_child(n)
	sk=n.find_child("Skeleton3D",true,false);var q:Skeleton3D=o.find_child("Skeleton3D",true,false)
	var same:=sk.get_bone_count()==65 and q.get_bone_count()==65
	for i in sk.get_bone_count():same=same and sk.get_bone_name(i)==q.get_bone_name(i) and sk.get_bone_parent(i)==q.get_bone_parent(i) and sk.get_bone_rest(i).is_equal_approx(q.get_bone_rest(i))
	check(same,"65 bones: names, parents and rest pose equal the source")
	var ap:AnimationPlayer=n.find_child("AnimationPlayer",true,false);var ap0:AnimationPlayer=o.find_child("AnimationPlayer",true,false)
	check(ap.get_animation_list()==ap0.get_animation_list() and ap.get_animation_list().size()==13,"13 clips present")
	# Body tracks must equal the source. Only finger and toe tracks were rebuilt.
	var off:=0.0
	for c in ap.get_animation_list():
		for k in 6:
			var t:float=ap0.get_animation(c).length*k/5.0
			ap0.play(c);ap.play(c);ap0.seek(t,true);ap.seek(t,true)
			for i in sk.get_bone_count():
				var b:=sk.get_bone_name(i)
				if b.contains("_0") and (b.begins_with("index") or b.begins_with("middle") or b.begins_with("ring") or b.begins_with("pinky") or b.begins_with("thumb")) or b.begins_with("ball"):continue
				off=maxf(off,sk.get_bone_pose_rotation(i).angle_to(q.get_bone_pose_rotation(i)))
	check(off<.02,"body motion of every clip equals the source (max %.4f rad)"%off)
	var mi:MeshInstance3D=n.find_child("SuperHero_Male",true,false);var bad:=0;var total:=0;var used:={}
	for s in mi.mesh.get_surface_count():
		var arr=mi.mesh.surface_get_arrays(s);var w:PackedFloat32Array=arr[Mesh.ARRAY_WEIGHTS];var b:PackedInt32Array=arr[Mesh.ARRAY_BONES];var cnt:int=arr[Mesh.ARRAY_VERTEX].size();var per:=w.size()/cnt;total+=cnt
		for i in cnt:
			var sum:=0.0;var m:=0
			for k in per:
				if w[i*per+k]>0:sum+=w[i*per+k];m+=1;used[mi.skin.get_bind_name(b[i*per+k])]=maxf(used.get(mi.skin.get_bind_name(b[i*per+k]),0.0),w[i*per+k])
			if absf(sum-1)>.01 or m>4 or m==0:bad+=1
	check(bad==0,"every vertex weighted, 4 bones at most, sum 1 (%d vertices, %d bad)"%[total,bad])
	var idle:=[]
	for s in ["_l","_r"]:
		for b in ["index","middle","ring","pinky","thumb"]:
			for j in 3:
				if used.get("%s_0%d%s"%[b,j+1,s],0.0)<.8:idle.append("%s_0%d%s"%[b,j+1,s])
		if used.get("ball"+s,0.0)<.8:idle.append("ball"+s)
	check(idle.is_empty(),"all 30 finger joints and both toe joints carry skin %s"%[idle])
	# Feet: lowest sole of the skinned mesh in the standing clips.
	var arr0=mi.mesh.surface_get_arrays(0);var V:PackedVector3Array=arr0[Mesh.ARRAY_VERTEX];var W:PackedFloat32Array=arr0[Mesh.ARRAY_WEIGHTS];var B:PackedInt32Array=arr0[Mesh.ARRAY_BONES];var per0:=W.size()/V.size();var low:=[]
	for i in V.size():
		if V[i].y<.035:low.append(i)
	var bind:=[]
	for b in mi.skin.get_bind_count():bind.append(sk.find_bone(mi.skin.get_bind_name(b)))
	for c in ["Idle_Loop","Crouch_Idle_Loop","Walk_Loop","Jog_Fwd_Loop","Sprint_Loop"]:
		var key:String=c if ap.has_animation(c) else c.trim_suffix("_Loop")
		var lo:=9.0;var flat:=0.0
		for k in 9:
			ap.play(key);ap.seek(ap.get_animation(key).length*k/9.0,true);var M:=[]
			for b in bind.size():M.append(sk.get_bone_global_pose(bind[b])*mi.skin.get_bind_pose(b))
			for i in low:
				var p:=Vector3.ZERO
				for j in per0:
					if W[i*per0+j]>0:p+=(M[B[i*per0+j]]*V[i])*W[i*per0+j]
				lo=minf(lo,p.y)
		print("  sole %s lowest %.3f m"%[key,lo])
		check(lo>-.05,"feet do not sink in %s"%key)
	print("RESULT ","PASS" if fails.is_empty() else "FAIL");quit(0 if fails.is_empty() else 1)

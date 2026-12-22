extends SceneTree
# Bull rig checks: skeleton unchanged, skin weights, rigid horns, joint direction, hooves on the ground, clips present.
# Run: VV_NO_SAVE=1 godot --headless --path . --fixed-fps 60 -s tests/rig_bull.gd
const NEW:="res://rigs/bull_rig.glb"
const SRC:="res://Stride03.glb"
const SOLE:=0.1013   # m. Hoof bone above the sole at arena scale (docs: kangayam_profile).
var a
var sk:Skeleton3D
var fails:=[]
var worst:={}        # joint -> [angle, move]
var low:={}          # move -> lowest hoof sole (m)
var move:=""
const SOFT:=["hump","dew1","dew2","dew3","tail1","tail2","tail3","tail4","tail5","tail6","ear_L","ear_R"]
var swing:={}        # soft bone -> degrees of travel per phase
var last_q:={}
var phase:=""

func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	print("PASS " if ok else "FAIL ",label)
	if not ok:fails.append(label)

func body(n:Node)->MeshInstance3D:
	var best:MeshInstance3D=null
	for m in n.find_children("*","MeshInstance3D",true,false):
		if best==null or m.mesh.surface_get_array_len(0)>best.mesh.surface_get_array_len(0):best=m
	return best

func skeleton_and_skin():
	var n=load(NEW).instantiate();var o=load(SRC).instantiate()
	var s:Skeleton3D=n.find_child("Skeleton3D",true,false);var q:Skeleton3D=o.find_child("Skeleton3D",true,false)
	var same:=s.get_bone_count()==62 and q.get_bone_count()==62
	for i in s.get_bone_count():same=same and s.get_bone_name(i)==q.get_bone_name(i) and s.get_bone_parent(i)==q.get_bone_parent(i) and s.get_bone_rest(i).is_equal_approx(q.get_bone_rest(i))
	check(same,"62 bones: names, parents and rest pose equal the source")
	var pa=n.find_child("AnimationPlayer",true,false);var pb=o.find_child("AnimationPlayer",true,false)
	check(pa.get_animation_list()==pb.get_animation_list(),"clips in the rig file: %s"%[pa.get_animation_list()])
	var mi=body(n);var arr=mi.mesh.surface_get_arrays(0);var w:PackedFloat32Array=arr[Mesh.ARRAY_WEIGHTS];var b:PackedInt32Array=arr[Mesh.ARRAY_BONES];var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
	var per:=w.size()/v.size();var bad:=0;var soft:=0;var horn:=0;var ok_ids:=[]
	for x in ["head","horn_L","horn_R"]:ok_ids.append(s.find_bone(x))
	for i in v.size():
		var sum:=0.0;var h:=0.0;var cnt:=0
		for k in per:
			var x:=w[i*per+k];sum+=x;cnt+=int(x>0.0)
			if mi.skin.get_bind_bone(b[i*per+k])in ok_ids or s.find_bone(mi.skin.get_bind_name(b[i*per+k]))in ok_ids:h+=x
		if absf(sum-1.0)>.01 or cnt>4 or cnt==0:bad+=1
		if v[i].y>1.13 and v[i].z>.48:
			horn+=1
			if h<.999:soft+=1
	check(bad==0 and per==4,"every vertex weighted, 4 bones at most, sum 1 (%d vertices, %d bad)"%[v.size(),bad])
	check(horn>300 and soft==0,"horns rigid with the head (%d vertices, %d soft)"%[horn,soft])
	# Soft parts must carry skin, or follow-through cannot show. The bones of one part move as a chain: add their weights.
	var held:={}
	for i in v.size():
		var part:={}
		for k in per:
			var bn:String=mi.skin.get_bind_name(b[i*per+k])
			if bn=="":bn=s.get_bone_name(mi.skin.get_bind_bone(b[i*per+k]))
			if bn in SOFT:
				var key:=bn.rstrip("0123456789");part[key]=part.get(key,0.0)+w[i*per+k]
		for key in part:
			if part[key]>=.5:held[key]=held.get(key,0)+1
	var ok:=true
	for key in ["hump","dew","tail","ear_L","ear_R"]:ok=ok and held.get(key,0)>=100
	check(ok,"hump, dewlap, tail and ears carry skin (vertices held 50 percent or more) %s"%[held])
	n.free();o.free()

# Signed bend in the leg plane. 0 is straight, sign shows the side.
func bend(p:String,q:String,r:String)->float:
	var x=sk.get_bone_global_pose(sk.find_bone(p)).origin;var y=sk.get_bone_global_pose(sk.find_bone(q)).origin;var z=sk.get_bone_global_pose(sk.find_bone(r)).origin
	var u:Vector3=y-x;var v:Vector3=z-y;return rad_to_deg(atan2(u.y*v.z-u.z*v.y,u.y*v.y+u.z*v.z))
func note(j:String,x:float,more:bool):
	if not worst.has(j) or (x>worst[j][0] if more else x<worst[j][0]):worst[j]=[snapped(x,.1),move]
func soft_sample():
	for bn in SOFT:
		var q:=sk.get_bone_pose_rotation(sk.find_bone(bn))
		if last_q.has(bn):
			var k:String=phase+":"+bn;swing[k]=swing.get(k,0.0)+rad_to_deg(q.angle_to(last_q[bn]))
		last_q[bn]=q
func sample():
	if phase!="":soft_sample()
	if move=="":return
	var X=sk.global_transform
	for l in ["fN_","fF_"]:
		note("elbow",bend(l+"hum",l+"rad",l+"can"),true);note("knee",bend(l+"rad",l+"can",l+"pas"),false)
	for l in ["hN_","hF_"]:
		note("stifle",bend(l+"fem",l+"tib",l+"mt"),false);note("hock",bend(l+"tib",l+"mt",l+"pas"),true)
	var m:=INF
	for l in ["fN_","fF_","hN_","hF_"]:
		var y:float=(X*sk.get_bone_global_pose(sk.find_bone(l+"hoof")).origin).y-SOLE
		m=minf(m,y)
	low[move]=minf(low.get(move,INF),m)

func run():
	skeleton_and_skin()
	a=load("res://arena.tscn").instantiate();root.add_child(a)
	await process_frame
	a.set_physics_process(false);a.ready_to_start=false;a.begin_emerge();sk=a.bull_skel;sk.skeleton_updated.connect(sample)
	var br=a.brain;a.horn_bone=sk.find_bone("horn_R");a.side_lock=1;br.b=Vector2(420,245);a.b=br.b;br.h=0;br.spd=0;br.alert=.8;br.go("stalk")
	for row in [["stand",0.0,"load"],["walk",1.2,"walk"],["trot",3.2,"trot"],["gallop",7.0,"dash"]]:
		br.clip=row[2];br.spd=row[1]*50
		for i in 70:
			if i==25:move=row[0]
			a.draw_game(Vector2.ZERO);await process_frame
		move=""
	# Information for the movement step, not a rig gate: how far the soft parts swing in a gallop and after a stop.
	br.clip="dash";br.spd=350;phase="run"
	for i in 40:
		a.draw_game(Vector2.ZERO);await process_frame
	br.spd=0;br.clip="load";phase="stop"
	for i in 40:
		a.draw_game(Vector2.ZERO);await process_frame
	phase="";var table:={}
	for bn in SOFT:
		var r:Array=[snapped(swing.get("run:"+bn,0.0),.1),snapped(swing.get("stop:"+bn,0.0),.1)];table[bn]=r
	print("soft travel, degrees over 40 frames [gallop, after stop] ",table)
	br.spd=0;br.go("windup");br.clip="load"
	for i in 20:
		a.draw_game(Vector2.ZERO);await process_frame
	for row in [["display","paw_ground","paw"],["intimidate","snort","snort"],["toss","head_toss","toss"],["display","horn_sweep","hook"],["display","restless_step","rear"],["kick","kick_hind","kick"],["kick","kick_hind","kick_right"]]:
		var key=row[2];br.go(row[0],1.0);br.clip=row[1];br.ev_kind=key;br.mv.step=1;br.mv.total=2.65;a.p=a.b+Vector2(-100,25 if key=="kick_right" else -25);move="take:"+key
		for i in 31:
			br.ev_t=i/30.0*(BullBrain.TELE+BullBrain.ACT);br.mv.et=i/30.0*BullMoves.KICK_LEN/BullMoves.KICK_SCALE
			if i>0:a.take_clock=i/30.0*a.take_duration-a.get_physics_process_delta_time()
			a.draw_game(Vector2.ZERO);await process_frame
		move="";br.go("windup");br.clip="load"
		for i in 12:
			a.draw_game(Vector2.ZERO);await process_frame
	# Clips with the leg solver that the arena uses during the catch.
	a.bull_rig.active=false;a.bull_tree.active=false;var ap:AnimationPlayer=a.bull.get_node("AnimationPlayer");ap.active=true;a.emph.active=true;a.emph.weight=0.0;a.emph.speed=0.0
	var clips:=ap.get_animation_list();var moving:=0;print("clips ",clips.size())
	for c in clips:
		var an:=ap.get_animation(c);move="clip:"+c;moving+=int(an.length>0.0);a.emph.set_clip(an,{});ap.play(c)
		for i in 7:
			ap.seek(an.length*i/6.0,true);await process_frame
	check(moving==clips.size() and clips.size()>=50,"every clip loads and plays (%d)"%clips.size())
	print("joint extremes ",worst);print("lowest sole ",low)
	check(worst.knee[0]>-15.0,"knees never fold forward past straight");check(worst.hock[0]<12.0,"hocks never fold the wrong way");check(worst.elbow[0]<5.0,"elbows point back");check(worst.stifle[0]>-5.0,"stifles point forward")
	var sink:=[]
	for k in low:
		if low[k]<-.04:sink.append([k,snapped(low[k],.001)])
	check(sink.is_empty(),"hooves stay above the sand (4 cm tolerance) %s"%[sink])
	print("RESULT ","PASS" if fails.is_empty() else "FAIL");quit(0 if fails.is_empty() else 1)

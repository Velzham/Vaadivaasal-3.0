extends SceneTree
# Leg quality through a natural round, split by turning and straight frames.
# Planted hooves must not slide, and the rig should rarely hand the skeleton to clips.
# Run: VV_NO_SAVE=1 SEED=7 godot --headless --path . --fixed-fps 120 -s tests/bull_turn_legs.gd
const SLIDE_BAD:=0.3      # m/s of a planted hoof
var a
var n=0
var sk
var prev:=[Vector3.INF,Vector3.INF,Vector3.INF,Vector3.INF]
var last_yaw=INF
var yaw_w=0.0
var rows={"turn":[0,0,0.0],"straight":[0,0,0.0]}   # frames, bad frames, worst slide
var switches=0
var owner=false
var leg_ids=[]
func _initialize():
	a=load("res://arena.tscn").instantiate();a.use_duel=false
	root.add_child(a)
func sample():
	var r=a.bull_rig
	if not a.bull_rig_active or not a.bull.visible:
		prev=[Vector3.INF,Vector3.INF,Vector3.INF,Vector3.INF]
		return
	var X=sk.global_transform
	var dt=1.0/120.0
	var worst=0.0
	for j in 4:
		var h=X*sk.get_bone_global_pose(leg_ids[j]).origin
		if r.planted[j] and prev[j]!=Vector3.INF:worst=maxf(worst,Vector2(h.x-prev[j].x,h.z-prev[j].z).length()/dt)
		prev[j]=h if r.planted[j] else Vector3.INF
	var row=rows["turn" if absf(yaw_w)>1.0 else "straight"]
	row[0]+=1
	if worst>SLIDE_BAD:row[1]+=1
	row[2]=maxf(row[2],worst)
func _physics_process(dt):
	n+=1
	if n==2:
		sk=a.bull_skel
		for b in ["fN_hoof","fF_hoof","hN_hoof","hF_hoof"]:leg_ids.append(sk.find_bone(b))
		sk.skeleton_updated.connect(sample)
		a.ai.rng.seed=int(OS.get_environment("SEED")) if OS.get_environment("SEED")!="" else 7
		a.ready_to_start=false
	if a.brain==null or n<4:return false
	var y=a.bull.rotation.y
	yaw_w=0.0 if last_yaw==INF else wrapf(y-last_yaw,-PI,PI)/dt
	last_yaw=y
	if a.bull_rig_active!=owner:switches+=1
	owner=a.bull_rig_active
	if n>4800:quit(0 if passed() else 1)
	return false
func passed()->bool:
	return rows.turn[1]<=rows.turn[0]*0.02 and rows.straight[1]<=rows.straight[0]*0.02 and switches<=6
func _finalize():
	for k in rows:print(k," frames ",rows[k][0]," sliding ",rows[k][1]," worst ",snapped(rows[k][2],.01)," m/s")
	print("owner switches ",switches)
	print("RESULT ","PASS" if passed() else "FAIL")

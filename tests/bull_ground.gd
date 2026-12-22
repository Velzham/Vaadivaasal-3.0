extends SceneTree
# The procedural bull must stay on the sand through a natural round: no sinking body, no buried hooves.
# Run: VV_NO_SAVE=1 SEED=7 godot --headless --path . --fixed-fps 120 -s tests/bull_ground.gd
const PELVIS_MIN:=1.0   # m. Standing pelvis is 1.28 m on Stride03 at arena scale.
const HOOF_MIN:=0.0     # m. Hoof bones sit about 0.1 m above the sand in stance.
var a
var n=0
var sk
var pel=0.0
var hoof=0.0
var rig_frames=0
var low:=[]
func _initialize():
	a=load("res://arena.tscn").instantiate();a.use_duel=false
	root.add_child(a)
func sample():
	var X=sk.global_transform
	pel=(X*sk.get_bone_global_pose(sk.find_bone("pelvis")).origin).y
	hoof=INF
	for b in ["fN_hoof","fF_hoof","hN_hoof","hF_hoof"]:hoof=minf(hoof,(X*sk.get_bone_global_pose(sk.find_bone(b)).origin).y)
func passed()->bool:return low.is_empty() and rig_frames>600
func _physics_process(_dt):
	n+=1
	if n==2:
		sk=a.bull_skel
		sk.skeleton_updated.connect(sample)
		a.ai.rng.seed=int(OS.get_environment("SEED")) if OS.get_environment("SEED")!="" else 7
		a.ready_to_start=false
	if a.brain==null or n<4:return false
	# Actions such as rear crouch on purpose. Check travel and standing only.
	if a.bull_rig_active and a.arena_take=="" and a.bull.visible:
		rig_frames+=1
		if pel<PELVIS_MIN or hoof<HOOF_MIN:low.append([snapped(n/120.0,.01),a.brain.st,a.bull_rig.gait_name,snapped(pel,.01),snapped(hoof,.01)])
	if n>4800:quit(0 if passed() else 1)
	return false
func _finalize():
	print("rig frames ",rig_frames," below limits ",low.size())
	for r in low.slice(0,10):print("LOW ",r)
	print("RESULT ","PASS" if passed() else "FAIL")

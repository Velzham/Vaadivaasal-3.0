class_name RunPose
extends SkeletonModifier3D
# Three additions on top of the running clip.
# Stride: at a sprint the legs swing further from the hip, so speed comes from a longer step as well as a faster one.
# Plant: a foot on the ground stays on its spot. The leg turns a little at the hip to hold it there.
# Stumble: a runner who has lost his balance: the trunk folds forward over the feet, both arms fly out to catch it, and he
# rolls from side to side over two or three short steps. Added on top of the running clip, so the feet keep running.
# The arena sets `amount` (0 steady, 1 almost falling) and `phase` (radians, grows with his steps).
var amount:=0.0
var phase:=0.0
var stride:=1.0        # 1 = the clip, 1.1 = each leg swings 10% further
var sprint:=0.0       # share of the sprint clip. Its left foot sweeps 8.0 m/s and its right 6.6: even them out
var plant:=0.0        # 1 = hold planted feet
const DOWN:=.075      # m, ball of the foot below this height is on the ground
const REACH:=.10      # m, largest correction; beyond it the foot gives way
var hold:={"l":Vector3.ZERO,"r":Vector3.ZERO}   # correction now, world
var spot:={}          # planted feet: world position
const EVEN={"l":-.08,"r":.11}
var ids:={}
var look:=0.0          # rad, + to his left: chest and head turn from the line of his legs to the bull

func _ready():
	var sk:=get_skeleton()
	for n in ["neck_01","spine_01","spine_02","spine_03","upperarm_l","upperarm_r","Head","thigh_l","thigh_r","foot_l","foot_r","ball_l","ball_r"]:
		var k:=sk.find_bone(n)
		if k<0:k=sk.find_bone(n.to_lower())
		if k>=0:ids[n]=k

func _process_modification_with_delta(dt:float)->void:
	var sk:=get_skeleton()
	if absf(stride-1.0)>.001 or sprint>.01:
		for s in ["l","r"]:
			if not (ids.has("thigh_"+s) and ids.has("foot_"+s)):continue
			var leg:=sk.get_bone_global_pose(ids["foot_"+s]).origin-sk.get_bone_global_pose(ids["thigh_"+s]).origin
			# Angle of the hip-to-foot line, 0 straight down, positive in front of him (+Z).
			turn(sk,"thigh_"+s,Basis(Vector3.RIGHT,-atan2(leg.z,-leg.y)*(stride*(1.0+EVEN[s]*sprint)-1.0)))
	for s in ["l","r"]:keep_foot(sk,s,dt)
	if absf(look)>.01:
		for share in [["spine_01",.18],["spine_02",.2],["spine_03",.22],["neck_01",.2],["Head",.2]]:
			turn(sk,share[0],Basis(Vector3.UP,look*share[1]))
	if amount<.01:return
	var sway:=sin(phase)
	# Model space: he faces +Z, his left is +X.
	for n in ["spine_01","spine_02","spine_03"]:
		turn(sk,n,Basis(Vector3.RIGHT,.20*amount)*Basis(Vector3.BACK,.09*sway*amount))
	turn(sk,"Head",Basis(Vector3.RIGHT,-.38*amount))      # eyes stay on the ground ahead, not on his feet
	turn(sk,"upperarm_l",Basis(Vector3.BACK,(.85+.35*sway)*amount))
	turn(sk,"upperarm_r",Basis(Vector3.BACK,-(.85-.35*sway)*amount))

func keep_foot(sk:Skeleton3D,s:String,dt:float):
	if not ids.has("ball_"+s) or not ids.has("thigh_"+s):return
	var at:=sk.global_transform*sk.get_bone_global_pose(ids["ball_"+s]).origin
	if plant>.5 and at.y<DOWN:
		if not spot.has(s):spot[s]=at+hold[s]
		var off:Vector3=spot[s]-at
		off.y=0.0
		if off.length()>.4:off=Vector3.ZERO       # he was moved, not slipping
		if off.length()>REACH:off=off.limit_length(REACH)
		spot[s]=at+off
		hold[s]=off
	else:
		spot.erase(s)
		hold[s]*=exp(-14.0*dt)
	if hold[s].length()<.001:return
	var hip:=sk.get_bone_global_pose(ids["thigh_"+s]).origin
	var leg:=sk.get_bone_global_pose(ids["ball_"+s]).origin-hip
	var to:Vector3=leg+sk.global_transform.basis.inverse()*hold[s]
	turn(sk,"thigh_"+s,Basis(Quaternion(leg.normalized(),to.normalized())))

func turn(sk:Skeleton3D,n:String,by:Basis):
	if not ids.has(n):return
	var g:=sk.get_bone_global_pose(ids[n])
	sk.set_bone_global_pose(ids[n],Transform3D(by*g.basis,g.origin))

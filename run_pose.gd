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
	for n in ["neck_01","spine_01","spine_02","spine_03","upperarm_l","upperarm_r","Head","thigh_l","thigh_r","calf_l","calf_r","foot_l","foot_r","ball_l","ball_r"]:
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
	if amount>=.01:stumble_pose(sk)
	if limits>0.0:limit(sk)

func stumble_pose(sk:Skeleton3D):
	var sway:=sin(phase)
	# Model space: he faces +Z, his left is +X.
	for n in ["spine_01","spine_02","spine_03"]:
		turn(sk,n,Basis(Vector3.RIGHT,.20*amount)*Basis(Vector3.BACK,.09*sway*amount))
	turn(sk,"Head",Basis(Vector3.RIGHT,-.38*amount))      # eyes stay on the ground ahead, not on his feet
	turn(sk,"upperarm_l",Basis(Vector3.BACK,(.85+.35*sway)*amount))
	turn(sk,"upperarm_r",Basis(Vector3.BACK,-(.85-.35*sway)*amount))

# Joint limits before the catch. The hold has its own.
var limits:=0.0      # share, 0 to 1
const MOST={"spine_01":.45,"spine_02":.55,"spine_03":.55,"neck_01":.62,"Head":.80,"thigh_l":2.18,"thigh_r":2.18,"foot_l":.90,"foot_r":.90}
const KNEE=[-.03,2.53]      # rad: not past straight, not past the thigh
func limit(sk:Skeleton3D):
	for n in MOST:
		if not ids.has(n):continue
		var rest:=sk.get_bone_rest(ids[n]).basis.get_rotation_quaternion()
		var q:=(rest.inverse()*sk.get_bone_pose_rotation(ids[n])).normalized()
		if q.w<0.0:q=-q
		var x:=q.get_angle()
		if x>MOST[n]*.8:sk.set_bone_pose_rotation(ids[n],(rest*Quaternion(q.get_axis().normalized(),lerpf(x,BullBody.soft(x,MOST[n]),limits))).normalized())
	for n in ["calf_l","calf_r"]:
		if not ids.has(n):continue
		var x:=knee(sk,n)
		var to:=clampf(x,KNEE[0],KNEE[1])
		if absf(x-to)<.001:continue
		sk.set_bone_pose_rotation(ids[n],(sk.get_bone_pose_rotation(ids[n])*Quaternion(hinge(sk,n),(to-x)*limits)).normalized())

func hinge(sk:Skeleton3D,n:String)->Vector3:
	return (sk.get_bone_global_rest(ids[n]).basis.orthonormalized().inverse()*Vector3.RIGHT).normalized()

# rad, + = the heel comes up behind him
func knee(sk:Skeleton3D,n:String)->float:
	var q:=(sk.get_bone_rest(ids[n]).basis.get_rotation_quaternion().inverse()*sk.get_bone_pose_rotation(ids[n])).normalized()
	return wrapf(2.0*atan2(Vector3(q.x,q.y,q.z).dot(hinge(sk,n)),q.w),-PI,PI)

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

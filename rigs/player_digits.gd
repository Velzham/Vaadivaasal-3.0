class_name PlayerDigits
extends RefCounted
# Finger poses for the 65-bone player rig. The finger bones rest below the modelled hand, and the rest pose must
# not change. So each finger turns about its real knuckle: the pose gives the bone a matching position as well.
# Knuckles are in skeleton rest space for the left hand (metres). The right hand is the mirror image.
# Keep equal to K in rigs/src/man_build.py.
const KNUCKLES:={
	"index":[Vector3(.372,.835,.036),Vector3(.360,.787,.033),Vector3(.325,.768,.030)],
	"middle":[Vector3(.370,.830,.010),Vector3(.362,.785,.008),Vector3(.330,.764,.005)],
	"ring":[Vector3(.372,.830,-.014),Vector3(.364,.785,-.016),Vector3(.335,.763,-.020)],
	"pinky":[Vector3(.372,.828,-.038),Vector3(.362,.788,-.040),Vector3(.342,.774,-.042)],
	"thumb":[Vector3(.332,.852,.034),Vector3(.314,.835,.046),Vector3(.303,.818,.052)]}

# curl: degrees at the three finger joints. 0 is the modelled relaxed hand, minus opens it, plus makes a fist.
static func pose(sk:Skeleton3D,suffix:String,curl:Vector3,thumb:float,weight:float):
	if weight<=0.0:return
	curl+=sk.get_meta("relax",Vector3.ZERO)
	var side:=1.0 if suffix=="_l" else -1.0
	var hand:=sk.get_bone_global_rest(sk.find_bone("hand"+suffix))
	var knuckles:Dictionary=sk.get_meta("knuckles",KNUCKLES)
	for f in knuckles:
		var turn:=Transform3D.IDENTITY
		var before:=hand
		for i in 3:
			var id:=sk.find_bone("%s_0%d%s"%[f,i+1,suffix])
			var k:Vector3=knuckles[f][i]*Vector3(side,1,1)
			var b:=Basis(Vector3.BACK,-side*deg_to_rad(curl[i])) if f!="thumb" else Basis(Vector3(1,.35*side,0).normalized(),deg_to_rad(thumb*[.5,.9,.8][i]))
			turn=turn*Transform3D(b,k-b*k)
			var now:=turn*sk.get_bone_global_rest(id)
			var local:=before.affine_inverse()*now
			sk.set_bone_pose_rotation(id,sk.get_bone_pose_rotation(id).slerp(local.basis.get_rotation_quaternion(),weight))
			sk.set_bone_pose_position(id,sk.get_bone_pose_position(id).lerp(local.origin,weight))
			before=now

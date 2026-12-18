class_name ArmIK
extends SkeletonModifier3D
# Analytic two-bone arm solver. Godot 4.8 TwoBoneIK3D did not move the Veeran arms in testing.
# Runs after the AnimationTree, blends by influence, keeps the animated hand orientation.
var prepare=0.0
var forward=Vector3.BACK
var lead=0
var arms=[]   # {a,b,c,target:Node3D,pole:Vector3 (model-space hint)}

func add_arm(root:String,mid:String,tip:String,target:Node3D,pole:Vector3):
	var sk=get_skeleton()
	arms.append({"a":sk.find_bone(root),"b":sk.find_bone(mid),"c":sk.find_bone(tip),"finger":sk.find_bone(tip.replace("hand","middle_01")),"t":target,"pole":pole,"w":1.0})

func _swing(sk:Skeleton3D,bone:int,from_dir:Vector3,to_dir:Vector3,w:float):
	var g=sk.get_bone_global_pose(bone)
	var q=Quaternion(from_dir.normalized(),to_dir.normalized())
	var nb=Basis(q)*g.basis
	g.basis=g.basis.slerp(nb,w)
	sk.set_bone_global_pose(bone,g)

func _process_modification():
	var sk=get_skeleton()
	if sk==null or influence<=0.001:return
	var inv=sk.global_transform.affine_inverse()
	for i in arms.size():
		var arm=arms[i]
		# SkeletonModifier3D applies the overall influence on commit.
		var infl=arm.w
		if infl<=0.001:continue
		var S=sk.get_bone_global_pose(arm.a).origin
		var E=sk.get_bone_global_pose(arm.b).origin
		var H=sk.get_bone_global_pose(arm.c).origin
		var T=inv*arm.t.global_position
		var l1=S.distance_to(E)
		var l2=E.distance_to(H)
		var pole=arm.pole
		if prepare>0:
			# Shoulder-relative targets remain in front even through a reversal.
			var front=(inv.basis*forward).normalized()
			var up=(inv.basis*Vector3.UP).normalized()
			var out=up.cross(front).normalized()
			if S.dot(out)<0:out=-out
			var reach=front*.78+up*.52+out*.13 if i==lead else front*.54-up*.39+out*.14
			T=T.lerp(S+reach*(l1+l2),prepare)
			pole=pole.lerp((-up+out*.42).normalized(),prepare)
		var to=T-S
		var d=clampf(to.length(),absf(l1-l2)+.02,l1+l2-.005)
		var u=to.normalized()
		var a=(l1*l1-l2*l2+d*d)/(2.0*d)
		var h=sqrt(maxf(l1*l1-a*a,0.0))
		var p=pole-u*pole.dot(u)
		if p.length()<.01:p=Vector3.DOWN
		p=p.normalized()
		var E2=S+u*a+p*h
		var T2=S+u*d
		_swing(sk,arm.a,E-S,E2-S,infl)
		# After the upper arm moves, elbow and hand follow. Re-read and swing the forearm.
		var E3=sk.get_bone_global_pose(arm.b).origin
		var H3=sk.get_bone_global_pose(arm.c).origin
		_swing(sk,arm.b,H3-E3,T2-E3,infl)
		if prepare>0 and arm.finger>=0:
			# Keep the wrist in line with the forearm through the ready pose.
			var wrist=sk.get_bone_global_pose(arm.c).origin
			var knuckle=sk.get_bone_global_pose(arm.finger).origin
			_swing(sk,arm.c,knuckle-wrist,wrist-E3,prepare)

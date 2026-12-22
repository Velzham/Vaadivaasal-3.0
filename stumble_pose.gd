class_name StumblePose
extends SkeletonModifier3D
# A runner who has lost his balance: the trunk folds forward over the feet, both arms fly out to catch it, and he
# rolls from side to side over two or three short steps. Added on top of the running clip, so the feet keep running.
# The arena sets `amount` (0 steady, 1 almost falling) and `phase` (radians, grows with his steps).
var amount:=0.0
var phase:=0.0
var ids:={}

func _ready():
	var sk:=get_skeleton()
	for n in ["spine_01","spine_02","spine_03","upperarm_l","upperarm_r","Head"]:
		var k:=sk.find_bone(n)
		if k<0:k=sk.find_bone(n.to_lower())
		if k>=0:ids[n]=k

func _process_modification_with_delta(_dt:float)->void:
	if amount<.01:return
	var sk:=get_skeleton()
	var sway:=sin(phase)
	# Model space: he faces +Z, his left is +X.
	for n in ["spine_01","spine_02","spine_03"]:
		turn(sk,n,Basis(Vector3.RIGHT,.20*amount)*Basis(Vector3.BACK,.09*sway*amount))
	turn(sk,"Head",Basis(Vector3.RIGHT,-.38*amount))      # eyes stay on the ground ahead, not on his feet
	turn(sk,"upperarm_l",Basis(Vector3.BACK,(.85+.35*sway)*amount))
	turn(sk,"upperarm_r",Basis(Vector3.BACK,-(.85-.35*sway)*amount))

func turn(sk:Skeleton3D,n:String,by:Basis):
	if not ids.has(n):return
	var g:=sk.get_bone_global_pose(ids[n])
	sk.set_bone_global_pose(ids[n],Transform3D(by*g.basis,g.origin))

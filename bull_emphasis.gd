class_name BullEmphasis
extends SkeletonModifier3D
# Readability gain for display clips: scales each listed bone's rotation away from the clip's first frame.
# Runs after the AnimationTree. Applies to temporary retargeted clips and any later clip alike.
var gains={}   # bone index -> gain
var ref={}     # bone index -> Quaternion at clip start

func set_clip(anim:Animation,bone_gains:Dictionary,prefix:String="Rig/Skeleton3D:"):
	gains.clear()
	ref.clear()
	var sk=get_skeleton()
	for bone in bone_gains:
		var i=sk.find_bone(bone)
		if i<0:continue
		var t=anim.find_track(NodePath(prefix+bone),Animation.TYPE_ROTATION_3D)
		if t<0:continue
		gains[i]=bone_gains[bone]
		ref[i]=anim.rotation_track_interpolate(t,0.0)

func _process_modification():
	var sk=get_skeleton()
	if sk==null or gains.is_empty() or influence<=0.001:return
	for i in gains:
		var q=sk.get_bone_pose_rotation(i)
		var d=(ref[i].inverse()*q).normalized()
		var ang=d.get_angle()
		if ang>PI:ang-=TAU
		var ax=d.get_axis()
		if ang<0.0005 and ang>-0.0005 or ax.length()<.5:continue
		ax=ax.normalized()
		var boosted=Quaternion(ax,ang*gains[i])
		var final=ref[i]*boosted
		sk.set_bone_pose_rotation(i,q.slerp(final,influence))

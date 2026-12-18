class_name BullEmphasis
extends SkeletonModifier3D

# Blend bounded local offsets over the sampled pose, including on clip exit.
var gains={}
var tracks={}
var current={}
var source:Animation
var sway=0.0
var load_shift=0.0
var lag=0.0
var bones={}

func set_clip(anim:Animation,bone_gains:Dictionary,prefix:String="Rig/Skeleton3D:"):
	gains.clear()
	tracks.clear()
	source=anim
	var sk=get_skeleton()
	for bone in bone_gains:
		var i=sk.find_bone(bone)
		var t=anim.find_track(NodePath(prefix+bone),Animation.TYPE_ROTATION_3D)
		if i<0 or t<0:continue
		gains[i]=bone_gains[bone]-1.0
		tracks[i]=t
		current[i]=current.get(i,Quaternion.IDENTITY)

func offset(sk:Skeleton3D,bone:String,axis:Vector3,angle:float):
	if not bones.has(bone):bones[bone]=sk.find_bone(bone)
	var i=bones[bone]
	if i>=0:sk.set_bone_pose_rotation(i,sk.get_bone_pose_rotation(i)*Quaternion(axis,angle))

var weight=0.0
var clip_time=0.0
func _process_modification():
	var sk=get_skeleton()
	if sk==null:return
	var blend=1.0-exp(-20.0*get_process_delta_time())
	for i in current:
		var target=Quaternion.IDENTITY
		if gains.has(i):
			# Measure authored action alone. The previous pose in a crossfade
			# must never be amplified by the new action's gain.
			var t=tracks[i]
			var q=source.rotation_track_interpolate(t,0).inverse()*source.rotation_track_interpolate(t,minf(clip_time,source.length))
			if q.w<0:q=-q
			var angle=q.get_angle()
			if angle>.0005:target=Quaternion(q.get_axis().normalized(),minf(angle*gains[i],.24)*weight)
		current[i]=current[i].slerp(target,blend)
		sk.set_bone_pose_rotation(i,sk.get_bone_pose_rotation(i)*current[i])
	lag=lerpf(lag,sway,blend*.45)
	offset(sk,"spine2",Vector3.UP,-lag*.32)
	offset(sk,"neck1",Vector3.RIGHT,-load_shift*.65)
	offset(sk,"head",Vector3.RIGHT,-load_shift*.35)
	offset(sk,"ear_L",Vector3.FORWARD,load_shift+lag*.65)
	offset(sk,"ear_R",Vector3.FORWARD,-load_shift+lag*.65)
	for j in 6:offset(sk,"tail"+str(j+1),Vector3.RIGHT,lag*(.4+.13*j))

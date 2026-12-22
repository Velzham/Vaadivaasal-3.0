class_name ArmIK
extends SkeletonModifier3D
# Analytic two-bone arm solver. Godot 4.8 TwoBoneIK3D did not move the Veeran arms in testing.
# Runs after the AnimationTree, blends by influence, uses a common moving frame for chest, elbows and palms.
var prepare=0.0
var forward=Vector3.BACK
var lead=0
var near_hand=0
var along=Vector3.RIGHT
var power=0.0
var hump=Transform3D.IDENTITY
var side=1.0
var strain=0.0
var clasp=0.0
var previous={}
# Hug grip of the current player: low stance, chest on the shoulder of the bull, arms round the hump.
var hug=false
const HUG_CHEST:=Vector3(.312,-.215,.030)   # shoulder line in the hump frame: out, up, forward
const HUG_STANCE:=.22                      # half distance between the feet along the bull
var arms=[]   # {a,b,c,target:Node3D,pole:Vector3 (model-space hint)}

func add_arm(root:String,mid:String,tip:String,target:Node3D,pole:Vector3):
	var sk=get_skeleton()
	arms.append({"a":sk.find_bone(root),"b":sk.find_bone(mid),"c":sk.find_bone(tip),"finger":sk.find_bone(tip.replace("hand","middle_01")),"t":target,"pole":pole,"w":1.0})

	arms.back().suffix=tip.right(2)
	arms.back().wrist_rest=sk.get_bone_global_rest(arms.back().c).basis
	# Palm centre in the frame of the hand bone. Zero for a hand whose bone already sits in the palm.
	var palm:Vector3=Vector3.ZERO
	if sk.has_meta("palm"):palm=sk.get_bone_global_rest(arms.back().c).affine_inverse()*(sk.get_meta("palm")*Vector3(1.0 if arms.size()==1 else -1.0,1,1))
	arms.back().palm=palm
	hug=palm!=Vector3.ZERO
	arms.back().reach=Vector3.ZERO
	arms.back().lower_rest=sk.get_bone_global_rest(arms.back().b).basis

func _swing(sk:Skeleton3D,bone:int,from_dir:Vector3,to_dir:Vector3,w:float):
	var g=sk.get_bone_global_pose(bone)
	var q=Quaternion(from_dir.normalized(),to_dir.normalized())
	# Other modifiers leave small rounding errors in the pose. slerp needs a clean rotation.
	g.basis=g.basis.orthonormalized()
	g.basis=g.basis.slerp(Basis(q)*g.basis,w)
	sk.set_bone_global_pose(bone,g)

var lift=0.0
var shift=Vector3.ZERO
var center=Vector3.ZERO
var load_back=0.0
var scramble=0.0      # 1 right after contact: the feet drag and hunt for the ground
var gaze=Vector3.ZERO
var sway=Vector3.ZERO  # m, world: the feet still carry the speed of the leap
var gaze_w=0.0
var stride=0.0
var soles={}
var previous_hip=Vector3.ZERO

func brace_legs(sk:Skeleton3D,hip:Vector3):
	var frame=sk.global_transform
	var inv=frame.affine_inverse()
	var travel=hip.distance_to(previous_hip)
	previous_hip=hip
	if travel>.48:soles.clear()
	stride=fposmod(stride+minf(travel,.22)/.94+scramble*.018,1.0)
	var outward=-forward.normalized()
	for suffix in ["_l","_r"]:
		var thigh=sk.find_bone("thigh"+suffix)
		var calf=sk.find_bone("calf"+suffix)
		var foot=sk.find_bone("foot"+suffix)
		var a=sk.get_bone_global_pose(thigh).origin
		var b=sk.get_bone_global_pose(calf).origin
		var c=sk.get_bone_global_pose(foot).origin
		var l=a.distance_to(b)
		var m=b.distance_to(c)
		var phase=fposmod(stride+(.5 if suffix=="_l" else 0.0),1.0)
		var home=frame*a+outward*.085-along*load_back
		home+=Vector3(sway.x,0,sway.z)
		home.y=.089
		if hug:
			# Wide base: rear foot back, front foot ahead, both clear of the bull.
			var fore:=signf((frame.basis*(a-sk.get_bone_global_pose(sk.find_bone("pelvis")).origin)).dot(along))
			home+=outward*.06+along*fore*HUG_STANCE
			home.y=.105
		if not soles.has(suffix):soles[suffix]=home
		var goal:Vector3=soles[suffix]
		var swing=smoothstep(.54,1,phase)*smoothstep(.0,.018,travel)
		home-=along*.22*scramble       # dragged behind the bull
		swing=maxf(swing,.5*scramble*absf(sin(phase*TAU)))
		if phase>.54 or goal.distance_to(home)>.45 or lift>.05:
			goal=goal.lerp(home+along*.09,maxf(swing,.25))
			soles[suffix]=goal
		goal.y+=.12*sin(PI*swing)+.23*lift
		var line=inv*goal-a
		var d=clampf(line.length(),absf(l-m)+.001,l+m-.004)
		var u=line.normalized()
		var knee=(inv.basis*(forward*.52+along*.85)).slide(u).normalized()
		var x=(l*l-m*m+d*d)/(2*d)
		var mid=a+u*x+knee*sqrt(maxf(0,l*l-x*x))
		var ankle=sk.get_bone_global_pose(foot)
		_swing(sk,thigh,b-a,mid-a,clasp)
		b=sk.get_bone_global_pose(calf).origin
		c=sk.get_bone_global_pose(foot).origin
		_swing(sk,calf,c-b,a+u*d-b,clasp)
		if hug:
			# Sole flat on the sand, toes to the bull and a little along its path. The heel lifts in the step.
			var toes:Vector3=(forward.normalized()+along*.45).normalized()
			var flat:=Basis(Vector3.UP,atan2(toes.x,toes.z))*Basis(Vector3.RIGHT,.55*sin(PI*swing)+.5*lift)*sk.get_bone_global_rest(foot).basis
			ankle.basis=ankle.basis.orthonormalized().slerp((frame.basis.orthonormalized().inverse()*flat).orthonormalized(),clasp)
		ankle.origin=sk.get_bone_global_pose(foot).origin
		sk.set_bone_global_pose(foot,ankle)

func support(sk:Skeleton3D,local:Transform3D):
	# Keep the animated ribcage and stride, but suspend the rider from
	# the shoulder line. Never lengthen the arm bones to force a contact.
	# Remove the one-sided twist inherited from Push. Turn from the
	# chest, keeping the neck and both clavicles in the same frame.
	if hug:
		# Hips low and out, trunk leaning in. The neck takes part of the lean back.
		var low:=sk.find_bone("pelvis")
		var base:=sk.get_bone_global_pose(low)
		base.basis=Basis(Vector3.RIGHT,.46*clasp)*base.basis
		sk.set_bone_global_pose(low,base)
	var across=sk.get_bone_global_pose(arms[0].a).origin-sk.get_bone_global_pose(arms[1].a).origin
	var wanted=local.basis*Vector3(-.15,0,-side)
	var twist=Quaternion(across.normalized(),wanted.normalized())
	var chest=sk.find_bone("spine_03")
	var ribs=sk.get_bone_global_pose(chest)
	var turn=minf(1.0,.78/maxf(.001,twist.get_angle()))
	ribs.basis=Basis(Quaternion.IDENTITY.slerp(twist,turn*clasp))*ribs.basis
	sk.set_bone_global_pose(chest,ribs)
	var shoulders=(sk.get_bone_global_pose(arms[0].a).origin+sk.get_bone_global_pose(arms[1].a).origin)*.5
	var anchor=local*(Vector3(-side*HUG_CHEST.x,HUG_CHEST.y,HUG_CHEST.z) if hug else Vector3(-side*.195,.055,.009))
	if hug:
		# The hump rises in the stride: the arms give, the hips stay low.
		var rise:float=(sk.global_transform*local.origin).y-1.50
		anchor+=local.basis.orthonormalized()*Vector3(-side*.04,-1,0)*clampf(rise*.8,0,.2)
		# Never past the reach of the arms.
		if power<=0:
			var to_world:=sk.global_transform.affine_inverse()
			for pass_i in 3:
				for arm in arms:
					var gap:Vector3=to_world*arm.t.global_position-arm.reach-(anchor+sk.get_bone_global_pose(arm.a).origin-shoulders)
					anchor+=gap-gap.limit_length(.556)
	# Let the shoulders yield slightly under load without unpinning a palm.
	anchor+=(shoulders-anchor).limit_length(.09)*.10
	if power>0:
		# Keep both sockets behind their targets when lifting the forward
		# hand to the horn. Share the extra reach through the ribs.
		var grip=arms[near_hand].t.global_position
		var horn=arms[1-near_hand].t.global_position
		var inv=sk.global_transform.affine_inverse()
		var middle=inv*((horn+grip)*.5)
		anchor=anchor.lerp(middle+local.basis*Vector3(-side*.183,-.082,0),power)
		for arm in arms:
			var socket=sk.get_bone_global_pose(arm.a).origin-shoulders
			var offset=inv*arm.t.global_position-arm.reach-(anchor+socket)
			anchor+=(offset-offset.limit_length(.468))*power
	var pelvis=sk.find_bone("pelvis")
	var pose=sk.get_bone_global_pose(pelvis)
	pose.origin+=(anchor-shoulders).limit_length(.56)*clasp
	var frame=sk.global_transform
	var hip=frame*pose.origin
	hip+=shift*clasp
	var out=Vector3(-along.z,0,along.x)*side
	hip+=out*clampf(.46-(hip-center).dot(out),0,.012)*clasp*(1-power)
	hip-=along*load_back*.28*clasp*(1-power)
	pose.origin=frame.affine_inverse()*hip
	sk.set_bone_global_pose(pelvis,pose)
	brace_legs(sk,hip)
	# Look down the line of travel with the cheek beside the hump.
	for part in ["neck_01","Head"]:
		var bone=sk.find_bone(part)
		var neck=sk.get_bone_global_pose(bone)
		neck.basis=neck.basis.rotated(Vector3.RIGHT,(-.44 if hug else -.078)*clasp).rotated(Vector3.UP,-side*.52*clasp)
		sk.set_bone_global_pose(bone,neck)

func cup_basis(arm:Dictionary,local:Transform3D,i:int,direction:float)->Basis:
	# In the rest pose the arm hangs: the fingers point down and the back of the hand faces outward.
	var sign_x=1.0 if i==0 else -1.0
	var over=i!=near_hand
	# Palm on the near slope of the hump, fingers up and over the crest, hands spread along the spine.
	var line=Vector3(-.50*side,.74,.42*direction) if over else Vector3(-.42*side,.80,.34*direction)
	var along_hand=(local.basis*line).normalized()
	var normal=(local.basis*Vector3(1.0*side,.42,0)).slide(along_hand).normalized()
	if hug:
		# Forearm across the back or the front of the hump, palm on it, fingers to the far side, thumb up.
		along_hand=(local.basis*Vector3(side,.30,direction*.22)).normalized()
		normal=(local.basis*Vector3(0,.22,-direction)).slide(along_hand).normalized()
	var align=Basis(normal*sign_x,-along_hand,(normal*sign_x).cross(-along_hand))
	return align*arm.wrist_rest

func cup(sk:Skeleton3D,arm:Dictionary,local:Transform3D,i:int,direction:float):
	if hug and power>0:PlayerDigits.pose(sk,arm.suffix,Vector3(38,46,30),26.0,clasp*power)   # close on the horn
	var w=clasp*(1.0-power)*arm.w
	if w<=.001:return
	var over=i!=near_hand
	var palm=sk.get_bone_global_pose(arm.c)
	var target=cup_basis(arm,local,i,direction)
	palm.basis=palm.basis.orthonormalized().slerp(target.orthonormalized(),w)
	sk.set_bone_global_pose(arm.c,palm)
	# The far hand reaches over the crown with open fingers. The near hand closes on the hump side.
	if hug:
		PlayerDigits.pose(sk,arm.suffix,Vector3(22,30,22).lerp(Vector3(38,46,30),power),lerpf(14.0,26.0,power),clasp*arm.w)
		return
	PlayerDigits.pose(sk,arm.suffix,Vector3(-26,-20,-8) if over else Vector3(-20,-12,-2),-8.0,w)

# Direction of the palm. The finger bones move with the grip, so read the rest offset from the hand.
func knuckle(sk:Skeleton3D,arm:Dictionary)->Vector3:
	return sk.get_bone_global_pose(arm.c)*sk.get_bone_rest(arm.finger).origin

func limit_wrist(sk:Skeleton3D,arm:Dictionary):
	# Distribute pronation along the forearm. The hand can hinge, but
	# the wrist itself cannot perform the entire palm rotation.
	var lower=sk.get_bone_global_pose(arm.b)
	var palm=sk.get_bone_global_pose(arm.c)
	var axis=(palm.origin-lower.origin).normalized()
	var fingers=(knuckle(sk,arm)-palm.origin).normalized()
	var excess=fingers.angle_to(axis)-deg_to_rad(47)
	if excess>0:
		palm.basis=palm.basis.rotated(fingers.cross(axis).normalized(),excess)
	var hand_frame=palm.basis*arm.wrist_rest.inverse()
	var shaft=(hand_frame*arm.lower_rest*sk.get_bone_rest(arm.c).origin).normalized()
	var aligned=Basis(Quaternion(shaft,axis))*hand_frame*arm.lower_rest
	lower.basis=lower.basis.orthonormalized().slerp(aligned.orthonormalized(),clasp)
	sk.set_bone_global_pose(arm.b,lower)
	sk.set_bone_global_pose(arm.c,palm)

# A sudden change of elbow plane during the catch must not snap the
# shoulders or wrists. Limit local rotations, independent of bull yaw.
func ease_joint(sk:Skeleton3D,id:int,dt:float):
	var q=sk.get_bone_pose_rotation(id)
	if previous.has(id):
		var old=previous[id]
		var angle=old.angle_to(q)
		var step=15.0*dt
		if angle>step:
			q=old.slerp(q,step/angle)
			sk.set_bone_pose_rotation(id,q)
	previous[id]=q

func look_at_hump(sk:Skeleton3D,point:Vector3):
	for part in [["spine_03",.3],["neck_01",.45],["Head",.6]]:
		var bone=sk.find_bone(part[0])
		var g=sk.get_bone_global_pose(bone)
		var face:Vector3=(g.basis.orthonormalized()*sk.get_bone_global_rest(bone).basis.orthonormalized().inverse())*Vector3.BACK
		var to:Vector3=(point-g.origin).normalized()
		var turn:=Quaternion(face.normalized(),to)
		var share:float=part[1]*((1.0-clasp) if part[0]=="spine_03" else 1.0)*minf(1.0,.8/maxf(.001,turn.get_angle()))*gaze_w
		g.basis=Basis(Quaternion.IDENTITY.slerp(turn,share))*g.basis
		sk.set_bone_global_pose(bone,g)

func _process_modification():
	var sk=get_skeleton()
	if sk==null or influence<=0.001:return
	var inv=sk.global_transform.affine_inverse()
	var local=inv*hump
	if clasp>.001:support(sk,local)
	else:
		previous.clear()
		soles.clear()
	var dt=clampf(get_process_delta_time(),.001,.05)
	if gaze_w>.001:look_at_hump(sk,inv*gaze)
	for i in arms.size():
		var arm=arms[i]
		if clasp>.001 and not previous.has(arm.a):
			for id in [arm.a,arm.b,arm.c]:
				previous[id]=sk.get_bone_pose_rotation(id)
		# SkeletonModifier3D applies the overall influence on commit.
		var infl=arm.w
		if infl<=0.001:
			# A free arm follows the clip, but no faster than a real arm.
			for id in [arm.a,arm.b,arm.c]:
				if clasp>.001 and previous.has(id):ease_joint(sk,id,dt)
				else:previous[id]=sk.get_bone_pose_rotation(id)
			continue
		var S=sk.get_bone_global_pose(arm.a).origin
		var E=sk.get_bone_global_pose(arm.b).origin
		var H=sk.get_bone_global_pose(arm.c).origin
		if arm.palm!=Vector3.ZERO and (clasp<=.001 or arm.reach==Vector3.ZERO):arm.reach=cup_basis(arm,local,i,1.0 if i==near_hand else -1.0)*arm.palm
		# Aim the palm, not the wrist. The offset comes from the last solved pose.
		var T=inv*arm.t.global_position-arm.reach*clasp
		var l1=S.distance_to(E)
		var l2=E.distance_to(H)
		var tangent=(inv.basis*along).normalized()
		var direction=1.0 if i==near_hand else -1.0
		var pole=(local.basis*Vector3(-side*.34,.31,-direction)).normalized()
		if hug:pole=(local.basis*Vector3(-side*.35,-.45,-direction*.8)).normalized()
		var outside=-(inv.basis*forward).normalized()
		if i!=near_hand:pole=pole.lerp(outside+Vector3.UP*.38+tangent*.25,power)
		else:pole=pole.lerp(outside-tangent*.85+Vector3.UP*.33,power)
		if prepare>0:
			# Shoulder-relative targets remain in front even through a reversal.
			var front=(inv.basis*forward).normalized()
			var up=(inv.basis*Vector3.UP).normalized()
			var out=up.cross(front).normalized()
			if S.dot(out)<0:out=-out
			var reach=front*.94-up*.14+out*.09 if i==lead else front*.42-up*.10+out*.28
			T=T.lerp(S+reach*(l1+l2),prepare)
			# Clear the near shoulder on the way in, then settle the grip.
			T+=(up*.115+out*.075)*sin(PI*prepare)
			pole=pole.lerp((-up+out*(.42 if i==lead else 1.05)).normalized(),prepare)
		var to=T-S
		# Bound elbow flexion on both the reach and the return.
		var sum_sq=l1*l1+l2*l2
		var d=clampf(to.length(),sqrt(sum_sq+2*l1*l2*cos(deg_to_rad(142))),sqrt(sum_sq+2*l1*l2*cos(deg_to_rad(21))))
		var u=to.normalized()
		var a=(l1*l1-l2*l2+d*d)/(2.0*d)
		var h=sqrt(maxf(l1*l1-a*a,0.0))
		var p=pole.slide(u)
		if p.length()<.04:p=(-tangent*direction+Vector3.UP*.2).slide(u)
		p=p.normalized()
		var E2=S+u*a+p*h
		var T2=S+u*d
		_swing(sk,arm.a,E-S,E2-S,infl)
		# After the upper arm moves, elbow and hand follow. Re-read and swing the forearm.
		var E3=sk.get_bone_global_pose(arm.b).origin
		var H3=sk.get_bone_global_pose(arm.c).origin
		_swing(sk,arm.b,H3-E3,T2-E3,infl)
		if arm.finger>=0:
			var wrist=sk.get_bone_global_pose(arm.c).origin
			var palm_end=knuckle(sk,arm)
			var ahead=(inv.basis*forward).normalized()
			var vertical=(inv.basis*Vector3.UP).normalized()
			# Palm out in the guard. Lay the fingers over the hump at contact.
			var guard=vertical*.84+ahead*.54 if i==lead else vertical*.54+ahead*.84
			var wrap=tangent*direction+ahead*.3-vertical*.3
			if i!=near_hand:wrap=wrap.lerp(ahead-vertical*.48,power)
			else:wrap=wrap.lerp(ahead+tangent*.18-vertical*.16,power)
			_swing(sk,arm.c,palm_end-wrist,wrap.lerp(guard,prepare),infl)
			cup(sk,arm,local,i,direction)
			if clasp>.001:limit_wrist(sk,arm)
			if prepare>0 and i==lead:
				PlayerDigits.pose(sk,arm.suffix,Vector3(-18,-14,-6),-6.0,prepare)
		if clasp>.001:
			for id in [arm.a,arm.b,arm.c]:ease_joint(sk,id,dt)
			if arm.palm!=Vector3.ZERO:
				var solved=sk.get_bone_global_pose(arm.c)
				arm.reach=arm.reach.lerp(solved*arm.palm-solved.origin,.5)
		elif influence>.95:
			for id in [arm.a,arm.b,arm.c]:previous[id]=sk.get_bone_pose_rotation(id)

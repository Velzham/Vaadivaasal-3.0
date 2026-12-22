class_name BullEmphasis
extends SkeletonModifier3D

# Blend bounded local offsets over the sampled pose, including on clip exit.
var gains={}
var tracks={}
var current={}
var source:Animation
var sway=0.0
var head_down=0.0     # rad: the head drops before a buck, a rear or a scoop
var head_turn=0.0     # rad toward a rising heading: the head leads a spin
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
	breath_phase=fmod(breath_phase+get_process_delta_time()*(3.1+5.2*fatigue),TAU)
	var heave=sin(breath_phase)*fatigue
	offset(sk,"spine2",Vector3.RIGHT,.019*heave)
	offset(sk,"neck1",Vector3.RIGHT,-.033*heave)
	offset(sk,"spine2",Vector3.UP,-lag*.32)
	offset(sk,"neck1",Vector3.RIGHT,-load_shift*.65)
	offset(sk,"head",Vector3.RIGHT,-load_shift*.35)
	offset(sk,"ear_L",Vector3.FORWARD,load_shift+lag*.65)
	offset(sk,"ear_R",Vector3.FORWARD,-load_shift+lag*.65)
	flow_tail(sk,minf(get_process_delta_time(),.06))
	# Rotate around skeleton up, independent of each bone's local rest axes.
	for part in ["spine2","neck1","head"]:
		var id=bones.get(part,-1)
		if id<0:continue
		var pose=sk.get_bone_global_pose(id)
		pose.basis=pose.basis.rotated(Vector3.UP,-turn*(.26 if part=="spine2" else .55)-(0.0 if part=="spine2" else look*.5))
		sk.set_bone_global_pose(id,pose)
	if absf(head_down)>.001 or absf(head_turn)>.001:
		for share in [["neck1",.5],["neck2",.25],["head",.35]]:
			var id=sk.find_bone(share[0])
			if id<0:continue
			var pose=sk.get_bone_global_pose(id)
			pose.basis=Basis(Vector3.UP,-head_turn*share[1])*Basis(Vector3.RIGHT,head_down*share[1])*pose.basis
			sk.set_bone_global_pose(id,pose)
	update_legs(sk)

# A travelling bend, with a quieter dock and a loose switch. Set each
# segment direction independently so the tip can curl back against the base.
var speed=0.0
var tail_time=0.0
var tail_ids=[]
var tail_pace=0.0
var tail_turn=0.0

func flow_tail(sk:Skeleton3D,dt:float):
	if tail_ids.is_empty():
		for i in 6:tail_ids.append(sk.find_bone("tail"+str(i+1)))
	tail_pace=lerpf(tail_pace,clampf(speed/7.4,0,1),1.0-exp(-9*dt))
	tail_turn=lerpf(tail_turn,turn,1.0-exp(-11*dt))
	tail_time+=dt*(4.9+tail_pace*4.3)
	for j in 6:
		var f=j*.2
		var wave=tail_time-3.8*f
		var flick=pow(maxf(0,sin(wave*.37)),5)*sin(wave*1.9)
		var sweep=(.22+.48*f)*sin(wave)+.42*flick+tail_turn*(1.2+f)
		var lift=.36+.82*tail_pace-.32*f+(.09+.31*f)*sin(wave+1.1)+.22*absf(flick)
		var tangent=Vector3(sin(sweep),-cos(lift)*cos(sweep),-sin(lift)*cos(sweep))
		var pose=sk.get_bone_global_pose(tail_ids[j])
		var axis=sk.get_bone_rest(tail_ids[j+1]).origin.normalized() if j<5 else Vector3.UP
		var direction=(pose.basis*axis).normalized()
		pose.basis=Basis(Quaternion(direction,tangent))*pose.basis
		sk.set_bone_global_pose(tail_ids[j],pose)

# Stride03 has a three-link leg. The imported IK bake leaves the cannon
# vertical through much of the swing. Solve to the authored pastern instead.
var legs=[]
func build_legs(sk:Skeleton3D):
	for prefix in ["fN","fF","hN","hF"]:
		var ids=[]
		var front=prefix.begins_with("f")
		for part in (["hum","rad","can","pas","hoof"] if front else ["fem","tib","mt","pas","hoof"]):
			ids.append(sk.find_bone(prefix+"_"+part))
		legs.append(ids)

func orient(sk:Skeleton3D,id:int,pose:Transform3D,src:Vector3,dst:Vector3):
	pose.basis=Basis(Quaternion(src.normalized(),dst.normalized()))*pose.basis
	sk.set_bone_global_pose(id,pose)

func solve(sk:Skeleton3D,ids:Array,front:bool,hoof:Vector3):
	var a=sk.get_bone_global_pose(ids[0])
	var b=sk.get_bone_global_pose(ids[1])
	var c=sk.get_bone_global_pose(ids[2])
	var end=sk.get_bone_global_pose(ids[3])
	var ab=b.origin-a.origin
	var bc=c.origin-b.origin
	var cd=end.origin-c.origin
	var l=sk.get_bone_rest(ids[1]).origin.length()
	var m=sk.get_bone_rest(ids[2]).origin.length()
	var n=sk.get_bone_rest(ids[3]).origin.length()
	sk.set_bone_pose_position(ids[4],sk.get_bone_rest(ids[4]).origin)
	var delta=hoof-sk.get_bone_global_pose(ids[4]).origin+end.origin-a.origin
	var axis=delta.normalized()
	var d=clampf(delta.length(),.25,l+m+n-.001)
	var pole=Vector3.BACK.slide(axis).normalized()
	if not front:pole=-pole
	# Reserve extension for the elbow. The carpus folds forward, hock back.
	var max_flex=acos(clampf((d*d+n*n-pow(l+m-.001,2))/(2*d*n),-1,1))
	var lower:Vector3
	var elbow:Vector3
	var knee:Vector3
	var swing=smoothstep(.095,.205,hoof.y)
	if front:
		# Treat radius and cannon as one support in stance. Only fold the
		# carpus on lift, solving the elbow behind the shoulder-hoof line.
		var bend=lerpf(.10,1.04,swing)
		var reach=sqrt(m*m+n*n+2*m*n*cos(bend))
		reach=maxf(reach,d-l+.001)
		var along=(l*l-reach*reach+d*d)/(2*d)
		elbow=axis*along-pole*sqrt(maxf(0,l*l-along*along))
		var distal=axis*d-elbow
		var split=(m*m-n*n+distal.length_squared())/(2*distal.length())
		knee=elbow+distal.normalized()*split+pole.slide(distal.normalized()).normalized()*sqrt(maxf(0,m*m-split*split))
		lower=axis*d-knee
		var hoof_pose=sk.get_bone_global_pose(ids[4])
		hoof_pose.basis=Basis.IDENTITY.slerp(Basis(Quaternion(cd.normalized(),lower.normalized())),swing*.82)*hoof_pose.basis
		sk.set_bone_global_pose(ids[4],hoof_pose)
	else:
		var flex=max_flex*.42
		lower=n*(axis*cos(flex)-pole*sin(flex))
		knee=axis*d-lower
		var u=knee.normalized()
		var along=(l*l-m*m+knee.length_squared())/(2*knee.length())
		elbow=u*along-pole.slide(u).normalized()*sqrt(maxf(0,l*l-along*along))
	orient(sk,ids[0],a,ab,elbow)
	b.origin=a.origin+elbow
	orient(sk,ids[1],b,bc,knee-elbow)
	c.origin=a.origin+knee
	orient(sk,ids[2],c,cd,lower)
	end.origin=a.origin+axis*d
	sk.set_bone_global_pose(ids[3],end)

var fatigue=0.0
var breath_phase=0.0
var compression=0.0
var look=0.0
var turn=0.0
var pivot_rate=0.0
var phase=0.0
var plant_weight=0.0
var anchors=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
var goals=anchors.duplicate()
var swinging=[false,false,false,false]

# Rig limit. A hock folds one way only, but some authored clips push it past straight. Mirror the bend: the
# leg keeps its length. Then swing the leg from the hip so the hoof stays where the clip put it.
func limit_hock(sk:Skeleton3D,ids:Array,hoof:Vector3):
	var u=sk.get_bone_global_pose(ids[2]).origin-sk.get_bone_global_pose(ids[1]).origin
	var cannon=sk.get_bone_global_pose(ids[2])
	var v=sk.get_bone_global_pose(ids[3]).origin-cannon.origin
	var over=atan2(u.y*v.z-u.z*v.y,u.y*v.y+u.z*v.z)
	if over<=0.0:return
	cannon.basis=Basis(Vector3.RIGHT,-2.0*over)*cannon.basis
	sk.set_bone_global_pose(ids[2],cannon)
	var hip=sk.get_bone_global_pose(ids[0])
	# Set the stifle so the hip to hoof distance matches the target again.
	var knee=sk.get_bone_global_pose(ids[1])
	var up=hip.origin-knee.origin
	var low=sk.get_bone_global_pose(ids[4]).origin-knee.origin
	var want=acos(clampf((up.length_squared()+low.length_squared()-hip.origin.distance_squared_to(hoof))/(2.0*up.length()*low.length()),-1,1))
	knee.basis=Basis(Vector3.RIGHT,up.angle_to(low)-want)*knee.basis
	sk.set_bone_global_pose(ids[1],knee)
	orient(sk,ids[0],hip,sk.get_bone_global_pose(ids[4]).origin-hip.origin,hoof-hip.origin)

func update_legs(sk:Skeleton3D):
	if legs.is_empty():build_legs(sk)
	var dt=minf(get_process_delta_time(),.05)
	var stepping=absf(pivot_rate)>.55
	var start=plant_weight==0.0
	plant_weight=move_toward(plant_weight,1.0 if stepping else 0.0,dt*9)
	var rate=clampf(absf(pivot_rate)*1.02,2.1,4.6)
	# One shared diagonal cycle per ~1.2 radians of root rotation.
	if start and stepping:phase=0.0
	if stepping:phase=fmod(phase+dt*rate,1.0)
	if plant_weight>0 or compression>0:
		var com=sk.find_bone("com")
		var pose=sk.get_bone_global_pose(com)
		pose.origin.y-=.09*plant_weight+.068*compression
		sk.set_bone_global_pose(com,pose)
	var frame=sk.global_transform
	var inv=frame.affine_inverse()
	lock_w=move_toward(lock_w,lock if plant_weight<=0.0 and compression<=0.0 else 0.0,dt*12.0)
	for j in 4:
		var ids=legs[j]
		var target=sk.get_bone_global_pose(ids[4]).origin
		var shift=stance_lock(j,target,frame,inv,dt)
		var full=j<2 or plant_weight>0 or compression>0
		if not full:
			# Hind legs keep their authored joint angles. Swing the whole leg from the hip onto the planted hoof.
			if shift.length_squared()>.0000001:
				var hip=sk.get_bone_global_pose(ids[0])
				orient(sk,ids[0],hip,target-hip.origin,target+shift-hip.origin)
			limit_hock(sk,ids,target+shift)
			continue
		target+=shift
		if plant_weight>0:
			# Diagonal support pairs alternate. Keep the stance target in
			# world space until lift, then land ahead of the rotating trunk.
			var t=fmod(phase+(.5 if j==1 or j==2 else 0.0),1.0)
			if start:
				anchors[j]=frame*target
				swinging[j]=false
			# Freeze the predicted touchdown at lift. Never recompute it on
			# contact, even when steering changes during swing.
			var point:Vector3=anchors[j]
			if t<.5:
				if not swinging[j]:
					var home=Vector3(.13 if j%2==0 else -.13,.085,.37 if j<2 else -.46)
					var ahead=(.79-t)/rate
					var landing=home.rotated(Vector3.UP,-pivot_rate*ahead)
					goals[j]=frame*landing+frame.basis.z.normalized()*speed*ahead
					goals[j].y=.126
					swinging[j]=true
				var u=t*2.0
				point=point.lerp(goals[j],smoothstep(0,1,u))
				point.y+=.135*sin(PI*u)
			elif swinging[j]:
				anchors[j]=goals[j]
				point=anchors[j]
				swinging[j]=false
			var planted=inv*point
			target=target.lerp(planted,smoothstep(0,1,plant_weight))
		target.y+=.068*compression
		solve(sk,ids,j<2,target)

# Stance foot lock. A hoof is in stance when its authored motion nearly cancels the body's travel, so it is
# almost still over the sand. Hold that hoof at its world position so the body rolls over a planted foot.
# Release on lift, on forward swing, or when the leg would overstretch. Uses the authored clips and the
# existing rig only.
var lock=1.0                 # set by the arena: 0 while the bull is lifted, thrown about or held
var lock_w=0.0
var lock_reach=.42           # m a planted fore hoof may trail or lead its authored place before it lets go
var lock_reach_hind=.32      # hind legs swing from the hip without changing length, so they reach less
var lock_lift=.045           # m of rise above the plant height that ends the stance
var lock_max_h=.17           # m above the bull's ground origin: never plant a raised hoof
var lock_stand=2.5           # m/s extra hoof speed tolerated before a standing hoof lets go
var lock_ease=.10            # s to return to the authored path after release
var planted=[false,false,false,false]
var plant_at=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
var plant_h=[0.0,0.0,0.0,0.0]
var carry=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]   # skeleton-space offset still applied
var auth_prev=[Vector3.INF,Vector3.INF,Vector3.INF,Vector3.INF]
var auth_v=[9.0,9.0,9.0,9.0]
var origin_prev=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
var locked_s=0.0             # diagnostics
var breaks=0

func stance_lock(j:int,auth:Vector3,frame:Transform3D,inv:Transform3D,dt:float)->Vector3:
	var world=frame*auth
	var h=world.y-frame.origin.y
	# Ground speed of the authored hoof from the stride and the body's travel only. Turning, lean and nod are
	# left out: a planted hoof must stay planted while the body rotates over it.
	if auth_prev[j]!=Vector3.INF and dt>0.0:
		var d=frame.basis*(auth-auth_prev[j])+frame.origin-origin_prev[j]
		auth_v[j]=lerpf(auth_v[j],Vector2(d.x,d.z).length()/dt,1.0-exp(-dt/.025))
	auth_prev[j]=auth
	origin_prev[j]=frame.origin
	var reach=lock_reach if j<2 else lock_reach_hind
	var ease=reach/lock_ease/frame.basis.get_scale().x
	if lock_w<=0.0:
		planted[j]=false
		carry[j]=carry[j].move_toward(Vector3.ZERO,dt*ease)
		return carry[j]
	# A standing bull never drags a low hoof: a change of stance holds the hoof until it lifts.
	var stand=lock_stand*(1.0-clampf(speed/.5,0,1))
	if planted[j]:
		var off=plant_at[j]-world
		off.y=0.0
		if h>plant_h[j]+lock_lift or auth_v[j]>.5+.8*speed+stand or off.length()>reach:
			planted[j]=false
			breaks+=1 if off.length()>reach else 0
		else:
			locked_s+=dt
			carry[j]=(inv.basis*off)*lock_w
			return carry[j]
	elif h<lock_max_h and auth_v[j]<.25+.45*speed+stand:
		planted[j]=true
		plant_h[j]=h
		# Plant where the hoof is drawn now, so touchdown does not jump.
		plant_at[j]=frame*(auth+carry[j])
		return carry[j]
	carry[j]=carry[j].move_toward(Vector3.ZERO,dt*ease)
	return carry[j]

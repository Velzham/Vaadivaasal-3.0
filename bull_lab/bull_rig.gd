class_name BullRig
extends SkeletonModifier3D
## Procedural puppetry for the Stride03 Kangayam rig (62 bones). M1 Bull Engine.
##
## The body is moved by its owner (BullMotor). This modifier derives everything else from that travel:
##  1. One phase clock. Each hoof has a phase offset. Walk, trot and gallop are offset sets that blend.
##  2. A planted hoof is held at a fixed world point until its phase lifts it. Stance cannot skate.
##  3. Each swing lands where the girdle will be at mid-stance (body pose predicted from velocity and turn).
##  4. Trunk height, pitch and roll follow the loads on the planted hooves through a spring.
##  5. Analytic IK: hind leg is a pantograph (femur and cannon move together), fore leg folds at the carpus.
##  6. Independent layers on top: gaze and head gestures, ears, tail, dewlap, breathing, paw.
## Every number is in BullParams. Skeleton space: +Z forward, +Y up, +X is the bull's left (N side).

signal footfall(leg:int, world:Vector3, speed:float)
signal scrape(world:Vector3)
signal snorted(world:Vector3)

const FORE=["fN","fF"]
const SIDE=[1.0,-1.0,1.0,-1.0]          # +1 left (near, +X)
const LEG_NAMES=["LF","RF","LH","RH"]
const ZF=Vector3(0,0,1)                  # skeleton forward
# Phase offsets [LF, RF, LH, RH]. Reference C16515/C13578 gallop: hind, hind, fore, fore, short suspension.
const OFF_WALK=[0.75,0.25,0.0,0.5]      # lateral sequence LH LF RH RF
const OFF_TROT=[0.5,0.0,0.0,0.5]        # diagonal pairs
const OFF_GALLOP=[0.267,0.467,0.0,0.133] # C16515 catalogue contacts (frames 16,18,20,23 of a 15-frame stride)

var P:BullParams
var ground:Callable=func(_x:float,_z:float)->float:return 0.0

# Inputs. The owner writes these every frame before the skeleton updates.
var velocity:=Vector3.ZERO     # world m/s
var yaw_rate:=0.0              # rad/s, + turns left
var accel:=Vector3.ZERO        # world m/s2
var gaze_target:=Vector3.INF   # world point
var preparing_kick:=false
var windup:=false
var _coil:=0.0
var _transfer:=Vector2.ZERO # longitudinal offset and velocity
var _impact_v:=0.0
var attention:=0.0             # 0 free glances, 1 fixed on gaze_target
var arousal:=0.0               # 0 calm, 1 alert
var threat:=0.0                # 0..1 head-low threat posture
var fatigue:=0.0               # 0..1 breathing and head carriage
var hold:=1.0                  # 0 releases every planted hoof (lifted, thrown, held)

# Set by the duel only. Zero and null everywhere else, the hold included.
var body:BullBody              # shapes the trunk before the legs are solved, see bull_body.gd
var hip_yaw:=0.0               # rad, + left: the hips and their hooves stand turned against the shoulders

# Read-only state for the Lab, tests and debugging.
var gait:=0.0                  # 0 walk, 1 trot, 2 gallop, continuous
var gait_name:="stand"
var phase:=0.0
var stepping:=false
var planted:=[true,true,true,true]
var foot:=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]   # world contact point (sole)
var hoof_world:=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO] # solved hoof position after IK
var stats:={}
var snapshot:=false          # copy the final local pose each update (baking). Godot restores poses after modifiers.
var snap_rot:=[]
var snap_pos:=[]

var _ready_rig:=false
var _s:=1.0                    # skeleton scale
var _id:={}
var _rest:={}                  # bone -> rest global transform
var _legs:=[]                  # per leg: dictionary of geometry
var _mesh:MeshInstance3D
var _shape:={}
var _rng:=RandomNumberGenerator.new()
var _curves:={}               # gait -> measured curves (data/gait_curves)
var _body_len:=1.6
var _t:=0.0

# Locomotion state per leg
var _off:=OFF_WALK.duplicate()
var _swing_from:=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
var _swing_to:=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
var _s_prog:=[0.0,0.0,0.0,0.0]
var _s_dur:=[0.5,0.5,0.5,0.5]
var _s_lift:=[0.1,0.1,0.1,0.1]
var _s_rush:=[true,true,true,true]
var _armed:=[true,true,true,true]
var _jitter:=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
var _settle_cool:=0.0
var _restep_t:=6.0
var _initialised:=false

# Body springs
var _h:=[0.0,0.0]              # girdle height offsets, world m (fore, hind)
var _hv:=[0.0,0.0]
var _roll:=0.0
var _rollv:=0.0
var _lat:=0.0
var _latv:=0.0
var _bend:=0.0
var _brace:=0.0
var _pitch:=0.0
var _bob:=[0.0,0.0]
var _hold_h:=[0.0,0.0]
var _sway_seed:=Vector3.ZERO

# Head
var _gz_goal:=Vector2.ZERO     # yaw, pitch the head is moving to
var _gz:=Vector2.ZERO
var _gzv:=Vector2.ZERO
var _gz_hold:=0.0
var _glance:=Vector2.ZERO
var _glance_t:=2.0
var _gestures:={}              # name -> elapsed seconds
var _paw_leg:=-1
var _paw_n:=3
var _paw_base:=Vector3.ZERO
var _paw_cycle:=-1
var _scrape_cycle:=-1

# Ears, tail, dewlap, breath
var _ear_flick:=[9.0,9.0]
var _ear_next:=[1.5,2.6]
var _ear:=[Vector2.ZERO,Vector2.ZERO]
var _tail_ids:=[]
var _tdir:=[]
var _tvel:=[]
var _tail_t:=0.0
var _flick_t:=9.0
var _flick_next:=4.0
var _flick_side:=1.0
var _flank:=0.0
var _flank_v:=0.0
var _sink:=0.0
var _overreach:=[false,false,false,false]
var _was_down:=[true,true,true,true]
const MAX_SINK:=0.06              # m the trunk may lower to keep a planted hoof in reach
var _pitch_history:Array[Vector2]=[]
var _travel:=0.0
var _drive_w:=0.0
var _impact:=0.0
var _hump:=0.0
var _humpv:=0.0
var _breath:=0.0
var _breath_rate:=0.3
var _prev_vel:=Vector3.ZERO

func _init():
	_rng.seed=7

func set_seed(seed:int):
	_rng.seed=seed

# Blender actions are optional in Bull Lab. Rest-space deltas keep the
# animation independent of the bone roll chosen by the glTF importer.
var _acting:Dictionary={}
var _take:=""
var _frame:=0.0
var _anchors:Dictionary={} # released leg -> original world contact
var _fold:=[0.0,0.0,0.0,0.0]
var _entry:Dictionary={}
var _entry_air:=0.0

func _load_acting():
	var path=OS.get_environment("LAB_ACTING")
	if path=="":path="res://bull_lab/review/stride.json"
	if not FileAccess.file_exists(path):return
	var data=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or data.get("fps")!=30 or not data.has("clips"):return
	for b in data.bones:
		if not _id.has(b):return
	for clip in data.clips.values():
		if clip.has("pair"):
			if int(clip.leg) not in [0,2] or clip.pair.size()!=clip.frames.size():return
			for sample in clip.pair:
				if sample.size()!=4:return
		if clip.has("expression") and clip.expression.size()!=clip.frames.size():return
		for row in clip.frames:
			if row.size()!=data.bones.size()*4+9:return
	_acting=data
	_add_flare()

# Local copy of the Stride03 muzzle shape. Preserve the imported mesh and
# skin, including all original shape channels, materials and surface flags.
func _add_flare():
	if not _mesh or _shape.has("Nostril flare"):return
	var src=_mesh.mesh as ArrayMesh
	if not src:return
	var dst=ArrayMesh.new()
	dst.blend_shape_mode=src.blend_shape_mode
	for i in src.get_blend_shape_count():dst.add_blend_shape(src.get_blend_shape_name(i))
	dst.add_blend_shape("Nostril flare")
	dst.add_blend_shape("Muzzle tension")
	for i in src.get_surface_count():
		var arrays=src.surface_get_arrays(i)
		var shapes=src.surface_get_blend_shape_arrays(i)
		var flare=shapes[0].duplicate(true)
		var relative=src.blend_shape_mode==Mesh.BLEND_SHAPE_MODE_RELATIVE
		for k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT]:
			if arrays[k]==null:continue
			flare[k]=arrays[k].duplicate()
			if relative:flare[k].fill(0.0 if k==Mesh.ARRAY_TANGENT else Vector3.ZERO)
		var tension=flare.duplicate(true)
		var mouth:PackedVector3Array=tension[Mesh.ARRAY_VERTEX]
		var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var delta:PackedVector3Array=flare[Mesh.ARRAY_VERTEX]
		for j in points.size():
			var point=points[j]
			if point.z>0.56:
				var lip=(point-Vector3(0.014,0.799,0.896))/Vector3(0.082,0.035,0.066)
				var brow=(Vector3(absf(point.x),point.y,point.z)-Vector3(0.094,1.018,0.76))/Vector3(0.038,0.032,0.057)
				mouth[j]+=Vector3(0,-0.016,-0.014)*exp(-lip.length_squared())
				mouth[j]+=Vector3(signf(point.x)*0.006,-0.009,0)*exp(-brow.length_squared())
			var p=point-Vector3(0.014,0.865,0.929)
			if p.z< -0.14:continue
			var d=Vector3((absf(p.x)-0.051)/0.035,p.y/0.031,p.z/0.042)
			delta[j]+=Vector3(signf(p.x)*0.014,0.009,0.006)*exp(-d.length_squared())
		flare[Mesh.ARRAY_VERTEX]=delta
		shapes.append(flare)
		tension[Mesh.ARRAY_VERTEX]=mouth
		shapes.append(tension)
		dst.add_surface_from_arrays(src.surface_get_primitive_type(i),arrays,shapes,{},src.surface_get_format(i))
		dst.surface_set_material(i,src.surface_get_material(i))
	_mesh.mesh=dst
	_shape["Nostril flare"]=src.get_blend_shape_count()
	_shape["Muzzle tension"]=src.get_blend_shape_count()+1

func _play_take(sk:Skeleton3D,X:Transform3D,dt:float):
	var clip=_acting.clips[_take]
	var last=clip.frames.size()-1
	var before=_frame
	_frame=last*_arena_phase if _arena_action!="" else minf(last,_frame+dt*_acting.fps)
	var a=clip.frames[int(_frame)]
	var b=clip.frames[mini(int(_frame)+1,last)]
	var t=_frame-int(_frame)
	var w=smoothstep(0,4,_frame)*smoothstep(0,6,last-_frame)
	var i=0
	for bone in _acting.bones:
		var id=_id[bone]
		var rest:Transform3D=_rest[bone]
		var rotation=Quaternion(a[i],a[i+1],a[i+2],a[i+3]).slerp(Quaternion(b[i],b[i+1],b[i+2],b[i+3]),t)
		var q=rest.basis.get_rotation_quaternion()
		var pose=sk.get_bone_rest(id)
		pose.basis*=Basis(q.inverse()*rotation*q)
		if bone=="com":
			# Blender exports translation in skeleton axes. Pose positions
			# are relative to the rotated root, unlike world hoof anchors.
			var travel=Vector3(a[-9],a[-8],a[-7]).lerp(Vector3(b[-9],b[-8],b[-7]),t)
			var parent_basis=rest.basis*sk.get_bone_rest(id).basis.inverse()
			pose.origin+=parent_basis.inverse()*travel
		sk.set_bone_pose(id,_entry.get(bone,sk.get_bone_rest(id)).interpolate_with(pose,w))
		i+=4
	var j=int(clip.leg)
	if _take=="paw" and j>=0:
		# Support the raised hoof on the opposite foreleg throughout the scrape.
		var com=sk.get_bone_global_pose(_id["com"])
		com.origin+=Vector3(-SIDE[j]*0.024,-0.012,-0.018)*w/_s
		sk.set_bone_global_pose(_id["com"],com)
	if j>=0:
		_take_foot(X,j,a,b,-6,t)
		if clip.has("pair"):
			var pair=clip.pair
			_take_foot(X,j+1,pair[int(_frame)],pair[mini(int(_frame)+1,last)],0,t)
	for channel in ["Flank expansion","Nostril flare"]:
		var idx=-2 if channel=="Flank expansion" else -1
		if _shape.has(channel):
			var value=lerpf(a[idx],b[idx],t)
			if idx==-2:value=lerpf(_entry_air,value,w)
			_mesh.set_blend_shape_value(_shape[channel],value)
	if clip.has("expression") and _shape.has("Muzzle tension"):
		var face=clip.expression
		_mesh.set_blend_shape_value(_shape["Muzzle tension"],lerpf(face[int(_frame)],face[mini(int(_frame)+1,last)],t))
	_support_height(sk,X,dt)
	for leg in 4:_solve_leg(sk,X,leg)
	for event in clip.events:
		if before<event[0] and event[0]<=_frame:
			match event[1]:
				"scrape":scrape.emit(foot[j])
				"land":footfall.emit(j,foot[j],5.0)
				"land_pair":footfall.emit(j+1,foot[j+1],5.0)
				"snort":
					var muzzle=_rest["head"].affine_inverse()*Vector3(0.014,0.865,0.947)
					snorted.emit(X*(sk.get_bone_global_pose(_id["head"])*muzzle))
	if _frame>=last:
		_take=""
		_anchors.clear()

# Both sides use their own touchdown, fold, and terrain height. The primary
# foot uses the final channels of the pose, its partner has a separate track.
func _take_foot(X:Transform3D,j:int,a:Array,b:Array,i:int,t:float):
	var start=Vector3(a[i],a[i+1],a[i+2])
	var offset=start.lerp(Vector3(b[i],b[i+1],b[i+2]),t)
	_fold[j]=lerpf(a[i+3],b[i+3],t)
	var at:Vector3=_anchors[j]+X.basis.orthonormalized()*offset
	at.y=ground.call(at.x,at.z)+offset.y
	foot[j]=at
	planted[j]=offset.length_squared()<0.000001

## Foot actions start from a stable stance. The standing legs retain their anchors.
func gesture(name:String):
	if _take!="":return
	if _acting.get("clips",{}).has(name):
		if not _gestures.is_empty():return
		var leg=int(_acting.clips[name].leg)
		if leg>=0 and (stepping or false in planted):return
		_take=name
		if _shape.has("Flank expansion"):_entry_air=_mesh.get_blend_shape_value(_shape["Flank expansion"])
		_frame=0.0
		if leg>=0:
			_anchors[leg]=foot[leg]
			if _acting.clips[name].has("pair"):_anchors[leg+1]=foot[leg+1]
		return
	if name in ["kick","kick_right","buck","rear"]:return
	if name=="paw":
		if stepping or _paw_leg>=0:return
		_paw_leg=0 if _rng.randf()<0.5 else 1
		_paw_n=2+_rng.randi()%2
		_paw_cycle=-1
		_scrape_cycle=-1
	_gestures[name]=0.0

func gesture_active(name:String)->bool:
	return _take==name or _gestures.has(name)

func busy()->bool:
	return _take!="" or not _gestures.is_empty()

# ---------------------------------------------------------------- setup

var _eyes:Array[ShaderMaterial]=[]
var _blink_time:=2.6
var _eye_aim:=Vector2.ZERO

func _prepare_eyes(sk:Skeleton3D):
	for name in ["Eye_L","Eye_R"]:
		var eye=sk.get_node_or_null(name) as MeshInstance3D
		if not eye or not eye.mesh:continue
		var surface=ArrayMesh.new()
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://bull_lab/bull_eye.gdshader")
		# Project once in bind space, retaining the original skin and indices.
		var centre=eye.mesh.get_aabb().get_center()
		for i in eye.mesh.get_surface_count():
			var arrays=eye.mesh.surface_get_arrays(i)
			var uv=PackedVector2Array()
			for point in arrays[Mesh.ARRAY_VERTEX]:
				uv.append(Vector2(0.5+(point.z-centre.z)/0.080,0.5+(point.y-centre.y)/0.048))
			arrays[Mesh.ARRAY_TEX_UV]=uv
			surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		eye.mesh=surface
		eye.material_override=mat
		_eyes.append(mat)

# Keep blinking through clip ownership changes, including a mounted hold.
func _process(dt:float):
	if _eyes.is_empty():return
	_blink_time-=dt
	if _blink_time< -0.19:_blink_time=3.6+sin(_t*1.73)*1.1
	var blink=smoothstep(0.0,0.065,-_blink_time)*(1.0-smoothstep(0.075,0.19,-_blink_time))
	var aim=(_gz_goal-_gz)*0.19+_gz*0.055 if active else Vector2.ZERO
	_eye_aim=_eye_aim.lerp(aim.limit_length(0.085),1.0-exp(-22.0*dt))
	for i in _eyes.size():
		_eyes[i].set_shader_parameter("blink",blink)
		_eyes[i].set_shader_parameter("gaze",Vector2(_eye_aim.x*(-1.0 if i==0 else 1.0),_eye_aim.y))

func _setup(sk:Skeleton3D):
	_prepare_eyes(sk)
	_s=sk.global_transform.basis.get_scale().x
	for i in sk.get_bone_count():
		_id[sk.get_bone_name(i)]=i
		_rest[sk.get_bone_name(i)]=sk.get_bone_global_rest(i)
	for j in 4:
		var front=j<2
		var pre=["fN","fF","hN","hF"][j]
		var g={"front":front,"pre":pre}
		var names=(["scap","hum","rad","can","pas","hoof"] if front else ["fem","tib","mt","pas","hoof"])
		var ids=[]
		for n in names:ids.append(_id[pre+"_"+n])
		g.ids=ids
		var o=[]
		for n in names:o.append(_rest[pre+"_"+n].origin)
		var k=1 if front else 0     # index of the first IK joint (shoulder or hip)
		var top:Vector3=o[k]
		var fet:Vector3=o[k+3]
		var d=(fet-top).normalized()
		var f=ZF.slide(d).normalized()
		var a=[_ang(o[k+1]-o[k],d,f),_ang(o[k+2]-o[k+1],d,f),_ang(o[k+3]-o[k+2],d,f)]
		var L=[(o[k+1]-o[k]).length(),(o[k+2]-o[k+1]).length(),(o[k+3]-o[k+2]).length()]
		g.L=L
		g.pastern=o[k+4]-o[k+3]
		g.hoof_h=o[k+4].y
		g.neutral=Vector3(o[k+4].x,0,o[k+4].z)
		if front:
			g.kappa0=a[2]-a[1]
			g.hum_rest=atan2(o[1+k].z-top.z,top.y-o[1+k].y)
			g.scap_ang0=atan2(o[k+4].z-o[0].z,-(o[k+4].y-o[0].y))
			g.max_len=(L[0]+_lower(L[1],L[2],g.kappa0).x)*0.985+g.pastern.length()
		else:
			g.delta=a[2]-a[0]
			var w=Vector2(L[0]*cos(a[0])+L[2]*cos(a[2]),L[0]*sin(a[0])+L[2]*sin(a[2]))
			g.a1=w.length()
			g.eps=a[0]-atan2(w.y,w.x)
			g.max_len=(g.a1+L[1])*0.985+g.pastern.length()
		g.top_rest=top
		_legs.append(g)
	_mesh=sk.find_child("Bull",true,false) as MeshInstance3D
	if _mesh and _mesh.mesh:
		for i in _mesh.mesh.get_blend_shape_count():_shape[str(_mesh.mesh.get_blend_shape_name(i))]=i
	for i in 6:_tail_ids.append(_id["tail"+str(i+1)])
	_body_len=(_rest["neck1"].origin-_rest["tail1"].origin).length()*_s
	_load_curves()
	_sway_seed=Vector3(_rng.randf()*50,_rng.randf()*50,_rng.randf()*50)
	_load_acting()
	_ready_rig=true

func _load_curves():
	_curves.clear()
	if P!=null and P.curve_weight>0.0 and P.gallop_curves!="" and FileAccess.file_exists(P.gallop_curves):
		_curves["gallop"]=JSON.parse_string(FileAccess.get_file_as_string(P.gallop_curves))

# Sample a measured table. Cyclic tables wrap (phase), swing tables clamp (0..1).
static func _table(a:Array,u:float,cyclic:bool)->float:
	var n=a.size()
	if n==0:return 0.0
	if cyclic:
		var x=fposmod(u,1.0)*n
		var i=int(x)
		return lerpf(float(a[i%n]),float(a[(i+1)%n]),x-i)
	var y=clampf(u,0,1)*(n-1)
	var k=mini(int(y),n-2)
	return lerpf(float(a[k]),float(a[k+1]),y-k)

func _swing_shape(j:int,key:String,s:float,fallback:float)->float:
	var w=clampf(gait-1.0,0,1)*P.curve_weight
	if w<=0.0 or not _curves.has("gallop"):return fallback
	return lerpf(fallback,_table(_curves.gallop.legs[LEG_NAMES[j]][key],s,false),w)

# Length and angle of radius plus cannon with the carpus at kappa.
func _lower(l2:float,l3:float,kappa:float)->Vector2:
	var v=Vector2(l2+l3*cos(kappa),l3*sin(kappa))
	return Vector2(v.length(),atan2(v.y,v.x))

static func _ang(x:Vector3,d:Vector3,f:Vector3)->float:
	return atan2(x.dot(f),x.dot(d))

static func _rot(x:Vector3,n:Vector3,a:float)->Vector3:
	return x*cos(a)+n.cross(x)*sin(a)

static func _wrap_lerp(a:float,b:float,t:float)->float:
	return fposmod(a+(fposmod(b-a+0.5,1.0)-0.5)*t,1.0)

static func _wrap_toward(a:float,b:float,step:float)->float:
	var d=fposmod(b-a+0.5,1.0)-0.5
	return fposmod(a+clampf(d,-step,step),1.0)

static func _spring(x:float,v:float,goal:float,freq:float,damp:float,dt:float)->Vector2:
	var w=TAU*freq
	# Substep fast springs so a 30 Hz frame cannot amplify head motion.
	var steps=maxi(1,ceili(w*dt/0.55))
	var h=dt/steps
	for i in steps:
		v+=(w*w*(goal-x)-2.0*damp*w*v)*h
		x+=v*h
	return Vector2(x,v)

# The rest spot of a hoof. The hind pair stands under hips that follow the shoulders late.
func _spot(j:int)->Vector3:
	var at:Vector3=_legs[j].neutral
	return at.rotated(Vector3.UP,hip_yaw) if j>1 and hip_yaw!=0.0 else at

# The step of the duel: the hoof lifts first, then travels, and comes down on its spot. x: share of the way, y: share of the lift.
static func _arc(u:float)->Vector2:
	var k=clampf((u-.13)/.74,0.0,1.0)
	return Vector2(k*k*k*(k*(k*6.0-15.0)+10.0),pow(sin(PI*clampf(u,0.0,1.0)),.6))

## Standing to gallop: both hind hooves push first, the forehand lifts.
func kick_off():
	gait=2.0
	_gait_target=2
	_off=OFF_GALLOP.duplicate()
	phase=.04
	stepping=true
	_armed=[true,true,true,true]
	_pivoting=false

func _neutral_world(j:int,xf:Transform3D)->Vector3:
	var p=xf*(_spot(j)+_jitter[j]/_s)
	p.y=ground.call(p.x,p.z)
	return p

# ---------------------------------------------------------------- frame

# The arena clock owns the action phase. Lab playback keeps the source FPS.
var _arena_action:=""
var _arena_phase:=0.0
var _arena_origin:=Vector3.ZERO

func prepare_arena():
	_setup(get_skeleton())

func has_take(key:String)->bool:
	return _acting.get("clips",{}).has(key)

func reset_contacts():
	_pivoting=false
	_turn_blend=0.0
	_pivot_load=0.0
	_pivot_drop=0.0
	_toe_release.fill(0.0)
	_initialised=false
	_coil=0.0
	_transfer=Vector2.ZERO
	_impact=0.0
	_impact_v=0.0
	_brace=0.0
	_tdir.clear()
	_tvel.clear()
	_anchors.clear()
	_take=""
	_arena_action=""
	_entry.clear()
	stepping=false
	_sink=0.0
	_overreach=[false,false,false,false]
	for key in ["Nostril flare","Muzzle tension"]:
		if _shape.has(key):_mesh.set_blend_shape_value(_shape[key],0.0)

func queue_arena_take(key:String,progress:float):
	_arena_action=key
	_arena_phase=progress
	# A take refused at its first frame (a hoof still in the air) starts as soon as the legs allow.
	if _pending and _initialised and _take=="":gesture(key)
	if _take!="":_pending=false

# Change the arena action without re-seating the hooves. Re-seating snaps every leg to neutral.
var _pending:=false
func switch_take(key:String):
	_take=""
	_arena_action=key
	_entry.clear()
	var sk=get_skeleton()
	if sk!=null:_arena_origin=sk.global_transform.origin
	for k in ["Nostril flare","Muzzle tension"]:
		if _shape.has(k):_mesh.set_blend_shape_value(_shape[k],0.0)
	_pending=key!=""
	if _pending and _initialised:
		gesture(key)
		if _take!="":_pending=false

func _process_modification():
	var pf=BullPerf.t0()
	_modify()
	BullPerf.add("rig.modify",pf)

func _modify():
	var sk=get_skeleton()
	if sk==null:return
	if not _ready_rig:_setup(sk)
	if P==null:P=BullParams.new()
	var dt=clampf(get_process_delta_time(),0.0,0.05)
	_t+=dt
	sk.reset_bone_poses()
	var X=sk.global_transform
	var basis=X.basis.orthonormalized()
	var flat_x=Transform3D(basis,X.origin)
	if not _initialised:
		for j in 4:
			foot[j]=_neutral_world(j,X)
			_armed[j]=true
			planted[j]=true
		for i in 6:
			_tdir.append(basis*(_tail_dir_rest(i)))
			_tvel.append(Vector3.ZERO)
		_initialised=true
		_arena_origin=X.origin
		if _arena_action!="":gesture(_arena_action)
	var fwd=basis.z
	var v=velocity
	v.y=0.0
	var v_long=v.dot(fwd)
	var a_long=accel.dot(fwd)
	for k in _gestures.keys():_gestures[k]+=dt

	_coil=move_toward(_coil,1.0 if windup else 0.0,dt*(3.8 if windup else 6.0))
	if _arena_action!="":
		# Follow a travelling resistance without stretching the legs back to its start.
		var travel=X.origin-_arena_origin
		for j in 4:
			foot[j]+=travel
			if _anchors.has(j):_anchors[j]+=travel
		_arena_origin=X.origin
		v=Vector3.ZERO
		yaw_rate=0.0
	if not _anchors.is_empty() and (v.length()>P.step_start or absf(yaw_rate)>0.1):
		for key in ["Nostril flare","Muzzle tension"]:
			if _shape.has(key):_mesh.set_blend_shape_value(_shape[key],0.0)
		for j in _anchors:
			if planted[j]:continue
			_swing_from[j]=foot[j]
			_swing_to[j]=_neutral_world(j,X)
			_s_prog[j]=0.0
			_s_dur[j]=0.16
			_s_lift[j]=0.04
			_s_rush[j]=false
		_anchors.clear()
		_take=""
	if _take!="":
		if stepping or v.length()>P.step_start:_locomote(X,flat_x,v,v_long,a_long,dt)
		_play_take(sk,X,dt)
	else:
		_locomote(X,flat_x,v,v_long,a_long,dt)
		var load_state=_body(sk,X,v,v_long,a_long,dt)
		_spine(sk,load_state,v_long,dt)
		if body!=null:body.trunk(self,sk,X,dt)
		_support_height(sk,X,dt)
		_head(sk,X,load_state,v_long,dt)
		if body!=null:body.finish(self,sk)
		for j in 4:_solve_leg(sk,X,j)
		if body!=null:
			body.limit_legs(sk)
			body.release(self)
			# A hoof that comes down short of its spot stands where it came down.
			# A hoof that the leg cannot reach steps at once. It is never dragged.
			for j in 4:
				var landed:bool=planted[j] and not _was_down[j]
				_was_down[j]=planted[j]
				if not planted[j]:continue
				var leg=_legs[j]
				var at=X*sk.get_bone_global_pose(leg.ids[leg.ids.size()-1]).origin
				# At a gallop the hip moves 7 to 14 cm in a frame: lift one frame before the leg runs out.
				if v.length()>3.0 and not landed:
					var top=X*sk.get_bone_global_pose(leg.ids[1 if leg.front else 0]).origin+v*dt
					var trail=foot[j]+Vector3.UP*leg.hoof_h*_s-top
					if trail.dot(v)<0.0 and trail.length()>leg.max_len*_s:_overreach[j]=true
				if Vector2(at.x-foot[j].x,at.z-foot[j].z).length()<=.012:continue
				if landed:foot[j]=Vector3(at.x,ground.call(at.x,at.z),at.z)
				else:_overreach[j]=true
		_tail(sk,basis,v,dt)
		_ears(sk,X,dt)
		_dewlap(sk,basis,dt)
		_breathe(dt,v.length())
		if not _acting.is_empty():
			for bone in _acting.bones:_entry[bone]=sk.get_bone_pose(_id[bone])
	_measure(sk,X,dt)
	_prev_vel=v
	if snapshot:
		snap_rot.resize(sk.get_bone_count())
		snap_pos.resize(sk.get_bone_count())
		for i in sk.get_bone_count():
			snap_rot[i]=sk.get_bone_pose_rotation(i)
			snap_pos[i]=sk.get_bone_pose_position(i)

# ---------------------------------------------------------------- locomotion

func _gait_period(g:float,v:float)->float:
	var tw=lerpf(P.walk_period_slow,P.walk_period_fast,smoothstep(0.4,1.45,v))
	# On a walking arc the outside hoof travels farther. Shorten the
	# cycle before the supporting leg runs out of lateral reach.
	if g<1.0:tw=minf(tw,maxf(.68,1.29/maxf(v+absf(yaw_rate)*0.22,0.1)))
	var tt=lerpf(P.trot_period_slow,P.trot_period_fast,clampf((v-1.5)/3.0,0,1))
	var tg=lerpf(P.gallop_period_slow,P.gallop_period_fast,clampf((v-3.5)/5.5,0,1))
	return lerpf(tw,tt,g) if g<=1.0 else lerpf(tt,tg,g-1.0)

func _duty(v:float)->float:
	# Leave enough time to bring the hind hoof through as the forefoot lifts.
	var walk_duty=maxf(0.56,P.duty_walk-0.09*smoothstep(0.4,1.4,v))
	return _gait_value(gait,walk_duty,P.duty_trot,lerpf(P.duty_gallop,P.duty_gallop_fast,clampf((v-4.0)/5.0,0,1)))

func _gait_value(g:float,a:float,b:float,c:float)->float:
	return lerpf(a,b,g) if g<=1.0 else lerpf(b,c,g-1.0)

func _gait_offset(g:float,j:int)->float:
	return _wrap_lerp(OFF_WALK[j],OFF_TROT[j],g) if g<=1.0 else _wrap_lerp(OFF_TROT[j],OFF_GALLOP[j],g-1.0)

# Turn on alternating diagonals. The opening pair steps farther around the
# arc so the following pair has room to come through underneath the trunk.
var _turn_follow:=0.0
var _pivoting:=false
var _pair:=0
var _turn_blend:=0.0
var _pivot_load:=0.0
var _pivot_drop:=0.0
var _toe_yaw:=[0.0,0.0,0.0,0.0]
var _toe_release:=[0.0,0.0,0.0,0.0]
var _toe_start:=[0.0,0.0,0.0,0.0]

func _pivot(X:Transform3D,v:Vector3,dt:float):
	var yaw=atan2(X.basis.z.x,X.basis.z.z)
	var rate=absf(yaw_rate)
	if not _pivoting:
		_pair=0 if yaw_rate>0 else 1
		for j in 4:
			_toe_yaw[j]=yaw
			# Finish any swing already underway before lifting another pair.
			if not planted[j]:
				_swing_from[j]=foot[j]
				_toe_start[j]=yaw
				_s_prog[j]=0.0
				_s_dur[j]=0.10
				_s_lift[j]=0.035
		_pivoting=true
	stepping=true
	if planted.count(true)==4:
		for j in [_pair,3-_pair]:
			planted[j]=false
			_swing_from[j]=foot[j]
			_toe_start[j]=_toe_yaw[j]
			_s_prog[j]=0.0
			_s_dur[j]=clampf(0.44/maxf(rate,0.1),0.105,0.245)
			_s_lift[j]=0.065 if j<2 else 0.052
			_s_rush[j]=false
		_pair=1-_pair
	# Shorten the remaining swing if the supporting leg is nearing extension.
	var urgent=false
	for j in 4:
		if planted[j] and _overreach[j]:urgent=true
	var weight=0.0
	var lift=0.0
	for j in 4:
		if planted[j]:continue
		var duration=minf(_s_dur[j],0.075) if urgent else _s_dur[j]
		_s_prog[j]=minf(1.0,_s_prog[j]+dt/duration)
		var u=_s_prog[j]
		var arc=sin(PI*u)
		var e=smoothstep(0.0,1.0,u)
		var opening=SIDE[j]*yaw_rate*(1 if j<2 else -1)>0
		var remain=(1.0-u)*duration
		var ahead=remain+_s_dur[j]*(0.62 if opening else 0.32)
		var heading=yaw+clampf(yaw_rate*ahead,-0.72,0.72)
		var local:Vector3=_spot(j)*_s
		local.x+=SIDE[j]*0.014
		var target=X.origin+v*ahead+local.rotated(Vector3.UP,heading)
		target.y=ground.call(target.x,target.z)
		if body!=null and u>.72:target=_swing_to[j]      # the spot is chosen before he comes down
		_swing_to[j]=target
		var step=_arc(u) if body!=null else Vector2(e,arc*arc)
		var p=_swing_from[j].lerp(target,step.x)
		p.y+=step.y*_s_lift[j]
		# The crossing hoof passes in front of (fore) or behind (hind) the one that stands.
		p+=Vector3.BACK.rotated(Vector3.UP,yaw)*(arc if body==null else step.x*(1.0-step.x)*4.0)*(0.045 if j<2 else -0.045)
		foot[j]=p
		_toe_yaw[j]=lerp_angle(_toe_start[j],heading,e)
		if j<2:weight=-SIDE[j]*arc
		lift=maxf(lift,arc)
		if u>=1.0:
			planted[j]=true
			_armed[j]=false
			footfall.emit(j,target,v.length())
	_pivot_load=lerpf(_pivot_load,weight,1.0-exp(-20.0*dt))
	_pivot_drop=lerpf(_pivot_drop,0.023-0.013*lift,1.0-exp(-17.0*dt))

# Signed local X points to the bull's left. Arena side +1 is its right.
var _strike:=""
var _strike_t:=0.0
var _strike_side:=1.0
var _strike_load:=0.0
var _strike_push:=0.0
var _strike_rebound:=0.0
var _check_feet:Array[Vector3]=[]

func strike_pose(id:String,clock:Dictionary,side:float):
	if id!=_strike:_check_feet.clear()
	_strike=id
	_strike_load=0.0
	_strike_push=0.0
	_strike_rebound=0.0
	if id=="":return
	_strike_side=-side
	_strike_t=clock.et-clock.warn
	var end=clock.end_hit-clock.warn
	var release=clock.total-clock.end_hit
	_strike_load=smoothstep(-clock.warn,-0.08,_strike_t)*(1.0-smoothstep(-0.07,.10,_strike_t))
	_strike_push=smoothstep(-.065,.14,_strike_t)*(1.0-smoothstep(end-.04,end+release*.54,_strike_t))
	_strike_rebound=_env(_strike_t-end,.18,.02,release-.21)

# Step outward with the near forefoot and then the near hind hoof.
# The far forefoot follows across before the last hind hoof closes.
func _check_step(X:Transform3D):
	if _check_feet.is_empty():_check_feet.assign(foot)
	var direction=X.basis.x.normalized()*_strike_side
	stepping=true
	for j in 4:
		var near=SIDE[j]*_strike_side>0
		var start=(-.23 if near else .025) if j<2 else (-.055 if near else .205)
		var u=clampf((_strike_t-start)/.17,0.0,1.0)
		var at=_check_feet[j]+direction*.34*smoothstep(0.0,1.0,u)
		at.y=ground.call(at.x,at.z)
		var landed=not planted[j] and u>=1.0
		planted[j]=u<=0.0 or u>=1.0
		_swing_from[j]=_check_feet[j]
		_swing_to[j]=at
		_s_prog[j]=u
		foot[j]=at+Vector3.UP*(.073 if j<2 else .052)*sin(PI*u)
		if landed:footfall.emit(j,at,1.6)

var _gait_target:=0
func _locomote(X:Transform3D,flat_x:Transform3D,v:Vector3,v_long:float,a_long:float,dt:float):
	var speed=v.length()
	var turn_speed=absf(yaw_rate)*0.55
	var turn_weight=smoothstep(0.35,1.4,absf(yaw_rate))*(1.0-smoothstep(1.5,3.2,speed))
	_turn_blend=lerpf(_turn_blend,turn_weight,1.0-exp(-15.0*dt))
	var eff=maxf(speed,turn_speed)
	# Gait choice with hysteresis. The blend passes through trot, so walk to gallop never skips the diagonal.
	if _gait_target==0 and speed>P.trot_up:_gait_target=1
	elif _gait_target==1 and speed<P.trot_down:_gait_target=0
	elif _gait_target==1 and speed>P.gallop_up:_gait_target=2
	elif _gait_target==2 and speed<P.gallop_down:_gait_target=1
	gait=move_toward(gait,float(_gait_target),dt/P.gait_blend)
	if _strike=="shoulder_check" and _strike_t>=-.23 and _strike_t<.41:
		_check_step(X)
		return
	if _take=="" and _paw_leg<0 and hold>0.5 and speed<1.65 and absf(yaw_rate)>(0.38 if _pivoting else 0.85) and turn_speed>speed*0.58:
		_pivot(X,v,dt)
		return
	if _pivoting:
		_pivoting=false
		stepping=false
		_settle_cool=0.0
		for j in 4:
			_armed[j]=planted[j]
			if preparing_kick and not planted[j]:
				_s_dur[j]=minf(_s_dur[j],0.13)
			_toe_release[j]=wrapf(_toe_yaw[j]-atan2(X.basis.z.x,X.basis.z.z),-PI,PI)
	for j in 4:
		_toe_release[j]=move_toward(_toe_release[j],0.0,dt*(2.0 if planted[j] else 6.0))
	_pivot_load*=exp(-12.0*dt)
	_pivot_drop*=exp(-9.0*dt)
	# Residual shoulder rotation must not start a new forward walking cycle.
	if speed<P.step_start and turn_speed<0.47:eff=speed
	var was=stepping
	stepping=eff>(P.step_start*(0.6 if was else 1.0)) and _paw_leg<0 and hold>0.5
	gait_name=("walk" if gait<0.5 else "trot" if gait<1.5 else "gallop") if stepping else "stand"
	var T=_gait_period(gait,eff)
	var duty=_duty(eff)
	var lift=_gait_value(gait,P.lift_walk*0.82,P.lift_trot,P.lift_gallop)
	var yaw=atan2(X.basis.z.x,X.basis.z.z)
	if stepping and not was:
		# Start with the hoof that trails its girdle most, so the first step is the useful one.
		var best=0
		var worst=-INF
		for j in 4:
			var e=(_neutral_world(j,X)-foot[j]).dot(v.normalized() if speed>0.01 else X.basis.z.normalized())
			if planted[j] and e>worst:
				worst=e
				best=j
		phase=fposmod(duty-_off[best]+0.001,1.0)
	if stepping:phase=fposmod(phase+dt/T,1.0)
	var stance_t=duty*T
	for j in 4:
		if j==_paw_leg:continue
		var target_off=_gait_offset(gait,j)
		if planted[j]:_off[j]=_wrap_toward(_off[j],target_off,dt/P.gait_blend)
		var psi=fposmod(phase+_off[j],1.0)
		if planted[j]:
			if hold<0.5:continue
			var trail=(foot[j]-_neutral_world(j,X))
			trail.y=0.0
			var limit=maxf(P.max_reach,0.5*eff*stance_t*1.35)
			if psi<duty:_armed[j]=true
			var want=stepping and psi>=duty and _armed[j]
			var forced=trail.length()>limit and _support(j)>=2
			# A hoof the leg can no longer reach lifts at once. Lowering the trunk to it buries the bull.
			if _overreach[j]:forced=true
			# During acceleration the next diagonal may still be airborne.
			# Release a trailing hoof before the blend can drag it beyond reach.
			if stepping and gait>0.0 and trail.dot(v.normalized())< -maxf(0.54,eff*stance_t*0.51):forced=true
			if speed<1.65 and _support(j)<2:continue
			if want or forced:
				planted[j]=false
				_swing_from[j]=foot[j]
				_s_prog[j]=0.0
				_s_dur[j]=maxf((1.0-psi)*T,0.5*(1.0-duty)*T) if want else maxf((1.0-duty)*T,0.3)
				_s_lift[j]=lift*(1.0 if j<2 else P.hind_lift_scale)
				_s_rush[j]=want
		else:
			if preparing_kick:_s_dur[j]=minf(_s_dur[j],0.15)
			_s_prog[j]+=dt/_s_dur[j]
			if stepping and _s_rush[j] and psi<duty*0.5:_s_prog[j]+=dt/0.08
			var s=clampf(_s_prog[j],0,1)
			if s<(0.8 if body==null else 0.72) or not stepping and body==null:
				var t_rem=(1.0-s)*_s_dur[j]
				var lead=(t_rem+(stance_t*0.5*P.stride_lead if stepping else 0.0))
				var fy=yaw+yaw_rate*lead
				var fx=Transform3D(Basis(Vector3.UP,fy)*Basis.from_scale(Vector3.ONE*_s),X.origin+v*lead)
				var to=fx*(_spot(j)+_jitter[j]/_s)
				if a_long<0.0 and v_long>0.0 and stepping:
					# Predict only as far as the stop. Brace the forefeet, gather the hind pair.
					var braking=minf(-a_long,P.brake*1.5)
					var stop_time=minf(lead,v_long/braking)
					to+=v*(stop_time-lead)-v.normalized()*0.5*braking*stop_time*stop_time
					var reach=minf(0.16,braking*P.brake_reach)*smoothstep(0.0,1.4,v_long)
					to+=fx.basis.z.normalized()*reach*(1.0 if j<2 else 0.25)
				to.y=ground.call(to.x,to.z)
				_swing_to[j]=to
			var e=_swing_shape(j,"swing_forward",s,s*s*(3.0-2.0*s))
			var p:Vector3=_swing_from[j].lerp(_swing_to[j],e)
			p.y=lerpf(_swing_from[j].y,_swing_to[j].y,e)+_s_lift[j]*_swing_shape(j,"swing_lift",s,sin(PI*pow(s,0.8)))
			if body!=null:
				var step=_arc(s)
				p=_swing_from[j].lerp(_swing_to[j],step.x)
				p.y+=_s_lift[j]*step.y
			foot[j]=p
			if _s_prog[j]>=1.0:
				planted[j]=true
				_armed[j]=false
				foot[j]=_swing_to[j]
				# Impact travels through the shoulder and softer flank at different rates.
				_humpv+=1.25 if j<2 else 0.45
				_flank_v+=1.8 if j>=2 else 1.1
				footfall.emit(j,foot[j],speed)
	_settle(X,dt)
	_paw(X,dt)

func _support(skip:int)->int:
	var n=0
	for j in 4:
		if j!=skip and planted[j]:n+=1
	return n

# A standing bull squares up one hoof at a time and now and then shifts its weight with a small step.
func _settle(X:Transform3D,dt:float):
	_settle_cool-=dt
	_restep_t-=dt
	if stepping or _paw_leg>=0 or hold<0.5 or preparing_kick:return
	for j in 4:
		if not planted[j]:return
	if _settle_cool>0.0:return
	var worst=-1
	var err=P.settle_error
	for j in 4:
		var e=foot[j]-_neutral_world(j,X)
		e.y=0
		if e.length()>err:
			err=e.length()
			worst=j
	if worst<0 and _restep_t<=0.0:
		_restep_t=P.restep_every*(0.6+0.8*_rng.randf())
		worst=_rng.randi()%4
		_jitter[worst]=Vector3(_rng.randf_range(-0.03,0.03),0,_rng.randf_range(-0.07,0.07))
	if worst<0:return
	planted[worst]=false
	_swing_from[worst]=foot[worst]
	_s_prog[worst]=0.0
	_s_dur[worst]=P.settle_step_time
	_s_lift[worst]=0.05 if worst<2 else 0.04
	_s_rush[worst]=false
	_settle_cool=P.settle_step_time+0.18+_rng.randf()*0.25

# Paw: lift, strike forward, drag back hard along the ground, repeat. The other three hooves hold.
func _paw(X:Transform3D,dt:float):
	if _paw_leg<0:return
	var j=_paw_leg
	var el=_gestures.get("paw",0.0)
	var cyc=0.78
	if _paw_cycle<0:
		if not planted[j]:return
		_paw_base=foot[j]
		_paw_cycle=0
	var fwd=X.basis.z.normalized()
	var n=int(el/cyc)
	var u=fmod(el,cyc)/cyc
	if n>=_paw_n:
		# Return to the stance spot and plant.
		var k=clampf((el-_paw_n*cyc)/0.25,0,1)
		foot[j]=foot[j].lerp(_paw_base,k)
		if k>=1.0:
			foot[j]=_paw_base
			planted[j]=true
			_paw_leg=-1
			_gestures.erase("paw")
		return
	planted[j]=false
	var up=Vector3.UP
	var g=_paw_base
	var lifted=g+fwd*0.14+up*0.24
	var strike=g+fwd*0.17
	var back=g-fwd*0.24
	var p:Vector3
	if u<0.28:p=(g if n==0 else back).lerp(lifted,smoothstep(0,1,u/0.28))+up*0.05*sin(PI*u/0.28)
	elif u<0.40:p=lifted.lerp(strike,smoothstep(0,1,(u-0.28)/0.12))
	elif u<0.70:
		p=strike.lerp(back,smoothstep(0,1,(u-0.40)/0.30))
		if _scrape_cycle!=n and u>0.47:
			_scrape_cycle=n
			scrape.emit(p)
	else:p=back+up*0.02*sin(PI*(u-0.7)/0.3)
	p.y=maxf(p.y,ground.call(p.x,p.z))
	foot[j]=p

# ---------------------------------------------------------------- body

# Front contact, compression, passing and push-off. Gallop bunches the two
# fore contacts into one transfer of weight, with a second nod on the lead.
func _rock(t:float,wg:float)->float:
	var step=-cos(TAU*2.0*(t+_off[0]-0.10))
	var bound=-cos(TAU*(t+_off[0]-0.055))
	return lerpf(step,bound,wg)

func _body(sk:Skeleton3D,X:Transform3D,v:Vector3,v_long:float,a_long:float,dt:float)->Dictionary:
	var duty=_duty(maxf(v.length(),absf(yaw_rate)*0.55))
	var ww=clampf(1.0-gait,0,1)
	var wt=clampf(1.0-absf(gait-1.0),0,1)
	var wg=clampf(gait-1.0,0,1)
	var target_drive=clampf(v.length()/0.8,0,1) if stepping and not _pivoting else 0.0
	_drive_w=lerpf(_drive_w,target_drive,1.0-exp(-9.0*dt))
	var move_w=_drive_w
	var drive_accel=clampf(a_long/6.0,-1.0,1.0)
	var load=[0.0,0.0,0.0,0.0]
	for j in 4:
		if planted[j]:
			var p=fposmod(phase+_off[j],1.0)/duty if stepping else 0.5
			load[j]=sin(PI*clampf(p,0,1))
	var basis=X.basis.orthonormalized()
	var targets=[0.0,0.0]
	var span=(_legs[0].top_rest.z-_legs[2].top_rest.z)*_s
	_travel=move_toward(_travel,move_w,dt*4.0)
	var rock=_rock(phase,wg)*_travel
	# The same load carries both ends down, then the planted pair pushes off.
	var support=0.5*(load[0]+load[1]+load[2]+load[3])
	var compression=ww*P.bob_walk*0.6*rock+wt*P.bob_trot*(0.5-support)*1.8+wg*P.bob_gallop*(0.47-support)
	compression+=move_w*(0.014*maxf(0.0,-drive_accel)+0.018*maxf(0.0,drive_accel))
	var impact=_spring(_impact,_impact_v,0.018*minf(0.0,drive_accel),3.0,0.55,dt)
	_impact=impact.x
	_impact_v=impact.y
	compression+=_impact
	var rise=0.5*span*tan(deg_to_rad(4.0))*rock
	for k in 2:
		# Offsets only. The girdle spring below smooths them. Feeding _h back in here integrates and sinks the body.
		var h=-0.018*_travel-0.012*maxf(0.0,drive_accel)
		# Follow the ground under this girdle's hooves.
		var gy=0.0
		for j in [k*2,k*2+1]:
			gy+=(foot[j].y if planted[j] else lerpf(_swing_from[j].y,_swing_to[j].y,clampf(_s_prog[j],0,1)))*0.5
		h+=gy-X.origin.y
		targets[k]=h
	# Hard braking: the trunk sinks and the forehand braces.
	_brace=move_toward(_brace,clampf(-a_long/maxf(P.brake,1.0),0,1) if v_long>0.4 else 0.0,dt*4.0)
	targets[0]-=P.drop_brace*_brace
	# Gallop crouch: C16515 hind legs stay 110 to 150 deg (hip-hock-hoof), well short of the standing 162.
	targets[1]-=P.gallop_crouch*0.55*wg*_travel
	targets[0]-=P.gallop_crouch*0.4*wg*_travel
	targets[1]-=P.drop_brace*_brace*0.4
	# Sit back before launch. Let the mass pass neutral and settle after a stop.
	var preload_w=smoothstep(0.0,1.0,_coil)
	targets[0]-=0.023*preload_w+_pivot_drop
	targets[1]-=0.054*preload_w+0.8*_pivot_drop
	_transfer=_spring(_transfer.x,_transfer.y,-0.052*preload_w+0.044*_brace,2.6,0.56,dt)
	match _strike:
		"horn_lift":
			targets[0]+=-.063*_strike_load+.026*_strike_push-.023*_strike_rebound
			targets[1]-=.042*_strike_push
		"shoulder_check":
			targets[0]-=.04*_strike_push
		"short_rush":
			targets[1]-=.064*_strike_load
			targets[0]-=.032*_strike_load+.043*_strike_rebound
	# Drive squats the hindquarters, braking dips the nose.
	var pitch_acc=clampf(a_long*P.accel_pitch,-0.12,0.12)
	targets[0]+=pitch_acc*0.45
	targets[1]-=pitch_acc*0.45
	for k in 2:
		var r=_spring(_h[k],_hv[k],targets[k],P.body_freq,P.body_damp,dt)
		_h[k]=r.x
		_hv[k]=r.y
		# Measured shoulder (k=0) and hip (k=1) rise and fall. Applied directly: the body spring is slower
		# than a 0.47 s stride and would delay and flatten it. Phase 0 = LH touchdown.
		_bob[k]=0.0
		if wg>0.0 and stepping and _curves.has("gallop"):
			var m=_table(_curves.gallop["shoulder_bob_body" if k==0 else "hip_bob_body"],phase+P.curve_phase,true)*_body_len*P.curve_bob_gain
			_bob[k]=m*wg*move_w*P.curve_weight
		_hold_h[k]=_h[k]+_bob[k]+compression*_travel+(rise if k==0 else -rise)
	var pitch=atan2(_hold_h[0]-_hold_h[1],span)
	# Roll: hips drop on the swinging side at walk; lean into turns at pace.
	var side_load=(load[2]-load[3])*ww*move_w+(load[0]-load[1])*0.4*ww*move_w
	var lean=P.turn_lean*atan(v.length()*yaw_rate/9.81)
	var idle_w=1.0-move_w
	var sway=Vector2(_noise(_t/P.sway_period,_sway_seed.x),_noise(_t/P.sway_period*0.8,_sway_seed.y))*P.sway_idle*idle_w
	sway.x+=0.042*_pivot_load
	if _strike=="shoulder_check":
		var shift=_strike_side*(.081*_strike_push-.054*_strike_load-.025*_strike_rebound)
		sway.x+=shift
		lean+=1.65*shift
	if _paw_leg>=0:sway.x+=SIDE[_paw_leg]*-0.03
	var rr=_spring(_roll,_rollv,P.roll_walk*side_load-lean+sway.x*0.8,P.body_freq*1.2,0.8,dt)
	_roll=rr.x
	_rollv=rr.y
	var lr=_spring(_lat,_latv,P.sway_walk*side_load+sway.x,P.body_freq,0.9,dt)
	_lat=lr.x
	_latv=lr.y
	_pitch=pitch
	# Apply at the centre of mass bone: height at its own position along the trunk, then pitch and roll.
	var com=_id["com"]
	var pose=sk.get_bone_global_pose(com)
	var hind_z=_legs[2].top_rest.z
	var frac=clampf((pose.origin.z-hind_z)/((_legs[0].top_rest.z-hind_z)),0,1)
	var dy=lerpf(_hold_h[1],_hold_h[0],frac)/_s
	pose.origin+=Vector3(_lat/_s,dy,(sway.y+_transfer.x)/_s)
	pose.basis=Basis(ZF,_roll)*Basis(Vector3.RIGHT,-pitch)*pose.basis
	sk.set_bone_global_pose(com,pose)
	return {"push":maxf(0.0,drive_accel),"drive":maxf(0.0,drive_accel),"pitch":pitch,"move_w":move_w,"ww":ww,"wt":wt,"wg":wg,"load":load,"duty":duty}

# Lower both girdles together to preserve pitch. Use the actual shoulder
# after scapular rotation and the fetlock target rather than rest heights.
func _support_height(sk:Skeleton3D,X:Transform3D,dt:float):
	var inv=X.affine_inverse()
	var drop=0.0
	var cap=MAX_SINK/_s
	for j in 4:
		_overreach[j]=false
		var g=_legs[j]
		var target=inv*(foot[j]+Vector3.UP*g.hoof_h*_s)
		if g.front:
			var sc=sk.get_bone_global_pose(g.ids[0])
			var ang=atan2(target.z-sc.origin.z,-(target.y-sc.origin.y))
			sc.basis=Basis(Vector3.RIGHT,clampf(-(ang-g.scap_ang0)*P.scapula_follow,-0.13,0.13))*sc.basis
			sk.set_bone_global_pose(g.ids[0],sc)
		if not planted[j]:continue
		var top=sk.get_bone_global_pose(g.ids[1 if g.front else 0]).origin
		var diff=top-(target-g.pastern)
		var reach=(g.max_len-g.pastern.length())*(1.0 if body==null else .972)      # some fold stays in the leg
		var vertical=sqrt(maxf(0.0,reach*reach-diff.x*diff.x-diff.z*diff.z))
		var need=diff.y-vertical
		if need>cap*0.5:_overreach[j]=true
		drop=maxf(drop,minf(need,cap))
	_sink=maxf(drop,_sink*exp(-12.0*dt))
	var com=sk.get_bone_global_pose(_id["com"])
	com.origin.y-=_sink
	sk.set_bone_global_pose(_id["com"],com)

func _noise(t:float,seed:float)->float:
	return (sin(t*TAU+seed)*0.6+sin(t*TAU*2.13+seed*1.7)*0.3+sin(t*TAU*0.47+seed*0.3)*0.4)/1.3

func _rot_bone(sk:Skeleton3D,bone:String,axis:Vector3,angle:float):
	if absf(angle)<0.00001:return
	var id=_id[bone]
	var pose=sk.get_bone_global_pose(id)
	pose.basis=Basis(axis.normalized(),angle)*pose.basis
	sk.set_bone_global_pose(id,pose)

func _spine(sk:Skeleton3D,body:Dictionary,v_long:float,dt:float):
	_bend=lerpf(_bend,clampf(P.spine_bend*yaw_rate*0.4,-0.16,0.16),1.0-exp(-8.0*dt))
	# The hips counter-turn so the whole trunk follows the curve, not just the shoulders.
	_rot_bone(sk,"pelvis",Vector3.UP,-_bend*0.35)
	var share={"spine1":0.12,"spine1b":0.14,"spine2":0.18,"spine2b":0.2,"chest":0.18,"chestb":0.18}
	var flex=-P.spine_flex_gallop*body.wg*body.pitch*2.0
	for b in share:
		_rot_bone(sk,b,Vector3.UP,_bend*share[b]*1.35)
		if b.begins_with("spine"):_rot_bone(sk,b,Vector3.RIGHT,flex*0.5)
	# Alternate shoulder loading during the first accelerating strides.
	var push=body.push*body.move_w
	_rot_bone(sk,"chest",ZF,0.038*push*(body.load[1]-body.load[0]))
	# Transfer braking load to the planted foreleg and propulsion to the rear.
	var brake=_brace*body.move_w
	_rot_bone(sk,"chest",ZF,.048*brake*(body.load[1]-body.load[0]))
	_rot_bone(sk,"pelvis",ZF,.032*body.drive*body.move_w*(body.load[3]-body.load[2]))
	# Breathing lifts the ribcage a little.
	_rot_bone(sk,"chest",Vector3.RIGHT,-0.012*sin(_breath)*(0.5+fatigue+0.35*attention))

# ---------------------------------------------------------------- head and gaze

func _head(sk:Skeleton3D,X:Transform3D,body:Dictionary,v_long:float,dt:float):
	_glance_t-=dt
	var desired=_glance*(1.0-0.8*body.ww*_travel)
	if _glance_t<=0.0:
		_glance_t=P.look_every*(0.5+_rng.randf())
		_glance=Vector2(_rng.randf_range(-0.9,0.9),_rng.randf_range(-0.45,0.12))*(1.0-0.7*clampf(absf(v_long)/2.0,0,1))
		if _rng.randf()<0.25 and not stepping and _acting.is_empty() and attention<0.5:gesture(["shake","sniff","sniff"][_rng.randi()%3])
	desired=_glance*(1.0-0.8*body.ww*_travel)
	if gaze_target!=Vector3.INF and attention>0.0:
		var inv=X.affine_inverse()
		var t=inv*gaze_target
		var neck=sk.get_bone_global_pose(_id["neck1"]).origin
		var head=sk.get_bone_global_pose(_id["head"]).origin
		var d=t-neck
		var yaw=atan2(d.x,d.z)-_bend*1.0
		var pitch=atan2((t.y-head.y)*_s,Vector2(d.x,d.z).length()*_s)
		var aim=Vector2(clampf(yaw,-P.gaze_yaw_limit,P.gaze_yaw_limit),clampf(pitch,-P.gaze_pitch_limit,P.gaze_pitch_limit))
		# At speed keep the horns aligned with travel even after a dodge.
		aim.x=lerpf(aim.x,clampf(aim.x,-0.19,0.19),smoothstep(2.0,5.0,v_long))
		desired=desired.lerp(aim,clampf(attention,0,1))
	# Fixate, hold, then re-fixate: quick head moves with small overshoot, not a smooth pursuit.
	_gz_hold-=dt
	if (desired-_gz_goal).length()>P.gaze_refix*(1.0-0.5*attention) and _gz_hold<=0.0:
		_gz_goal=desired
		_gz_hold=P.gaze_hold*(0.6+0.8*_rng.randf())*(1.0-0.5*arousal)
	elif _gz_hold<=0.0 and (desired-_gz_goal).length()>0.02 and attention>0.5:
		_gz_goal=_gz_goal.lerp(desired,0.35)
	# Exact damped response for both gaze axes, including long mobile frames.
	var w=TAU*P.gaze_freq*(1.0+.6*arousal)
	var decay=.72*w
	var wd=maxf(.001,w*sqrt(1.0-.72*.72))
	var c=cos(wd*dt)
	var s=sin(wd*dt)/wd
	var attenuation=exp(-decay*dt)
	var offset=_gz-_gz_goal
	_gz=_gz_goal+attenuation*(offset*c+(_gzv+offset*decay)*s)
	_gzv=attenuation*(_gzv*c-(_gzv*decay+offset*w*w)*s)
	var yaw=clampf(_gz.x+P.turn_lead*clampf(yaw_rate,-1.35,1.35),-0.85-_bend,0.85-_bend)
	var pitch=_gz.y+P.alert_head_up*arousal*(1.0-threat)-P.threat_head_low*threat-0.12*fatigue
	pitch-=0.085*smoothstep(0.0,1.0,_coil)
	pitch-=P.head_stabilise*body.pitch
	# Hold the head level in space: the neck counter-rotates against the shoulder's rise and fall.
	if body.wg>0.0:pitch-=atan(_bob[0]/0.55)*P.head_stabilise
	var roll=0.0
	# Sample the loaded trunk two animation frames ago, including the
	# compression at contact. Keep timing independent of render cadence.
	var lag=_t-2.0/30.0
	var shoulder:float=body.pitch+(_hold_h[0]+_hold_h[1]-2.0*_sink*_s)*0.35
	_pitch_history.append(Vector2(_t,shoulder))
	while _pitch_history.size()>2 and _pitch_history[1].x<=lag:
		_pitch_history.pop_front()
	var first=_pitch_history[0]
	var last=_pitch_history[mini(1,_pitch_history.size()-1)]
	var delayed=lerpf(first.y,last.y,clampf((lag-first.x)/maxf(last.x-first.x,0.00001),0,1))
	pitch+=delayed*lerpf(P.nod_walk,P.neck_pump_gallop,body.wg)*12.0*_travel
	# Carry the poll high and absorb the chest roll through the neck.
	# The delayed nod remains visible without driving the nose into each step.
	var carry:float=body.ww*_travel*(1.0-threat)*(1.0-attention)
	pitch+=carry*(0.09-0.95*body.pitch-0.20*delayed)
	roll-=_roll*carry*0.75
	pitch-=P.gallop_head_low*body.wg*_travel
	match _strike:
		"horn_lift":
			pitch+=-.46*_strike_load+.48*_strike_push-.12*_strike_rebound
			yaw*=1.0-.82*(_strike_load+_strike_push)
		"shoulder_check":
			yaw+=_strike_side*(.24*_strike_load-.32*_strike_push)
			roll+=_strike_side*.14*_strike_push
			pitch-=.21*_strike_push
		"short_rush":
			pitch+=-.34*_strike_load-.25*_strike_push+.14*_strike_rebound
	var g=_gesture_head(dt)
	yaw+=g.x
	pitch+=g.y
	roll+=g.z+_gz.x*0.12
	var shares=[["neck1",0.42,0.42],["neck2",0.33,0.33],["head",0.25,0.25]]
	var acc_yaw=_bend*0.0
	for sh in shares:
		var id=_id[sh[0]]
		var pose=sk.get_bone_global_pose(id)
		var yb=Basis(Vector3.UP,yaw*sh[1])
		var right=(Basis(Vector3.UP,acc_yaw+yaw*sh[1])*Vector3.RIGHT)
		var fwdv=(Basis(Vector3.UP,acc_yaw+yaw*sh[1])*ZF)
		pose.basis=Basis(fwdv,roll*sh[2])*Basis(right,-pitch*sh[2])*yb*pose.basis
		sk.set_bone_global_pose(id,pose)
		acc_yaw+=yaw*sh[1]

func _env(el:float,a:float,h:float,r:float)->float:
	# attack, hold, release envelope
	if el<a:return smoothstep(0,1,el/a)
	if el<a+h:return 1.0
	return 1.0-smoothstep(0,1,(el-a-h)/r)

func _gesture_head(dt:float)->Vector3:
	var o=Vector3.ZERO
	for name in _gestures.keys():
		var el:float=_gestures[name]
		var done=false
		match name:
			"toss":
				# Dip, then snap up and settle (reference C6390).
				o.y+=-0.25*_env(el,0.18,0.0,0.15)*(1.0 if el<0.33 else 0.0)
				if el>=0.2:o.y+=0.75*_env(el-0.2,0.14,0.08,0.45)
				o.x+=0.18*sin(el*9.0)*_env(el,0.1,0.4,0.3)
				done=el>1.0
			"snort":
				o.y+=-0.12*_env(el,0.06,0.05,0.25)
				if el>0.05 and not _gestures.has("_snorted"):
					_gestures["_snorted"]=0.0
					snorted.emit(_head_world())
				done=el>0.55
			"shake":
				var e=_env(el,0.1,0.35,0.35)
				o.z+=0.35*sin(el*TAU*3.6)*e
				o.x+=0.12*sin(el*TAU*3.6+0.6)*e
				done=el>0.85
			"sniff":
				o.y+=-0.7*_env(el,0.6,0.8,0.6)
				o.x+=0.1*sin(el*1.7)*_env(el,0.6,0.8,0.6)
				done=el>2.0
			"hook":
				var e=_env(el,0.12,0.06,0.3)
				o.x+=0.45*e
				o.y+=0.5*e-0.2*_env(el,0.05,0.0,0.1)
				o.z+=0.25*e
				done=el>0.55
			"paw":
				o.y+=-0.25*_env(el,0.3,_paw_n*0.78-0.3,0.4)
			"_snorted":
				done=not _gestures.has("snort")
		if done:_gestures.erase(name)
	return o

func _head_world()->Vector3:
	var sk=get_skeleton()
	return sk.global_transform*(sk.get_bone_global_pose(_id["head"])*Vector3(0,-0.08,0.22))

# ---------------------------------------------------------------- legs

const HOCK_MIN:=0.03   # rad of fold kept in the hock at full push-off
func _solve_leg(sk:Skeleton3D,X:Transform3D,j:int):
	var g=_legs[j]
	var ids=g.ids
	var inv=X.affine_inverse()
	var target:Vector3=inv*(foot[j]+Vector3.UP*g.hoof_h*_s)
	var swing=0.0
	if not planted[j]:
		if _anchors.has(j):swing=_fold[j]
		elif j==_paw_leg:swing=clampf((foot[j].y-ground.call(foot[j].x,foot[j].z))/0.2,0,1)
		else:swing=_swing_shape(j,"swing_fold",clampf(_s_prog[j],0,1),sin(PI*clampf(_s_prog[j],0,1)))
	# A low lateral step needs only the fold supported by actual clearance.
	# The running fold peaks before touchdown and used to buckle both wrists.
	if g.front and not _anchors.has(j) and j!=_paw_leg:
		var clearance=maxf(0.0,foot[j].y-ground.call(foot[j].x,foot[j].z))
		swing=lerpf(swing,clampf(clearance/0.19,0.0,0.52),1.0 if _strike=="shoulder_check" else _turn_blend)
	var speed_f=clampf(velocity.length()/6.0,0.35,1.0)
	var curl=P.pastern_curl*pow(swing,1.3)*(0.6+0.4*speed_f)
	var k=1 if g.front else 0
	var top=sk.get_bone_global_pose(ids[k]).origin
	var bucking=_take=="buck" and _anchors.has(j)
	if bucking:
		# Unroll the pastern on extension, then tuck it again for landing.
		curl+=1.38*smoothstep(0.6,1.95,foot[j].y-_anchors[j].y)
	if body!=null and planted[j]:
		# A leg that trails rolls over its toe: the heel lifts before the hoof does.
		curl+=clampf((atan2(top.z-target.z,top.y-target.y)-.22)*1.2,0.0,.62)
	var pastern=Basis(Vector3.RIGHT,curl)*g.pastern
	var fet=target-pastern
	var hp=fet-top
	var L=g.L
	var flex=0.0
	var a1:float=g.get("a1",0.0)
	var eps:float=g.get("eps",0.0)
	var delta:float=g.get("delta",0.0)
	var len_low=0.0
	var lam=0.0
	if g.front:
		flex=P.carpus_fold*pow(swing,1.2)*(1.26 if _take=="rear" else 0.55+0.45*speed_f)
		# Keep the elbow under the ribcage. When the shoulder sinks,
		# take up the extra length at the carpus before solving the elbow.
		var rear_limit=g.hum_rest-_pitch-deg_to_rad(24.0-10.0*_turn_blend)
		var bend=maxf(0.0,atan2(hp.z,-hp.y)-rear_limit)
		var chord=sqrt(maxf(0.0,hp.length_squared()+L[0]*L[0]-2.0*L[0]*hp.length()*cos(bend)))
		var knee=acos(clampf((chord*chord-L[1]*L[1]-L[2]*L[2])/(2.0*L[1]*L[2]),-1,1))
		flex=maxf(flex,minf(g.kappa0+knee,1.65))
		if not planted[j] and not _anchors.has(j) and j!=_paw_leg:
			# Unfold the knee as the hoof passes forward for landing.
			# Keep the reaching forearm below the lowered muzzle. Release
			# the angle limit into the last part of the landing arc.
			var landing=smoothstep(0.82,1.0,_s_prog[j])
			if body!=null:landing=maxf(landing,1.0-smoothstep(0.0,0.3,_s_prog[j]))      # and from the spot he lifts it from
			hp.z=lerpf(minf(hp.z,-hp.y*0.55),hp.z,landing)
			var forward=atan2(hp.z,-hp.y)
			flex*=1.0-0.85*smoothstep(0.05,0.50,forward)
		# Unfold before reaching the straight-arm singularity.
		if _turn_blend>0.0 and not _anchors.has(j):
			var lower_need=maxf(0.0,hp.length()-L[0]+0.012)
			var fold_limit=acos(clampf((lower_need*lower_need-L[1]*L[1]-L[2]*L[2])/(2.0*L[1]*L[2]),-1.0,1.0))
			flex=lerpf(flex,clampf(flex,g.kappa0,minf(0.38,g.kappa0+fold_limit)),_turn_blend)
		var lw=_lower(L[1],L[2],g.kappa0-flex)
		len_low=lw.x
		lam=lw.y
		var reach=(L[0]+len_low)*0.995
		if hp.length()>reach and not planted[j]:
			# Preserve the direction of an unreachable stride. Solving height
			# alone can swing the entire leg up to shoulder level.
			if _anchors.has(j):
				var horiz=Vector2(hp.x,hp.z).length()
				if horiz<reach:hp.y=-sqrt(reach*reach-horiz*horiz)
			else:hp=hp.limit_length(reach)
	else:
		var hf=P.hind_fold*swing*(1.0 if _anchors.has(j) else clampf(gait-1.0,0,1))
		var w2=Vector2(L[0]+L[2]*cos(g.delta-hf),L[2]*sin(g.delta-hf))
		a1=w2.length()
		eps=-atan2(w2.y,w2.x)
		delta=g.delta-hf
		var reach=(a1+L[1])*0.995
		if hp.length()>reach and not planted[j]:
			var horiz=Vector2(hp.x,hp.z).length()
			if bucking or not _anchors.has(j):hp=hp.limit_length(reach)
			elif horiz<reach:hp.y=-sqrt(reach*reach-horiz*horiz)
	var c=hp.length()
	var d=hp/c
	var f=Vector3(0,0,1).slide(d).normalized()
	# A forward pole changes side when a hoof rises above the hip.
	# Keep the hock in the same bending plane throughout the buck.
	var n=Vector3.LEFT.slide(d).normalized() if bucking else d.cross(f)
	var p1:Vector3
	var p2:Vector3
	var p3:Vector3
	if g.front:
		c=clampf(c,absf(L[0]-len_low)+0.001,L[0]+len_low-0.0005)
		var alpha=acos(clampf((L[0]*L[0]+c*c-len_low*len_low)/(2.0*L[0]*c),-1,1))
		var hum=_rot(d,n,-alpha)
		p1=top+hum*L[0]
		var low=((top+d*c)-p1).normalized()
		var rad=_rot(low,n,-lam)
		p2=p1+rad*L[1]
		var can=_rot(rad,n,g.kappa0-flex)
		p3=p2+can*L[2]
	else:
		# A full push-off can open the hock past straight. Give the linkage more fold until it stays short of
		# straight. The hoof target does not change.
		var m:Vector3
		var reach_c:float=c
		for pass_i in 5:
			c=clampf(reach_c,absf(a1-L[1])+0.001,a1+L[1]-0.0005)
			var alpha=acos(clampf((a1*a1+c*c-L[1]*L[1])/(2.0*a1*c),-1,1))
			var wdir=_rot(d,n,alpha)
			var u=_rot(wdir,n,eps)
			p1=top+u*L[0]
			var tib=((top+d*c)-(top+wdir*a1)).normalized()
			p2=p1+tib*L[1]
			m=_rot(u,n,delta)
			var over=HOCK_MIN-atan2(n.dot(tib.cross(m)),tib.dot(m))
			if over<=0.001 or bucking:break
			delta+=over
			var w3=Vector2(L[0]+L[2]*cos(delta),L[2]*sin(delta))
			a1=w3.length()
			eps=-atan2(w3.y,w3.x)
		p3=p2+m*L[2]
	_aim(sk,ids[k],top,p1)
	_aim(sk,ids[k+1],p1,p2)
	_aim(sk,ids[k+2],p2,p3)
	_aim(sk,ids[k+3],p3,p3+pastern)
	var hoof=sk.get_bone_global_pose(ids[k+4])
	hoof.basis=Basis(Vector3.RIGHT,curl)*_rest[g.pre+"_hoof"].basis
	if _pivoting:
		var yaw=atan2(X.basis.z.x,X.basis.z.z)
		hoof.basis=Basis(Vector3.UP,wrapf(_toe_yaw[j]-yaw,-PI,PI))*hoof.basis
	elif _toe_release[j]!=0.0:
		hoof.basis=Basis(Vector3.UP,_toe_release[j])*hoof.basis
	sk.set_bone_global_pose(ids[k+4],hoof)

# Rotate a bone so it points from a to b, and place it at a.
func _aim(sk:Skeleton3D,id:int,a:Vector3,b:Vector3):
	var pose=sk.get_bone_global_pose(id)
	var child=-1
	for c in sk.get_bone_children(id):
		child=c
		if not sk.get_bone_name(c).begins_with("ctl"):break
	var cur:Vector3=(pose.basis*sk.get_bone_rest(child).origin) if child>=0 else pose.basis.y
	var want=b-a
	if cur.length_squared()<1e-10 or want.length_squared()<1e-10:return
	pose.basis=Basis(Quaternion(cur.normalized(),want.normalized()))*pose.basis
	pose.origin=a
	sk.set_bone_global_pose(id,pose)

# ---------------------------------------------------------------- tail, ears, dewlap, breath

func _tail_dir_rest(i:int)->Vector3:
	var a=_rest["tail"+str(i+1)].origin
	var b=_rest["tail"+str(i+2)].origin if i<5 else a+(a-_rest["tail5"].origin)
	return (b-a).normalized()

func _tail(sk:Skeleton3D,basis:Basis,v:Vector3,dt:float):
	if dt<=0.0:return
	var pace=clampf(v.length()/7.0,0,1)
	_turn_follow=lerpf(_turn_follow,clampf(yaw_rate*0.10,-0.4,0.4),1.0-exp(-6.0*dt))
	_tail_t+=dt*(1.0+pace*1.5)
	_flick_next-=dt
	if _flick_next<=0.0 and not stepping:
		_flick_next=P.tail_flick_every*(0.5+_rng.randf())
		_flick_t=0.0
		_flick_side=1.0 if _rng.randf()<0.5 else -1.0
	_flick_t+=dt
	var flick=_env(_flick_t,0.12,0.1,0.5) if _flick_t<0.8 else 0.0
	var acc=(v-_prev_vel)/dt
	var inv_b=basis.inverse()
	var local_acc=inv_b*acc
	for i in 6:
		var f=i/5.0
		var lift=(0.15+0.35*arousal+0.55*pace*pace+0.25*threat)*(1.0-0.55*f)+0.12*pace*f
		lift-=0.28*_brace*f
		var sw=P.tail_swish*(0.35+0.65*f)*sin(_tail_t*1.45-f*2.7)*(1.0-0.35*pace)
		sw+=_flick_side*flick*(0.5+0.9*f)*(1.0 if _flick_t>f*0.12 else 0.3)
		sw+=_turn_follow*f
		sw-=clampf(local_acc.x*0.02,-0.4,0.4)*f
		var d=Basis(ZF,sw)*Basis(Vector3.RIGHT,lift)*_tail_dir_rest(i)
		var goal=basis*d
		var freq=P.tail_freq*(0.58-0.055*i)
		var w=TAU*freq
		_tvel[i]+=(w*w*(goal-_tdir[i])-2.0*0.72*w*_tvel[i])*dt
		_tdir[i]=(_tdir[i]+_tvel[i]*dt).normalized()
		var id=_tail_ids[i]
		var pose=sk.get_bone_global_pose(id)
		var cur=pose.basis*(_rest["tail"+str(i+1)].basis.inverse()*_tail_dir_rest(i))
		var want=inv_b*_tdir[i]
		pose.basis=Basis(Quaternion(cur.normalized(),want.normalized()))*pose.basis
		sk.set_bone_global_pose(id,pose)

func _ears(sk:Skeleton3D,X:Transform3D,dt:float):
	var head=sk.get_bone_global_pose(_id["head"])
	var tgt_side=0.0
	if gaze_target!=Vector3.INF and attention>0.2:
		var t=X.affine_inverse()*gaze_target-head.origin
		tgt_side=clampf(atan2(t.x,t.z),-1.5,1.5)
	# Loose ears: they drop when the head rises and sweep back when it drives forward.
	var acc:=_shaken("head",X*head.origin,X.basis.orthonormalized(),dt) if dt>0.0 else Vector3.ZERO
	for e in 2:
		var name="ear_L" if e==0 else "ear_R"
		var sgn=1.0 if e==0 else -1.0
		_ear_next[e]-=dt
		if _ear_next[e]<=0.0:
			_ear_next[e]=P.ear_flick_every*(0.4+1.2*_rng.randf())*(1.0+arousal)
			_ear_flick[e]=0.0
		_ear_flick[e]+=dt
		var fl=_env(_ear_flick[e],0.05,0.02,0.18) if _ear_flick[e]<0.3 else 0.0
		# Forward with attention (more on the target's side), pinned back under threat.
		var fwd=P.ear_attend*attention*(0.72+0.28*clampf(tgt_side*sgn,-1,1))-0.7*threat
		if _strike=="shoulder_check" and sgn==_strike_side:fwd-=.62*_strike_load
		var goal=Vector2(fwd-0.6*fl,0.25*arousal-0.25*threat+0.5*fl-0.15*fatigue)
		_ear[e]=_ear[e].lerp(goal,1.0-exp(-14.0*dt))
		_ear_flop[e]=_spring(_ear_flop[e].x,_ear_flop[e].y,clampf(-acc.y*0.013-acc.x*sgn*0.008,-0.26,0.26),3.6,0.28,dt)
		_ear_sweep[e]=_spring(_ear_sweep[e].x,_ear_sweep[e].y,clampf(-acc.z*0.010,-0.24,0.24),3.4,0.30,dt)
		var pose=sk.get_bone_global_pose(_id[name])
		var hb=(head.basis*_rest["head"].basis.inverse()).orthonormalized()
		pose.basis=Basis(hb*ZF,(_ear[e].y+_ear_flop[e].x)*sgn)*Basis(hb*Vector3.UP,-(_ear[e].x+_ear_sweep[e].x)*sgn)*pose.basis
		sk.set_bone_global_pose(_id[name],pose)

# Acceleration of a point on the solved body, in skeleton directions. The gait shakes the neck and head
# even at a steady speed, so the soft parts follow every stride.
var _shake:={}
func _shaken(key:String,at:Vector3,basis:Basis,dt:float)->Vector3:
	var s:Dictionary=_shake.get(key,{})
	if s.is_empty() or at.distance_to(s.at)>0.6:
		_shake[key]={"at":at,"v":velocity,"a":Vector3.ZERO}
		return Vector3.ZERO
	var v:Vector3=s.v.lerp((at-s.at)/dt,1.0-exp(-45.0*dt))
	s.a=s.a.lerp(((v-s.v)/dt).limit_length(30.0),1.0-exp(-30.0*dt))
	s.v=v
	s.at=at
	return basis.inverse()*s.a

var _dews:=[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]     # x: sideways, y: fore and aft
var _dewvs:=[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
func _dewlap(sk:Skeleton3D,basis:Basis,dt:float):
	if dt<=0.0:return
	var X:=sk.global_transform
	var acc:=_shaken("neck",X*sk.get_bone_global_pose(_id["neck1"]).origin,basis,dt)
	# The skin fold trails the throat. Vertical bounce swings it because it hangs in front of the brisket.
	var goal:=Vector2(-acc.x*0.022+_gzv.x*0.05,-acc.z*0.016+acc.y*0.010)*P.dewlap_swing
	for i in 3:
		# Each lower fold is slower and swings further, so the wave runs down the dewlap.
		var push:Vector2=goal*(1.0+0.35*i) if i==0 else goal*0.4+_dews[i-1]*0.9
		var f:=2.6-0.45*i
		var a:=_spring(_dews[i].x,_dewvs[i].x,push.x,f,0.26,dt)
		var b:=_spring(_dews[i].y,_dewvs[i].y,push.y,f,0.26,dt)
		_dews[i]=Vector2(a.x,b.x).limit_length(0.30)
		_dewvs[i]=Vector2(a.y,b.y)
		_rot_bone(sk,"dew%d"%(i+1),ZF,_dews[i].x*(0.75 if i<2 else 0.6))
		_rot_bone(sk,"dew%d"%(i+1),Vector3.RIGHT,_dews[i].y*(0.75 if i<2 else 0.6))
	var hump_a:=_shaken("hump",X*sk.get_bone_global_pose(_id["hump"]).origin,basis,dt)
	var hr=_spring(_hump,_humpv,clampf(-hump_a.y*0.006-hump_a.z*0.004,-0.09,0.09)+0.01*sin(_breath),3.0,0.24,dt)
	_hump=hr.x
	_humpv=hr.y
	_rot_bone(sk,"hump",Vector3.RIGHT,_hump)
	_hump_side=_spring(_hump_side.x,_hump_side.y,clampf(-hump_a.x*0.008,-0.08,0.08),2.7,0.24,dt)
	_rot_bone(sk,"hump",ZF,_hump_side.x)

var _hump_side:=Vector2.ZERO
var _ear_flop:=[Vector2.ZERO,Vector2.ZERO]
var _ear_sweep:=[Vector2.ZERO,Vector2.ZERO]

func _breathe(dt:float,speed:float):
	var bounce=_spring(_flank,_flank_v,0.0,2.5,0.42,dt)
	_flank=bounce.x
	_flank_v=bounce.y
	var want=lerpf(P.breath_rest,P.breath_max,clampf(maxf(fatigue,arousal*0.45)+speed/12.0,0,1))
	_breath_rate=lerpf(_breath_rate,want,1.0-exp(-0.8*dt))
	_breath=fposmod(_breath+dt*TAU*_breath_rate,TAU)
	if _mesh==null:return
	# In-breath is quicker than the out-breath.
	var b=0.5+0.5*sin(_breath-0.4*cos(_breath))
	if _shape.has("Nostril flare"):
		_mesh.set_blend_shape_value(_shape["Nostril flare"],clampf(0.18*b+0.32*arousal+0.28*_coil,0,1))
	if _shape.has("Flank expansion"):_mesh.set_blend_shape_value(_shape["Flank expansion"],clampf(P.breath_depth*b*(0.6+0.6*fatigue+0.16*attention)+_flank,0.0,1.0))
	for e in 2:
		var key="Triceps bearing N" if e==0 else "Triceps bearing F"
		if _shape.has(key):
			var w=1.0 if planted[e] else 0.0
			_mesh.set_blend_shape_value(_shape[key],lerpf(_mesh.get_blend_shape_value(_shape[key]),w*0.8,1.0-exp(-10.0*dt)))

# ---------------------------------------------------------------- measurement

var _hoof_prev:=[Vector3.INF,Vector3.INF,Vector3.INF,Vector3.INF]
func _measure(sk:Skeleton3D,X:Transform3D,dt:float):
	if stats.is_empty():stats={"frames":0,"stance_frames":0,"slide_sum":0.0,"slide_max":0.0,"contact_err_max":0.0,"contact_err_sum":0.0,"steps":0}
	stats.frames+=1
	for j in 4:
		var g=_legs[j]
		var h=X*sk.get_bone_global_pose(g.ids[g.ids.size()-1]).origin-Vector3.UP*g.hoof_h*_s
		if planted[j] and _hoof_prev[j]!=Vector3.INF and dt>0.0:
			var dv=h-_hoof_prev[j]
			var slide=Vector2(dv.x,dv.z).length()/dt
			stats.stance_frames+=1
			stats.slide_sum+=slide
			stats.slide_max=maxf(stats.slide_max,slide)
			var err=(h-foot[j]).length()
			stats.contact_err_sum+=err
			stats.contact_err_max=maxf(stats.contact_err_max,err)
		_hoof_prev[j]=h if planted[j] else Vector3.INF
		hoof_world[j]=h

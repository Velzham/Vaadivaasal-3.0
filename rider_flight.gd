extends RefCounted
# Local flight presentation. Time is counted in arena ticks, independent of animation playback.
const BONES=["pelvis","Head","hand_l","hand_r","foot_l","foot_r"]
const DRAG=1.45
const STEP=1.0/120.0
var sk:Skeleton3D
var clip=Animation.new()
var ids=[]
var lag=[]
var points=[]
var active=false
var ticks=0
var ground=-1
var kick=false
var direction:Vector3
var origin:Vector3
var travel:Vector3
var impulse=8.0
var gravity=16.0
var duration=1.0
var skid=0.0
var stop=false
var backwards=0.0
var locked_bull:Transform3D
var recovering=false

func _init(actor):
 sk=actor.find_child("Skeleton3D",true,false)
 for name in BONES:points.append(sk.find_bone(name))
 var ap=actor.get_node("AnimationPlayer")
 # The root bone carries the lying turn of GetUp. Without it he lands standing.
 # Normalised key times. Sample only major joints, leaving finger tracks alone.
 var keys=[[0.0,"Hit_Chest",.9],[.12,"Hit_Chest",.2],[.29,"Jump",.21],
  [.53,"Jump",.53],[.78,"Jump",.87],[.96,"Idle",.2],[1.0,"GetUp",0.0]]
 var source=ap.get_animation("Hit_Chest")
 for i in source.get_track_count():
  if source.track_get_type(i)!=Animation.TYPE_ROTATION_3D:continue
  var path=source.track_get_path(i)
  if not path.get_subname_count():continue
  var name=String(path.get_subname(0))
  var group=name.trim_suffix("_l").trim_suffix("_r")
  if group not in ["root","pelvis","spine_01","spine_02","spine_03","neck_01","Head","clavicle","upperarm","lowerarm","hand","thigh","calf","foot"]:continue
  var idx=clip.add_track(Animation.TYPE_ROTATION_3D)
  clip.track_set_path(idx,path)
  ids.append(sk.find_bone(name))
  lag.append(0 if group.begins_with("spine") or group in ["root","pelvis"] else (8 if group in ["Head","hand","foot"] else (4 if name.ends_with("_l") else 6)))
  for key in keys:
   var anim=ap.get_animation(key[1])
   var track=anim.find_track(path,Animation.TYPE_ROTATION_3D)
   var q=anim.rotation_track_interpolate(track,key[2]*anim.length) if track>=0 else sk.get_bone_rest(ids.back()).basis.get_rotation_quaternion()
   clip.rotation_track_insert_key(idx,key[0],q)

func begin(a,forward:Vector3):
 active=true
 recovering=false
 locked_bull=a.bull.transform
 ticks=0
 ground=-1
 kick=a.launch_kind=="kick"
 direction=-forward if kick else forward
 origin=a.world(a.launch_from)
 travel=a.world(a.launch_to)-origin
 impulse={"spin":5.2,"scoop":6.6}.get(a.launch_kind,4.8 if kick else 8.0)
 gravity=12.8 if kick else 16.0
 duration=2.0*impulse/gravity
 skid=.18 if kick else .25
 a.man_tree.active=false
 sk.reset_bone_poses()

func point(i):
 return sk.global_transform*sk.get_bone_global_pose(points[i]).origin

func swing(name:String,axis:Vector3,angle:float):
 var id=sk.find_bone(name)
 var pose=sk.get_bone_global_pose(id)
 pose.basis=Basis(axis,angle)*pose.basis
 var parent=sk.get_bone_global_pose(sk.get_bone_parent(id))
 sk.set_bone_pose_rotation(id,(parent.basis.inverse()*pose.basis).get_rotation_quaternion().normalized())

# Exact constant-gravity and linear horizontal drag solution sampled on the fixed tick.
# Reparameterise presentation only. At mid-air the apparent velocity drops, then catches up.
func phase(delay=0):
 # The 48 existing slow ticks spend only 16.8 ticks of simulated time.
 var span=duration/STEP+(0.0 if kick else 48.0*(1.0-.35))
 var u=clampf((ticks-delay-6.0)/(span-6.0),0,1)
 return u+.32*sin(TAU*u)/TAU-(0.0 if kick else .065*sin(PI*u))

func position_at(u:float):
 var t=u*duration
 var distance=(1.0-exp(-DRAG*t))/(1.0-exp(-DRAG*duration))
 var lift=impulse*t-.5*gravity*t*t
 var reach=0.0 # launch_from already lies on the horn envelope
 var offset=lerpf(reach,.29,distance)
 var height=lerpf(.97,.15,u*u)+lift
 var flank=Vector3(-direction.z,0,direction.x)*(.0 if kick else .26)*(1.0-distance)
 if ground>=0:
  var post=maxf(0,ground-4)*STEP
  var slide=clampf(post/skid,0,1)
  offset=.57-.28*pow(1.0-slide,2)
  height=.15+(.07 if kick else .11)*sin(PI*clampf(post/.15,0,1))-.03*slide
 return origin+travel*distance+flank+direction*offset+Vector3.UP*height

func pose(a):
 var u=phase()
 var post=maxf(0,ground-4)
 var settle=.72*smoothstep(.82,1,u)+.28*smoothstep(0,20,post)
 # Sample the keyed pose, then apply head snap, asymmetric reach and knee follow-through.
 for i in ids.size():
  var sample=phase(lag[i])
  var key=clip.rotation_track_interpolate(i,minf(.96,sample)).normalized()
  var prone=clip.rotation_track_interpolate(i,1.0).normalized()
  sk.set_bone_pose_rotation(ids[i],key.slerp(prone,settle))
 var open=sin(PI*u)
 var recoil=sin(PI*clampf(post/17.0,0,1))
 swing("Head",Vector3.RIGHT,.32*(1.0-smoothstep(0,.13,u))-.28*sin(PI*minf(1,u*2))+.25*recoil)
 swing("upperarm_l",Vector3.BACK,.58*open+.22*recoil)
 swing("spine_02",Vector3.RIGHT,.26*(1.0-smoothstep(0,.12,u))-.16*open)
 swing("upperarm_r",Vector3.BACK,-.31*open)
 swing("thigh_l",Vector3.RIGHT,-.45*open-.28*recoil)
 swing("calf_r",Vector3.RIGHT,.38*open)
 backwards=deg_to_rad(-12+30*smoothstep(0,.12,u)+44*smoothstep(.1,.52,u)+28*smoothstep(.52,1,u))
 var yaw=atan2(-direction.x,-direction.z)
 var roll=deg_to_rad(20.0)*open
 var pivot=sk.get_bone_global_pose(points[0]).origin
 var actor=a.veeran
 actor.rotation=Vector3.ZERO
 actor.basis=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-backwards*(1.0-settle))*Basis(Vector3.BACK,roll)
 actor.position=position_at(u)-actor.basis*pivot
 # Prevent the delayed limbs from penetrating the sand during compression.
 var floor_y=0.0
 for i in points.size():floor_y=minf(floor_y,point(i).y-.06)
 actor.position.y-=floor_y

func update(a):
 if a.launch_t<=0 and ground<0:ground=0
 stop=ticks<6 or (ground>=0 and ground<4)
 if ground==0:locked_bull=a.bull.transform
 if stop:
  a.bull.transform=locked_bull
  a.bull_tree.set(a.pace_paths[a.bull_key],0.0)
 else:a.bull_tree.set(a.pace_paths[a.bull_key],a.bull_scale)
 pose(a)
 if ground>=0:ground+=1
 ticks+=1
 if a.fall_t<=0:
  active=false
  recovering=true
  a.veeran.position=a.world(a.p)
  a.man_tree.active=true
  a.man_tree.set("parameters/getup/speed/scale",2.08)
  a.man_motion.start("getup",true)
  a.man_tree.advance(0)
  a.man_state="getup"

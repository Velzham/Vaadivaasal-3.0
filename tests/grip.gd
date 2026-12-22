# Run once per flank with SIDE=1 and SIDE=-1, VV_NO_SAVE=1 and --fixed-fps 30.
extends SceneTree

var a
var side=-1 if OS.get_environment("SIDE")=="-1" else 1
var frame=0
var count=0
var horn_samples=0
var worst=0.0
var horn_error=0.0
var elbow_min=180.0
var elbow_max=0.0
var wrist_max=0.0
var step_max=0.0
var previous={}
var seen=-1
var grip_f=0
var horn_f=0
const MOVES=["buck","shake","twist","hook","spin","stop"]

func _initialize():
 a=load("res://arena.tscn").instantiate()
 root.add_child(a)

func _process(_dt):
 frame+=1
 if frame==1:
  a.ready_to_start=false
  a.rules.cfg.merge({"win_grip_metres":1e6,"win_grip_seconds":1e6,"win_jumps":99,"lose_failed_counters":99,"legal_zone_exit_metres":99.0},true)   # pose test: the match must not end
  a.ai.rng.seed=42
  a.hand_ik.get_skeleton().skeleton_updated.connect(measure)
  return false
 var br=a.brain
 if br==null:return false
 if a.caught:a.taps=a.taps_per_move
 if frame==4:
  br.b=Vector2(420,245)
  br.h=0
  br.alert=1
  br.go("stalk")
  a.p=br.b+Vector2(-20,60*side)
  a.touch.grip=true
 # Exercise each resistance independently of the seed and refill grip
 # so we can check the pose through all six events.
 if frame>=28 and (frame-28)%48==0:
  br.ev_kind=MOVES[(frame-28)/48]
  br.ev_t=0
  br.turn_dir=1
  a.stamina=1
 if frame in [101,193]:a.horn_left=.93
 if frame==306:
  # Two horn grabs, two hands, at least four landed frames each.
  var ok=count>400 and horn_samples>=16 and a.side_lock==side
  ok=ok and worst<.012 and horn_error<.04 and elbow_min>20 and elbow_max<125
  ok=ok and wrist_max<48 and step_max<30
  print("GRIP ",side," ",count," samples, elbow ",elbow_min,"..",elbow_max,", wrist ",wrist_max,", step ",step_max,", grip error ",worst,", horn error ",horn_error,", horn samples ",horn_samples)
  print("RESULT ","PASS" if ok else "FAIL")
  quit(0 if ok else 1)
 return false

func measure():
 if not a.caught or a.grip_w<.001:return
 # Rate-limited joints need 0.2 s to land on the hump and 0.1 s on the horn. Count frames, not samples.
 if frame!=seen:
  seen=frame
  grip_f=grip_f+1 if a.grip_w>.999 and a.horn_weight<=.001 else 0
  horn_f=horn_f+1 if a.horn_weight>.99 else 0
 var sk=a.hand_ik.get_skeleton()
 for arm in a.hand_ik.arms:
  for bone in [arm.a,arm.b,arm.c]:
   var q=sk.get_bone_pose_rotation(bone)
   if previous.has(bone):
    step_max=maxf(step_max,rad_to_deg(q.angle_to(previous[bone])))
   previous[bone]=q
  var hand=sk.get_bone_global_pose(arm.c).origin
  # The hand bone of the current player is at the wrist. The contact is the palm.
  var contact=sk.global_transform*(sk.get_bone_global_pose(arm.c)*arm.palm)
  var gap=arm.t.global_position.distance_to(contact)
  if a.horn_weight>.99 and horn_f>3:
   horn_error=maxf(horn_error,gap)
   horn_samples+=1
  if a.grip_w<.999 or a.horn_weight>.001 or grip_f<=6:continue
  var shoulder=sk.get_bone_global_pose(arm.a).origin
  var elbow=sk.get_bone_global_pose(arm.b).origin
  var knuckle=sk.get_bone_global_pose(arm.finger).origin
  var bend=rad_to_deg((elbow-shoulder).angle_to(hand-elbow))
  elbow_min=minf(elbow_min,bend)
  elbow_max=maxf(elbow_max,bend)
  wrist_max=maxf(wrist_max,rad_to_deg((hand-elbow).angle_to(knuckle-hand)))
  worst=maxf(worst,gap)
  count+=1

extends SceneTree
# Run with VV_NO_SAVE=1 and --fixed-fps 60. Optional CAPTURE_DIR for rendered frames.
var a
var failures=[]
var scrapes=0
var breaths=0
var captures=OS.get_environment("CAPTURE_DIR")

func _initialize():
 a=load("res://arena.tscn").instantiate();a.use_duel=false
 root.add_child(a)
 run.call_deferred()

func check(ok,label):
 if not ok:failures.append(label)

func run():
 await process_frame
 var rig=a.bull_rig
 check(not rig.active and a.bull_tree.active,"idle")
 a.set_physics_process(false)
 a.ready_to_start=false
 a.begin_emerge()
 var br=a.brain
 a.horn_bone=a.bull_skel.find_bone("horn_R")
 a.side_lock=1
 br.b=Vector2(420,245)
 a.b=br.b
 br.h=0
 br.spd=0
 br.alert=.8
 rig.scrape.connect(func(_pos):scrapes+=1)
 rig.snorted.connect(func(_pos):breaths+=1)
 for row in [["display","paw_ground","paw"],["intimidate","snort","snort"],
   ["toss","head_toss","toss"],["rest","weight_shift","sniff"],
   ["display","horn_sweep","hook"],["display","restless_step","rear"],
   ["kick","kick_hind","kick"],["kick","kick_hind","kick_right"]]:
  var key=row[2]
  br.go(row[0],1.0)
  br.clip=row[1]
  br.ev_kind=key
  br.mv.step=1
  br.mv.total=2.65
  a.caught=row[0]=="carry"
  a.p=a.b+Vector2(-100,25 if key=="kick_right" else -25)
  for i in 31:
   br.ev_t=i/30.0*(BullBrain.TELE+BullBrain.ACT)
   br.mv.et=i/30.0*BullMoves.KICK_LEN/BullMoves.KICK_SCALE
   if i>0:a.take_clock=i/30.0*a.take_duration-a.get_physics_process_delta_time()
   a.draw_game(Vector2.ZERO)
   await process_frame
   if i==14:
    check(a.arena_take==key and rig._take==key and rig._frame>0,key)
    check(rig.active and not a.bull_tree.active and not a.emph.active,key+" ownership")
    if captures!="":
     await RenderingServer.frame_post_draw
     root.get_texture().get_image().save_png(captures+"/"+key+".png")
  for foot in rig.foot:check(foot.is_finite(),key+" hoof")
  br.go("windup")
  br.clip="load"
  a.draw_game(Vector2.ZERO)
  await process_frame
 check(scrapes==3 and breaths==1,"action cues %d %d"%[scrapes,breaths])
 # The hold: a clip in step with its path, or the rig on the live speed. Never both.
 a.start_grip(false)
 var clips=0
 var walks=0
 for i in 240:
  a.struggle.grip=1.0
  a.struggle.only="burst" if i<120 else "trot"
  a.struggle.bull_tick(br,1.0/120.0)
  a.b=br.b
  a.struggle.man_tick(1.0/120.0,br.b,br.h,false)
  a.draw_game(Vector2.ZERO)
  await process_frame
  var clip=a.hold_pose.clip!=null
  clips+=int(clip)
  walks+=int(not clip)
  if clip==rig.active or a.bull_tree.active or a.emph.active:
   check(false,"one owner of the bull in the hold")
   break
 check(clips>20 and walks>20,"clips and gait both play in the hold %d %d"%[clips,walks])
 # Off the hump and 4 m further on: the ground rig must not keep old contacts.
 a.caught=false
 br.go("stalk")
 a.b.x+=200
 for row in [["walk",1.2],["trot",3.2],["dash",7.0]]:
  br.clip=row[0]
  br.spd=row[1]*50
  for i in 45:
   a.draw_game(Vector2.ZERO)
   await process_frame
   if i==1:
    for foot in rig.foot:check(foot.distance_to(a.bull.position)<3,"stale hoof")
  check(rig.gait_name==("gallop" if row[0]=="dash" else row[0]),row[0]+" got "+rig.gait_name)
 # The rig owns the bull on the ground, standing included. Clips take over only for the carry.
 br.clip="load"
 br.spd=0
 a.draw_game(Vector2.ZERO)
 await process_frame
 check(rig.active and not a.bull_tree.active,"rig keeps the standing bull")
 print("RESULT ","PASS" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)

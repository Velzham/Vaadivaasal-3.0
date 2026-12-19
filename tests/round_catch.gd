# Round 3 catch harness (from Astra's build/round3-catch/round.gd). Lean input is now screen relative.
extends SceneTree
var a
var n=0
var pressed=false
var trigger=false
var mode=OS.get_environment("MODE")
var t=0.
func button(on):
 if on==pressed:return
 pressed=on
 if mode=="touch":
  var e=InputEventScreenTouch.new()
  e.index=2
  e.position=a.touch.HOLD_C
  e.pressed=on
  a.touch._input(e)
 else:
  var e=InputEventKey.new()
  e.keycode=KEY_SPACE
  e.pressed=on
  Input.parse_input_event(e)
func _initialize():
 a=load("res://arena.tscn").instantiate()
 root.add_child(a)
func _process(dt):
 n+=1
 if n==1:
  a.ai.rng.seed=42
  a.ready_to_start=false
  return false
 var br=a.brain
 if br==null:return false
 if not trigger and br.st=="charge" and a.p.distance_to(a.b)<90.0+(.06 if mode=="late" else .26)*br.spd:
  trigger=true
  print("PRESS ",n," ",a.p.distance_to(a.b))
  if mode!="none":
   a.touch.move=Vector2.UP if mode=="far" else Vector2.DOWN
   button(true)
 if trigger:
  t+=dt
  if t<.75 and n%3==0:print(n," ",br.st," ",a.cut_t," ",a.b," ",a.p," ",a.caught," ",a.man_state)
  if a.caught:
   a.touch.move=BroadcastCam.world_to_screen(br.threat_vec) if br.threat>0 else Vector2.ZERO
   button(br.ev_kind=="" or (br.ev_t>.17 and br.ev_t<.36) or br.ev_t>.55)
 if a.fall_t>0 or a.outcome!="" or n>2600:
  print("END ",mode," ",a.outcome," grips ",a.grips," survived ",br.survived," fall ",a.fall_t," side ",a.side_lock)
  quit()
 return false

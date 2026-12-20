# Round 3 catch harness (from Astra's build/round3-catch/round.gd). Lean input is now screen relative.
extends SceneTree
var a
var n=0
var pressed=false
var trigger=false
var mode=OS.get_environment("MODE")
var t=0.
# Optional review inputs: LEAN_DELAY = rider reaction in seconds, STYLE and UYIR = bull under test.
var lean_delay=float(OS.get_environment("LEAN_DELAY")) if OS.get_environment("LEAN_DELAY")!="" else 0.0
var low=1.0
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
 var bull=root.get_node("GameState").assigned_bull()
 if OS.get_environment("STYLE")!="":bull.personality=OS.get_environment("STYLE")
 if OS.get_environment("UYIR")!="":
  var u=OS.get_environment("UYIR").split(",")
  for i in 4:bull[["udal","iyal","arivu","uravu"][i]]=int(u[i])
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
   a.touch.move=BroadcastCam.world_to_screen(br.threat_vec) if br.threat>0 and br.ev_t>=lean_delay else Vector2.ZERO
   low=minf(low,a.stamina)
   button(br.ev_kind=="" or (br.ev_t>.17 and br.ev_t<.36) or br.ev_t>.55)
 if a.fall_t>0 or a.outcome!="" or n>2600:
  print("END ",mode," ",a.outcome," grips ",a.grips," survived ",br.survived," fall ",a.fall_t," side ",a.side_lock," lowest grip ",snappedf(low,.01)," lean delay ",lean_delay)
  var ok=(a.grips==0 and not a.caught) if mode=="none" else a.grips>=1
  print("RESULT round_catch ","PASS" if ok else "FAIL")
  quit(0 if ok else 1)
 return false

extends Node3D
var bull:Node3D
var bull_motion:AnimationNodeStateMachinePlayback
var bull_uyir={}
var speed_mult=1.0
var lane_mult=1.0
var man_motion:AnimationNodeStateMachinePlayback
var bull_state="breathe"
var man_state="loco"
var man_tree:AnimationTree
var aaa_moves=OS.get_environment("VV_AAA_MOVES")!="0"
var flight
var leap=preload("res://leap.gd").new()
var fight:FightHud
var struggle:=Struggle.new()     # the hold: bull moves, his hanging body, the grip. See struggle.gd
var hold_pose:HoldPose
var lying=0.0             # s he stays down after the tumble
var lie_aim=Vector2.ZERO
var body_fade=0.0
var horn_cd=0.0
var held_for=0.0
var sand_puff:GPUParticles3D
var clods:Array[GPUParticles3D]=[]
var duel:=Duel.new()          # the bull before the catch. See duel.gd
var grip_was=false
var use_duel=true          # tests of the older hunt switch it off before the gate opens
var duel_only=false       # the duel test: it starts in the ring, R starts it again
var hold_only=false       # the hold test: it starts on the hump, R starts it again
var release_hold=false    # E: he chose to step off
var hand_peel=0.0
var rider_speed=Vector3.ZERO   # m/s, world: how fast he is carried, for the throw
var rider_prev=Vector3.ZERO
var plant_t=0.0           # s left of the planted foot that turns him
var back_pedal=false
var leapt=false           # this grip came from a leap
var grip_weak=0.0         # s left with only one arm on
var settle=0.0            # s left of the unsteady moment after contact
var swing=Vector3.ZERO    # m: his legs and hips swinging past the hold, a damped spring
var swing_v=Vector3.ZERO
var entry=Vector3.ZERO    # m: from where the flight ended to his place in the hold
var man_last=Vector3.ZERO
const SETTLE:=.55
signal flight_cue(beat:String,at:Vector3)
var vis_v=0.0
var hand_ik:ArmIK
var hand_mark=[]
var grip_w=0.0
var clasp_t=0.0
var ready_w=0.0         # one arm raised toward the hump: the catch cue
var ready_hand=0
var reaching=false
var focusing=false
var catch_buffer=0.0
var cut_t=0.0
var cut_side=1.0
var close_view=0.0
var view_angle=0.0
var view_center=Vector3.ZERO
var sneaking=false
var bull_skel:Skeleton3D
var hump_bone=-1
var hand_pick=0
var side_lock=1.0
var fall_t=0.0
var getup_t=0.0
var stamina=1.0
var mv_key=""
var mv_t=0.0
var mv_total=1.0
var yaw_off=0.0
var mv_scale=1.0
var jink_done=false
var jink_v=0.0
var mv_log={}
var thrown=false
var jump_t=0.0
var jump_from=Vector3.ZERO
var man_prev=Vector3.ZERO
var stam=ColorRect.new()
# Rider movement (px/s). 50 px = 1 m. Clip native speeds, measured at the planted foot: walk 1.0, jog 5.7, sprint 6.6 m/s.
const RUN_V=315.0    # one pace: no sprint key, no sneak key
const SPRINT_V=420.0
const SNEAK_V=47.0   # hold C or Ctrl: quiet. Touch: a light push on the stick walks quietly
var noise_r=0.0
var cone_mesh:MeshInstance3D
var cone_mat:StandardMaterial3D
var alert_lbl=Label.new()
const DODGE_V=640.0   # px/s at the start of the roll, eases out
const DODGE_T=.42     # whole roll
const DODGE_INV=Vector2(.04,.34)   # invulnerable window inside the roll (s from start)
const DODGE_CD=.5     # cooldown after the roll ends
var dodge_dir=Vector2(1,0)
var dodge_inv=false
var dodge_buf=0.0   # a tap is remembered for 0.15 s so a quick press is never lost
const ACC=850.0      # speeding up (19 m/s2: quick, but he has weight)
const DEC=860.0      # braking and reversing
const TURN_MAX=15.0  # rad/s, body yaw. A half turn takes about 0.2 s
var vel=Vector2.ZERO
var turn_rate=0.0
var face_prev=0.0
var brain:BullBrain
var outcome=""
var hvw=Vector3(1,0,0)
var prompt=Label.new()
var in_zone=false
# Grab zone in the bull's frame (px): from behind the hips to the shoulder, beside the flank. Not in front of the head.
var jump_duration=.22
# Grip stamina drains with time and with each resistance move that is not answered. At zero the bull breaks the grip.
# The rates are in data/match_rules.json.
const HORN_WINDOW=Vector2(.74,.88)
var horn_tried=false
var horn_left=0.0
var horn_weight=0.0
var horn_bone=-1
var horn_local=Vector3.ZERO
var horn_miss=0.0
var grip_grace=0.0
# Win rules: match_rules.gd decides, data/match_rules.json holds the numbers. A drill or practice has no referee.
var rules:=MatchRules.new()
var bout:ArenaMatch      # set when the match came through ArenaMatch.begin()
var card={}              # the bull record in this match
var grip_from=Vector2.ZERO
var touch:TouchUI
var overlay:CanvasLayer
var doors={}
const DOOR_Y=1.75
var rig:BroadcastCam
var power:BullPower
var started=false
var startup_t=-1.0
var over_t=0.0
var result_shown=false
var result_recorded=false
var best_hold=0.0
var grips=0
var match_time=0.0
var walked=0.0        # metres on his own feet since the last knockdown
var moves_survived_total=0
var prev_brain_survived=0
var horn_counters_hit=0
var horn_counters_missed=0
var knockdowns=0
var thrown_count=0
var dodges_performed=0
var pause_overlay:PauseMenuOverlay
var active_event_title=""
var round_hint=""
var ai:BullAI
var bull_tree:AnimationTree
var bull_rig:BullRig
var ai_debug:BullAIDebug
var arena_take=""
var take_clock=0.0
var take_duration=1.0
var bull_rig_active=false
var rig_last_yaw=INF
var bull_trans:AnimationNodeTransition
var bull_key=""
var bull_scale=1.0
var emph:BullEmphasis
var emph_w=0.0
var emph_on=false
# Gains per display clip (rotation away from first frame) tuned to read on a phone in landscape.
const EMPH={
 "head_toss":{"neck1":4.5,"neck2":4.5,"head":5.5,"ear_L":2.5,"ear_R":2.5,"dew1":2.0},
 "root_ground":{"neck1":3.4,"neck2":3.4,"head":3.8,"chest":1.6,"fN_hum":1.5,"fN_rad":1.3,"fN_can":1.3},
 "snort":{"neck1":4.0,"neck2":4.0,"head":3.6,"ear_L":2.5,"ear_R":2.5,"dew1":2.0,"dew2":2.0},
 "paw_ground":{"fN_hum":1.8,"fN_rad":1.5,"fN_can":1.5,"neck1":2.4,"neck2":2.4,"head":2.6},
 "scrape_ground":{"fN_hum":1.5,"fN_rad":1.4,"neck1":1.8,"head":1.9},
 "horn_sweep":{"neck1":3.2,"neck2":3.2,"head":2.6,"chest":2.0},
 "head_lower_raise":{"neck1":2.8,"neck2":2.7,"head":2.4},
 "kick_hind":{"hF_fem":1.6,"hF_mt":1.5,"hN_tib":1.5,"head":1.8,"chest":1.4}}
var bull_display="paw_ground"
var buck_t=0.0
var best_events=0
var buck_done=false
# Fresh Kangayam copy (VaadiVaasal-2.0 m1c-blockout, byte-identical, see docs/ASSET_LICENCES.md):
# same 62-bone rig/mesh as Stride03, adds defensive clips. Last, so existing gait/display clips win name clashes.
const CLIP_FILES=["res://bull/clips_trellis.glb","res://bull/clips_codex.glb","res://bull/kangayam_bull_fresh.glb"]
const BULL_LOOPS=["trot","walk","run","charge","gallop","idle_breathe"]
var veeran:Node3D
var camera=Camera3D.new()
var lane:MeshInstance3D
var hud=Label.new()
var cue=Label.new()
var meter=ColorRect.new()
var phase="aim"
var timer=2.15
var p=Vector2(560,245)
var b=Vector2(75,245)
var dir=1
var score=0
var passes=0
var caught=false
var missed=false
var hold=0.0
var speed=145.0
var dash=0.0
var cooldown=0.0
var paused=false
var ready_to_start=true
var materials={}
var was_caught=false
var was_dash=false
var bull_dust:GPUParticles3D
var man_dust:GPUParticles3D
var burst:GPUParticles3D
var puff:GPUParticles3D
var vapor:GPUParticles3D
var stride_dust:Array[GPUParticles3D]=[]
var hoofdust:GPUParticles3D
var cue_clock=0.0
var soil:GPUParticles3D
var root_clock=0.0
var root_beat=0
var cue_fired=0
var dust_tex:Texture2D
const TEAL=VVTheme.HEX_TEAL
const GOLD=VVTheme.HEX_GOLD
const RED=VVTheme.HEX_RED
const IVORY=VVTheme.HEX_IVORY
# North-star arena colours come from the palette tokens (Sunrise Crimson,
# docs/ART_BIBLE.md): bone + ice cyan maximum, ancient orange + gold
# supporting, crimson accents. One-file palette switch via RevampTheme.
var pal:VVPaletteTokens=VVPaletteTokens.sunrise_crimson()
func tok(token:String)->String:
 return pal.color(token).to_html(false)

func box(pos:Vector3,size:Vector3,color:String):
 var obj=MeshInstance3D.new()
 var mesh=BoxMesh.new()
 mesh.size=size
 obj.mesh=mesh
 if not materials.has(color):
  var m=StandardMaterial3D.new()
  m.albedo_color=Color(color)
  m.roughness=0.9
  materials[color]=m
 obj.material_override=materials[color]
 add_child(obj)
 obj.position=pos
 return obj

var crowd_material:ShaderMaterial
var last_call=""
var cheer=0.0

func field():
 pal=RevampTheme.tokens
 var env=WorldEnvironment.new()
 env.environment=Environment.new()
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.environment.ambient_light_color=pal.color("base")
 env.environment.ambient_light_energy=.55
 var sky=Sky.new()
 var sky_m=ProceduralSkyMaterial.new()
 # Bright golden sunrise: ice-cyan sky over bone/gold horizon (Art Bible).
 sky_m.sky_top_color=pal.color("ice").lerp(pal.color("secondary"),.45)
 sky_m.sky_horizon_color=pal.color("base").lerp(pal.color("ice"),.38)
 sky_m.ground_horizon_color=pal.color("gold").lerp(pal.color("base"),.45)
 sky_m.ground_bottom_color=pal.color("warm").darkened(.25)
 sky_m.sky_energy_multiplier=1.15
 sky.sky_material=sky_m
 env.environment.sky=sky
 env.environment.background_mode=Environment.BG_SKY
 env.environment.fog_enabled=true
 env.environment.fog_light_color=pal.color("base").lerp(pal.color("ice"),.3)
 env.environment.fog_light_energy=.7
 env.environment.fog_density=.005
 env.environment.fog_sky_affect=.35
 env.environment.adjustment_enabled=true
 env.environment.adjustment_brightness=1.04
 env.environment.adjustment_saturation=1.12
 add_child(env)
 var sun=DirectionalLight3D.new()
 add_child(sun)
 # Sunrise behind the gate/gopuram (west), long shadows down the lane toward
 # the tower camera; warm rim on bull and player, ambient bone fill.
 sun.rotation_degrees=Vector3(-27,-79,0)
 sun.light_color=pal.color("gold").lerp(pal.color("base"),.45)
 sun.light_energy=1.05
 sun.shadow_opacity=.62
 sun.shadow_enabled=true
 sun.directional_shadow_max_distance=60
 sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
 sun.shadow_bias=0.03
 sun.shadow_normal_bias=0.65
 add_child(camera)
 rig=BroadcastCam.new(camera)
 var ground=box(Vector3(0,-0.1,0),Vector3(76,.2,52),tok("gold"))
 var sand=ShaderMaterial.new()
 sand.shader=load("res://sand.gdshader") if ResourceLoader.exists("res://sand.gdshader") else null
 sand.set_shader_parameter("bone",pal.color("base"))
 sand.set_shader_parameter("warm",pal.color("warm"))
 sand.set_shader_parameter("gold",pal.color("gold"))
 sand.set_shader_parameter("crimson",pal.color("crimson"))
 ground.material_override=sand
 lane=box(Vector3.ZERO,Vector3(17.6,.004,1.4),tok("accent"))
 var mat=StandardMaterial3D.new()
 mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 lane.material_override=mat
 lane.cast_shadow=0
 Gallery.build(self)
 make_gate()
 make_sunrise_backdrop()
 if practice_mode:
  ground.material_override=StandardMaterial3D.new()
  ground.material_override.albedo_color=pal.color("leaf")
  var practice_turf=box(Vector3(0,-.215,0),Vector3(50,.025,50),tok("leaf"))
  practice_turf.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  lane.visible=false
  for child in get_children():
   if child.name in ["Gallery", "Gate"]:child.visible=false

func make_sunrise_backdrop():
 # Golden sun disc behind the gopuram + palms beyond the stands + exit
 # markers framing the foreground (north-star telecast composition).
 var disc=MeshInstance3D.new()
 var sm=SphereMesh.new()
 sm.radius=4.6
 sm.height=9.2
 sm.radial_segments=24
 sm.rings=12
 disc.mesh=sm
 var dm=StandardMaterial3D.new()
 dm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 dm.albedo_color=pal.color("gold").lerp(pal.color("base"),.35)
 disc.material_override=dm
 disc.position=Vector3(-32,12.0,10)
 disc.scale=Vector3(.18,1,1)
 disc.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(disc)
 for spot in [[-16,-13],[-13,13.5],[-4,-14.5],[6,14.5],[14,-14],[17,13]]:
  var px=float(spot[0]);var pz=float(spot[1])
  var trunk=box(Vector3(px,2.6,pz),Vector3(.34,5.4,.34),tok("timber"))
  trunk.rotation.z=.1*signf(pz)
  for k in 6:
   var frond=box(Vector3(px,5.6,pz),Vector3(3.4,.09,.5),tok("leaf"))
   frond.rotation.y=k*PI/3.0
   frond.rotation.z=.42
 for j in [-1,1]:
  box(Vector3(12.9,1.7,j*7.4),Vector3(.3,3.4,.3),tok("timber"))
  box(Vector3(12.9,3.55,j*7.4),Vector3(.42,.3,.42),tok("gold"))
  var eflag=box(Vector3(12.35,3.05,j*7.4),Vector3(1.1,.62,.05),tok("accent"))
  eflag.rotation.y=j*.15

 # Batch static rails and decorations by material. The clay and charge lane stay independent.
 for material in materials.values():
  var batch=SurfaceTool.new()
  batch.begin(Mesh.PRIMITIVE_TRIANGLES)
  var found=false
  for part in get_children():
   if part is MeshInstance3D and part.material_override==material:
    batch.append_from(part.mesh,0,part.transform)
    part.queue_free()
    found=true
  if found:
   var combined=MeshInstance3D.new()
   combined.mesh=batch.commit()
   combined.material_override=material
   add_child(combined)

var ease_curve=Curve.new()
const FADE={"hold>fall":.32,"fall>getup":.05,"getup>loco":.28,"loco>brace":.26,"loco>leap":.08,"brace>leap":.07,"sneak>leap":.08,"leap>hold":.16,"leap>loco":.14,"leap>dodge":.08,"leap>fall":.10,"brace>loco":.30,"loco>dodge":.07,"dodge>loco":.20,"loco>hold":.10,"hold>loco":.30,"stand>run":.20,"run>stand":.24,"stand>brace":.26,"brace>stand":.30,"brace>run":.16,"run>brace":.18,
"run>dodge":.07,"dodge>run":.16,"stand>dodge":.07,"dodge>stand":.20,"brace>dodge":.06,"dodge>brace":.18,
"run>hold":.10,"stand>hold":.10,"brace>hold":.08,"dodge>hold":.08,"hold>stand":.34,"hold>run":.26,"hold>brace":.30,"hold>dodge":.10,
"breathe>load":.34,"load>breathe":.40,"load>dash":.10,"dash>carry":.16,"carry>dash":.16,"carry>breathe":.45,"dash>breathe":.40,"breathe>dash":.12,"load>carry":.14,"carry>load":.30,"dash>load":.30,"breathe>carry":.14}
func fade_time(src,dst):
 return FADE.get(str(src)+">"+str(dst),.2)

# Stride 03 corrective shape keys, sampled from the master and step8 Blender actions at 30 fps.
func morph_tracks(actor:Node3D,clip_name:String,weights:Dictionary):
 var clip:Animation=actor.get_node("AnimationPlayer").get_animation(clip_name)
 for shape in weights:
  var idx=clip.add_track(Animation.TYPE_BLEND_SHAPE)
  clip.track_set_path(idx,NodePath("Rig/Skeleton3D/Bull:"+shape))
  clip.track_set_interpolation_type(idx,Animation.INTERPOLATION_LINEAR)
  var vals=weights[shape]
  for i in vals.size():clip.track_insert_key(idx,i/30.0,float(vals[i]))

func make_gate():
 # Vaadivaasal gate, north-star remodel: wide opening on the lane axis,
 # stepped gopuram tower behind it against the sunrise, crimson name board
 # with gold Tamil/English, garland swags and hanging banners. The bull
 # bursts out here and runs the straight lane to the exit/camera end.
 var x=-9.85
 var bone=tok("base");var warm=tok("warm");var gold=tok("gold")
 var crimson=tok("crimson");var accent=tok("accent");var ice=tok("ice")
 for j in [-1,1]:
  # Timber refuge posts, rope bindings and outer pen.
  box(Vector3(x+.68,1.32,j*2.9),Vector3(.31,2.64,.31),tok("timber"))
  for y in [.62,.73,1.72,1.83,2.42]:
   box(Vector3(x+.68,y,j*2.9),Vector3(.35,.074,.35),gold)
  for k in 5:
   box(Vector3(x-k,.76,j*4.6),Vector3(.16,1.52,.16),tok("timber"))
  for y in [.46,1.22]:
   box(Vector3(x-2,y,j*4.6),Vector3(4.15,.13,.13),tok("bamboo"))
  # Flanking walls and gate pillars.
  box(Vector3(x,.85,j*5.6),Vector3(.4,1.7,3.4),crimson)
  box(Vector3(x,1.78,j*5.6),Vector3(.52,.14,3.4),gold)
  box(Vector3(x,2.35,j*3.15),Vector3(1.05,4.7,1.05),warm)
  box(Vector3(x,.25,j*3.15),Vector3(1.45,.5,1.45),gold)
  box(Vector3(x,4.85,j*3.15),Vector3(1.3,.3,1.3),gold)
  for h in [1.2,2.7,4.0]:
   box(Vector3(x,h,j*3.15),Vector3(1.18,.16,1.18),crimson)
  # Hanging banner on each pillar (bone / ice, gold trim).
  box(Vector3(x+.58,3.1,j*3.15),Vector3(.06,2.5,.78),bone if j<0 else ice)
  box(Vector3(x+.58,4.42,j*3.15),Vector3(.08,.18,.9),gold)
  box(Vector3(x-2.0,.95,j*2.9),Vector3(4.2,1.9,.3),tok("timber"))
  box(Vector3(x-2.0,1.95,j*2.9),Vector3(4.3,.12,.42),gold)
 box(Vector3(x-4.1,.95,0),Vector3(.3,1.9,6.0),tok("timber"))
 # Name board + stepped gopuram tiers rising behind the gate.
 box(Vector3(x,5.25,0),Vector3(1.05,.95,7.6),crimson)
 box(Vector3(x,5.82,0),Vector3(1.15,.16,7.8),gold)
 var tiers=[[6.9,6.6,warm],[7.8,5.4,crimson],[8.7,4.2,warm],[9.55,3.1,crimson],[10.3,2.1,warm]]
 for t in tiers:
  box(Vector3(x-.35,float(t[0]),0),Vector3(.9,.82,float(t[1])),t[2])
  box(Vector3(x-.35,float(t[0])+.48,0),Vector3(1.0,.14,float(t[1])+.25),gold)
  for j in [-1,1]:
   box(Vector3(x-.35,float(t[0])+.72,j*(float(t[1])*.5-.25)),Vector3(.34,.42,.34),gold)
 box(Vector3(x-.35,11.15,0),Vector3(.42,.75,.42),gold)
 box(Vector3(x-.35,11.7,0),Vector3(.2,.4,.2),accent)
 # Garland swags across the gate face (gold / ancient orange marigold).
 for i in range(-14,15):
  var gz=i*.27
  var gy=4.62-.34*abs(sin(i*.42))
  box(Vector3(x+.6,gy,gz),Vector3(.07,.26,.17),gold if i%2==0 else warm)
  box(Vector3(x+.6,gy-.3,gz),Vector3(.06,.2,.14),accent if i%3==0 else warm)
 var font=SystemFont.new()
 font.font_names=PackedStringArray(["Tamil Sangam MN","Noto Sans Tamil","Latha","Nirmala UI"])
 for face in [1,-1]:
  for line in [["வாடிவாசல்",150,5.42],["VAADIVAASAL",56,4.92]]:
   var l=Label3D.new()
   l.text=line[0]
   l.font=font
   l.font_size=line[1]
   l.pixel_size=.0062
   l.modulate=Color(gold)
   l.outline_modulate=Color(crimson)
   l.outline_size=14
   l.shaded=false
   l.double_sided=false
   l.position=Vector3(x+face*.58,line[2],0)
   l.rotation.y=PI/2 if face==1 else -PI/2
   add_child(l)

func make_doors():
 # Vaadivaasal: the single gate, on the left. The far side is open.
 var m=StandardMaterial3D.new()
 m.albedo_color=pal.color("warm").lightened(.15)
 m.roughness=.9
 var d=MeshInstance3D.new()
 var bm=BoxMesh.new()
 bm.size=Vector3(.24,3.5,3.8)
 d.mesh=bm
 d.material_override=m
 d.position=Vector3(-9.85,DOOR_Y,0)
 add_child(d)
 doors[-1]=d
 for z in [-1.4,-.47,.47,1.4]:
  var plank=box(Vector3(-9.95,DOOR_Y,z),Vector3(.1,3.5,.12),tok("timber"))
  plank.reparent(d)
  plank.position=Vector3(.14,0,z)
 for h in [-1.1,1.1]:
  var band=box(Vector3(-9.95,DOOR_Y+h,0),Vector3(.12,.16,3.8),tok("gold"))
  band.reparent(d)
  band.position=Vector3(.14,h,0)

func door_open(side:int,amount:float):
 doors[side].position.y=DOOR_Y+3.7*clampf(amount,0,1)

# Existing clip played backwards: gives a get-up from Death01 without a new rig or new animation work.
func reversed_clip(src:Animation,lead:float=0.0)->Animation:
 # `lead` trims the resting tail of the source so the get-up starts rising immediately.
 var out=Animation.new()
 out.length=src.length-lead
 var cut=src.length-lead
 for t in src.get_track_count():
  var ty=src.track_get_type(t)
  var ti=out.add_track(ty)
  out.track_set_path(ti,src.track_get_path(t))
  out.track_set_interpolation_type(ti,src.track_get_interpolation_type(t))
  var v=null
  if ty==Animation.TYPE_POSITION_3D:v=src.position_track_interpolate(t,cut)
  elif ty==Animation.TYPE_ROTATION_3D:v=src.rotation_track_interpolate(t,cut)
  elif ty==Animation.TYPE_SCALE_3D:v=src.scale_track_interpolate(t,cut)
  if v!=null:out.track_insert_key(ti,0.0,v)
  for k in src.track_get_key_count(t):
   var tt=src.track_get_key_time(t,k)
   if tt<cut:out.track_insert_key(ti,cut-tt,src.track_get_key_value(t,k))
 return out

func motion_tree(actor:Node3D,states:Dictionary):
 var player:AnimationPlayer=actor.get_node("AnimationPlayer")
 if states.has("getup") and not player.has_animation("GetUp"):
  player.get_animation_library("").add_animation("GetUp",reversed_clip(player.get_animation("Death01"),.9))
 var machine=AnimationNodeStateMachine.new()
 for state in states:
  var node=AnimationNodeAnimation.new()
  node.animation=states[state]
  var clip=player.get_animation(node.animation)
  # One-shot moves hold their last frame. A loop would start a second roll during the fade out.
  clip.loop_mode=Animation.LOOP_NONE if state in ["dodge","fall","getup","jump"] else Animation.LOOP_LINEAR
  if state=="breathe":
   node.use_custom_timeline=true
   node.start_offset=60.0/30.0
   node.timeline_length=78.0/30.0
   node.loop_mode=Animation.LOOP_LINEAR
  elif state in ["load","dash","carry"]:
   clip.length={"load":36,"dash":15,"carry":18}[state]/30.0
  if state=="sneak":
   # Shorten the walk stride with the rig's crouch. At rest settle into cover.
   var combo=AnimationNodeBlendTree.new()
   var low=AnimationNodeAnimation.new()
   low.animation="Crouch_Idle"
   combo.add_node("walk",node)
   combo.add_node("pace",AnimationNodeTimeScale.new())
   combo.add_node("low",low)
   combo.add_node("stance",AnimationNodeBlend2.new())
   combo.connect_node("pace",0,"walk")
   combo.connect_node("stance",0,"pace")
   combo.connect_node("stance",1,"low")
   combo.connect_node("output",0,"stance")
   machine.add_node(state,combo)
   continue
  if state=="loco":
   # Speed-driven locomotion: idle, walk and jog blend by ground speed. Time scale follows speed to plant feet.
   var combo=AnimationNodeBlendTree.new()
   var space=AnimationNodeBlendSpace1D.new()
   space.min_space=0.0
   space.max_space=6.6
   # One shared step cycle: the clips have equal foot phase but different lengths.
   space.sync_mode=AnimationNodeBlendSpace1D.SYNC_MODE_CYCLIC_MUTABLE
   for pair in [["Idle",0.0],["Walk",1.0],["Jog_Fwd",5.7],["Sprint",6.6]]:
    var an=AnimationNodeAnimation.new()
    an.animation=pair[0]
    player.get_animation(pair[0]).loop_mode=Animation.LOOP_LINEAR
    space.add_blend_point(an,pair[1],-1,pair[0])
   combo.add_node("space",space)
   combo.add_node("speed",AnimationNodeTimeScale.new())
   combo.connect_node("speed",0,"space")
   combo.connect_node("output",0,"speed")
   machine.add_node(state,combo)
   continue
  if state=="dodge" or state=="fall" or state=="jump" or state=="getup":
   var combo=AnimationNodeBlendTree.new()
   combo.add_node("clip",node)
   combo.add_node("speed",AnimationNodeTimeScale.new())
   combo.connect_node("speed",0,"clip")
   combo.connect_node("output",0,"speed")
   machine.add_node(state,combo)
   continue
  if state=="carry":
   var combo=AnimationNodeBlendTree.new()
   combo.add_node("clip",node)
   combo.add_node("speed",AnimationNodeTimeScale.new())
   combo.connect_node("speed",0,"clip")
   combo.connect_node("output",0,"speed")
   machine.add_node(state,combo)
   continue
  if state=="hold":
   # Keep running below the waist while reaching over the hump.
   var combo=AnimationNodeBlendTree.new()
   var legs=AnimationNodeAnimation.new()
   legs.animation="Walk"
   var reach=AnimationNodeBlend2.new()
   reach.filter_enabled=true
   for idx in clip.get_track_count():
    var path=clip.track_get_path(idx)
    if path.get_subname_count()==0:continue
    var bone=String(path.get_subname(0)).to_lower()
    if not (bone in ["pelvis","root"] or bone.begins_with("thigh") or bone.begins_with("calf") or bone.begins_with("foot") or bone.begins_with("ball")):
     reach.set_filter_path(path,true)
   combo.add_node("stride",legs)
   combo.add_node("pace",AnimationNodeTimeScale.new())
   combo.connect_node("pace",0,"stride")
   combo.add_node("upper",node)
   combo.add_node("reach",reach)
   combo.connect_node("reach",0,"pace")
   combo.connect_node("reach",1,"upper")
   combo.connect_node("output",0,"reach")
   machine.add_node(state,combo)
  else:
   machine.add_node(state,node)

 for src in states:
  for dst in states:
   if src==dst:continue
   var fade=AnimationNodeStateMachineTransition.new()
   fade.xfade_time=fade_time(src,dst)
   fade.xfade_curve=ease_curve
   machine.add_transition(src,dst,fade)
 var tree=AnimationTree.new()
 actor.add_child(tree)
 tree.anim_player=tree.get_path_to(player)
 tree.tree_root=machine
 tree.active=true
 if states.has("hold"):
  tree.set("parameters/hold/reach/blend_amount",1.0)
  tree.set("parameters/hold/pace/scale",.55)
  tree.set("parameters/dodge/speed/scale",1.46/DODGE_T)
  tree.set("parameters/fall/speed/scale",1.6)
  tree.set("parameters/getup/speed/scale",2.4)
  tree.set("parameters/jump/speed/scale",3.0)
  man_tree=tree
 if states.has("carry"):tree.set("parameters/carry/speed/scale",.6)
 var playback=tree.get("parameters/playback")
 playback.start(states.keys()[0])
 return playback

var pace_paths={}
var bank=0.0
var pitch=0.0
var last_speed=0.0
var last_heading=0.0
var body_lag=0.0
var recovering_step=false
var stumble=0.0       # 1 almost down, 0 steady. Set by a loose release, a grazed dodge and the first steps after a fall
var run_pose:RunPose
var man_limit:RunPose
var body_acc=Vector2.ZERO   # smoothed, m/s2: he leans against his own push and brake
var vel_prev=Vector2.ZERO
var release_offset=Vector3.ZERO
var rider_roll=0.0
var hump_follow=Vector3.ZERO
var solved_hump=Vector3.ZERO

# He loses his balance but keeps his feet.
func trip(amount:float):
 stumble=maxf(stumble,amount)

func setup_bull_locomotion():
 bull_rig=BullRig.new()
 bull_rig.P=preload("res://data/bull_m1.tres").duplicate()
 bull_rig.name="ArenaBullRig"
 bull_rig.active=false
 bull_skel.add_child(bull_rig)
 bull_rig.prepare_arena()
 bull_rig.scrape.connect(func(pos):kick(hoofdust,pos))
 bull_rig.snorted.connect(func(pos):kick(vapor,pos))
 bull_rig.footfall.connect(func(leg,pos,speed):
  if in_duel():
   # Hooves throw sand on the run. A quiet beat at a walk.
   if speed>3.0:hoof_fx(leg,clampf(speed/8.0,.4,1.0) if leg>1 else .5)
   else:Audio.hoof(.25)
   return
  if arena_take!="":kick(hoofdust,pos)
  elif bull_rig._pivoting and absf(bull_rig.yaw_rate)>2.2 and leg>=2:
   var sweep=Vector3.UP.cross(pos-bull.position)*signf(bull_rig.yaw_rate)
   stride_dust[leg].process_material.direction=Vector3.UP*.55+sweep
   kick(stride_dust[leg],pos+Vector3.UP*.04)
  elif speed>1.2:
   var force=bull_rig.accel.dot(hvw)
   var braking=force< -2.0
   if (braking and leg<2) or (leg>=2 and (force>2.0 or speed>5.0)):
    var dust=stride_dust[leg]
    dust.process_material.direction=Vector3.UP*.65+hvw*(.8 if braking else -1.0)
    kick(dust,pos+Vector3.UP*.05))

const DISPLAY_TAKES={"paw_ground":"paw","scrape_ground":"paw","snort":"snort",
 "head_toss":"toss","horn_sweep":"hook","restless_step":"rear"}

func acting_for(st:String,key:String)->String:
 match st:
  "display","intimidate":return DISPLAY_TAKES.get(key,"")
  "rest":return "sniff"
  # Brake on the legs out of the charge first. A take pins the hooves, so it would skate them at speed.
  "toss":return "toss" if brain.spd*.02<.10 else ""
  "kick":
   # Keep the chosen leg even if the rider dodges across the centre line.
   if arena_take in ["kick","kick_right"]:return arena_take
   return "kick_right" if brain.hv().cross(p-b)>0 else "kick"
  "carry":
   if key==brain.ev_kind and key in ["buck","rear"]:return key
   if key=="body_shake":return "shake"
 return ""

# The bull while he is held: a clip in step with its own path, or BullRig on the live speed and turn.
func drive_hold():
 var seg=struggle.seg
 bull_tree.active=false
 emph.active=false
 var walk:bool=seg.is_empty() or seg.clip==""
 if walk:
  if not bull_rig.active or arena_take!="":bull_rig.reset_contacts()
  arena_take=""
  bull_rig.strike_pose("",brain.mv,1.0)
  bull_rig.preparing_kick=false
  bull_rig.windup=false
  bull_rig.velocity=Vector3(struggle.vel.x,0,struggle.vel.y)
  bull_rig.yaw_rate=-struggle.turn
  bull_rig.accel=Vector3(struggle.acc.x,0,struggle.acc.y)
  bull_rig.arousal=1.0
  bull_rig.attention=0.0
  bull_rig.threat=move_toward(bull_rig.threat,.25,.03)
 hold_pose.clip=null if walk else Struggle.clips()[seg.clip]
 if not walk:hold_pose.clip_t=seg.a+struggle.seg_t*seg.k
 bull_rig.active=walk
 bull_rig_active=true
 hold_pose.neck=struggle.neck
 hold_pose.bend=struggle.bend
 if struggle.cut:hold_pose.carry_over(.13)
 rig_last_yaw=bull.rotation.y

func in_duel()->bool:
 return not caught and brain!=null and brain.duel!=null and duel.on(brain)

# The bull before the catch: BullRig places every hoof, bull_body.gd lays the clip over the trunk and the acting leg.
var duel_body:=BullBody.new()
var hold_params:BullParams
var duel_params:BullParams
func drive_duel():
 bull_tree.active=false
 emph.active=false
 if not bull_rig.active or arena_take!="":bull_rig.reset_contacts()
 arena_take=""
 if duel_params==null:
  hold_params=bull_rig.P
  duel_params=bull_rig.P.duplicate()
  duel_params.turn_lean=.75       # the weight goes into the curve
  duel_params.brake=duel.cfg.body.brake
 if bull_rig.body==null:
  bull_rig.P=duel_params
  bull_rig.body=duel_body
  duel_body.reset()
  if duel_fresh:hold_pose.drop()
  else:hold_pose.carry_over(.2)
  duel_fresh=false
 bull_rig.strike_pose("",brain.mv,1.0)
 bull_rig.preparing_kick=duel.act in ["kick","show","rear","buck"]
 bull_rig.windup=duel.act=="tell"
 if duel.act=="launch" and duel_was!="launch":bull_rig.kick_off()
 duel_was=duel.act
 bull_rig.velocity=Vector3(duel.vel.x,0,duel.vel.y)
 bull_rig.yaw_rate=-duel.turn
 bull_rig.hip_yaw=duel.hip_yaw(brain.h)
 bull_rig.accel=Vector3(duel.acc.x,0,duel.acc.y)
 bull_rig.arousal=.35+.65*duel.rage.value
 bull_rig.fatigue=.85*duel.rage.value
 bull_rig.gaze_target=veeran.position+Vector3(0,1.1,0)
 bull_rig.attention=1.0
 bull_rig.threat=duel.threat
 duel_body.clip=duel.clip
 duel_body.clip_t=duel.clip_t
 duel_body.weight=duel.clip_w
 duel_body.legs=duel.clip_legs
 duel_body.neck=duel.neck
 duel_body.bend=duel.bend
 duel_body.pitch=duel.pitch
 duel_body.shift=duel.shift
 duel_body.sink=duel.sink
 duel_body.rise=duel.rise
 duel_body.hop=duel.hop
 duel_body.sway=duel.sway
 duel_body.leg_k=duel.leg_k
 # In a power move his hooves leave the sand together: no walking steps in between.
 var mighty:bool=duel.act in ["rear","buck"]
 duel_body.travel=mighty
 bull_rig.hold=0.0 if mighty else 1.0
 hold_pose.clip=null
 hold_pose.neck=Vector3.ZERO
 hold_pose.bend=0.0
 bull_rig.active=true
 bull_rig_active=true
 rig_last_yaw=bull.rotation.y

var duel_was=""
var duel_gap:=0
var duel_fresh:=false      # he was put on a new place: nothing to blend from
# The hold and every other scene get the step rig back as it was.
func end_duel_body():
 if bull_rig==null or bull_rig.body==null:return
 bull_rig.body=null
 bull_rig.hip_yaw=0.0
 bull_rig.hold=1.0
 bull_rig.fatigue=0.0
 bull_rig.P=hold_params
 duel_was=""

func dirt_fx(kind:String):
 var at=bull_skel.global_transform*bull_skel.get_bone_global_pose(bull_skel.find_bone({"paw":"fF_hoof","paw_m":"fN_hoof"}.get(kind,"head"))).origin
 at.y=.05
 if kind=="root":
  soil.process_material.direction=Vector3.UP+hvw*.5
  kick(soil,at+hvw*.35)
  return
 var i=1 if kind=="paw" else 0
 clods[i].process_material.direction=(Vector3.UP*.6-hvw).normalized()
 clods[i].amount_ratio=.8
 kick(clods[i],at)
 kick(hoofdust,at)
 Audio.hoof(.6)

# He is off: hand the body back to the ground rig without a pop.
func end_hold_pose():
 if hold_pose==null or (hold_pose.clip==null and hold_pose.neck==Vector3.ZERO):return
 hold_pose.clip=null
 hold_pose.neck=Vector3.ZERO
 hold_pose.bend=0.0
 hold_pose.carry_over(.26)
 bull_rig_active=false

# His five masses as the arm solver wants them. shift: the drawn hump is a tick ahead of the simulated one.
func hang(shift:Vector3):
 var list:Array[Vector3]=[]
 for q in struggle.at:list.append(q+shift)
 hand_ik.body=list

func hoof_fx(leg:int,force:float):
 var bone=bull_skel.find_bone(["fN_hoof","fF_hoof","hN_hoof","hF_hoof"][leg])
 var at=bull_skel.global_transform*bull_skel.get_bone_global_pose(bone).origin
 at.y=.05
 var m=struggle if caught else duel
 var way=Vector3(m.vel.x,0,m.vel.y)
 # Driving hooves throw sand behind him, braking ones in front.
 var back=-way.normalized() if way.length()>.6 else Vector3.ZERO
 if (struggle.seg.has("stop") if caught else duel.act=="brake"):back=-back
 back+=Vector3.UP.cross(at-bull.position)*signf(-m.turn)*minf(1.0,absf(m.turn)*.14)
 clods[leg].process_material.direction=(back+Vector3.UP*.75).normalized()
 clods[leg].amount_ratio=clampf(force,.35,1.0)
 kick(clods[leg],at)
 if force>.7:kick(sand_puff,at)
 Audio.hoof(force)

func stomp_fx(power:float):
 kick(sand_puff,bull.position+hvw*.55+Vector3.UP*.1)
 Audio.thud(.55*power)

func slam_fx(speed:float):
 var hard=clampf(speed/7.0,.2,1.0)
 Audio.thud(hard)
 if struggle.free:kick(sand_puff,Vector3(struggle.at[2].x,.08,struggle.at[2].z))

# His breath shows: more often and thicker as he tires.
var breath_t=0.0
func hold_breath(dt:float,hard:float):
 breath_t-=dt
 if breath_t>0.0:return
 breath_t=lerpf(1.7,.55,hard)
 vapor.amount_ratio=lerpf(.35,1.0,hard)
 kick(vapor,bull_skel.global_transform*bull_skel.get_bone_global_pose(bull_skel.find_bone("head")).origin+hvw*.5)

func drive_bull_rig(st:String,key:String,speed:float,omega:float,accel:float)->bool:
 if caught:
  end_duel_body()
  drive_hold()
  return true
 if in_duel():
  duel_gap=0
  drive_duel()
  return true
 # A hit takes the brain out of the duel for a tick or two. His legs do not notice.
 duel_gap+=1
 if bull_rig.body!=null and not caught and duel_gap<5:return true
 end_duel_body()
 end_hold_pose()
 var live=brain!=null and not ready_to_start
 var take=acting_for(st,key) if live else ""
 if st in ["display","rest","intimidate"] and speed>.1:take=""
 if take!="" and not bull_rig.has_take(take):take=""
 # The procedural rig owns the bull on the ground: travel, turns on the spot, standing and displays.
 # Keep the same foot solver during a mounted spin and an unmounted turn.
 var spinning=st=="carry" and brain.ev_kind=="spin"
 var gait=live and (not caught or spinning) and (bull.position.y<.01 or st=="loom")
 var enabled=gait or take!=""
 if enabled!=bull_rig_active:
  if enabled:bull_rig.reset_contacts()
  bull_rig_active=enabled
  bull_rig.active=enabled
  bull_tree.active=not enabled
  emph.active=not enabled
  arena_take=""
 if take!=arena_take:
  if enabled:bull_rig.switch_take(take)
  arena_take=take
  take_clock=0.0
  if take!="":
   take_duration=maxf(brain.t,.1)
   if st=="intimidate":take_duration=BullMoves.INTIMIDATE[brain.mv.step][1]
   elif st=="carry":take_duration=BullBrain.TELE+BullBrain.ACT
   elif st=="kick":take_duration=BullMoves.KICK_LEN/BullMoves.KICK_SCALE
 var dt=get_physics_process_delta_time()
 # Feed the body's real motion. The rendered yaw adds lean lag and the hook bump to the brain heading,
 # and hoof landings are predicted from this rate.
 var real_w=wrapf(bull.rotation.y-rig_last_yaw,-PI,PI)/dt if rig_last_yaw!=INF else -omega
 rig_last_yaw=bull.rotation.y
 if not enabled:return false
 bull_rig.strike_pose(st if st in BullMoves.STRIKES else "",brain.mv,brain.turn_dir)
 bull_rig.preparing_kick=st in ["kick_setup","kick"]
 bull_rig.windup=st=="windup" or (spinning and brain.ev_t<BullBrain.TELE*.6)
 bull_rig.velocity=hvw*speed
 if st=="evade":
  bull_rig.velocity+=Vector3(brain.step_velocity.x,0,brain.step_velocity.y)*.02
 if st=="shoulder_check":bull_rig.velocity+=Vector3(-hvw.z,0,hvw.x)*brain.mv.side_speed*.02
 bull_rig.yaw_rate=real_w
 bull_rig.accel=hvw*accel
 bull_rig.arousal=brain.alert
 bull_rig.fatigue=brain.fatigue
 # Head carriage is the readable tell: eyes on the player, head low before and during an attack.
 bull_rig.gaze_target=(veeran.position if caught else world(brain.known))+Vector3(0,1.2,0)
 bull_rig.attention=clampf(brain.alert,0,1) if st!="escape" else 0.0
 if st in ["assess","windup","charge"] and brain.blind_t<=0.0:
  bull_rig.attention=maxf(bull_rig.attention,.88 if st=="assess" else 1.0)
 var low=0.0
 match st:
  "windup","intimidate":low=1.0
  "display":low=.75 if brain.after_display=="windup" else .35
  "charge":low=.8
  "stalk","circle":low=.3*brain.alert
 if st=="search" and brain.alert<.5:
  bull_rig.gaze_target=bull.position+hvw.rotated(Vector3.UP,-brain.focus)*3.0+Vector3.UP*1.5
  bull_rig.attention=.9
 if st=="kick_setup":
  low=.36
  bull_rig.attention=.32
 if spinning:
  low=.55
  bull_rig.attention=0.0
 bull_rig.threat=move_toward(bull_rig.threat,low,dt*4.0)
 if take!="":
  take_clock+=get_physics_process_delta_time()
  if st=="carry":take_clock=brain.ev_t
  elif st=="kick":take_clock=brain.mv.et
  bull_rig.queue_arena_take(take,clampf(take_clock/take_duration,0,1))
 return true

func build_bull_tree(master:String):
 # One crossfading Transition node over every bull clip. Library clips are baked on the identical Stride 03 rig.
 var player:AnimationPlayer=bull.get_node("AnimationPlayer")
 var lib=player.get_animation_library("")
 for f in CLIP_FILES:
  if not ResourceLoader.exists(f):
   push_warning("build_bull_tree: missing clip file "+f+", skipping")
   continue
  var n=load(f).instantiate()
  var src:AnimationPlayer=n.get_node_or_null("AnimationPlayer")
  if src==null:
   push_warning("build_bull_tree: no AnimationPlayer in "+f+", skipping")
   n.queue_free()
   continue
  for a in src.get_animation_list():
   if a.begins_with("Delhi") or lib.has_animation(a):continue
   lib.add_animation(a,src.get_animation(a).duplicate())
  n.queue_free()
 var keys={"breathe":master,"load":"ready_stance","dash":"charge","carry":"run"}
 for a in lib.get_animation_list():
  if not a.begins_with("Delhi") and not keys.has(a) and a!="ready_stance" and a!="charge" and a!="run":keys[a]=a
 var tr=AnimationNodeTransition.new()
 tr.input_count=keys.size()
 var root=AnimationNodeBlendTree.new()
 root.add_node("beh",tr)
 var i=0
 for k in keys:
  var an=AnimationNodeAnimation.new()
  an.animation=keys[k]
  var clip=player.get_animation(keys[k])
  clip.loop_mode=Animation.LOOP_LINEAR if (k in ["breathe","load","dash","carry"] or keys[k] in BULL_LOOPS) else Animation.LOOP_NONE
  if k=="breathe":
   an.use_custom_timeline=true
   an.start_offset=60.0/30.0
   an.timeline_length=78.0/30.0
   an.loop_mode=Animation.LOOP_LINEAR
  elif k in ["load","dash","carry"]:
   clip.length={"load":36,"dash":15,"carry":18}[k]/30.0
  root.add_node("a"+str(i),an)
  # Keep fades in real time. Only advance the selected clip at its gait rate.
  var pace_id="pace"+str(i)
  root.add_node(pace_id,AnimationNodeTimeScale.new())
  root.connect_node(pace_id,0,"a"+str(i))
  root.connect_node("beh",i,pace_id)
  pace_paths[k]="parameters/"+pace_id+"/scale"
  tr.set_input_name(i,k)
  i+=1
 root.connect_node("output",0,"beh")
 tr.xfade_curve=Curve.new()
 tr.xfade_curve.add_point(Vector2.ZERO)
 tr.xfade_curve.add_point(Vector2.ONE)
 bull_trans=tr
 tr.xfade_time=.3
 bull_tree=AnimationTree.new()
 bull.add_child(bull_tree)
 bull_tree.anim_player=bull_tree.get_path_to(player)
 bull_tree.tree_root=root
 bull_tree.active=true
 bull_tree.set("parameters/beh/transition_request","breathe")
 bull_key="breathe"
 emph=BullEmphasis.new()
 bull.find_child("Skeleton3D",true,false).add_child(emph)
 emph.influence=1.0

func bull_play(key:String,fade:float=.3,scale:float=1.0):
 if not pace_paths.has(key):
  push_warning("bull_play: unknown clip key '"+key+"', ignoring")
  return
 if key==bull_key and absf(bull_scale-scale)<.01:return
 bull_scale=scale
 if key!=bull_key:
  bull_trans.xfade_time=fade
  bull_tree.set("parameters/beh/transition_request",key)
  bull_key=key
  emph_w=0.0
  emph.clip_time=0.0
  cue_clock=0.0
  cue_fired=0
  emph.set_clip(bull.get_node("AnimationPlayer").get_animation(key if bull.get_node("AnimationPlayer").has_animation(key) else "charge"),EMPH.get(key,{}))
  emph_on=EMPH.has(key)
 bull_tree.set(pace_paths[key],scale)

const CUES={"paw_ground":[["hoof",.30],["hoof",.62],["hoof",.94]],"scrape_ground":[["hoof",.35],["hoof",.7]],"snort":[["vapor",.35],["vapor",.8]],"head_lower_raise":[["head",.5]],"head_toss":[["vapor",.3]],"horn_sweep":[["hoof",.35]]}
func root_fx(dt:float):
 # Rooting: head down, horns dig, soil is thrown and the front hoof scrapes. Beats every 0.2 s.
 if brain==null or brain.st!="display" or not brain.root_mode:
  root_clock=0.0
  root_beat=0
  return
 root_clock+=dt
 var sk=bull_skel
 var hp=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("head")).origin
 while root_clock>=.18*root_beat+.12:
  root_beat+=1
  var ground=Vector3(hp.x+hvw.x*.5,.05,hp.z+hvw.z*.5)
  soil.process_material.direction=Vector3(-hvw.x*.6,1.0,-hvw.z*.6)
  kick(soil,ground)
  if root_beat%2==0:
   var fh=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("fN_hoof")).origin
   kick(hoofdust,Vector3(fh.x,.06,fh.z))
  if root_beat%2==1:kick(puff,ground+Vector3(0,.15,0))
  if root_beat%3==0:kick(burst,ground+Vector3(hvw.x*.2,.1,hvw.z*.2))

func cue_tick(dt:float):
 root_fx(dt)
 # Dust and breath cues make pitch-only motions readable from the high game camera.
 if bull_rig_active or brain==null or not CUES.has(bull_key) or not (brain.st in ["display","intimidate"]):return
 cue_clock+=dt*bull_scale
 var list=CUES[bull_key]
 while cue_fired<list.size() and cue_clock>=list[cue_fired][1]:
  var kind=list[cue_fired][0]
  cue_fired+=1
  var sk=bull_skel
  if kind=="hoof":
   kick(hoofdust,sk.global_transform*sk.get_bone_global_pose(sk.find_bone("fN_hoof")).origin+Vector3(0,.08,0))
  elif kind=="head":
   kick(puff,sk.global_transform*sk.get_bone_global_pose(sk.find_bone("head")).origin+Vector3(hvw.x*.35,-.55,hvw.z*.35))
  else:
   kick(vapor,sk.global_transform*sk.get_bone_global_pose(sk.find_bone("head")).origin+Vector3(hvw.x*.55,-.35,hvw.z*.55))

func start_mv(key:String,scale:float=1.0):
 if not bull.get_node("AnimationPlayer").has_animation(key):return
 mv_key=key
 mv_scale=scale
 mv_t=bull_clip_len(key)/maxf(scale,.1)
 mv_total=mv_t
 if key=="sudden_brake":kick(burst,bull.position+Vector3(0,.1,0))
 mv_log[key]=mv_log.get(key,0)+1

func emph_tick(dt:float):
 emph_w=move_toward(emph_w,1.0 if emph_on else 0.0,dt/.25)
 emph.weight=smoothstep(0,1,emph_w)
 emph.clip_time+=dt*bull_scale

func bull_clip_len(key:String)->float:
 var n=bull.get_node("AnimationPlayer")
 return n.get_animation(key).length if n.has_animation(key) else 1.0


func load_scene_guarded(path:String)->Node3D:
 # Asset-swap safety (e.g. Kangayam): a missing scene must not crash _ready.
 if not ResourceLoader.exists(path):
  push_error("arena: missing scene "+path+", using empty placeholder")
  return Node3D.new()
 var res=load(path)
 if res==null:
  push_error("arena: failed to load "+path+", using empty placeholder")
  return Node3D.new()
 return res.instantiate()

func _ready():
 practice_mode=ArenaPractice.practice
 ArenaPractice.practice=false
 hold_only=ArenaPractice.hold_only
 duel_only=ArenaPractice.duel_only
 ease_curve.add_point(Vector2(0,0),0,0)
 ease_curve.add_point(Vector2(1,1),2.0,0)
 field()
 make_doors()
 bull=load_scene_guarded("res://rigs/bull_rig.glb")
 add_child(bull)
 bull.scale=Vector3.ONE*1.49
 var master="Delhi • Rig | Walk 1–48  Idle 61–138"
 var morph=JSON.parse_string(FileAccess.get_file_as_string("res://morph.json"))
 morph_tracks(bull,master,morph.idle)
 morph_tracks(bull,"charge",morph.charge)
 morph_tracks(bull,"run",morph.run)
 bout=ArenaMatch.current if ArenaPractice.drill=="" and not practice_mode else null
 card=bout.bull() if bout!=null else GameState.assigned_bull()
 bull_uyir={"udal":int(card.udal),"iyal":int(card.iyal),"arivu":int(card.arivu),"uravu":int(card.uravu)}
 speed_mult=GameState.charge_speed_mult(bull_uyir)*(.92+.16*float(card.get("speed",50))/100.0)
 # Trained skills and worn gear. An untrained player with no gear plays at exactly 1.0.
 run_mult=1.0+.10*Career.edge("speed")
 grip_mult=(1.0-.35*Career.edge("grip"))*(.90 if Career.player_wears("wraps") else 1.0)
 dodge_cd=DODGE_CD*(1.0-.30*Career.edge("timing"))*(.85 if Career.player_wears("towel") else 1.0)
 horn_window=HORN_WINDOW+Vector2(-.04,.05)*Career.edge("timing")
 rise_time=.7*(1.0-.30*Career.edge("courage"))
 modes=BoutModes.new()
 modes.setup(self,GameState.match_mode if bout==null and not Career.run().is_empty() and ArenaPractice.drill=="" else "catcher",ArenaPractice.drill)
 if modes.owner_mode():
  # The rival has his own skills, not yours.
  run_mult=1.0;grip_mult=1.0;dodge_cd=DODGE_CD;horn_window=HORN_WINDOW;rise_time=.7
 lane_mult=GameState.lane_track_mult(bull_uyir)
 if not practice_mode and not hold_only and not duel_only:GameState.start_arena_round()
 var ev_def=GameState.get_event_by_id(bout.arena_id) if bout!=null else GameState.get_active_event()
 active_event_title=ev_def.title if ev_def!=null else "Vaadi Vaasal"
 if modes.drill!="":active_event_title=str(Career.drill(modes.drill).name)
 ai=BullAI.new(bull_uyir)
 build_bull_tree(master)
 veeran=load_scene_guarded(PlayerV3.path())
 add_child(veeran)
 man_motion=motion_tree(veeran,{"loco":"Idle","sneak":"Walk","brace":"Crouch_Idle","dodge":"Roll","hold":"Push","celebrate":"Dance","fall":"Death01","getup":"GetUp","jump":"Jump_Start","leap":"Jump"})
 veeran.rotation.y=-PI/2
 skin_fix()
 PlayerV3.arena_lift(veeran)
 make_ik()
 fight=FightHud.new()
 fight.setup(self,modes.drill=="" and not hold_only and not duel_only and not modes.owner_mode() and (OS.get_environment("VV_LESSON")=="1" or OS.get_environment("VV_NO_SAVE")!="1"))
 fight.watch(bull_skel,hand_ik.get_skeleton())
 flight=preload("res://rider_flight.gd").new(veeran)
 make_dust()
 power=BullPower.new()
 add_child(power)
 BullMoveset.reload()
 ai_debug=BullAIDebug.new()
 add_child(ai_debug)
 power.rig=rig
 power.setup(bull,dust_tex)
 make_cone()
 overlay=CanvasLayer.new()
 add_child(overlay)
 overlay.add_child(alert_lbl)
 alert_lbl.add_theme_font_size_override("font_size",54)
 alert_lbl.add_theme_color_override("font_outline_color",pal.color("ink"))
 alert_lbl.add_theme_constant_override("outline_size",10)
 alert_lbl.size=Vector2(80,70)
 alert_lbl.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 alert_lbl.visible=false
 for y in [0,670]:
  var bar=ColorRect.new()
  bar.color=pal.color("ink");bar.color.a=.86
  bar.size=Vector2(1280,50)
  bar.position.y=y
  overlay.add_child(bar)
  var strip=ColorRect.new()
  strip.color=pal.color("gold")
  strip.size=Vector2(1280,3)
  strip.position.y=47 if y==0 else 670
  overlay.add_child(strip)
 for label in [hud,cue]:
  overlay.add_child(label)
  label.position.y=9 if label==hud else 679
  label.size.x=1280
  label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  label.add_theme_font_size_override("font_size",VVTheme.FS_SMALL)
  label.modulate=pal.color("on_accent")
 make_broadcast_ui()
 overlay.add_child(modes)
 overlay.add_child(fight)
 overlay.add_child(meter)
 overlay.add_child(stam)
 overlay.add_child(prompt)
 prompt.text="HOLD"
 prompt.add_theme_font_size_override("font_size",VVTheme.FS_PROMPT)
 prompt.add_theme_color_override("font_color",pal.color("gold"))
 prompt.add_theme_color_override("font_outline_color",pal.color("ink"))
 prompt.add_theme_constant_override("outline_size",10)
 prompt.size=Vector2(200,60)
 prompt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 prompt.visible=false
 stam.position.y=652
 meter.color=pal.color("gold")
 meter.position.y=665
 touch=TouchUI.new()
 touch.grab_pressed.connect(grip_press)
 touch.visible=DisplayServer.is_touchscreen_available() or OS.get_cmdline_user_args().has("--touch") or OS.get_environment("VV_TOUCH")!=""
 overlay.add_child(touch)
 pause_overlay=PauseMenuOverlay.new()
 pause_overlay.visible=false
 pause_overlay.setup(func():_toggle_pause(),func():
  get_tree().paused=false
  get_tree().reload_current_scene(),func():
  if ranked_bout():
   forfeit()
   leave_arena(bout.return_screen)
  else:leave_arena("home" if modes.drill=="" else "training"))
 pause_overlay.ranked=ranked_bout()
 overlay.add_child(pause_overlay)
 if hold_only:start_on_hump()
 elif duel_only:start_duel()
 draw_game(Vector2.ZERO)

func make_ik():
 # Arm IK on the existing Veeran skeleton. Targets ride the hump bone of the bull.
 var sk:Skeleton3D=veeran.find_child("Skeleton3D",true,false)
 bull_skel=bull.find_child("Skeleton3D",true,false)
 setup_bull_locomotion()
 hump_bone=bull_skel.find_bone("hump")
 hold_pose=HoldPose.new()
 bull_skel.add_child(hold_pose)
 struggle.hoof.connect(hoof_fx)
 struggle.stomp.connect(stomp_fx)
 struggle.slam.connect(slam_fx)
 struggle.rage=duel.rage
 duel.hoof.connect(hoof_fx)
 duel.stomp.connect(stomp_fx)
 duel.dirt.connect(dirt_fx)
 hand_ik=ArmIK.new()
 sk.add_child(hand_ik)
 bull_skel.skeleton_updated.connect(func():
  place_grip()
  solved_hump=hand_ik.hump.origin
  if caught:
   var seen=struggle.root(b,brain.h).affine_inverse()*solved_hump
   struggle.hump_seen=struggle.hump_seen.lerp(seen,.35)
   hang(solved_hump-struggle.hump_at))
 for i in 2:
  var side=["_l","_r"][i]
  var mk=Node3D.new()
  mk.name="HandMark"+str(i)
  add_child(mk)
  hand_mark.append(mk)
  hand_ik.add_arm("upperarm"+side,"lowerarm"+side,"hand"+side,mk,Vector3(0,-1,-.35))
 hand_ik.influence=0.0
 hand_ik.active=false

func grip_ik(dt:float):
 var catching=caught
 # Keep the lead arm up until the jump has brought the hump within reach.
 var approach=catching and jump_t>.19
 var flying:bool=leap.phase=="air"
 if focusing and not reaching:
  var side_to_bull=(b-p).normalized()
  ready_hand=1 if side_to_bull.x>=0 else 0
 reaching=focusing
 var prepare=focusing or approach or flying
 if catching:
  # The hands are already there from the flight. The body follows over 0.32 s.
  if not approach:clasp_t=minf(.32,clasp_t+dt)
  grip_w=smoothstep(0,.32,clasp_t)
 else:
  clasp_t=0.0
  grip_w=move_toward(grip_w,0.0,dt/.14)
 ready_w=move_toward(ready_w,1.0 if prepare else 0.0,dt/(.13 if prepare else .14))
 var any=minf(1.0,grip_w+ready_w)
 hand_ik.active=(any>.001 or hand_ik.body_w>0.0) and not flight.active
 hand_ik.influence=1.0 if catching and grip_w>.001 else smoothstep(0,1,any)
 hand_ik.lead=ready_hand
 hand_ik.prepare=1.0-grip_w
 hand_ik.clasp=grip_w
 if catching and leapt:
  # The hands arrived on the hump in the air. They do not draw back.
  hand_ik.influence=1.0
  hand_ik.prepare=0.0
 if flying:
  hand_ik.active=true
  hand_ik.influence=smoothstep(0,.7,leap.u)
  hand_ik.prepare=(1.0-smoothstep(.1,.95,leap.u))
  ready_w=1.0
 if hand_ik.body_w>0.0 and not catching:
  hand_ik.influence=1.0
  hand_ik.clasp=hand_ik.body_w
 # Eyes and chest follow the hump from the approach to the settle.
 hand_ik.gaze_w=move_toward(hand_ik.gaze_w,1.0 if flying or (catching and settle>0) else 0.0,dt/.12)
 hand_ik.gaze=bull_skel.global_transform*bull_skel.get_bone_global_pose(hump_bone).origin
 hand_ik.forward=Vector3(sin(veeran.rotation.y),0,cos(veeran.rotation.y))
 for i in 2:
  # A weak catch holds with one arm: the far one never gets there. It comes on only if he survives the first moment.
  var far:=1.0
  if i!=hand_pick:
   if flying and leap.kind=="weak":far=1.0-smoothstep(0.0,.6,leap.u)
   elif catching and grip_weak>0:far=1.0-smoothstep(0.0,.35,grip_weak)
  # Hand by hand: the far hand goes first, the near one last.
  if hand_ik.body_w>0.0 and not catching:far=0.0
  if catching:far*=1.0-smoothstep(0.0 if i!=hand_pick else .45,.55 if i!=hand_pick else 1.0,hand_peel)
  hand_ik.arms[i].w=far
 if catching or flying:place_grip()

# The render pose includes the bull's shoulder and spine modifiers. Both
# arms and the torso need the same frame, particularly on a fast turn.
func place_grip():
 if not caught and leap.phase!="air":return
 var side=side_lock
 var frame=bull_skel.global_transform
 var hump=frame*bull_skel.get_bone_global_pose(hump_bone)
 hand_ik.hump=hump
 hand_ik.center=bull.position
 hand_ik.side=side
 var rear=hump*Vector3(.045*side,.176,-.084)
 var front=hump*Vector3(.048*side,.208,.031)
 if hand_ik.hug:
  # Behind and in front of the hump, on its middle line.
  rear=hump*Vector3(.0,.055,-.180)
  front=hump*Vector3(.0,.065,.222)
 var horn=frame*bull_skel.get_bone_global_pose(horn_bone)*horn_local
 var slid=Vector3.ZERO
 var out_way=Vector3(-hvw.z,0,hvw.x)*side
 var far_slide=smoothstep(.34,.66,grip_slip)*(1.0-horn_weight)
 var near_slide=smoothstep(.62,.9,grip_slip)*(1.0-horn_weight)
 hand_ik.near_hand=hand_pick
 hand_ik.along=hvw
 hand_ik.power=horn_weight
 var brace=hump*Vector3(-side*.046,.195,-.014)
 # Slide the grip down the near slope as the hump rises.
 var outward=Vector3(-hvw.z,0,hvw.x)*side
 var depth=clampf(rear.y-1.55,0,.30)
 hand_ik.shift=(outward*(.075+depth*.36)-Vector3.UP*depth)*(1.0-horn_weight)
 if hand_ik.hug:
  hand_ik.shift=Vector3.ZERO
  outward=Vector3.ZERO
 hand_mark[hand_pick].global_position=rear.lerp(brace,horn_weight)+hand_ik.shift
 # The hump is wider at the front, so the front hand sits further out.
 hand_mark[1-hand_pick].global_position=front.lerp(horn,horn_weight)+hand_ik.shift+Vector3.UP*.095*sin(PI*horn_weight)+outward*.04*(1.0-horn_weight)
 if caught:
  # A slipping grip shows: first the far hand slides down the hump, then the near one.
  hand_mark[1-hand_pick].global_position+=(out_way*.10-Vector3.UP*.17)*far_slide
  hand_mark[hand_pick].global_position+=(out_way*.09-Vector3.UP*.14)*near_slide

func horn_open()->bool:
 return false      # the horn grab is not part of the struggle

func horn_tick(dt:float,move:Vector2,pressed:bool):
 pressed=false      # two counters only during a hold
 horn_left=maxf(0,horn_left-dt)
 horn_miss=maxf(0,horn_miss-dt)
 if not caught:
  horn_left=0
  horn_weight=0
  horn_miss=0
  return
 if brain.ev_kind=="":
  horn_tried=false
 elif pressed and not horn_tried and horn_left<=0:
  var perfect=horn_open() and move.length()>.3 and move.normalized().dot(brain.threat_vec)>.86
  horn_tried=true
  if perfect:
   horn_left=.93
   horn_counters_hit+=1
   stamina=minf(1,stamina+.22)
  else:
   horn_miss=.46
   horn_counters_missed+=1
   stamina-=.12
 horn_weight=smoothstep(0,1,clampf(minf(.93-horn_left,horn_left)/.27,0,1))

func skin_fix():
 # Stylised animated-film reskin (docs/ART_BIBLE.md, docs/RIG_AUDIT.md):
 # procedural vertex-colour repaint + wrap/rim shader, garland/bandana.
 # Rig, Bull Engine and blend shapes untouched.
 Wardrobe.dress_bull(bull,GameState.assigned_bull())
 Wardrobe.dress_player(veeran,[] if modes!=null and modes.owner_mode() else GameState.career.get("player_worn",[]))

func dust_node(amount:int,life:float,size:float,vel:Vector2,alpha:float,one_shot:bool=false,tint:Color=Color(.93,.66,.38)):
 var d=GPUParticles3D.new()
 var q=QuadMesh.new()
 q.size=Vector2.ONE*size
 var m=StandardMaterial3D.new()
 m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 m.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES
 m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 m.vertex_color_use_as_albedo=true
 m.albedo_texture=dust_tex
 q.material=m
 d.draw_pass_1=q
 d.amount=amount
 d.lifetime=life
 d.one_shot=one_shot
 d.explosiveness=.9 if one_shot else 0.0
 d.emitting=false
 d.local_coords=false
 d.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 d.visibility_aabb=AABB(Vector3(-4,-1,-4),Vector3(8,4,8))
 var pm=ParticleProcessMaterial.new()
 pm.direction=Vector3(0,1,0)
 pm.spread=55
 pm.initial_velocity_min=vel.x
 pm.initial_velocity_max=vel.y
 pm.gravity=Vector3(0,-.5,0)
 pm.damping_min=1.4
 pm.damping_max=2.2
 pm.scale_min=.7
 pm.scale_max=1.3
 var grow=Curve.new()
 grow.min_value=0.0
 grow.max_value=2.0
 grow.add_point(Vector2(0,.35))
 grow.add_point(Vector2(1,1.5))
 var gtex=CurveTexture.new()
 gtex.curve=grow
 pm.scale_curve=gtex
 var g=Gradient.new()
 g.set_color(0,Color(tint,alpha))
 g.set_color(1,Color(tint,0))
 var ramp=GradientTexture1D.new()
 ramp.gradient=g
 pm.color_ramp=ramp
 pm.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
 pm.emission_sphere_radius=.28
 d.process_material=pm
 add_child(d)
 return d

func make_cone():
 # Awareness cone on the ground: shows where the bull is looking. Built once per bull.
 var half=BullBrain.new(ai,1.0).cone
 var sight=BullBrain.new(ai,1.0).sight
 var st_=SurfaceTool.new()
 st_.begin(Mesh.PRIMITIVE_TRIANGLES)
 var seg=14
 for i in seg:
  var a0=-half+2.0*half*i/seg
  var a1=-half+2.0*half*(i+1)/seg
  st_.add_vertex(Vector3.ZERO)
  st_.add_vertex(Vector3(sin(a1),0,cos(a1)))
  st_.add_vertex(Vector3(sin(a0),0,cos(a0)))
 cone_mat=StandardMaterial3D.new()
 cone_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 cone_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 cone_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 cone_mesh=MeshInstance3D.new()
 cone_mesh.mesh=st_.commit()
 cone_mesh.material_override=cone_mat
 cone_mesh.scale=Vector3.ONE*sight*.02
 cone_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 cone_mesh.visible=false
 add_child(cone_mesh)

func make_dust():
 var gt=GradientTexture2D.new()
 gt.fill=GradientTexture2D.FILL_RADIAL
 gt.fill_from=Vector2(.5,.5)
 gt.fill_to=Vector2(.5,0)
 gt.width=64
 gt.height=64
 var gr=Gradient.new()
 gr.set_color(0,Color(1,1,1,.9))
 gr.set_color(1,Color(1,1,1,0))
 gt.gradient=gr
 dust_tex=gt
 bull_dust=dust_node(26,.8,.9,Vector2(.5,1.4),.34)
 man_dust=dust_node(14,.55,.5,Vector2(.3,.9),.3)
 puff=dust_node(16,.5,.5,Vector2(.8,1.8),.38,true)
 burst=dust_node(34,.9,.9,Vector2(1.2,3.0),.46,true)
 # Hold dust is the colour of the lit sand and stays thin: it must not hide the two bodies.
 sand_puff=dust_node(12,.7,.75,Vector2(1.4,3.4),.13,true,Color(.86,.74,.47))
 vapor=dust_node(12,.7,.45,Vector2(.5,1.2),.55,true,Color(1,.97,.9))
 for leg in 4:stride_dust.append(dust_node(6,.36,.32,Vector2(.65,1.55),.32,true))
 for leg in 4:
  # Sand clods: heavy, thrown, they fall back.
  var c=dust_node(22,.75,.17,Vector2(2.4,6.0),1.0,true,Color(.62,.36,.17))
  c.process_material.gravity=Vector3(0,-9.8,0)
  c.process_material.damping_min=.1
  c.process_material.damping_max=.4
  c.process_material.spread=24
  c.process_material.scale_curve=null
  c.process_material.emission_sphere_radius=.12
  clods.append(c)
 hoofdust=dust_node(14,.55,.55,Vector2(.7,1.7),.5,true)
 soil=dust_node(48,.9,.5,Vector2(2.6,5.2),.95,true,Color(.33,.18,.08))
 soil.process_material.gravity=Vector3(0,-9.0,0)
 soil.process_material.damping_min=.2
 soil.process_material.damping_max=.5
 soil.process_material.spread=70
 soil.process_material.scale_curve=null
 soil.process_material.emission_sphere_radius=.18

func kick(node:GPUParticles3D,pos:Vector3):
 node.global_position=pos
 node.restart()
 node.emitting=true

func grip_press():
 if paused or brain==null or round_done():return
 if not caught and fall_t<=0 and getup_t<=0:
  catch_buffer=.62
  leap.press()

func _toggle_pause():
 if round_done() or result_shown:return
 paused=not paused
 for actor in [bull,veeran]:
  if is_instance_valid(actor):actor.process_mode=Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
 get_tree().paused=paused
 if pause_overlay:
  pause_overlay._subview="main"
  pause_overlay._rebuild()
  pause_overlay.visible=paused

func _input(event):
 if pause_overlay and pause_overlay.visible:return
 if event is InputEventKey and event.pressed and not event.echo:
  if modes.owner_mode():
   ready_to_start=false if event.keycode==KEY_SPACE else ready_to_start
   modes.owner_key(event.keycode)
  else:
   if event.keycode==KEY_SPACE:
    ready_to_start=false
    fight.used("leap")
    grip_press()
   if event.keycode==KEY_SHIFT:
    dodge_buf=.15
    fight.used("dodge")
  if event.keycode==KEY_R and not result_shown and not ranked_bout():
   if hold_only:start_on_hump()
   elif duel_only:start_duel()
   else:get_tree().reload_current_scene()
  if event.keycode==KEY_P or event.keycode==KEY_ESCAPE:_toggle_pause()

# He chooses to step off. No fall. The grip starts again from zero.
func let_go():
 if caught:release_hold=true

func hump_point()->Vector3:
 return bull_skel.global_transform*bull_skel.get_bone_global_pose(hump_bone).origin

# From him to his place beside the hump.
func beside_gap()->float:
 var n=leap.left_of(brain.hv())
 var s=signf((p-b).dot(n))
 return p.distance_to(b+duel.ahead(.4)+n*(s if s!=0 else 1.0)*leap.SIDE_OUT)

# Space before the catch. A real opening within reach: he leaps on. Anything else fails, and the bull answers.
func duel_leap(dt:float,move:Vector2):
 if leap.age<0.0:return
 var hv=brain.hv()
 if leap_ready():
  leap.assist=60.0
  leap.commit(p,vel.limit_length(SPRINT_V),b,hv)
  begin_leap()
  return
 leap.age+=dt
 # In the roll he may press early. On his feet a press counts at once, so that mashing does not find the moment.
 var wait=.30 if dash>0 or duel.is_open() else .05
 if leap.age<wait or dash>.12:return
 leap.assist=38.0
 var near=p.distance_to(b)<200.0
 if leap.horn_side(p,b,hv) and near and leap.try_start(0.0,p,vel,b,hv,duel.vel*50.0,false,false):
  begin_leap()
  return
 var way=(b-p).normalized() if near else (move.normalized() if move.length()>.1 else (vel.normalized() if vel.length()>20 else Vector2(sin(veeran.rotation.y),cos(veeran.rotation.y))))
 leap.hop(p,vel.limit_length(SPRINT_V),way)
 leap.side=signf((p-b).dot(leap.left_of(hv))) if (p-b).dot(leap.left_of(hv))!=0 else 1.0
 begin_leap()
 duel.refuse(brain,p)

# The marker: a leap from here reaches the hump.
func leap_ready()->bool:
 if caught or brain==null or round_done() or leap.active() or fall_t>0 or getup_t>0:return false
 if brain.duel!=null:return duel.on(brain) and duel.is_open() and not leap.horn_side(p,b,brain.hv()) and beside_gap()<=leap.reach(maxf(vel.length(),RUN_V))-4.0
 if dash>0:return false
 if brain.st in ["emerge","brake","calm","carry","kick","toss"] or not brain.catchable(p):return false
 var hv=brain.hv()
 var s=signf((p-b).dot(leap.left_of(hv)))
 return p.distance_to(b+leap.left_of(hv)*(s if s!=0 else 1.0)*leap.SIDE_OUT)<=leap.reach(vel.length())

func ranked_bout()->bool:
 return bout!=null and bout.ranked

# The player gives up a ranked bout: a loss, reported once. ArenaMatch.finish() ignores a second call.
func forfeit():
 if not ranked_bout() or not bout.result.is_empty():return
 rules.quit()
 if brain!=null:BullProfile.store(bout.bull_profile,brain,"escaped")
 bout.finish(rules.result())

func _notification(what):
 if what==NOTIFICATION_WM_CLOSE_REQUEST:forfeit()

func refereed()->bool:
 return modes.drill=="" and not practice_mode

func round_done()->bool:
 return outcome!=""

func axis(a,c):
 # The place of the key counts too, so that WASD works with a Tamil or other layout.
 return float(Input.is_key_pressed(a) or Input.is_key_pressed(c) or Input.is_physical_key_pressed(a))

func _physics_process(dt):
 if paused:return
 var pf=BullPerf.t0()
 _physics_body(dt)
 BullPerf.add("arena.physics",pf)

func _physics_body(dt):
 emph_tick(dt)
 cue_tick(dt)
 in_zone=false
 if round_done():
  over_t+=dt
  # The bull runs out before the result. It never takes longer than the limit in the rules.
  var leaving=outcome=="escaped" and not brain.escaped and over_t<rules.num("escape_view_seconds")
  if duel_only and over_t>4.0:
   start_duel()       # the test goes on: a new duel after a win
   return
  if over_t>1.5 and not leaving and not result_shown and not hold_only and not duel_only:show_result()
  if not is_inside_tree():return
  if outcome=="escaped" and launch_t<=0:
   vel=vel.move_toward(Vector2.ZERO,560.0*dt)
   p=(p+vel*dt).clamp(Vector2(30,0),Vector2(830,490))
  if brain!=null and (brain.st=="escape" or brain.duel!=null and duel.act=="spent" and duel.on(brain)):brain.tick(dt,p,true);b=brain.b
  draw_game(Vector2.ZERO)
  return
 var move=Vector2(axis(KEY_D,KEY_RIGHT)-axis(KEY_A,KEY_LEFT),axis(KEY_S,KEY_DOWN)-axis(KEY_W,KEY_UP)).normalized()
 if touch.move.length()>0:move=touch.move
 if move.length()>.1:fight.used("move")
 move=BroadcastCam.screen_to_world(move)
 var grip=Input.is_key_pressed(KEY_SPACE) or touch.grip
 dodge_buf=maxf(0.0,dodge_buf-dt)
 var dodge_edge=touch.take_dash() or dodge_buf>0
 if modes.owner_mode():
  # The AI plays Veeran. The person at the keys helps the bull (bout_modes.gd).
  var ai_in=modes.pilot(dt)
  move=ai_in.move
  grip=ai_in.grip
  dodge_edge=ai_in.dodge
 horn_tick(dt,move,dodge_edge)
 grip_weak=maxf(0.0,grip_weak-dt)
 settle=maxf(0.0,settle-dt)
 if caught:dodge_buf=0
 var dash_pressed=dodge_edge
 var sprint=touch.sprint      # the AI rival and the tests only
 if modes.owner_mode():sprint=brain!=null and brain.st in ["escape","recover","brake"]
 sneaking=false
 # Every kind of grip input counts as a press when it starts: key, touch button, AI rival.
 if grip and not grip_was and not caught and in_duel():leap.press()
 grip_was=grip

 if ready_to_start:
  if grip or move.length()>0 or Input.is_key_pressed(KEY_SPACE):
   ready_to_start=false
  else:
   draw_game(move)
   return
 if not started:
  # No await in _physics_process: count the startup delay down in ticks so
  # match_time/input cannot run before begin_emerge() (startup race, P0).
  if startup_delay>0.0:
   if startup_t<0.0:startup_t=startup_delay
   startup_t-=dt
   if startup_t>0.0:
    draw_game(move)
    return
  started=true
  begin_emerge()
 match_time+=dt
 if refereed() and not duel_only:
  var left=rules.time_left()
  rules.clock(dt,caught)
  if left>30.0 and rules.time_left()<=30.0:announce("30 SECONDS","The bull wins when time runs out")
  # A held rider is thrown off below. Otherwise the bull simply runs out.
  if rules.reason=="time_up" and not caught and launch_t<=0:
   leap.reset()
   outcome="escaped"
   announce("TIME UP","The bull was not held")
   brain.begin_escape()
   draw_game(Vector2.ZERO)
   return
 dash=maxf(0,dash-dt)
 if dash<=0 and not caught:stumble=maxf(0.0,stumble-dt/.75)
 cooldown=maxf(0,cooldown-dt)
 if dash_pressed and cooldown<=0 and dash<=0 and not caught and not leap.active() and fall_t<=0 and getup_t<=0:
  dash=DODGE_T
  duel.dodged=0.0
  if in_duel():duel.rage.gain("dodge")
  dodges_performed+=1
  cooldown=DODGE_T+dodge_cd
  dodge_buf=0.0
  # Direction: the stick, else a sidestep away from the bull's line, else straight ahead.
  if move.length()>.1:dodge_dir=move.normalized()
  elif brain!=null and brain.st!="emerge":
   var hn=brain.hv()
   var nn=Vector2(-hn.y,hn.x)
   var sd=signf((p-b).dot(nn))
   dodge_dir=nn*(sd if sd!=0 else 1.0)
  elif vel.length()>10:dodge_dir=vel.normalized()
 var el=DODGE_T-dash
 dodge_inv=dash>0 and el>=DODGE_INV.x and el<=DODGE_INV.y
 var down=fall_t>0 or getup_t>0
 catch_buffer=maxf(0,catch_buffer-dt)
 cut_t=maxf(0,cut_t-dt)
 if down or dash>0:
  cut_t=0
  if down:catch_buffer=0
  # Space in a dodge is not lost: he leaps out of the roll.
  if down or brain.duel==null:leap.reset()
 elif brain.duel==null and not caught and modes.drill not in ["sprint","care"] and (catch_buffer>0 or (grip and brain.st=="charge")) and cut_t<=0 and cooldown<=0 and not brain.catchable(p) and brain.st not in ["emerge","brake","calm"] and b.distance_to(p)<=BullBrain.GRAB_RADIUS and not leap.active() and vel.dot((b-p).normalized())<100.0:
  # Cut across the charge line. A stick direction chooses either shoulder.
  var normal=brain.hv().orthogonal()
  var choice=move.dot(normal)
  if absf(choice)<.2:choice=(p-b).dot(normal)
  cut_side=1.0 if choice>=0 else -1.0
  var landing=p+normal*cut_side*87
  if landing.x<30 or landing.x>830 or landing.y<30 or landing.y>460:cut_side=-cut_side
  cut_t=.38
  cooldown=.74
  catch_buffer=.60
 if cut_t>0 and catch_buffer>0:leap.press()
 if caught or leap.active():
  if caught:vel=Vector2.ZERO
 elif struggle.free:tumble(dt)
 elif fall_t>0:
  if launch_t>0:launch_step(dt)
  else:
   vel=vel.move_toward(Vector2.ZERO,(560.0 if thrown else 900.0)*dt)
   p=(p+vel*dt).clamp(Vector2(30,0),Vector2(830,490))
 else:
  if cut_t>0:
   var forward=brain.hv()
   var flank=forward.orthogonal()*cut_side
   var gap=p-b
   var across=clampf((88-gap.dot(flank))*8,0,420)
   var close=clampf((gap.dot(forward)-36)*2.6,0,255)
   vel=vel.move_toward(flank*across-forward*close,4400*dt)
  elif dash>0:
   var k=clampf(1.0-el/DODGE_T,0,1)
   # He drives off the outside foot: the run turns into the roll over 0.05 s.
   vel=vel.lerp(dodge_dir*DODGE_V*(.15+.85*k*k),clampf(.18+el/.05,0,1))
   if dodge_inv and brain.gore_open and b.distance_to(p)<62:trip(.6)
  else:
   var tv=move*(SNEAK_V if sneaking else (SPRINT_V if sprint else RUN_V)*run_mult)
   var rate=ACC if tv.length()>.1 else DEC
   # A sharp change at speed: he plants a foot, sheds speed, then drives the new way.
   if tv.length()>.1 and vel.length()>170 and vel.normalized().dot(tv.normalized())<-.2 and plant_t<=0:plant_t=.14
   plant_t=maxf(0.0,plant_t-dt)
   if recovering_step:
    rate=315.0
    if vel.length()<28 or move.length()>.1:recovering_step=false
   if vel.dot(tv)<0 and vel.length()>60:rate=DEC*1.2
   if plant_t>0:rate=2100.0
   rate*=1.0-.55*stumble
   vel=vel.move_toward(tv,rate*dt)
   if move.length()>.1:walked+=vel.length()*.02*dt
  p=(p+vel*dt).clamp(Vector2(30,0),Vector2(830,490))
 # --- bull
 noise_r=clampf(vel.length()*(.4 if vel.length()<=130.0 else .62),0.0,260.0) if not caught else 0.0
 if caught:
  brain.grip_side=side_lock
  brain.balance_loss=maxf(imbalance,1.0-stamina)
  brain.horn_grip=horn_weight>.5
 # The bull reads the player's action through its reaction delay (bull_tactics.gd).
 brain.player_action=BullMoveset.classify(brain,p,move,vel,dash>0,dodge_dir,grip and not caught,caught)
 brain.struggle=struggle
 duel.easy=fight.lesson!=""
 duel.leaping=leap.active() and leap.kind=="clean"
 if not in_duel():duel.open=0.0       # an opening ends with the catch
 if duel_only and brain.let_be=="escape":brain.let_be="back_off"
 if fight.lesson!="" and brain.duel==null:
  # First bout: a slow bull that does not attack until the leap is learned.
  brain.speed_mult=speed_mult*.55
  brain.mv.recovery=maxf(brain.mv.recovery,.5)
 else:brain.speed_mult=speed_mult
 var pt=BullPerf.t0()
 if modes.leads():modes.lead_bull(dt,p)
 else:brain.tick(dt,p,down,noise_r,move)
 modes.after_tick(dt)
 BullPerf.add("brain.tick",pt)
 if ai_debug.visible:
  ai_debug.note_action(brain.player_action)
  ai_debug.refresh(brain,caught)
 b=brain.b
 if caught:
  # The man on the hump. Everything he feels comes from how the bull moved in this tick.
  struggle.man_tick(dt,b,brain.h,grip)
  stamina=struggle.grip
  imbalance=1.0-struggle.held
  horn_cd=maxf(0.0,horn_cd-dt)
  if struggle.horns and horn_cd<=0.0 and held_for>.4 and fight.touching("horn") and struggle.balance<.25:
   horn_cd=1.1
   struggle.horn_hit()
   Audio.thud(.8)
   if struggle.grip<=0.0:fight.fell("horn")
  while struggle.jumps>jumps_seen:
   jumps_seen+=1
   if refereed():rules.move_ended("buck",true)
  hold_breath(dt,maxf(struggle.tired,duel.rage.value))
 elif in_duel():hold_breath(dt,duel.rage.value)
 b=brain.b
 for ev in brain.events:
  if ev=="skid":kick(burst,bull.position+Vector3(0,.1,0))
  elif ev=="dust_burst":
   kick(puff,bull.position+Vector3(0,.15,0))
   if in_duel():
    for i in 2:hoof_fx(i+2,1.0)
   else:power.release(bull.position)
  else:move_fx(ev)
 brain.events.clear()
 if brain.st=="emerge":
  # Clear the horns before launch and wait for the hind hooves to pass.
  door_open(-1,smoothstep(0,.24,.24-brain.t)*(1.0-smoothstep(15,145,b.x)))
 else:
  door_open(-1,0)
 var hvp=brain.hv()
 var rel=p-b
 if leap.active():
  if rules.over() and brain.escaped:leap.reset()
  else:
   var bull_v=hvp*brain.spd
   if in_duel():
    var left=maxf(leap.dur-leap.t,.02) if leap.phase=="air" else .4
    bull_v=duel.ahead(left)/left
   var result:String=leap.step(dt,p,b,hvp,bull_v)
   p=leap.at.clamp(Vector2(30,0),Vector2(830,490))
   vel=leap.vel
   if result=="horn" and not fight.touching():result=""      # not yet: no touch, no fall
   if result!="":
    if result=="horn":leap.reset()
    end_leap(result)
 elif not caught and not down and dash<.12 and not rules.over() and modes.drill not in ["sprint","care"] and (in_duel() or brain.st not in ["emerge","calm","carry","kick","toss"]) and (cut_t<=0 or not leap.horn_side(p,b,hvp)):
  if in_duel():duel_leap(dt,move)
  elif leap.try_start(dt,p,vel,b,hvp,hvp*brain.spd,grip,brain.catchable(p)):begin_leap()
 var contact=separate_body(hvp) if not caught and not leap.active() and launch_t<=0 and not struggle.free else false
 rel=p-b
 if caught:
  p=b
  if not release_hold:
   # The hold needs no key. It ends by a win, by a throw, or because he steps off.
   hold+=dt
   held_for+=dt
   best_hold=maxf(best_hold,hold)
   best_events=maxi(best_events,brain.survived)
   if brain.survived>prev_brain_survived:
    moves_survived_total+=brain.survived-prev_brain_survived
    prev_brain_survived=brain.survived
   grip_slip=move_toward(grip_slip,maxf(imbalance*.5,1.0-stamina),dt*1.4)
   if refereed() and jump_t<=0:
    rules.grip_tick(dt,b.distance_to(grip_from)*.02)
   grip_from=b
   if refereed() and brain.escaped:rules.left_zone()
   if hold_only or duel_only:
    brain.escaped=false
   var lost=struggle.lost(dt)
   if hold_only and not lost:pass      # the hold test goes on after a win
   elif refereed() and not hold_only and rules.winner==MatchRules.VEERAN:
    caught=false
    p=b+Vector2(-hvp.y,hvp.x)*side_lock*40
    score=1
    outcome="won"
    brain.start_calm()
    if in_duel_bout():duel.beaten(brain)
   elif refereed() and not hold_only and rules.reason in ["time_up","left_zone"]:
    if rules.reason=="time_up":announce("TIME UP","The bull was not held long enough")
    else:announce("OVER THE LINE","The bull is out of the zone")
    step_off(hvp)
    outcome="escaped"
    brain.begin_escape()
   elif lost or (refereed() and rules.winner==MatchRules.BULL):
    thrown_off()
  else:
   announce("RELEASE","Veeran steps off")
   step_off(hvp)
  if brain.escaped and practice_mode:
   brain.escaped=false
   brain.b=Vector2(360,245)
   brain.go("assess",.5)
  elif brain.escaped and outcome=="":outcome="escaped"
 else:
  prev_brain_survived=0
  in_zone=leap_ready() if brain.duel!=null else brain.catchable(p) and not down
  if brain.duel!=null:
   var kick_hit:bool=duel.act=="kick"
   if not down and not dodge_inv and (not leap.active() or leap.kind=="hop") and launch_t<=0 and duel.hits(brain,p) and fight.touching("hoof" if kick_hit else ""):
    var how="kick" if kick_hit else ("toss" if duel.act in ["launch","charge","brake"] else "flick")
    fight.fell({"toss":"charge","flick":"hook","kick":"kick"}[how])
    duel.hit()
    launch_rider(how)
    moment(how)
    Audio.thud(.9)
    missed=true
  elif brain.gore_open and not down and not dodge_inv and contact and brain.st in ["charge","hook"] and fight.touching():
   # Gored: the charge tosses him, a hook flicks him. The bull keeps hunting after a grace period.
   var gore_kind="toss" if brain.st=="charge" else "flick"
   fight.fell("charge" if brain.st=="charge" else "hook")
   brain.on_gore()
   launch_rider(gore_kind)
   power.power_up()
   moment(gore_kind)
   missed=true
  elif not down and not dodge_inv and BullMoves.strike_hits(brain,p,contact) and fight.touching():
   fight.fell(brain.st)
   brain.hit_flag=true
   brain.learn(brain.st,1.0)
   brain.tactics.event("hit")
   launch_rider("check" if brain.st=="shoulder_check" else "flick")
   moment(brain.st)
   missed=true
  elif BullMoves.kick_hits(brain,p) and not down and not dodge_inv and fight.touching("hoof"):
   fight.fell("kick")
   launch_rider("kick")
   moment("kick")
   missed=true
  if brain.escaped and practice_mode:
   brain.escaped=false
   brain.b=Vector2(360,245)
   brain.go("assess",.5)
  elif brain.escaped and outcome=="":outcome="escaped"
 if outcome!="":
  if brain.escaped and refereed() and not rules.over():rules.left_zone()
  passes=brain.charges
  over_t=0.0
 draw_game(move)

# He leaves the bull on his feet. Never a fall.
func step_off(forward:Vector2):
 release_hold=false
 missed=true
 caught=false
 var clear=Vector2(-forward.y,forward.x)*side_lock
 p=(b+clear*40).clamp(Vector2(30,0),Vector2(830,490))
 vel=forward*minf(115,brain.spd*.72)+clear*(sqrt(630.0*54.0*brain.reach)+25*imbalance)
 # At the rail redirect the recovery stride behind the shoulder.
 var stride_end=p+vel*vel.length()/630.0
 if stride_end!=stride_end.clamp(Vector2(30,0),Vector2(830,490)):
  vel=clear*35-forward*sqrt(630.0*88.0*brain.reach)
 recovering_step=true
 trip(.45+.55*imbalance)
 cooldown=maxf(cooldown,.24+.3*imbalance)
 brain.release()

# The grip is gone. He leaves at once, with the speed and the direction that the bull gave him.
func in_duel_bout()->bool:return brain.duel!=null and not hold_only

func thrown_off():
 var by_horn:bool=struggle.horns and horn_cd>1.0
 if refereed() and rules.winner=="" and not hold_only and not duel_only:rules.grip_broken()
 var out_v=struggle.let_go(brain.h)
 if not by_horn:fight.fell("thrown_"+struggle.move)
 thrown_count+=1
 fight.hold_over(held_for)
 caught=false
 missed=true
 thrown=true
 jump_t=0.0
 lying=0.0
 fall_t=.4
 p=ground_of(struggle.at[2])
 vel=Vector2(out_v.x,out_v.z)*50.0
 walked=0.0
 BullMoves.rider_down(brain,2.5)
 if in_duel_bout():duel.threw(brain)
 else:brain.loom()
 if not hold_only:announce("THROWN OFF","%.1f seconds on the hump"%held_for)

func ground_of(at:Vector3)->Vector2:
 return Vector2(at.x/.02+420,at.z/.02+245).clamp(Vector2(30,0),Vector2(830,490))

# In the air, then over the sand. The same five masses, now without his hands.
func tumble(dt:float):
 var still=struggle.fall_tick(dt,b,brain.h)
 p=ground_of(struggle.at[2])
 vel=Vector2(struggle.mass_v.x,struggle.mass_v.z)*50.0
 fall_t=maxf(fall_t,.05)
 if not still:return
 lying+=dt
 if lying<.35:return
 # GetUp starts on his back with the head behind him. Turn it to the way he lies.
 var head=struggle.shoulders()-struggle.at[2]
 lie_aim=-Vector2(head.x,head.z).normalized() if Vector2(head.x,head.z).length()>.05 else Vector2(1,0)
 p=(ground_of(struggle.at[2])+lie_aim*28.0).clamp(Vector2(30,0),Vector2(830,490))
 vel=Vector2.ZERO
 struggle.free=false
 body_fade=1.0
 fall_t=0.0
 getup_t=rise_time*1.35
 man_tree.set("parameters/getup/speed/scale",2.4*.7/getup_t)
 BullMoves.rider_down(brain,getup_t+.35)

# The hold test and its restart. No reload: the ring, the bull and the man stay in memory.
func start_on_hump():
 Engine.time_scale=1.0
 slow_ticks=0
 ready_to_start=false
 started=true
 rules=MatchRules.new()
 begin_emerge()
 outcome=""
 over_t=0.0
 score=0
 fall_t=0.0
 getup_t=0.0
 launch_t=0.0
 dash=0.0
 stumble=0.0
 recovering_step=false
 body_fade=0.0
 match_time=0.0
 prev_brain_survived=0
 leap.reset()
 door_open(-1,0)
 brain.b=Vector2(randf_range(330,520),randf_range(190,300))
 brain.h=randf_range(-PI,PI)
 brain.alert=1.0
 brain.events.clear()
 b=brain.b
 var flank=1.0 if randf()<.5 else -1.0
 leap.side=flank
 aim_grip(flank)
 struggle.free=false
 p=b
 hold_pose.carry_over(.01)
 start_grip(false)
 clasp_t=.32
 rig.settle(Vector3((b.x-420)*.02,.75,(b.y-245)*.02))
 settle=0.0

# The duel test and its restart. No reload.
func start_duel():
 Engine.time_scale=1.0
 end_duel_body()
 bull_rig.active=false      # his hooves start fresh at the new place
 duel_fresh=true
 slow_ticks=0
 ready_to_start=false
 started=true
 rules=MatchRules.new()
 begin_emerge()
 for k in ["over_t","score","fall_t","getup_t","launch_t","dash","cooldown","stumble","body_fade","match_time","lying","air_h","jump_t"]:set(k,0.0)
 outcome=""
 caught=false
 thrown=false
 struggle.free=false
 recovering_step=false
 prev_brain_survived=0
 leap.reset()
 door_open(-1,0)
 brain.b=Vector2(270,245)
 brain.h=0.0
 brain.spd=0.0
 brain.go("assess",.1)
 brain.events.clear()
 b=brain.b
 p=Vector2(590,245)
 vel=Vector2.ZERO
 rig.duel=1.0
 rig.boom=0.0
 rig.wide=1.3
 rig.settle(world((b+p)*.5)+Vector3.UP*.8)
 for i in 120:rig.ride(1.0/60.0,{"duel":true,"struggle":true,"b":world(b),"p":world(p)})

# --- The running jump and clench. See leap.gd.
func begin_leap():
 recovering_step=false
 cut_t=0
 catch_buffer=0
 aim_grip(leap.side)

# Which flank, and where the hands go. Needed from the start of the flight.
func aim_grip(flank:float):
 side_lock=flank
 hand_pick=0 if side_lock>0 else 1
 horn_bone=bull_skel.find_bone("horn_R" if flank>0 else "horn_L")
 var shaft=Vector3(-.108,1.156,.663) if flank>0 else Vector3(.097,1.156,.63)
 horn_local=bull_skel.get_bone_global_rest(horn_bone).affine_inverse()*shaft

func end_leap(result:String):
 if result=="horn":
  # He came in from the front.
  fight.fell("horn_front")
  var closing=(vel-brain.hv()*brain.spd).length()
  brain.on_gore()
  launch_rider("check" if closing<260.0 else "flick")
  moment("shoulder_check")
  missed=true
 elif result=="miss" or rules.over():
  miss_leap()
 else:
  start_grip(result=="weak")

# He passes the hump. How hard he lands follows from how fast he was going.
func miss_leap():
 missed=true
 cooldown=maxf(cooldown,.7)
 var out=Vector2(-brain.hv().y,brain.hv().x)*leap.side
 var speed_in=maxf(vel.length(),leap.pace)   # how fast he was flying, not only the last tick
 vel=(vel*.6+out*110.0).limit_length(SPRINT_V)
 if speed_in<190.0:
  trip(.85)
 else:
  # Too fast to stay up: he rolls out of it, the faster the further, and comes up unsteady.
  dash=DODGE_T*(.92 if speed_in<320.0 else 1.0)
  dodge_dir=vel.normalized()
  cooldown=DODGE_T+.4
  trip(.7 if speed_in<320.0 else 1.0)

# Contact. The grip starts here, never earlier.
func start_grip(weak:bool):
 caught=true
 leapt=true
 horn_tried=false
 grip_weak=.9 if weak else 0.0
 settle=SETTLE
 release_hold=false
 rider_speed=Vector3.ZERO
 fight.done("leap")
 hump_follow=Vector3.ZERO
 grip_slip=.6 if weak else 0.0
 grips+=1
 rules.grip_started()
 grip_from=brain.b
 grip_grace=.68
 cut_t=0
 catch_buffer=0
 dash=0
 stamina=.55 if weak else 1.0
 thrown=false
 missed=false
 jump_t=0.0
 jump_from=man_prev
 brain.grab()
 held_for=0.0
 jumps_seen=0
 horn_cd=0.0
 body_fade=0.0
 struggle.open_side=refereed() and not hold_only and not duel_only
 struggle.begin(side_lock,brain.hv()*brain.spd*.02)
 if weak:struggle.grip=.6
 struggle.lesson=fight.hold_lesson()
 struggle.man_tick(1.0/120.0,brain.b,brain.h,false)
 if not hold_only:struggle.arrive(man_last+Vector3.UP*.9,Vector3(leap.vel.x,0,leap.vel.y)*.02)
 hang(Vector3.ZERO)
 end_flight_pose()

func end_flight_pose():
 if hold_only:
  hand_ik.previous.clear()
  hand_ik.bend_side.clear()
  hand_ik.trunk_set=false
 hold_pose.carry_over(.16)

# Rounded trunk and tapered neck in the moving bull frame. Radii include
# Veeran’s hips. Horn tips span the head perpendicular to the spine.
func separate_body(forward:Vector2)->bool:
 var axis=forward.rotated(-yaw_off-body_lag)
 var across=Vector2(-axis.y,axis.x)
 var gap=p-b
 var local=Vector2(gap.dot(axis),gap.dot(across))
 var reach=brain.reach
 var tip=Vector2(52*reach,clampf(local.y,-13*reach,13*reach))
 var hit=local.distance_to(tip)<23 and local.x>35
 for i in 2:
  for shape in [Vector3(-34,15,32),Vector3(15,48,25),Vector3(52,52,15)]:
   var center=Vector2(clampf(local.x,shape.x*reach,shape.y*reach),0)
   if shape.x==52:center=Vector2(tip.x,clampf(local.y,-13*reach,13*reach))
   var delta=local-center
   if delta.length()>=shape.z:continue
   var normal=delta.normalized() if delta.length()>.001 else Vector2.DOWN
   local=center+normal*shape.z
   var out=axis*normal.x+across*normal.y
   vel-=out*minf(0,vel.dot(out))
 # A passing animal deflects the runner across the lane, never carries him
 # down the centre line on its horns.
 if hit and brain.st=="escape":
  if not brushed:announce("GLANCING CONTACT","The bull runs past")
  brushed=true
  var sign_y=-1.0 if gap.dot(across)<0 else 1.0
  vel+=across*sign_y*maxf(0,minf(175,brain.spd*.55)-sign_y*vel.dot(across))
 p=(b+axis*local.x+across*local.y).clamp(Vector2(30,0),Vector2(830,490))
 return hit

var jumps_seen=0
var brushed=false
var imbalance=0.0
var grip_slip=0.0
var practice_mode=false
var modes:BoutModes
var run_mult=1.0
var grip_mult=1.0
var dodge_cd=DODGE_CD
var horn_window=HORN_WINDOW
var rise_time=.7
var startup_delay=-1.0

func begin_emerge():
 brain=BullBrain.new(ai,speed_mult)
 brain.configure(card)
 brain.tune.exit_x=420.0+rules.num("legal_zone_exit_metres")*50.0
 brain.counter_lean=rules.num("counter_lean_seconds")
 brain.clip_len=bull_clip_len
 duel.reset()
 if use_duel and modes.drill not in ["sprint","care"]:brain.duel=duel
 b=brain.b
 phase="hunt"
 stamina=1.0
 thrown=false
 missed=false
 hold=0

func show_result():
 if practice_mode:
  result_shown=false
  outcome=""
  score=0
  return
 result_shown=true
 if modes.drill!="":
  Career.finish_drill(modes.drill,modes.amount)
  leave_arena("training")
  return
 var won=score>=1
 var defeat_reason=""
 if won:
  defeat_reason=WIN_TEXT.get(rules.reason,"")
 elif rules.reason=="failed_counters":
  defeat_reason="%d power moves went unanswered and the bull broke free."%rules.failed_counters
 elif rules.reason=="time_up":
  defeat_reason="Time ran out and the bull was still free."
 elif rules.reason=="grip_broken":
  defeat_reason="The bull broke the grip and ran clear."
 elif thrown_count>0:
  defeat_reason="Thrown from the hump before the bull escaped."
 elif knockdowns>0:
  defeat_reason="Knocked down (%d×) and the bull escaped out the far side." % knockdowns
 elif grips>0:
  defeat_reason="Lost grip on the hump and the bull broke away."
 else:
  defeat_reason="Bull escaped without charging." if passes==0 else "Bull escaped after %d charges without a catch." % passes
 if modes.owner_mode():
  # The player owns the bull: an escape is his win.
  won=outcome=="escaped"
  defeat_reason=("No one laid a hand on %s." if grips==0 else "%s broke free and reached the open side.") if won else "The catcher held %s to the end."
  defeat_reason=defeat_reason%str(card.get("name","your bull"))
 if bout!=null:
  # A match from ArenaMatch.begin(): the caller pays and saves. See arena_match.gd.
  if bout.ranked and brain!=null:BullProfile.store(bout.bull_profile,brain,outcome)
  victory_sound(won)
  bout.finish(rules.result())
  leave_arena(bout.return_screen)
  return
 if not result_recorded:
  result_recorded=true
  ArenaMatch.last_result=rules.result()
  # Fold what the bull learned in this bout into its persistent profile before the save.
  if brain!=null:BullProfile.store(card,brain,outcome)
  Career.finish_bout({
   "won":won,
   "reason":defeat_reason,
   "grips":grips,
   "best_hold_secs":best_hold,
   "best_events":best_events,
   # The reward sheet shows moves survived out of a target. Scale it to the real progress of the best grip.
   "hold_events_target":maxi(1,ceili(best_events/maxf(rules.best_progress,.01))),
   "match":rules.result(),
   "moves_survived_total":moves_survived_total,
   "horn_counters_hit":horn_counters_hit,
   "horn_counters_missed":horn_counters_missed,
   "knockdowns":knockdowns,
   "thrown_count":thrown_count,
   "dodges_performed":dodges_performed,
   "passes":passes,
   "duration":match_time,
   "event_id":GameState.active_event_id
  })
  victory_sound(won)
 leave_arena("victory")

const WIN_TEXT={"grip_metres":"Held the hump for the full distance.","grip_seconds":"Held the hump for the full time.","jumps":"Stayed on through every leap."}
func victory_sound(won:bool):
 if won:Audio.play_victory()
 else:Audio.play_defeat()

func leave_arena(screen:String):
 if screen!="training" and pause_overlay.visible:pause_overlay.visible=false
 get_tree().paused=false
 ArenaPractice.drill=""
 Engine.set_meta("revamp_start",screen)
 if get_tree().current_scene==self:get_tree().change_scene_to_file("res://revamp/main.tscn")

func world(pos):
 return Vector3((pos.x-420)*.02,0,(pos.y-245)*.02)

# The bull says what is coming with its head, before its body moves.
func head_tell(dt:float):
 var down=0.0
 var turn=0.0
 if brain!=null:
  var k=brain.ev_kind
  var et=brain.ev_t
  if k in ["buck","rear"]:down=.75*smoothstep(-BullBrain.LEAD,-.08,et)*(1.0-smoothstep(.22,.5,et))
  elif k in ["spin","throw_spin"]:turn=brain.turn_dir*.85*smoothstep(-BullBrain.LEAD,-.08,et)*(1.0-smoothstep(.55,.9,et))
  elif k=="throw_scoop":down=.95*smoothstep(-BullBrain.LEAD,-.05,et)*(1.0-smoothstep(.22,.36,et))-.55*smoothstep(.28,.5,et)*(1.0-smoothstep(.6,.9,et))
  elif leap.active() and leap.kind=="horn":down=.6*smoothstep(0,.22,leap.t+(.08 if leap.phase=="air" else 0.0))
 emph.head_down=move_toward(emph.head_down,down,dt*7.0)
 emph.head_turn=move_toward(emph.head_turn,turn,dt*6.0)

func draw_game(move):
 var hunting=brain!=null
 var d_bp=b.distance_to(p)
 # TV telecast: the tower camera pans and zooms with the action. See broadcast_cam.gd.
 var hv3=Vector3(cos(brain.h),0,sin(brain.h)) if hunting else Vector3.RIGHT
 rig.update(1.0/120.0,{"b":world(b),"p":world(p),"hv":hv3,"st":brain.st if hunting else "idle",
  "duel":in_duel() or (duel_only and not caught),
  "struggle":hold_only or duel_only or in_duel() or caught or struggle.free or lying>0.0 and getup_t>0.0,"caught":caught or leap.active(),"air":air_h if launch_t>0 else 0.0,"spd":brain.spd*.02 if hunting else 0.0,"started":started and not ready_to_start})
 bull.position=world(b)
 bull.visible=hunting and not (brain.st=="emerge" and brain.t>.24)
 emph.compression=0.0
 emph.fatigue=brain.fatigue if hunting else 0.0
 if hunting and brain.entrance=="burst":
  if brain.st=="emerge":
   var progress=clampf((b.x+38.0)/(BullBrain.GATE_X+38.0),0,1)
   bull.position.y+=.22*4*progress*(1-progress)
  elif brain.st=="brake":
   emph.compression=sin(PI*clampf((420.0/brain.tune.brake-brain.t)/.31,0,1))
 var h=brain.h if hunting else 0.0
 hvw=Vector3(cos(h),0,sin(h))
 var nw=Vector3(-sin(h),0,cos(h))
 var st=brain.st if hunting else "idle"
 head_tell(1.0/120.0)
 var yaw_t=0.0
 if st=="hook":yaw_t=brain.yaw_bump
 elif st=="carry":yaw_t=brain.yaw_bump*(.58 if brain.ev_kind=="hook" else .42)
 yaw_off=lerpf(yaw_off,yaw_t,.25)
 # Lean into a turn and transfer weight onto the forequarters under braking.
 var speed=brain.spd*.02 if hunting else 0.0
 var omega=wrapf(h-last_heading,-PI,PI)*120.0
 var accel=(speed-last_speed)*120.0
 last_speed=speed
 last_heading=h
 # Heading is authoritative for attacks. The shoulder follows the head.
 body_lag=clampf((body_lag+omega/120.0)*.90,-.24,.24)
 emph.turn=body_lag
 emph.look=lerpf(emph.look,brain.focus if st=="assess" else 0.0,.09)
 emph.speed=speed
 # Plant stance hooves only while the bull stands on the sand under its own motion.
 emph.lock=1.0 if hunting and bull.position.y<.01 and not caught and st not in ["emerge","toss","kick","hook"] else 0.0
 # Step in place only when nearly standing. A travelling turn is handled by the stance lock.
 emph.pivot_rate=clampf(omega,-6,6) if speed<.6 else 0.0
 bank=lerpf(bank,clampf(omega*clampf(speed,1.0,3.0)*.016,-.105,.105),.085)
 pitch=lerpf(pitch,clampf(-accel*.004,-.055,.075),.075)
 # Load the neck before contact, then lift and settle through the brake.
 var nod=0.0
 if st=="charge":nod=.045*(1.0-smoothstep(95.0,180.0,d_bp))
 elif st=="toss":
  var elapsed=BullMoves.TOSS_LEN-brain.t
  nod=.045-.135*smoothstep(.02,.23,elapsed)+.09*smoothstep(.23,.68,elapsed)
 elif st=="intimidate":nod=.065*sin(PI*brain.mv.et/brain.mv.total)
 if hunting and brain.clip=="head_lower_raise":nod+=.024*sin(match_time*14.0)
 bull.rotation=Vector3(pitch+nod,PI/2-h+yaw_off+body_lag,bank)
 if caught:
  yaw_off=0.0
  body_lag=0.0
  pitch=struggle.pitch
  bank=lerpf(bank,clampf(-struggle.turn*.022,-.11,.11),.12)
  bull.position.y=struggle.lift
  bull.rotation=Vector3(pitch,PI/2-h,bank)
 elif in_duel():
  # Clip and steps both expect the plain heading. Any extra yaw would drag the hooves.
  yaw_off=0.0
  body_lag=0.0
  # Lean and weight shift are in the body, over hooves that stand.
  pitch=0.0
  bank=0.0
  bull.rotation=Vector3(0,PI/2-h,0)
 elif st=="loom" and struggle.lift>.001:
  struggle.lift=move_toward(struggle.lift,0.0,2.6/120.0)
  bull.position.y=struggle.lift
 emph.sway=bank
 emph.load_shift=pitch
 if caught:
  hvw=Vector3(cos(h-yaw_off-body_lag),0,sin(h-yaw_off-body_lag))
  nw=Vector3(-hvw.z,0,hvw.x)
 var t=Time.get_ticks_msec()/1000.0
 var bk="breathe"
 var bs=1.0
 var bf=.3
 if hunting and not ready_to_start:
  bk=brain.clip
  bs=brain.cscale
  if bk in ["snort","weight_shift","breathe"]:bs*=1.0+.36*brain.fatigue
  bf=brain.cfade
  # Median stance velocities measured on Stride03 at the arena scale.
  if bk=="carry":bk="dash" if speed>4.1 else ("walk" if speed<2.05 else "trot")
  if bk=="walk":bs=clampf(speed/1.39,.12,1.6)
  elif bk=="trot":bs=clampf(speed/2.74,.4,1.55)
  elif bk=="dash":bs=maxf(.15,speed/7.42)
  elif bk=="buck":bs=1.23
 if not drive_bull_rig(st,bk,speed,omega,accel):
  bull_play(bk,bf,bs)
 # In the duel only his body and the dirt speak: no glow, no rings. The one ring is the open hump.
 power.tick(1.0/120.0,{"pos":bull.position,"st":"duel" if in_duel() else st,"root":hunting and brain.root_mode,"spd":speed})
 broadcast_tick(1.0/120.0)
 if was_caught and not caught:
  release_offset=veeran.position-world(p)
 release_offset=release_offset.lerp(Vector3.ZERO,.12)
 veeran.position=world(p)+release_offset+Vector3(0,air_h,0)
 if leap.active():
  veeran.position=world(leap.at)+Vector3(0,leap.height,0)
  if leap.phase=="crouch":veeran.position.y-=.11*sin(PI*.5*clampf(leap.t/leap.CROUCH,0,1))
 if not caught:man_prev=veeran.position
 var action="brace" if hunting and st in ["charge","hook","windup","loom"] and d_bp<155 and not caught else "loco"
 var aim=Vector2(b.x-p.x,b.y-p.y).normalized() if hunting else Vector2(1,0)
 aim=Vector2(aim.x,aim.y)
 if caught:
  # The masses place him. The arm solver keeps his hands on the hump.
  var facing=(struggle.at[0]-struggle.at[1]).cross(Vector3.UP)
  veeran.position=struggle.at[2]-Vector3.UP*.9
  aim=Vector2(facing.x,facing.z).normalized()
  hand_ik.tuck=struggle.held
  hand_ik.body_w=1.0 if hold_only else smoothstep(0.0,.22,held_for)
  hand_ik.joint_speed=15.0 if held_for<.2 else lerpf(15.0,200.0,smoothstep(.2,.35,held_for))
  hand_ik.hanging=true
  hand_ik.air=struggle.feet_off
  hand_ik.strain=imbalance
  hand_ik.lift=0.0
  hand_ik.load_back=0.0
  hand_peel=0.0
  rider_roll=0.0
  man_tree.set("parameters/hold/pace/scale",clampf(speed/1.1,.3,1.65))
  action="hold"
 elif struggle.free:
  var facing=(struggle.at[0]-struggle.at[1]).cross(struggle.shoulders()-struggle.at[2])
  if Vector2(facing.x,facing.z).length()>.05:aim=Vector2(facing.x,facing.z).normalized()
  hang(Vector3.ZERO)
  hand_ik.body_w=1.0
  hand_ik.hanging=false
  hand_ik.air=1.0
  veeran.position=struggle.at[2]-Vector3.UP*.9
 elif leap.active():
  var hp=bull_skel.global_transform*bull_skel.get_bone_global_pose(hump_bone).origin
  aim=Vector2(hp.x-veeran.position.x,hp.z-veeran.position.z).normalized()
  action="brace" if leap.phase=="crouch" else "leap"
 elif dash>0:
  aim=dodge_dir
  action="dodge"
 elif move.length()>0 or vel.length()>25.0:
  aim=vel.normalized() if vel.length()>25 else move
  action="loco"
 if sneaking and not caught and dash<=0 and not round_done():
  action="sneak"
  var quiet=clampf(vel.length()/SNEAK_V,0,1)
  man_tree.set("parameters/sneak/stance/blend_amount",lerpf(1.0,.35,quiet))
  man_tree.set("parameters/sneak/pace/scale",1.31*quiet)
 if fall_t>0:
  fall_t-=1.0/120.0
  if fall_t>1.0 and launch_t<=0 and vel.length()>10:aim=-vel.normalized()
  action="fall"
  if struggle.free:action="leap"
  elif launch_t>0 or not thrown:aim=Vector2(-hvw.x,-hvw.z)
  if fall_t<=0 and not struggle.free:
   getup_t=rise_time
   man_tree.set("parameters/getup/speed/scale",2.4*.7/rise_time)
 elif getup_t>0:
  getup_t-=1.0/120.0
  action="getup"
  aim=Vector2(-hvw.x,-hvw.z)
  if lying>0.0:
   aim=lie_aim
   veeran.rotation.y=atan2(aim.x,aim.y)
   if getup_t<=0:
    lying=0.0
    trip(.35)
    man_tree.set("parameters/getup/speed/scale",2.4)
    if refereed() and rules.winner==MatchRules.BULL and outcome=="":
     # The bull made his point. Now he runs out.
     outcome="escaped"
     over_t=0.0
     brain.begin_escape()
  if flight.recovering:
   aim=-Vector2(flight.direction.x,flight.direction.z)
   if getup_t<=0:
    trip(.4)
    flight.recovering=false
    man_tree.set("parameters/getup/speed/scale",2.4)
 if round_done() and over_t>.4 and not caught:
  action="celebrate" if outcome=="won" else "loco"
  aim=Vector2(0,1)
 # Anticipation is visible even on the approach to the blind side.
 focusing=hunting and not ready_to_start and not caught and not round_done() and action in ["loco","sneak","brace"] and d_bp<=BullBrain.GRAB_RADIUS
 if focusing:
  var hp=bull_skel.global_transform*bull_skel.get_bone_global_pose(hump_bone).origin
  var toward=Vector2(hp.x-veeran.position.x,hp.z-veeran.position.z)
  if toward.length()>.15:
   var look=toward.normalized()
   if vel.length()>70 and not sneaking:
    # Align the running feet with travel while turning into the catch.
    aim=look.rotated(clampf(look.angle_to(vel.normalized()),-.62 if cut_t>0 else -1.15,.62 if cut_t>0 else 1.15))
   else:aim=look
 # Near the bull he keeps his eyes and chest on the hump. His legs follow where he is going.
 back_pedal=false
 var twist=0.0
 if focusing and action=="loco" and cut_t<=0:
  var hp2=hump_point()
  var toward2=Vector2(hp2.x-veeran.position.x,hp2.z-veeran.position.z).normalized()
  if vel.length()<25:aim=toward2
  else:
   var way=vel.normalized()
   var off=absf(way.angle_to(toward2))
   if off<=1.9:aim=way
   elif vel.length()<RUN_V*.8:
    aim=-way
    back_pedal=true
   else:aim=way          # running away: he turns and goes
   if off<=1.9 or back_pedal:
    var legs=Vector2(sin(veeran.rotation.y),cos(veeran.rotation.y))
    twist=clampf(-legs.angle_to(toward2),-1.35,1.35)
   else:aim=way
  if vel.length()<25:aim=toward2
 if action in ["brace","sneak"]:veeran.position.y=-.038
 # Visual ground speed follows the player with short acceleration and braking ramps.
 var run_v=vel.length()*.02 if action=="loco" else 0.0
 var push=(vel-vel_prev)*2.4 if not caught and action=="loco" else Vector2.ZERO
 if plant_t>0 and not caught:veeran.position.y-=.07*sin(PI*plant_t/.14)
 vel_prev=vel
 body_acc=body_acc.lerp(push.limit_length(26.0),.11)
 if caught and action=="loco":run_v=minf(8.5,jump_from.distance_to(bull.position)/jump_duration)
 vis_v=lerpf(vis_v,run_v,.18)
 # Clip blend points sit at the clips' native speeds, so only the over-sprint range needs a time scale.
 var gallop=clampf((vis_v-5.7)/.9,0,1)   # share of the sprint clip, whose planted feet move at 7.4 m/s
 var need=lerpf(1.0,vis_v/7.4,gallop)
 var pace=need if need<1.0 else minf(sqrt(need),1.3)
 # Above the clip speed, share the rest equally: longer stride and faster steps. Playback stays under 1.3.
 man_tree.set("parameters/loco/space/blend_position",vis_v)
 man_tree.set("parameters/loco/speed/scale",-pace if back_pedal else pace)
 if action!=man_state:
  man_motion.travel(action)
  man_state=action
 var yaw_prev=veeran.rotation.y
 if caught or action=="dodge" or leap.active():veeran.rotation.y=lerp_angle(yaw_prev,atan2(aim.x,aim.y),.55 if caught else .24)
 else:veeran.rotation.y=yaw_prev+clampf(wrapf(atan2(aim.x,aim.y)-yaw_prev,-PI,PI)*.16,-TURN_MAX/120.0,TURN_MAX/120.0)
 turn_rate=lerpf(turn_rate,wrapf(veeran.rotation.y-yaw_prev,-PI,PI)*120.0,.2)
 if not caught:rider_roll=lerpf(rider_roll,0.0,.1)
 veeran.rotation.z=lerpf(veeran.rotation.z,rider_roll+clampf(-turn_rate*.045,-.22,.22)*clampf(vis_v/3.0,0,1),.15)
 if caught or struggle.free:
  veeran.rotation=Vector3(0,atan2(aim.x,aim.y),0)
  rider_roll=0.0
 var lean=0.0 if caught or struggle.free else .235 if action=="hold" else (.11 if action=="brace" else (.2 if action=="dodge" else (.07+.10*clampf((vis_v-3.0)/4.0,0,1))*clampf(vis_v/1.5,0,1)))
 if focusing:lean=.13 if cut_t<=0 else .21
 if leap.phase=="crouch":lean=.34
 elif leap.phase=="air":lean=.20+.24*sin(PI*.5*leap.u)
 if not caught:
  leapt=false
  hand_peel=0.0
  hand_ik.scramble=0.0
  hand_ik.sway=Vector3.ZERO
 if caught:
  var now_v=(veeran.position-rider_prev)*120.0
  if was_caught and now_v.length()<20.0:rider_speed=rider_speed.lerp(now_v,.2)
  rider_prev=veeran.position
 man_last=veeran.position
 if not caught and not struggle.free:
  # From the sand to the get-up: the clip takes over from the masses.
  body_fade=maxf(0.0,body_fade-1.0/120.0/.32)
  hand_ik.joint_speed=15.0
  hand_ik.body_w=smoothstep(0.0,1.0,body_fade)
  if body_fade>0.0:hand_ik.hanging=false
 if action=="loco" and not caught:
  # Forward into a push, back against a brake, inward in a turn.
  var ahead=Vector2(sin(veeran.rotation.y),cos(veeran.rotation.y))
  lean+=clampf(body_acc.dot(ahead)*.013,-.30,.16)
  veeran.rotation.z=lerpf(veeran.rotation.z,clampf(-body_acc.dot(Vector2(ahead.y,-ahead.x))*.012,-.26,.26),.10)
 veeran.rotation.x=lerpf(veeran.rotation.x,lean,.22 if leap.active() else .12)
 if run_pose==null:
  run_pose=RunPose.new()
  var man_skel=hand_ik.get_skeleton()
  man_skel.add_child(run_pose)
  man_skel.move_child(run_pose,hand_ik.get_index())
 run_pose.look=lerpf(run_pose.look,twist,.1)
 var reel=stumble if action=="loco" and not caught else 0.0
 run_pose.amount=lerpf(run_pose.amount,smoothstep(0.0,.7,reel),.14)
 run_pose.stride=maxf(1.0,pace) if action=="loco" and not caught else 1.0
 run_pose.sprint=gallop if action=="loco" and not caught else 0.0
 run_pose.plant=1.0 if action=="loco" and not caught and dash<=0 else 0.0
 run_pose.phase+=TAU*1.9/120.0
 if man_limit==null:
  # The same joint limits as the last word, after the arms and the gaze. They fade out in the hold, which has its own.
  man_limit=RunPose.new()
  hand_ik.get_skeleton().add_child(man_limit)
 man_limit.limits=1.0 if in_duel() and hand_ik.body_w<=0.0 else move_toward(man_limit.limits,0.0,1.0/24.0)
 if flight.active:
  flight.update(self)
  rig.frame_flight(flight,bull.position,hvw)
 elif launch_t>0:
  veeran.rotation.x=launch_pitch()
  if launch_kind=="toss":
   # Keep the fall clip clear of the horns without moving the gameplay target.
   var u=1.0-launch_t/launch_dur
   veeran.position+=(hvw*1.38+Vector3.UP*.24)*(1.0-smoothstep(.08,.68,u))
 # Contact feedback: dust, impact shake and grip strain.
 bull_dust.global_position=bull.position-hvw*.55+Vector3(0,.06,0)
 bull_dust.process_material.direction=Vector3(-hvw.x*.8,.7,-hvw.z*.8)
 bull_dust.emitting=hunting and st in ["charge","escape"] and not ready_to_start
 man_dust.global_position=veeran.position+Vector3(0,.16,0)
 var sliding=flight.active and flight.ground>4 and flight.ground<flight.skid*120+4
 if sliding:man_dust.global_position=flight.point(0)
 man_dust.emitting=(dash>0 or caught or sliding) and not paused
 if caught and not was_caught:
  kick(sand_puff,bull.position+hvw*.1+nw*side_lock*.55+Vector3(0,.2,0))
 if dash>0 and not was_dash:kick(puff,veeran.position+Vector3(0,.05,0))
 if caught and not was_caught:
  # The forward arm crosses to the crest, the trailing one braces the flank.
  hand_pick=0 if side_lock>0 else 1
 if was_caught and not caught:
  kick(puff,veeran.position+Vector3(0,.1,0))
 grip_ik(1.0/120.0)
 was_caught=caught
 was_dash=dash>0
 lane.visible=false
 var show_cone=hunting and brain.duel==null and st in ["stalk","search","display","windup","assess","pivot","counter"]
 cone_mesh.visible=show_cone
 if show_cone:
  cone_mesh.position=bull.position+Vector3(0,.04,0)
  cone_mesh.rotation.y=PI/2-h
  var al=brain.alert
  cone_mat.albedo_color=Color(pal.color("base"),.16).lerp(Color(pal.color("accent"),.28),clampf(al*1.4-.2,0,1))
 alert_lbl.visible=hunting and brain.duel==null and st in ["stalk","search","display","windup","assess","pivot","counter"] and brain.alert>.12
 if alert_lbl.visible:
  var ap=camera.unproject_position(bull.position+Vector3(0,3.0,0))*Vector2(1280.0/get_viewport().get_visible_rect().size.x,720.0/get_viewport().get_visible_rect().size.y)
  alert_lbl.position=ap-Vector2(40,35)
  alert_lbl.text="!" if brain.alert>=.5 else "?"
  alert_lbl.add_theme_color_override("font_color",pal.color("accent") if brain.alert>=.5 else pal.color("gold"))
 meter.size=Vector2(1280*rules.progress() if caught or outcome=="won" else 0.0,5)
 stam.size=Vector2.ZERO      # fight.gd draws the grip beside him
 stam.color=pal.color("gold").lerp(pal.color("accent"),1.0-clampf(stamina,0,1))
 prompt.visible=false
 # Fade unavailable controls during flight, retaining multi-touch ownership.
 touch.modulate.a=move_toward(touch.modulate.a,0.0 if launch_t>0 else 1.0,.08)
 touch.tapping=false
 touch.prompt=(focusing or in_zone) and not caught
 touch.horn_mode=false
 touch.dodge_ready=cooldown<=0 and not caught
 touch.queue_redraw()
 var clock_s=ceili(rules.time_left()) if refereed() else int(match_time)
 hud.text="● LIVE   %s    |    %s    |    %s" % [active_event_title,"TRAINING" if modes.drill!="" else ("LET NO ONE HOLD ON" if modes.owner_mode() else "HOLD THE BULL"),"LAST HOLD" if rules.last_hold else "%02d:%02d"%[clock_s/60,clock_s%60]]
 if duel_only:hud.text="VAADIVAASAL    |    THE DUEL"
 var hint=HINTS.get(st,"")
 if hunting and st=="display" and brain.root_mode:hint="ROOTING! A charge is coming. Get ready to dodge"
 if sneaking and not caught:hint="Sneaking • Approach the flank"
 if focusing:hint="Circle to its side. The gold ring means a leap can reach"
 if cut_t>0:hint="Reach for the hump"
 if in_zone:hint="Tap GRAB to leap" if touch.visible else "Press SPACE to leap"
 if hunting and brain.duel!=null and not caught:hint=duel_hint()
 if caught:hint="It explodes: hold SPACE. It eases: let go      "+("%.1f s"%held_for if hold_only else tally())
 if hold_only and not caught:hint="%.1f s on the hump      R   Again      M   Sound"%held_for
 if fall_t>0 and not hold_only and not caught:hint="Knocked down!" if not thrown else "Thrown!"
 if round_done():hint="VAAGAI!    Bull held" if outcome=="won" else "The bull escaped"
 if ready_to_start:hint=("SPACE   Open the gate" if modes.drill=="" else "SPACE   Start the drill") if not touch.visible else "Touch a control to start"
 var special=modes.hint() if modes.special() and not ready_to_start else ""
 if special!="":hint=special
 if duel_only:hint+="      •      R  Again      M  Sound"
 cue.text=hint if hold_only or duel_only or (brain!=null and brain.duel!=null and hunting) or special!="" or touch.visible or caught or focusing else "ARROWS / WASD  Move      SHIFT  Dodge      SPACE  Leap, grip      •      "+hint+"      •      P  Pause"+("" if ranked_bout() else "      R   Retry")

func duel_hint()->String:
 if not in_duel():return "It guards its hump. Make it charge" if fall_t<=0 and getup_t<=0 else "Get up. It is waiting"
 if leap_ready():return "SPACE now"
 if duel.is_open():return "Its hump is open. Get to it"
 return {"tell":"It loads. Get ready to dodge","launch":"Dodge late","charge":"Dodge late","hook":"Horn hook! Step aside","kick":"Hind kick! Get out from behind","rear":"It rears! Get clear","buck":"Stay clear of the hooves","swing":"It guards its hump. Make it miss first","show":"It warns you","prowl":"Get up. It is waiting"}.get(duel.act,"It guards its hump. Make it charge")

func tally()->String:
 var c=rules.cfg
 if not refereed():return "MOVES %d"%brain.survived
 return "%d/%d m   %d/%d s   JUMPS %d/%d"%[rules.grip_metres,c.win_grip_metres,rules.grip_seconds,c.win_grip_seconds,rules.jumps,c.win_jumps]

func lean_word(v:Vector2)->String:
 v=BroadcastCam.world_to_screen(v)
 if absf(v.x)>absf(v.y):return "RIGHT" if v.x>0 else "LEFT"
 return "DOWN" if v.y>0 else "UP"

const HINTS={"loom":"It comes back for you. Get up","horn_lift":"Horns dropping! Step sideways","shoulder_check":"Shoulder check! Back away","short_rush":"Short rush! Sidestep","emerge":"The bull is released","brake":"The bull is released","assess":"It is looking for you","stalk":"It is stalking you. Keep clear of the horns","display":"It is about to charge","windup":"Dodge! It charges","charge":"Sidestep, then get beside it","hook":"Horn hook!","recover":"It missed. Get on its side now","escape":"It is running! Catch it before it leaves","carry":"","calm":"","back_off":"It gives you room. Get up and move","pivot":"It is turning on you","search":"It lost you. Stay low (C / Ctrl) and come at its blind side","counter":"It spun on you!","intimidate":"It is trying to scare you. Keep your nerve","circle":"It circles you. Face it, then dodge the charge","kick_setup":"It is lining up a kick. Move sideways!","kick":"Hind kick! Step out from behind it","toss":"Tossed!"}

# --- Rider launches: toss (charge gore), flick (hook gore) and hind-leg kick. See bull_moves.gd.
# dur is the flight, lie is time on the ground before the existing GetUp, dist is metres x 50 px, height is metres.
const LAUNCH={"check":{"dur":.51,"lie":.38,"dist":80.0,"height":.42,"pitch":-.46},"toss":{"dur":1.0,"lie":.55,"dist":170.0,"height":2.0,"pitch":-1.3},
 "spin":{"dur":.66,"lie":.55,"dist":120.0,"height":.7,"pitch":-.8},"scoop":{"dur":.82,"lie":.55,"dist":95.0,"height":1.3,"pitch":-1.0},
 "flick":{"dur":.7,"lie":.5,"dist":90.0,"height":.9,"pitch":-.7},
 "kick":{"dur":.75,"lie":.5,"dist":150.0,"height":.8,"pitch":-.9}}
var launch_t=0.0
var launch_dur=1.0
var launch_kind=""
var launch_from=Vector2.ZERO
var launch_to=Vector2.ZERO
var air_h=0.0
func launch_rider(kind:String):
 leap.reset()
 var c=LAUNCH[kind]
 var hv=brain.hv()
 # A kick sends him straight back from the hips. A gore carries him along the bull's line, away from the near horn.
 var away=-hv if kind=="kick" else hv
 var side=Vector2(-hv.y,hv.x)*signf((p-b).cross(hv)) * -1.0
 if kind=="check":
  away=Vector2(-hv.y,hv.x)*brain.turn_dir
  side=Vector2.ZERO
 launch_kind=kind
 # Low-speed hooks displace the rider without the hang time of a running hit.
 var strength=lerpf(.38,1.0,smoothstep(35.0,210.0,brain.spd)) if kind=="flick" else 1.0
 launch_dur=c.dur*sqrt(strength)
 launch_from=p
 launch_to=(p+away*c.dist*sqrt(strength)+(side*30.0 if kind!="kick" else Vector2.ZERO)).clamp(Vector2(30,0),Vector2(830,490))
 if in_duel() and kind in ["toss","flick"]:
  # The horns throw him aside, not onto the bull's own path. To his side of the line, or to the side with room.
  var n=Vector2(-hv.y,hv.x)
  var off=(p-b).dot(n)
  var s=1.0 if off>=0 else -1.0
  var on=p+away*c.dist*.6*sqrt(strength)
  if not Rect2(40,10,780,470).has_point(on+n*(s*115.0-off)):s=-s
  launch_to=(on+n*(s*115.0-off)).clamp(Vector2(30,0),Vector2(830,490))
 launch_t=launch_dur
 fall_t=launch_dur+c.lie
 thrown=kind!="flick"
 knockdowns+=1
 brain.rider_fell(walked<float(rules.cfg.pinned.walk_metres))
 walked=0.0
 vel=Vector2.ZERO
 BullMoves.rider_down(brain,fall_t+.7)
 if aaa_moves and kind in ["toss","kick"]:
  flight.begin(self,Vector3(hv.x,0,hv.y))
  flight_cue.emit("contact",flight.position_at(0))
 kick(burst,(world(p) if flight.active else veeran.position)+Vector3(0,.1,0))
func launch_step(dt:float):
 launch_t=maxf(0.0,launch_t-dt)
 var u=1.0-launch_t/launch_dur
 p=launch_from.lerp(launch_to,u*(2.0-u))
 air_h=LAUNCH[launch_kind].height*pow(launch_dur/LAUNCH[launch_kind].dur,2)*4.0*u*(1.0-u)
 if launch_t<=0:
  air_h=0.0
  if flight.active:flight_cue.emit("landing",world(p))
  kick(puff,(world(p) if flight.active else veeran.position)+Vector3(0,.05,0))
func launch_pitch()->float:
 var u=1.0-launch_t/launch_dur
 if launch_kind=="toss":
  return LAUNCH.toss.pitch*smoothstep(.04,.4,u)*(1.0-smoothstep(.5,.96,u))
 return LAUNCH[launch_kind].pitch*sin(PI*u)
func move_fx(ev:String):
 var sk=bull_skel
 if ev=="strike_push":
  var offset=Vector3(-hvw.z,0,hvw.x)*brain.turn_dir*.24 if brain.st=="shoulder_check" else -hvw*.64
  kick(hoofdust,bull.position+offset+Vector3.UP*.055)
 elif ev=="kick_tell":
  var hoof="hF_hoof" if brain.turn_dir>0 else "hN_hoof"
  kick(hoofdust,sk.global_transform*sk.get_bone_global_pose(sk.find_bone(hoof)).origin)
 elif ev=="toss_hit":
  kick(burst,bull.position+hvw*.9+Vector3(0,.3,0))

# --- Telecast layer: lower-third banner, slow motion on impact, power flash. See broadcast_cam.gd and bull_power.gd.
var banner_bar:ColorRect
var banner_lbl:Label
var flash:ColorRect
var banner_t=0.0
var slow_ticks=0
const MOMENTS={"horn_lift":["HORN LIFT","A rising strike"],"short_rush":["SHORT RUSH","A burst from close range"],"shoulder_check":["SHOULDER CHECK","The bull drives sideways"],"toss":["TOSSED!","The charge connects"],"flick":["HORN HIT!","A hook sends him flying"],"kick":["HIND KICK!","Never chase from behind"],"spin":["SPIN THROW","The whip breaks his hands loose"],"scoop":["SCOOP THROW","Under him with the neck"]}
func make_broadcast_ui():
 flash=ColorRect.new()
 flash.mouse_filter=Control.MOUSE_FILTER_IGNORE
 flash.size=Vector2(1280,720)
 flash.color=Color(1,.7,.25,0)
 overlay.add_child(flash)
 banner_bar=ColorRect.new()
 banner_bar.color=Color(pal.color("ink"),.86)
 banner_bar.size=Vector2(470,84)
 banner_bar.position=Vector2(0,566)
 banner_bar.modulate.a=0.0
 banner_bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
 overlay.add_child(banner_bar)
 var strip=ColorRect.new()
 strip.color=pal.color("gold")
 strip.size=Vector2(9,84)
 banner_bar.add_child(strip)
 banner_lbl=Label.new()
 banner_lbl.position=Vector2(24,4)
 banner_lbl.size=Vector2(440,76)
 banner_lbl.add_theme_font_size_override("font_size",25)
 banner_lbl.add_theme_color_override("font_color",pal.color("gold"))
 banner_bar.add_child(banner_lbl)
func announce(title:String,detail:String):
 banner_lbl.text=title+"\n"+detail
 banner_bar.position.y=122 if touch.visible else 566
 banner_t=1.55

func moment(kind:String):
 var hv=Vector3(cos(brain.h),0,sin(brain.h))
 var calm=brain.duel!=null        # the duel keeps one calm view and real time
 if not calm:
  rig.cut(world(b),world(p),hv,1.5 if kind!="kick" else 1.2)
  if flight.active:rig.flight_angle(flight,hv)
 announce(MOMENTS[kind][0],MOMENTS[kind][1])
 banner_t=2.2
 if kind!="kick" and not calm:
  Engine.time_scale=.35
  slow_ticks=48
func broadcast_tick(dt:float):
 var call=outcome if outcome!="" else (brain.st if brain!=null else "")
 if call=="emerge" and brain.t>.24:call=""
 if call!=last_call:
  last_call=call
  if call in ["emerge","charge","carry","escape","escaped","won"]:
   cheer=1.0 if call in ["carry","won","escaped"] else .65
   Audio.arena_sound(bull,call in ["emerge","carry"])
   if call in ["emerge","escaped","won"] and launch_t<=0:
    announce("THE BULL",{"emerge":"At the gate","escaped":"Bull victory","won":"Veeran victory"}[call])
 cheer=move_toward(cheer,0.0,dt*.64)
 crowd_material.set_shader_parameter("cheer",cheer)
 if slow_ticks>0:
  slow_ticks-=1
  if slow_ticks==0:Engine.time_scale=1.0
 banner_t=maxf(0.0,banner_t-dt)
 banner_bar.modulate.a=clampf(banner_t/.35,0,1)
 banner_bar.position.x=lerpf(-470.0,0.0,smoothstep(0.0,.25,2.2-banner_t)) if banner_t>.35 else banner_bar.position.x
 flash.color=Color(1,.7,.25,power.screen_flash*.6*GameState.flash_scale())
func _exit_tree():
 forfeit()
 if practice_mode and brain!=null:BullProfile.store(GameState.assigned_bull(),brain,"practice")
 Engine.time_scale=1.0
 if get_tree():get_tree().paused=false

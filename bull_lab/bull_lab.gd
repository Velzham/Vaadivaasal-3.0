extends Node3D
## Bull Lab. Interactive development scene for the M1 bull on the real Stride03 Kangayam rig.
## Keys: see HELP. Scripted runs for recordings and tests: LAB_SCENARIO, LAB_SECONDS, LAB_CAM, LAB_SLOW, LAB_OUT.

const HELP="""MODE  M manual / encounter   R reset   U panel
BULL  W/S gear (stand walk trot canter gallop)  A/D turn  Space stop
      P paw  T toss  N snort  H shake  G sniff  K hook  J/L kick left/right  V buck  Y rear
HUMAN arrows move (Shift runs)  left click: walk there
CAM   right drag orbit  wheel zoom  1 side 2 front 3 hooves 4 head 5 wide 6 rear 7 opposite  F follow
TIME  [ slower  ] faster  \\ real time      VIEW  B skeleton  C contacts"""
const SCALE=1.49
const GEARS=[0.0,1.2,2.9,5.2,8.6]
const GEAR_NAMES=["stand","walk","trot","canter","gallop"]
const PRESETS={
	"opposite":{"yaw":-PI*0.5,"pitch":0.12,"dist":6.0,"focus":0.95,"rel":true},
	"side":{"yaw":PI*0.5,"pitch":0.12,"dist":6.0,"focus":0.95,"rel":true},
	"front":{"yaw":0.65,"pitch":0.14,"dist":5.2,"focus":1.0,"rel":true},
	"hooves":{"yaw":PI*0.5,"pitch":0.06,"dist":3.4,"focus":0.38,"rel":true},
	"head":{"yaw":0.55,"pitch":0.05,"dist":2.6,"focus":1.35,"rel":true},
	"wide":{"yaw":0.9,"pitch":0.62,"dist":19.0,"focus":0.6,"rel":false},
	"rear":{"yaw":2.45,"pitch":0.2,"dist":5.6,"focus":1.0,"rel":true},
	"ref_high":{"yaw":PI*0.5+0.25,"pitch":0.45,"dist":9.0,"focus":0.8,"rel":true}}   # approximates the C16515 camera

var P:BullParams
var bull:Node3D
var sk:Skeleton3D
var rig:BullRig
var motor:=BullMotor.new()
var mind:=BullMind.new()
var human:Node3D
var human_anim:AnimationPlayer
var human_vel:=Vector3.ZERO
var human_goal:=Vector3.INF
var camera:=Camera3D.new()
var cam_yaw:=PI*0.5
var cam_pitch:=0.12
var cam_dist:=6.0
var cam_focus_h:=0.95
var cam_rel:=true
var cam_focus:=Vector3.ZERO
var cam_heading:=0.0
var follow:=true
var ai:=false
var gear:=0
var time_scale:=1.0
var show_bones:=false
var show_contacts:=true
var lines:=ImmediateMesh.new()
var lines_mi:=MeshInstance3D.new()
var prints:=[]
var print_i:=0
var dust:CPUParticles3D
var vapor:CPUParticles3D
var ui:=CanvasLayer.new()
var panel:PanelContainer
var status:=Label.new()
var scenario:=""
var seconds:=0.0
var clock:=0.0
var out_path:=""
var gait_log:=[]
var last_gait:=""
var gait_since:=0.0
var stats_moving:={"n":0,"slide":0.0}
var drag:=false

func _ready():
	P=load("res://data/bull_m1.tres") if ResourceLoader.exists("res://data/bull_m1.tres") else BullParams.new()
	P=P.duplicate()
	scenario=OS.get_environment("LAB_SCENARIO")
	seconds=float(OS.get_environment("LAB_SECONDS")) if OS.get_environment("LAB_SECONDS")!="" else 0.0
	out_path=OS.get_environment("LAB_OUT")
	_world()
	_spawn_bull()
	_spawn_human()
	_overlays()
	_build_ui()
	_preset(OS.get_environment("LAB_CAM") if OS.get_environment("LAB_CAM")!="" else "side")
	if OS.get_environment("LAB_SLOW")!="":time_scale=float(OS.get_environment("LAB_SLOW"))
	Engine.time_scale=time_scale
	if scenario!="":_scenario_setup()

# ------------------------------------------------------------------ world

func ground_y(x:float,z:float)->float:
	# Flat working floor with one low mound to show ground-aware hoof placement.
	var d2=(x+7.0)*(x+7.0)+(z-5.0)*(z-5.0)
	return 0.38*exp(-d2/7.0)

func _world():
	var env=WorldEnvironment.new()
	env.environment=Environment.new()
	var sky=Sky.new()
	var sm=ProceduralSkyMaterial.new()
	sm.sky_top_color=Color("4f8fa8")
	sm.sky_horizon_color=Color("f2c48a")
	sm.ground_horizon_color=Color("d79a5c")
	sm.ground_bottom_color=Color("b57a44")
	sky.sky_material=sm
	env.environment.sky=sky
	env.environment.background_mode=Environment.BG_SKY
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.environment.ambient_light_energy=0.55
	env.environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-42,-128,0)
	sun.light_color=Color("fff0d8")
	sun.light_energy=1.05
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=40
	sun.shadow_bias=0.02
	add_child(sun)
	# Ground: subdivided plane displaced by ground_y, clay shading with a faint metre grid to judge sliding.
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n=140
	var size=70.0
	for i in n:
		for k in n:
			var quad=[Vector2(i,k),Vector2(i+1,k),Vector2(i+1,k+1),Vector2(i,k),Vector2(i+1,k+1),Vector2(i,k+1)]
			for q in quad:
				var x=-size*0.5+q.x*size/n
				var z=-size*0.5+q.y*size/n
				var e=0.05
				var nrm=Vector3(ground_y(x-e,z)-ground_y(x+e,z),2*e,ground_y(x,z-e)-ground_y(x,z+e)).normalized()
				st.set_normal(nrm)
				st.add_vertex(Vector3(x,ground_y(x,z),z))
	var floor_mi=MeshInstance3D.new()
	floor_mi.mesh=st.commit()
	var sh=Shader.new()
	sh.code="""shader_type spatial;
varying vec3 wp;
float hash(vec2 v){return fract(sin(dot(v,vec2(34.72,81.63)))*4375.54);}
float noise(vec2 v){vec2 a=floor(v),b=smoothstep(vec2(0.),vec2(1.),fract(v));
 return mix(mix(hash(a),hash(a+vec2(1,0)),b.x),mix(hash(a+vec2(0,1)),hash(a+1.),b.x),b.y);}
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 float grit=noise(wp.xz*58.);
 float n=noise(wp.xz*1.7)*.31+noise(wp.xz*6.)*.18+grit*.33+.08;
 vec3 clay=mix(vec3(.51,.29,.14),vec3(.84,.54,.29),n);
 vec2 g=abs(fract(wp.xz)-.5);
 float line=1.-smoothstep(.485,.495,max(g.x,g.y));
 ALBEDO=mix(clay*.78,clay,line);
 ROUGHNESS=1.;}"""
	var mat=ShaderMaterial.new()
	mat.shader=sh
	floor_mi.material_override=mat
	add_child(floor_mi)
	add_child(camera)
	camera.fov=42
	camera.current=true

func _spawn_bull():
	bull=load("res://Stride03.glb").instantiate()
	add_child(bull)
	bull.scale=Vector3.ONE*SCALE
	sk=bull.find_child("Skeleton3D",true,false)
	rig=BullRig.new()
	rig.P=P
	rig.ground=ground_y
	sk.add_child(rig)
	rig.footfall.connect(_on_footfall)
	rig.scrape.connect(_on_scrape)
	rig.snorted.connect(_on_snort)
	motor.P=P
	motor.ground=ground_y
	motor.pos=Vector3.ZERO
	motor.yaw=0.0
	motor.cmd_yaw=0.0
	mind.setup(P,motor,rig)
	_place_bull()

func _place_bull():
	bull.position=motor.pos
	bull.rotation=Vector3(0,motor.yaw,0)

func _spawn_human():
	human=load("res://Veeran.glb").instantiate()
	add_child(human)
	var skin=ShaderMaterial.new()
	skin.shader=load("res://skin.gdshader")
	for mi in human.find_children("*","MeshInstance3D",true,false):mi.material_override=skin
	human_anim=human.find_child("AnimationPlayer",true,false)
	for a in ["Idle","Walk","Jog_Fwd","Sprint"]:
		if human_anim.has_animation(a):human_anim.get_animation(a).loop_mode=Animation.LOOP_LINEAR
	human.position=Vector3(5.5,0,9.0)
	human.rotation.y=PI+0.6
	human_anim.play("Idle")

func _overlays():
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo=true
	m.no_depth_test=true
	m.render_priority=10
	lines_mi.mesh=lines
	lines_mi.material_override=m
	lines_mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lines_mi)
	var pm=StandardMaterial3D.new()
	pm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_color=Color(0.2,0.1,0.04,0.55)
	for i in 64:
		var q=MeshInstance3D.new()
		var pmesh=PlaneMesh.new()
		pmesh.size=Vector2(0.13,0.16)
		q.mesh=pmesh
		q.material_override=pm.duplicate()
		q.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.visible=false
		add_child(q)
		prints.append(q)
	dust=_particles(Color(0.86,0.62,0.38,0.7),0.55,0.68,32)
	vapor=_particles(Color(0.95,0.95,0.92,0.45),0.42,0.72,24)

func _particles(c:Color,size:float,life:float,amount:int)->CPUParticles3D:
	var p=CPUParticles3D.new()
	var q=QuadMesh.new()
	q.size=Vector2.ONE*size
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale=true
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color=Color(c.r,c.g,c.b,c.a*0.82)
	var tex=GradientTexture2D.new()
	tex.fill=GradientTexture2D.FILL_RADIAL
	tex.fill_from=Vector2(0.5,0.5)
	tex.fill_to=Vector2(1.0,0.5)
	var gg=Gradient.new()
	gg.set_color(0,Color(1,1,1,1))
	gg.set_color(1,Color(1,1,1,0))
	tex.gradient=gg
	m.albedo_texture=tex
	q.material=m
	p.mesh=q
	p.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount=amount
	p.lifetime=life
	p.one_shot=true
	p.explosiveness=0.72
	p.emitting=false
	p.direction=Vector3(0,1,0)
	p.spread=50
	p.initial_velocity_min=0.6
	p.initial_velocity_max=1.8
	p.gravity=Vector3(0,-2.0,0)
	p.scale_amount_min=0.4
	p.scale_amount_max=1.0
	var fade=Curve.new()
	fade.add_point(Vector2(0,0.24))
	fade.add_point(Vector2(0.18,1))
	fade.add_point(Vector2(1,0))
	p.scale_amount_curve=fade
	add_child(p)
	return p

func _burst(p:CPUParticles3D,at:Vector3,dir:Vector3=Vector3.UP):
	p.global_position=at+Vector3.UP*0.045
	p.direction=dir
	p.restart()
	p.emitting=true

func _on_footfall(leg:int,at:Vector3,speed:float):
	var q:MeshInstance3D=prints[print_i]
	print_i=(print_i+1)%prints.size()
	q.position=at+Vector3(0,0.006,0)
	q.rotation.y=motor.yaw
	q.visible=show_contacts
	q.set_meta("born",clock)
	if speed>4.5:_burst(dust,at,Vector3(0,1,0)-motor.forward()*0.6)

func _on_scrape(at:Vector3):
	_burst(dust,at,Vector3(0,0.8,0)-motor.forward())

func _on_snort(at:Vector3):
	_burst(vapor,at,motor.forward()*0.8+Vector3(0,-0.3,0))

# ------------------------------------------------------------------ UI

func _build_ui():
	add_child(ui)
	panel=PanelContainer.new()
	panel.position=Vector2(8,8)
	panel.size=Vector2(330,704)
	var sb=StyleBoxFlat.new()
	sb.bg_color=Color(0.07,0.05,0.04,0.78)
	sb.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel",sb)
	ui.add_child(panel)
	var scroll=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(314,688)
	panel.add_child(scroll)
	var box=VBoxContainer.new()
	box.custom_minimum_size.x=300
	scroll.add_child(box)
	status.add_theme_font_size_override("font_size",13)
	box.add_child(status)
	var row=HBoxContainer.new()
	box.add_child(row)
	for b in [["Manual/AI",func():_toggle_ai()],["Reset",func():_reset()],["Save",func():_save()]]:
		var btn=Button.new()
		btn.text=b[0]
		btn.focus_mode=Control.FOCUS_NONE
		btn.pressed.connect(b[1])
		row.add_child(btn)
	var row2=HBoxContainer.new()
	box.add_child(row2)
	var power_row=HBoxContainer.new()
	box.add_child(power_row)
	for g in ["paw","toss","snort","shake","sniff","hook","kick","kick_right","buck","rear"]:
		var btn=Button.new()
		btn.text={"kick":"kick left","kick_right":"kick right"}.get(g,g)
		btn.focus_mode=Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size",11)
		btn.pressed.connect(func():rig.gesture(g))
		(power_row if g in ["kick","kick_right","buck","rear"] else row2).add_child(btn)
	var row3=HBoxContainer.new()
	box.add_child(row3)
	for c in PRESETS:
		var btn=Button.new()
		btn.text=c
		btn.focus_mode=Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size",11)
		btn.pressed.connect(func():_preset(c))
		row3.add_child(btn)
	_slider(box,"time scale",0.1,1.0,0.05,time_scale,func(v):time_scale=v;Engine.time_scale=v)
	for t in [["skeleton",show_bones,func(v):show_bones=v],["hoof contacts",show_contacts,func(v):show_contacts=v]]:
		var cb=CheckBox.new()
		cb.text=t[0]
		cb.button_pressed=t[1]
		cb.focus_mode=Control.FOCUS_NONE
		cb.toggled.connect(t[2])
		box.add_child(cb)
	var help=Label.new()
	help.text=HELP
	help.add_theme_font_size_override("font_size",10)
	help.modulate=Color(1,1,1,0.75)
	box.add_child(help)
	# One slider per exported parameter, grouped as in BullParams.
	for prop in P.get_property_list():
		if prop.usage & PROPERTY_USAGE_GROUP:
			var head=Label.new()
			head.text=prop.name.to_upper()
			head.add_theme_font_size_override("font_size",12)
			head.modulate=Color("f2c48a")
			box.add_child(head)
			continue
		if prop.type!=TYPE_FLOAT or prop.hint!=PROPERTY_HINT_RANGE:continue
		var r=prop.hint_string.split(",")
		var nm:String=prop.name
		_slider(box,nm,float(r[0]),float(r[1]),float(r[2]),P.get(nm),func(v):P.set(nm,v))

func _slider(box:VBoxContainer,name:String,lo:float,hi:float,step:float,value:float,cb:Callable):
	var row=HBoxContainer.new()
	var l=Label.new()
	l.text=name
	l.custom_minimum_size.x=150
	l.add_theme_font_size_override("font_size",11)
	l.clip_text=true
	var s=HSlider.new()
	s.min_value=lo
	s.max_value=hi
	s.step=step
	s.value=value
	s.custom_minimum_size.x=95
	s.focus_mode=Control.FOCUS_NONE
	var val=Label.new()
	val.text=str(snappedf(value,step))
	val.add_theme_font_size_override("font_size",11)
	s.value_changed.connect(func(v):cb.call(v);val.text=str(snappedf(v,step)))
	row.add_child(l)
	row.add_child(s)
	row.add_child(val)
	box.add_child(row)

func _save():
	var err=ResourceSaver.save(P,"res://data/bull_m1.tres")
	if err!=OK:err=ResourceSaver.save(P,"user://bull_m1.tres")
	status.text+="\nsaved (%s)"%error_string(err)

func _toggle_ai():
	ai=not ai
	gear=0
	motor.cmd_speed=0.0
	motor.cmd_yaw=motor.yaw
	if ai:
		mind.home=motor.pos
		mind._go("calm")
	else:
		rig.threat=0.0

func _reset():
	motor.pos=Vector3.ZERO
	motor.yaw=0.0
	motor.speed=0.0
	motor.omega=0.0
	motor.cmd_speed=0.0
	motor.cmd_yaw=0.0
	gear=0
	mind.arousal=0.0
	mind.fatigue=P.fatigue
	mind._go("calm")
	human.position=Vector3(5.5,0,9.0)
	human_goal=Vector3.INF
	rig._initialised=false
	rig._tdir.clear()
	rig._tvel.clear()

func _preset(name:String):
	if not PRESETS.has(name):return
	var c=PRESETS[name]
	cam_yaw=c.yaw
	cam_pitch=c.pitch
	cam_dist=maxf(c.dist,6.4) if scenario=="power" else c.dist
	cam_focus_h=1.29 if scenario=="power" else c.focus
	cam_rel=c.rel
	cam_heading=motor.yaw
	cam_focus=motor.pos+Vector3(0,cam_focus_h,0)

# ------------------------------------------------------------------ input

func _unhandled_input(e:InputEvent):
	if scenario in ["acting","power"]:return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_M:_toggle_ai()
			KEY_R:_reset()
			KEY_U:panel.visible=not panel.visible
			KEY_B:show_bones=not show_bones
			KEY_C:show_contacts=not show_contacts
			KEY_F:follow=not follow
			KEY_W:gear=mini(gear+1,4)
			KEY_S:gear=maxi(gear-1,-1)
			KEY_SPACE:gear=0
			KEY_P:rig.gesture("paw")
			KEY_T:rig.gesture("toss")
			KEY_N:rig.gesture("snort")
			KEY_H:rig.gesture("shake")
			KEY_G:rig.gesture("sniff")
			KEY_K:rig.gesture("hook")
			KEY_J:rig.gesture("kick")
			KEY_L:rig.gesture("kick_right")
			KEY_V:rig.gesture("buck")
			KEY_Y:rig.gesture("rear")
			KEY_BRACKETLEFT:time_scale=maxf(0.1,time_scale-0.1);Engine.time_scale=time_scale
			KEY_BRACKETRIGHT:time_scale=minf(1.0,time_scale+0.1);Engine.time_scale=time_scale
			KEY_BACKSLASH:time_scale=1.0;Engine.time_scale=1.0
			KEY_1:_preset("side")
			KEY_2:_preset("front")
			KEY_3:_preset("hooves")
			KEY_4:_preset("head")
			KEY_5:_preset("wide")
			KEY_6:_preset("rear")
			KEY_7:_preset("opposite")
	if e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_RIGHT:drag=e.pressed
		if e.button_index==MOUSE_BUTTON_WHEEL_UP and e.pressed:cam_dist=maxf(1.2,cam_dist*0.9)
		if e.button_index==MOUSE_BUTTON_WHEEL_DOWN and e.pressed:cam_dist=minf(40.0,cam_dist*1.1)
		if e.button_index==MOUSE_BUTTON_LEFT and e.pressed:
			var o=camera.project_ray_origin(e.position)
			var d=camera.project_ray_normal(e.position)
			if d.y<-0.01:human_goal=o+d*(-o.y/d.y)
	if e is InputEventMouseMotion and drag:
		cam_yaw-=e.relative.x*0.006
		cam_pitch=clampf(cam_pitch+e.relative.y*0.004,-0.1,1.4)

# ------------------------------------------------------------------ frame

func _process(delta:float):
	var dt=minf(delta,0.05)
	clock+=dt
	if scenario!="":_scenario_tick(dt)
	_human(dt)
	if scenario=="":
		if ai:mind.tick(dt,human.position,human_vel)
		else:_manual(dt)
	elif ai:mind.tick(dt,human.position,human_vel)
	motor.step(dt)
	_place_bull()
	rig.velocity=motor.velocity
	rig.yaw_rate=motor.omega
	rig.accel=motor.accel
	rig.gaze_target=human.position+Vector3(0,1.25,0)
	if not ai and scenario=="":
		var d=(human.position-motor.pos).length()
		rig.attention=move_toward(rig.attention,1.0 if d<P.notice_radius else 0.0,dt*2.0)
		rig.arousal=move_toward(rig.arousal,clampf(1.0-d/P.notice_radius,0,1)*0.6,dt*0.5)
	_camera(dt)
	_draw_overlays()
	_status()
	_log_gait(dt)

func _manual(dt:float):
	motor.cmd_speed=GEARS[gear] if gear>=0 else -P.back_speed
	var turn=0.0
	if Input.is_key_pressed(KEY_A):turn+=1.0
	if Input.is_key_pressed(KEY_D):turn-=1.0
	if turn!=0.0:motor.cmd_yaw=wrapf(motor.yaw+turn*0.9,-PI,PI)
	elif absf(wrapf(motor.cmd_yaw-motor.yaw,-PI,PI))>0.9:motor.cmd_yaw=motor.yaw

func _human(dt:float):
	var dir=Vector3.ZERO
	if scenario=="":
		if Input.is_key_pressed(KEY_UP):dir.z-=1
		if Input.is_key_pressed(KEY_DOWN):dir.z+=1
		if Input.is_key_pressed(KEY_LEFT):dir.x-=1
		if Input.is_key_pressed(KEY_RIGHT):dir.x+=1
		if dir!=Vector3.ZERO:
			# Screen-relative: up arrow moves away from the camera.
			dir=dir.rotated(Vector3.UP,atan2(camera.global_basis.z.x,camera.global_basis.z.z))
			human_goal=Vector3.INF
	var spd=4.5 if Input.is_key_pressed(KEY_SHIFT) else 1.6
	if human_goal!=Vector3.INF:
		var g=human_goal-human.position
		g.y=0
		if g.length()<0.15:human_goal=Vector3.INF
		else:dir=g.normalized()
		spd=human_goal_speed
	var want=dir.normalized()*spd if dir!=Vector3.ZERO else Vector3.ZERO
	human_vel=human_vel.move_toward(want,dt*8.0)
	human.position+=human_vel*dt
	human.position.y=ground_y(human.position.x,human.position.z)
	var s=human_vel.length()
	if s>0.1:human.rotation.y=lerp_angle(human.rotation.y,atan2(human_vel.x,human_vel.z),1.0-exp(-10*dt))
	var anim="Idle" if s<0.2 else ("Walk" if s<2.4 else ("Jog_Fwd" if s<4.0 else "Sprint"))
	if human_anim.current_animation!=anim:human_anim.play(anim,0.25)
	human_anim.speed_scale=1.0 if anim=="Idle" else clampf(s/(1.4 if anim=="Walk" else 3.2 if anim=="Jog_Fwd" else 5.0),0.5,1.6)

var human_goal_speed:=1.6

func _camera(dt:float):
	var focus=motor.pos+Vector3(0,cam_focus_h,0)
	if follow:cam_focus+=Vector3(motor.velocity.x,0,motor.velocity.z)*dt
	cam_focus=cam_focus.lerp(focus,1.0-exp(-(4.0 if follow else 0.0)*dt))
	cam_heading=lerp_angle(cam_heading,motor.yaw,1.0-exp(-2.0*dt))
	var yaw=cam_yaw+(cam_heading if cam_rel else 0.0)
	var dir=Vector3(sin(yaw)*cos(cam_pitch),sin(cam_pitch),cos(yaw)*cos(cam_pitch))
	camera.global_position=cam_focus+dir*cam_dist
	camera.look_at(cam_focus,Vector3.UP)

func _draw_overlays():
	lines.clear_surfaces()
	lines.surface_begin(Mesh.PRIMITIVE_LINES)
	var any=false
	if show_bones:
		var X=sk.global_transform
		for i in sk.get_bone_count():
			var parent=sk.get_bone_parent(i)
			var nm=sk.get_bone_name(i)
			if parent<0 or nm.begins_with("ctl") or nm.begins_with("IK") or nm.begins_with("Cannon"):continue
			lines.surface_set_color(Color(0.3,0.9,1.0))
			lines.surface_add_vertex(X*sk.get_bone_global_pose(parent).origin)
			lines.surface_set_color(Color(1.0,1.0,1.0))
			lines.surface_add_vertex(X*sk.get_bone_global_pose(i).origin)
			any=true
	if show_contacts:
		for j in 4:
			var p:Vector3=rig.foot[j]
			var c=Color(0.2,1.0,0.3) if rig.planted[j] else Color(1.0,0.55,0.1)
			var r=0.11 if rig.planted[j] else 0.06
			for k in 12:
				var a0=TAU*k/12.0
				var a1=TAU*(k+1)/12.0
				var gy=ground_y(p.x,p.z)+0.01
				lines.surface_set_color(c)
				lines.surface_add_vertex(Vector3(p.x+cos(a0)*r,gy if rig.planted[j] else p.y,p.z+sin(a0)*r))
				lines.surface_set_color(c)
				lines.surface_add_vertex(Vector3(p.x+cos(a1)*r,gy if rig.planted[j] else p.y,p.z+sin(a1)*r))
			any=true
		for q in prints:
			if q.visible and q.has_meta("born"):
				var age=clock-float(q.get_meta("born"))
				q.material_override.albedo_color.a=clampf(0.55*(1.0-age/8.0),0,0.55)
				if age>8.0:q.visible=false
	if not any:
		lines.surface_add_vertex(Vector3.ZERO)
		lines.surface_add_vertex(Vector3.ZERO)
	lines.surface_end()

func _status():
	if not panel.visible:return
	var s=rig.stats
	var slide=(s.slide_sum/maxf(s.stance_frames,1)) if s.has("slide_sum") else 0.0
	status.text="%s  |  %s  |  gait %s (%.2f)\nspeed %.2f m/s  turn %.2f rad/s  gear %s\narousal %.2f  fatigue %.2f  threat %.2f\nhuman %.1f m  bearing %.0f deg  time x%.2f\nstance slide mean %.3f m/s  contact err max %.3f m" % [
		"ENCOUNTER" if ai else "MANUAL",mind.state if ai else "-",rig.gait_name,rig.gait,motor.speed,motor.omega,
		GEAR_NAMES[gear] if gear>=0 else "back",rig.arousal,rig.fatigue,rig.threat,mind.dist,rad_to_deg(mind.bearing),
		time_scale,slide,s.get("contact_err_max",0.0)]
	if not ai:
		mind.dist=(human.position-motor.pos).length()
		mind.bearing=motor.bearing_to(human.position)

func _log_gait(dt:float):
	if rig.gait_name!=last_gait:
		if last_gait!="":gait_log.append([snappedf(clock-gait_since,0.01),last_gait,rig.gait_name,snappedf(clock,0.01),snappedf(motor.speed,0.01)])
		last_gait=rig.gait_name
		gait_since=clock

# ------------------------------------------------------------------ scripted runs

var _sc_events:=[]
func _scenario_setup():
	show_contacts=OS.get_environment("LAB_CONTACTS")!="0"
	show_bones=OS.get_environment("LAB_BONES")=="1"
	panel.visible=OS.get_environment("LAB_UI")=="1"
	rig.set_seed(3)
	match scenario:
		"idle":
			human.position=Vector3(6,0,7)
		"encounter","encounter_retreat","encounter_dodge":
			ai=true
			motor.yaw=PI*0.5
			motor.cmd_yaw=motor.yaw
			human.position=Vector3(-3,0,17)
			if scenario=="encounter_retreat":
				P.aggression=0.18
				P.caution=0.85
			mind.home=motor.pos
	_place_bull()

func _human_to(p:Vector3,spd:float):
	human_goal=p
	human_goal_speed=spd

var _cue:=0
const ACTS=["paw","snort","toss","sniff","shake","hook","kick","kick_right","buck","rear"]
const CUES=[12,87,135,180,266,320,382,444,506,578]

func _scenario_tick(dt:float):
	var t=clock
	match scenario:
		"acting","power":
			var frame=t*30.0
			if scenario=="power":
				_cue=maxi(_cue,6)
				frame+=CUES[6]-12
			if _cue<ACTS.size() and frame+0.001>=CUES[_cue]:
				rig.gesture(ACTS[_cue])
				print("ACT ",ACTS[_cue]," ",rig._take)
				_cue+=1
		"idle":
			motor.cmd_speed=0.0
			rig.attention=0.0 if t<7.0 else 1.0
			rig.arousal=0.0 if t<7.0 else 0.35
			if t>7.5 and t<7.6:_human_to(Vector3(-5,0,6),1.3)
			if t>13.0 and t<13.1:_human_to(Vector3(4,0,-3),1.3)
		"walk":motor.cmd_speed=GEARS[1] if t>0.8 else 0.0
		"trot":motor.cmd_speed=GEARS[2] if t>0.8 else 0.0
		"gallop":motor.cmd_speed=5.8 if t>0.8 else 0.0
		"charge":motor.cmd_speed=8.4 if t>0.8 else 0.0
		"bake":
			motor.cmd_speed=5.2 if t>0.5 else 0.0
			_bake_tick()
		"transitions":
			var plan=[[0.8,1.2],[4.5,2.9],[8.0,5.2],[10.5,8.4],[13.0,2.9],[16.0,1.2],[19.0,0.0]]
			for st in plan:
				if t>st[0]:motor.cmd_speed=st[1]
		"brake":motor.cmd_speed=8.4 if (t>0.8 and t<4.2) else 0.0
		"turn":
			# Walk a curve, pivot on the spot, then a tighter trot turn.
			if t<1.0:motor.cmd_speed=0.0
			elif t<7.0:
				motor.cmd_speed=GEARS[1]
				motor.cmd_yaw=wrapf(motor.yaw+0.5,-PI,PI)
			elif t<8.0:motor.cmd_speed=0.0
			elif t<11.5:
				motor.cmd_speed=0.0
				if t<8.1:motor.cmd_yaw=wrapf(motor.yaw+PI*0.95,-PI,PI)
			elif t<17.0:
				motor.cmd_speed=GEARS[2]
				motor.cmd_yaw=wrapf(motor.yaw-0.9,-PI,PI)
			else:motor.cmd_speed=0.0
		"terrain":
			motor.cmd_speed=GEARS[1] if t>0.8 else 0.0
			motor.face_point(Vector3(-7,0,12))
		"encounter","encounter_retreat":
			# The human walks in, stops, edges closer, then side-steps whatever the bull does.
			if t>1.0 and t<1.1:_human_to(Vector3(0.5,0,9.5),1.4)
			if t>9.0 and t<9.1:_human_to(Vector3(1.5,0,6.5),0.9)
			if mind.state=="charge" and mind.dist<4.5 and human_goal==Vector3.INF:
				var side=motor.forward().cross(Vector3.UP).normalized()
				_human_to(human.position+side*2.2,5.0)
			if t>26.0 and t<26.1:_human_to(Vector3(-6,0,20),1.6)
		"encounter_dodge":
			if t>1.0 and t<1.1:_human_to(Vector3(0.5,0,8.0),2.0)
	if seconds>0.0 and t>=seconds:_finish()

# Bake one steady stride of the live rig into an in-place clip on the Stride03 rig (all bones, local
# rotation, com and hoof translation, flank and triceps shapes). Starts and ends on the same rig phase.
var _bake:Animation
var _bake_t0:=-1.0
var _bake_prev:=0.0
func _bake_tick():
	rig.snapshot=true
	var ph=rig.phase
	var wrapped=ph<_bake_prev
	_bake_prev=ph
	if clock<3.5 or (_bake==null and not wrapped):return
	if _bake==null:
		_bake=Animation.new()
		_bake_t0=clock
		for i in sk.get_bone_count():
			var path=NodePath("Rig/Skeleton3D:"+sk.get_bone_name(i))
			_bake.track_set_path(_bake.add_track(Animation.TYPE_ROTATION_3D),path)
			_bake.track_set_path(_bake.add_track(Animation.TYPE_POSITION_3D),path)
	var t=clock-_bake_t0
	if wrapped and t>0.1:
		_bake.length=t
		_bake.loop_mode=Animation.LOOP_LINEAR
		_finish_bake()
		return
	for i in sk.get_bone_count():
		_bake.rotation_track_insert_key(i*2,t,rig.snap_rot[i])
		_bake.position_track_insert_key(i*2+1,t,rig.snap_pos[i])

func _finish_bake():
	var dir=OS.get_environment("LAB_BAKE_DIR")
	ResourceSaver.save(_bake,dir+"/gallop_ref_C16515.res")
	# Export the Stride03 scene with only this clip for Blender. The procedural modifier is removed first.
	set_process(false)
	rig.queue_free()
	await get_tree().process_frame
	var player:AnimationPlayer=bull.get_node("AnimationPlayer")
	var lib=AnimationLibrary.new()
	lib.add_animation("gallop_ref_C16515",_bake)
	for l in player.get_animation_library_list():player.remove_animation_library(l)
	player.add_animation_library("",lib)
	bull.scale=Vector3.ONE
	bull.position=Vector3.ZERO
	bull.rotation=Vector3.ZERO
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	var err=doc.append_from_scene(bull,state)
	if err==OK:err=doc.write_to_filesystem(state,dir+"/gallop_ref_C16515.glb")
	print("BAKE length ",_bake.length," keys ",_bake.track_get_key_count(0)," export ",error_string(err))
	get_tree().quit()

func _finish():
	if out_path!="":
		var s=rig.stats
		var report={"scenario":scenario,"seconds":clock,
			"stance_slide_mean":s.slide_sum/maxf(s.stance_frames,1),"stance_slide_max":s.slide_max,
			"contact_err_mean":s.contact_err_sum/maxf(s.stance_frames,1),"contact_err_max":s.contact_err_max,
			"stance_frames":s.stance_frames,"gaits":gait_log,"states":mind.history,
			"end_speed":motor.speed,"end_pos":[motor.pos.x,motor.pos.z],"fatigue":mind.fatigue}
		var f=FileAccess.open(out_path,FileAccess.WRITE)
		f.store_string(JSON.stringify(report,"  "))
		f.close()
	get_tree().quit()

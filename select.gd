extends Screen
# Bull selection: the in-game Stride 03 model in a live preview, browse owned bulls, pick one.
var idx=0
var vp:SubViewport
var holder:Control
var anim:AnimationPlayer
var yaw=0.0
var drag=false

func _ready():
	gs=get_node("/root/GameState")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in gs.bulls.size():
		if gs.bulls[k].id==gs.selected:idx=k
	make_preview()
	rebuild()

func rebuild():
	for c in get_children():
		if c!=holder:c.queue_free()
	var bg=UI.backdrop(self)
	move_child(holder,get_child_count()-1) # keep preview above backdrop
	build()

func make_preview():
	holder=SubViewportContainer.new()
	holder.position=Vector2(420,110)
	holder.size=Vector2(440,470)
	holder.stretch=true
	holder.mouse_filter=Control.MOUSE_FILTER_PASS
	vp=SubViewport.new()
	vp.own_world_3d=true
	vp.transparent_bg=true
	vp.msaa_3d=Viewport.MSAA_2X
	vp.size=Vector2i(440,470)
	holder.add_child(vp)
	add_child(holder)
	var env=Environment.new()
	env.background_mode=Environment.BG_CLEAR_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	# Same light as the arena (arena.gd field()): ambient ffeddb 0.40, sun fff3dd 0.72 at (-41,-128).
	env.ambient_light_color=Color(VVTheme.HEX_LIGHT_AMBIENT)
	env.ambient_light_energy=.40
	var we=WorldEnvironment.new()
	we.environment=env
	vp.add_child(we)
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-41,-128,0)
	sun.light_color=Color(VVTheme.HEX_LIGHT_SUN)
	sun.light_energy=.72
	sun.shadow_enabled=true
	sun.shadow_opacity=.77
	sun.shadow_bias=0.018
	sun.shadow_normal_bias=0.35
	vp.add_child(sun)
	var cam=Camera3D.new()
	cam.fov=34
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0,2.5,4.6),Vector3(0,1.0,0))
	var pivot=Node3D.new()
	pivot.name="Pivot"
	vp.add_child(pivot)
	var bull=load("res://Stride03.glb").instantiate()
	bull.scale=Vector3.ONE*1.1
	pivot.add_child(bull)
	pivot.rotation.y=deg_to_rad(-60)
	yaw=pivot.rotation.y
	anim=bull.get_node_or_null("AnimationPlayer")
	if anim:
		for a in anim.get_animation_list():
			if a.begins_with("Delhi"):
				anim.play(a)
				anim.seek(2.0,true)
				break

func _process(dt):
	if anim and anim.is_playing():
		# loop the idle section of the master timeline (frames 61-138 at 30 fps)
		if anim.current_animation_position>138.0/30.0:anim.seek(61.0/30.0,true)
		elif anim.current_animation_position<61.0/30.0:anim.seek(61.0/30.0,true)
	if not drag:yaw+=dt*.25
	var pv=vp.get_node("Pivot")
	pv.rotation.y=yaw

func _gui_input(ev):
	pass

func _input(ev):
	if ev is InputEventScreenTouch or ev is InputEventMouseButton:
		var pos=ev.position
		if Rect2(holder.position,holder.size).has_point(pos):drag=ev.pressed
		else:drag=false
	elif (ev is InputEventScreenDrag or ev is InputEventMouseMotion) and drag:
		yaw+=ev.relative.x*.012

func build():
	UI.header(self,"SELECT BULL",get_tree())
	var b=gs.bulls[idx]
	var chosen=b.id==gs.selected
	UI.label(self,b.name,Vector2(420,96),38,UI.GOLD,440,HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(self,"%d of %d" % [idx+1,gs.bulls.size()],Vector2(420,570),24,UI.IVORY,440,HORIZONTAL_ALIGNMENT_CENTER)
	UI.button(self,"<",Vector2(390,330),Vector2(80,100),func():step(-1))
	UI.button(self,">",Vector2(810,330),Vector2(80,100),func():step(1))
	var card=UI.panel(self,Vector2(40,120),Vector2(330,400))
	UI.label(card,"Uyir",Vector2(0,14),34,UI.GOLD,330,HORIZONTAL_ALIGNMENT_CENTER)
	UI.uyir_block(card,Vector2(20,70),b,290)
	UI.label(card,"Value  %d coins" % gs.price(b),Vector2(0,340),24,UI.IVORY,330,HORIZONTAL_ALIGNMENT_CENTER)
	var info=UI.panel(self,Vector2(930,200),Vector2(310,150))
	UI.label(info,"Health %d" % b.get("health",100),Vector2(16,14),24)
	UI.label(info,"Hunger %d" % b.get("hunger",100),Vector2(16,52),24)
	UI.label(info,"Mood %d" % b.get("mood",50),Vector2(16,90),24)
	UI.button(self,"SELECTED" if chosen else "SELECT",Vector2(40,540),Vector2(330,90),func():
		gs.selected=b.id
		gs.save()
		rebuild(),not chosen)
	UI.button(self,"Arena",Vector2(930,540),Vector2(310,90),func():
		gs.selected=b.id
		gs.save()
		go("arena"),true)

func step(d:int):
	idx=(idx+d+gs.bulls.size())%gs.bulls.size()
	rebuild()

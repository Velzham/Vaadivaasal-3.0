class_name BullPower
extends Node3D
# Visual power system for the bull, inspired by Tamil mass-hero moments and Zelda charge attacks.
#   charge   (windup, rooting)  aura builds, rings contract into the hooves, embers rise
#   release  (charge starts)    shockwave ring, dust, camera punch, slim flash
#   after-image (fast charge)   glowing ghosts of the pose trail behind
#   power up (gore)             band of light sweeps up the body, embers, flash. Level 0-3 raises the idle glow.
# No gameplay effect. The arena owns the clock and calls tick() every physics frame.
const GHOSTS=4
const GHOST_EVERY=.075
const GHOST_LIFE=.30

var mesh:MeshInstance3D
var aura:ShaderMaterial
var ring_charge:MeshInstance3D
var ring_wave:MeshInstance3D
var ring_charge_m:ShaderMaterial
var ring_wave_m:ShaderMaterial
var embers:GPUParticles3D
var ghosts=[]
var ghost_mi=[]
var skel:Skeleton3D
var ghost_age=[]
var ghost_i=0
var ghost_clock=0.0
var level=0            # gores this round, capped 3
var charge=0.0         # 0..1 windup build
var flare=0.0          # release and power-up flash
var sweep=-1.0
var wave=-1.0
var screen_flash=0.0
var bake_us=0
var bake_n=0
var rig:BroadcastCam

func setup(bull:Node3D,tex:Texture2D):
	var best=0
	for m in bull.find_children("*","MeshInstance3D",true,false):
		if not m.mesh is ArrayMesh:continue # garland/accessory primitives
		var n=0
		for s in m.mesh.get_surface_count():n+=m.mesh.surface_get_array_len(s)
		if n>best:
			best=n
			mesh=m
	aura=ShaderMaterial.new()
	aura.shader=load("res://power_aura.gdshader")
	mesh.material_overlay=aura
	ring_charge_m=ShaderMaterial.new()
	ring_charge_m.shader=load("res://power_ring.gdshader")
	ring_charge=_disc(ring_charge_m,5.0)
	ring_wave_m=ShaderMaterial.new()
	ring_wave_m.shader=load("res://power_ring.gdshader")
	ring_wave_m.set_shader_parameter("mode",1.0)
	ring_wave=_disc(ring_wave_m,12.0)
	ring_charge.visible=false
	ring_wave.visible=false
	skel=mesh.get_parent() as Skeleton3D
	for i in GHOSTS:
		_make_ghost()
	embers=_embers(tex)

# A ghost is a frozen copy of the pose: a bone-only Skeleton3D clone that shares the mesh and skin.
# The GPU skins it, so a snapshot costs about 62 bone copies. Mesh baking took 54 ms per snapshot and was dropped.
func _make_ghost():
	var sk2=Skeleton3D.new()
	for b in skel.get_bone_count():sk2.add_bone(skel.get_bone_name(b))
	for b in skel.get_bone_count():
		sk2.set_bone_parent(b,skel.get_bone_parent(b))
		sk2.set_bone_rest(b,skel.get_bone_rest(b))
	var g=MeshInstance3D.new()
	g.mesh=mesh.mesh
	g.skin=mesh.skin
	var gm=ShaderMaterial.new()
	gm.shader=load("res://power_aura.gdshader")
	gm.set_shader_parameter("ghost",1.0)
	g.material_override=gm
	g.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sk2.add_child(g)
	g.skeleton=NodePath("..")
	g.transform=mesh.transform
	sk2.visible=false
	add_child(sk2)
	ghosts.append(sk2)
	ghost_mi.append(g)
	ghost_age.append(9.0)

func _disc(mat:ShaderMaterial,size:float)->MeshInstance3D:
	var q=QuadMesh.new()
	q.size=Vector2.ONE*size
	q.orientation=PlaneMesh.FACE_Y
	var m=MeshInstance3D.new()
	m.mesh=q
	m.material_override=mat
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m

func _embers(tex:Texture2D)->GPUParticles3D:
	var d=GPUParticles3D.new()
	var q=QuadMesh.new()
	q.size=Vector2.ONE*.14
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo=true
	m.albedo_texture=tex
	q.material=m
	d.draw_pass_1=q
	d.amount=48
	d.lifetime=1.1
	d.emitting=false
	d.local_coords=false
	d.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.visibility_aabb=AABB(Vector3(-5,-1,-5),Vector3(10,6,10))
	var pm=ParticleProcessMaterial.new()
	pm.direction=Vector3(0,1,0)
	pm.spread=35
	pm.initial_velocity_min=1.2
	pm.initial_velocity_max=2.8
	pm.gravity=Vector3(0,.6,0)
	pm.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents=Vector3(.9,.35,.4)
	pm.scale_min=.6
	pm.scale_max=1.4
	var g=Gradient.new()
	g.set_color(0,Color(1,.78,.25,1))
	g.set_color(1,Color(1,.2,.05,0))
	var ramp=GradientTexture1D.new()
	ramp.gradient=g
	pm.color_ramp=ramp
	d.process_material=pm
	add_child(d)
	return d

# Gore: the bull powers up.
func power_up():
	level=mini(level+1,3)
	sweep=0.0
	flare=1.0
	screen_flash=.32
	embers.restart()
	embers.emitting=true
	if rig!=null:rig.punch=maxf(rig.punch,5.0)

# Charge begins: the stored power goes out as a shockwave.
func release(at:Vector3):
	wave=0.0
	flare=maxf(flare,.8+.05*level)
	charge=0.0
	ring_wave.global_position=Vector3(at.x,.04,at.z)
	if rig!=null:rig.punch=maxf(rig.punch,3.0+level)

func tick(dt:float,s:Dictionary):
	var bpos:Vector3=s.pos
	var st:String=s.st
	# Power builds through the whole lock-on and peaks in the windup.
	var goal=0.0
	if st=="windup":goal=1.0
	elif st=="intimidate":goal=.8
	elif st=="display":goal=.7 if s.root else .45
	charge=move_toward(charge,goal,dt/(.3 if goal>charge else .2))
	flare=move_toward(flare,0.0,dt/.9)
	if sweep>=0.0:
		sweep+=dt/.9
		if sweep>1.2:sweep=-1.0
	var idle=.16*level
	var power=clampf(maxf(idle+.8*charge,flare*.9),0.0,.9)
	aura.set_shader_parameter("intensity",power)
	aura.set_shader_parameter("sweep",sweep)
	aura.set_shader_parameter("base_y",bpos.y)
	ring_charge.visible=charge>.02
	ring_charge.global_position=Vector3(bpos.x,.035,bpos.z)
	ring_charge_m.set_shader_parameter("intensity",charge*(.7+.1*level))
	if wave>=0.0:
		wave+=dt/.65
		ring_wave.visible=wave<1.0
		ring_wave_m.set_shader_parameter("progress",clampf(wave,0,1))
		if wave>=1.0:wave=-1.0
	else:ring_wave.visible=false
	embers.global_position=bpos+Vector3(0,.9,0)
	if embers.emitting and sweep<0.0 and flare<.05:embers.emitting=false
	screen_flash=move_toward(screen_flash,0.0,dt/.45)
	_ghosts(dt,s)

func _ghosts(dt:float,s:Dictionary):
	var fast=s.st in ["charge","escape"] and s.spd>4.0
	for i in GHOSTS:
		ghost_age[i]+=dt
		var life=clampf(1.0-ghost_age[i]/GHOST_LIFE,0.0,1.0)
		ghosts[i].visible=life>0.0
		if life>0.0:
			(ghost_mi[i].material_override as ShaderMaterial).set_shader_parameter("intensity",life*life*(.55+.12*level))
	ghost_clock-=dt
	if fast and ghost_clock<=0.0:
		ghost_clock=GHOST_EVERY
		var t0=Time.get_ticks_usec()
		var sk2:Skeleton3D=ghosts[ghost_i]
		sk2.global_transform=skel.global_transform
		for b in skel.get_bone_count():
			sk2.set_bone_pose_position(b,skel.get_bone_pose_position(b))
			sk2.set_bone_pose_rotation(b,skel.get_bone_pose_rotation(b))
			sk2.set_bone_pose_scale(b,skel.get_bone_pose_scale(b))
		for k in mesh.get_blend_shape_count():
			ghost_mi[ghost_i].set_blend_shape_value(k,mesh.get_blend_shape_value(k))
		bake_us+=Time.get_ticks_usec()-t0
		bake_n+=1
		ghost_age[ghost_i]=0.0
		ghost_i=(ghost_i+1)%GHOSTS

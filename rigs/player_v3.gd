class_name PlayerV3
extends RefCounted
# The player (approved 22 Dec 2026). VV_PLAYER=old loads the player before it.
# glTF cannot carry the low shine of the materials, the knuckle positions or the scarf springs, so set them here.
const OLD:="res://rigs/player_rig.glb"
const NEW:="res://rigs/player_v3_rig.glb"
const SHINE:={"Hair":.05,"Cloth":.05,"Skin":.15,"SkinHead":.15,"Eye":0.0,"Vest":.05,"Shorts":.05,"Bead":.35}
# Left hand, skeleton rest space, metres. Written by art/veeran_v3 join.py (digits_v3.json).
const KNUCKLES:={
	"index":[Vector3(.3498,.7259,.0558),Vector3(.3418,.6968,.0606),Vector3(.3295,.6723,.0627)],
	"middle":[Vector3(.3584,.7254,.026),Vector3(.3473,.6875,.0211),Vector3(.3348,.6581,.0186)],
	"ring":[Vector3(.3618,.7314,.0031),Vector3(.3537,.6988,-.007),Vector3(.3433,.6723,-.0135)],
	"pinky":[Vector3(.3585,.7415,-.0198),Vector3(.3511,.7195,-.0297),Vector3(.3429,.7044,-.036)],
	"thumb":[Vector3(.3489,.8031,.0501),Vector3(.3226,.7897,.0706),Vector3(.2997,.7603,.092)]}

static func path()->String:
	return OLD if OS.get_environment("VV_PLAYER")=="old" else NEW

static func dress(root:Node3D)->bool:
	if root.find_child("VV_Shorts",true,false)==null:return false
	if root.has_meta("vv_v3"):return true
	root.set_meta("vv_v3",true)
	for m in root.find_children("*","MeshInstance3D",true,false):
		for i in m.mesh.get_surface_count():
			var k:=m.mesh.surface_get_material(i) as StandardMaterial3D
			if k and SHINE.has(k.resource_name):k.metallic_specular=SHINE[k.resource_name]
	var sk:Skeleton3D=root.find_child("Skeleton3D",true,false)
	sk.set_meta("knuckles",KNUCKLES)
	sk.set_meta("palm",Vector3(.318,.768,.022))
	sk.set_meta("relax",Vector3(26,28,16))
	var spring:=SpringBoneSimulator3D.new()
	spring.name="ScarfSpring"
	sk.add_child(spring)
	spring.setting_count=2
	for i in 2:
		var t:String=["scarf_a","scarf_b"][i]
		spring.set_root_bone_name(i,t+"_01")
		spring.set_end_bone_name(i,t+"_03")
		spring.set_extend_end_bone(i,true)
		spring.set_end_bone_length(i,.12)
		spring.set_stiffness(i,.9)
		spring.set_drag(i,.32)
		spring.set_gravity(i,.18)
	return true

# The tower camera looks into the sun, so the player shows it the shaded side.
# The player's own colours give back a part of the light. The arena lights do not change.
const LIFT:={"Vest":.48,"Cloth":.75,"Shorts":.55,"Skin":.26,"SkinHead":.30,"Hair":.10}
static func arena_lift(root:Node3D)->void:
	if not root.has_meta("vv_v3"):return
	for m in root.find_children("*","MeshInstance3D",true,false):
		for i in m.mesh.get_surface_count():
			var k:=m.mesh.surface_get_material(i) as StandardMaterial3D
			if k==null or not LIFT.has(k.resource_name):continue
			var lit:=k.duplicate() as StandardMaterial3D
			lit.emission_enabled=true
			lit.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
			lit.emission=k.albedo_color
			lit.emission_texture=k.albedo_texture
			lit.emission_energy_multiplier=LIFT[k.resource_name]
			lit.rim_enabled=true
			lit.rim=.55
			lit.rim_tint=.35
			m.set_surface_override_material(i,lit)

extends SceneTree
## Character reskin + rig audit regression (docs/RIG_AUDIT.md):
## 62-bone bull rig intact, blend shapes preserved, stylised materials and
## procedural accessories applied, palette tokens present.

var fails: Array[String] = []
var _ran := false

func check(name: String, ok: bool, info: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + name + (" | " + info if info != "" else ""))
	if not ok:
		fails.append(name)

func _process(_dt: float) -> bool:
	if _ran:
		return false
	_ran = true
	run_all()
	return false

func run_all() -> void:
	var pal = root.get_node("RevampTheme").tokens
	for tok in ["bull_hide", "bull_hide_dark", "bull_hide_light", "bull_horn",
			"player_skin", "player_cloth", "player_hair", "dust", "marigold"]:
		check("token " + tok, pal.color(tok) != pal.color("text") or tok == "player_hair")

	var bull = load("res://Stride03.glb").instantiate()
	root.add_child(bull)
	var bsk: Skeleton3D = bull.find_child("Skeleton3D", true, false)
	check("bull skeleton 62 bones", bsk.get_bone_count() == 62, str(bsk.get_bone_count()))
	for bone in ["hump", "head", "horn_L", "horn_R", "ear_L", "neck2", "tail6"]:
		check("bull bone " + bone, bsk.find_bone(bone) >= 0)
	CharacterSkin.apply_bull(bull)
	var body: MeshInstance3D = null
	for mi in bull.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "Bull":
			body = mi
	check("bull body found", body != null)
	check("bull blend shapes preserved", body.mesh.get_blend_shape_count() == 36,
		str(body.mesh.get_blend_shape_count()))
	check("bull blend shape names preserved",
		body.mesh.get_blend_shape_name(0) == "Flank expansion")
	body.set_blend_shape_value(0, 0.5)
	check("bull blend shape settable", absf(body.get_blend_shape_value(0) - 0.5) < 0.001)
	check("bull stylised material", body.material_override is ShaderMaterial)
	var eye: MeshInstance3D = bull.find_child("Eye_L", true, false)
	check("bull eye surfaces reskinned", eye != null and eye.get_surface_override_material(1) != null)
	check("garland attached", bull.find_child("VV_Garland", true, false) != null)
	# Idempotent: second apply is a no-op (no duplicate garland).
	CharacterSkin.apply_bull(bull)
	var garlands := 0
	for n in bull.find_children("VV_Garland", "BoneAttachment3D", true, false):
		garlands += 1
	check("apply_bull idempotent", garlands == 1, str(garlands))

	var veeran = load("res://Veeran.glb").instantiate()
	root.add_child(veeran)
	var vsk: Skeleton3D = veeran.find_child("Skeleton3D", true, false)
	check("player skeleton 65 bones", vsk.get_bone_count() == 65, str(vsk.get_bone_count()))
	for bone in ["Head", "upperarm_l", "hand_r", "spine_03"]:
		check("player bone " + bone, vsk.find_bone(bone) >= 0)
	CharacterSkin.apply_player(veeran)
	var pbody: MeshInstance3D = veeran.find_child("SuperHero_Male", true, false)
	check("player stylised material", pbody != null and pbody.material_override is ShaderMaterial)
	for acc in ["VV_Bandana", "VV_Face", "VV_Necklace", "VV_WristBand"]:
		check("accessory " + acc, veeran.find_child(acc, true, false) != null)
	var ua := vsk.find_bone("upperarm_l")
	# No bone pose scale: scaled bases break arm-IK quaternion casts
	# (measured Basis errors in grip/moves); mesh is already muscular.
	check("no bone pose scale (IK-safe)", vsk.get_bone_pose_scale(ua).is_equal_approx(Vector3.ONE),
		str(vsk.get_bone_pose_scale(ua)))

	print("----")
	print("character_skin fails=", fails.size(), " ", fails)
	quit(0 if fails.is_empty() else 1)

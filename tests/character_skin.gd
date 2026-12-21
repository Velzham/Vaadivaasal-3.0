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
			"player_skin", "player_skin_light", "player_cloth", "player_hair",
			"dust", "marigold"]:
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
	# Blender round: baked albedo/roughness drive bull, no vertex repaint.
	var bmat := body.material_override as ShaderMaterial
	check("bull texture mode", bmat.get_shader_parameter("use_texture") == 1.0)
	check("bull albedo bound", bmat.get_shader_parameter("albedo_tex") is Texture2D)
	check("bull roughness bound", bmat.get_shader_parameter("roughness_tex") is Texture2D)
	var barr := body.mesh.surface_get_arrays(0)
	var bverts: PackedVector3Array = barr[Mesh.ARRAY_VERTEX]
	var bidx: PackedInt32Array = barr[Mesh.ARRAY_INDEX]
	print("bull verts=", bverts.size(), " tris=", bidx.size() / 3)
	check("bull not subdivided (62k tris)", bidx.size() / 3 == 61924, str(bidx.size() / 3))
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
	# Blender round: towel removed in mesh, baked texture, no subdivision.
	var parr := pbody.mesh.surface_get_arrays(0)
	var pverts: PackedVector3Array = parr[Mesh.ARRAY_VERTEX]
	var pidx: PackedInt32Array = parr[Mesh.ARRAY_INDEX]
	var pnor: PackedVector3Array = parr[Mesh.ARRAY_NORMAL]
	var pw: PackedFloat32Array = parr[Mesh.ARRAY_WEIGHTS]
	print("player verts=", pverts.size(), " tris=", pidx.size() / 3)
	check("player blender mesh tris", pidx.size() / 3 == 18078, str(pidx.size() / 3))
	var weights_ok := true
	var normals_ok := true
	var finite_ok := true
	for v in range(0, pverts.size(), 97):
		var sum := 0.0
		for k in 4:
			sum += pw[v * 4 + k]
		if absf(sum - 1.0) > 0.01:
			weights_ok = false
		if absf(pnor[v].length() - 1.0) > 0.01:
			normals_ok = false
		if not pverts[v].is_finite():
			finite_ok = false
	check("player weights renormalised", weights_ok)
	check("player normals unit", normals_ok)
	check("player verts finite", finite_ok)
	var pmat := pbody.material_override as ShaderMaterial
	check("player texture mode", pmat.get_shader_parameter("use_texture") == 1.0)
	check("player albedo bound", pmat.get_shader_parameter("albedo_tex") is Texture2D)
	check("player roughness bound", pmat.get_shader_parameter("roughness_tex") is Texture2D)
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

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

	var bull = load("res://rigs/bull_rig.glb").instantiate()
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
	# Painterly round: vertex-colour albedo/roughness drive bull.
	var bmat := body.material_override as ShaderMaterial
	check("bull painterly vertex mode", bmat.get_shader_parameter("use_texture") == 0.0)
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

	var veeran = load("res://rigs/player_rig.glb").instantiate()
	root.add_child(veeran)
	var vsk: Skeleton3D = veeran.find_child("Skeleton3D", true, false)
	check("player skeleton 65 bones", vsk.get_bone_count() == 65, str(vsk.get_bone_count()))
	for bone in ["Head", "upperarm_l", "hand_r", "spine_03"]:
		check("player bone " + bone, vsk.find_bone(bone) >= 0)
	CharacterSkin.apply_player(veeran)
	var pbody: MeshInstance3D = veeran.find_child("SuperHero_Male", true, false)
	check("player stylised material", pbody != null and pbody.material_override is ShaderMaterial)
	# Painterly round: towel geometry removed, vertex paint, no subdivision.
	var parr := pbody.mesh.surface_get_arrays(0)
	var pverts: PackedVector3Array = parr[Mesh.ARRAY_VERTEX]
	var pidx: PackedInt32Array = parr[Mesh.ARRAY_INDEX]
	var pnor: PackedVector3Array = parr[Mesh.ARRAY_NORMAL]
	var pw: PackedFloat32Array = parr[Mesh.ARRAY_WEIGHTS]
	print("player verts=", pverts.size(), " tris=", pidx.size() / 3)
	check("player free-GLB tris", pidx.size() / 3 < 50000, str(pidx.size() / 3))  # Vi quality bar 21 Dec: hero fidelity, still mobile-safe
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
	check("player painterly texture mode", pmat.get_shader_parameter("use_texture") == 1.0)
	var pcols: PackedColorArray = parr[Mesh.ARRAY_COLOR] if parr[Mesh.ARRAY_COLOR] else PackedColorArray()
	var red_towel := 0
	for c in pcols:
		if c.r > 0.45 and c.g < 0.08 and c.b < 0.08:
			red_towel += 1
	check("no red towel paint", red_towel == 0, str(red_towel))
	for acc in ["VV_Bandana"]:
		check("accessory " + acc, veeran.find_child(acc, true, false) != null)
	# Face small-piece round: lids/lash/brows/moustache parts present,
	# none cast shadows onto the face (black double-row regression).
	var face_att = veeran.find_child("VV_Face", true, false)
	var face_parts := 0
	var face_shadows := 0
	if face_att:
		for part in face_att.find_children("*", "MeshInstance3D", true, false):
			face_parts += 1
			if part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				face_shadows += 1
	check("face parts present (free GLB: none, face in texture)", face_parts == 0, str(face_parts))
	# Face redo: lip geometry flattened (no brown second moustache).
	var lip_z := 0.0
	for v in pverts:
		if absf(v.x) < 0.052 and v.y > 1.600 and v.y < 1.650:
			lip_z = maxf(lip_z, v.z)
	# MPFB natural lips/nose depth (old clay head needed flattening;
	# single-moustache guard is the dark-band check below).
	check("natural lip depth, single moustache", lip_z < 0.120, str(lip_z))
	# No mouth shelf: plate edges must curve back to the cheeks
	# (flat z=0.084 cap read as a brown second moustache, face2).
	var shelf_z := 0.0
	var dark_mouth := 0
	for i in pverts.size():
		var v := pverts[i]
		if absf(v.x) > 0.040 and absf(v.x) < 0.058 and v.y > 1.615 and v.y < 1.645:
			shelf_z = maxf(shelf_z, v.z)
		if absf(v.x) < 0.044 and v.y > 1.620 and v.y < 1.646 and v.z > 0.055 \
				and i < pcols.size() and pcols[i].r < 0.07:
			dark_mouth += 1
	check("no mouth shelf plate", shelf_z < 0.076, str(shelf_z))
	check("no dark mouth band paint", dark_mouth < 25, str(dark_mouth))
	check("face parts cast no shadow", face_shadows == 0, str(face_shadows))
	var ua := vsk.find_bone("upperarm_l")
	# No bone pose scale: scaled bases break arm-IK quaternion casts
	# (measured Basis errors in grip/moves); mesh is already muscular.
	check("no bone pose scale (IK-safe)", vsk.get_bone_pose_scale(ua).is_equal_approx(Vector3.ONE),
		str(vsk.get_bone_pose_scale(ua)))

	print("----")
	print("character_skin fails=", fails.size(), " ", fails)
	quit(0 if fails.is_empty() else 1)

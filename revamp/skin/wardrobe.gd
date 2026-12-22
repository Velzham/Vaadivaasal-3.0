class_name Wardrobe
extends RefCounted
## Coat and gear on the existing models. Rig, meshes and clips stay untouched:
## the coat is a shader tint, gear hangs on bones or copies the hide's own skin weights.

static var _cloth_mesh: ArrayMesh
static var _horn_data: Dictionary = {}
static var _coat_mats: Dictionary = {}

static func dress_bull(root: Node3D, b: Dictionary) -> void:
	if root == null:
		return
	CharacterSkin.apply_bull(root)
	var skel: Skeleton3D = root.find_child("Skeleton3D", true, false)
	if skel == null or b.is_empty():
		return
	var body := skel.get_node_or_null("Bull") as MeshInstance3D
	if body and body.material_override is ShaderMaterial:
		var m := body.material_override as ShaderMaterial
		var coat := str(b.get("coat", "Deep brown"))
		m.set_shader_parameter("coat_color", RevampTheme.color(coat))
		m.set_shader_parameter("coat_amount", 0.0 if coat == "Deep brown" else 0.88)
	var worn: Array = b.get("worn", [])
	_toggle(skel, "Bells", "bells" in worn, func() -> void: _add_bells(skel))
	_toggle(skel, "HornCaps", "horncaps" in worn, func() -> void: _add_caps(skel, body))
	_toggle(skel, "Cloth", "cloth" in worn, func() -> void: _add_cloth(skel, body))

static func dress_player(root: Node3D, worn: Array) -> void:
	if root == null:
		return
	CharacterSkin.apply_player(root)
	var skel: Skeleton3D = root.find_child("Skeleton3D", true, false)
	if skel == null:
		return
	_toggle(skel, "Sash", "towel" in worn, func() -> void: _add_sash(skel))
	_toggle(skel, "Wraps", "wraps" in worn, func() -> void: _add_wraps(skel))

static func _toggle(skel: Skeleton3D, key: String, on: bool, make: Callable) -> void:
	var group := "gear_" + key
	var have: Array = skel.get_children().filter(func(n: Node) -> bool: return n.has_meta(group))
	if on and have.is_empty():
		var before := skel.get_child_count()
		make.call()
		for i in range(before, skel.get_child_count()):
			skel.get_child(i).set_meta(group, true)
	elif not on:
		for n in have:
			n.queue_free()

# Larger brass bells below the garland.
static func _add_bells(skel: Skeleton3D) -> void:
	var brass := CharacterSkin._std(RevampTheme.color("gold"), 0.3, 0.6)
	var n := Node3D.new()
	n.name = "Bells"
	for k in 3:
		var x := (k - 1) * 0.085
		var bell := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.018
		cone.bottom_radius = 0.043
		cone.height = 0.07
		cone.radial_segments = 20
		cone.material = brass
		bell.mesh = cone
		bell.position = Vector3(x, -0.02 - 0.02 * float(k == 1), 0)
		n.add_child(bell)
		n.add_child(CharacterSkin._sphere(0.014, brass, bell.position + Vector3(0, -0.04, 0)))
	CharacterSkin._attach(skel, "neck2", n, Transform3D(Basis.IDENTITY, Vector3(0.01, 0.60, 0.66)))

# Horn tips measured once from the hide mesh, in rest space.
static func _measure_horns(skel: Skeleton3D, body: MeshInstance3D) -> void:
	if not _horn_data.is_empty() or body == null:
		return
	var a := body.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for side in [["horn_L", 1.0], ["horn_R", -1.0]]:
		var tip := Vector3(0, -9, 0)
		for v in verts:
			if v.z > 0.5 and v.x * side[1] > 0.0 and v.y > tip.y:
				tip = v
		var base := Vector3.ZERO
		var n := 0
		for v in verts:
			var d := v.distance_to(tip)
			if v.x * side[1] > 0.0 and d > 0.085 and d < 0.115:
				base += v
				n += 1
		if n > 0:
			var r := 0.0
			base /= n
			for v in verts:
				var d := v.distance_to(tip)
				if v.x * side[1] > 0.0 and d > 0.085 and d < 0.115:
					r = maxf(r, v.distance_to(base) * 0.8)
			_horn_data[side[0]] = [tip, base, r]

static func _add_caps(skel: Skeleton3D, body: MeshInstance3D) -> void:
	_measure_horns(skel, body)
	for bone in _horn_data:
		var tip: Vector3 = _horn_data[bone][0]
		var base: Vector3 = _horn_data[bone][1]
		var r: float = _horn_data[bone][2]
		var up := (tip - base).normalized()
		var basis := Basis(Quaternion(Vector3.UP, up))
		var n := Node3D.new()
		n.name = "HornCaps"
		for part in [[0.0, 0.050, 1.16, 0.95, "accent"], [0.050, 0.018, 0.98, 0.98, "gold"], [0.068, 0.055, 0.86, 0.30, "accent"]]:
			var mi := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.height = part[1]
			cyl.bottom_radius = r * part[2] + 0.003
			cyl.top_radius = r * part[3] + 0.002
			cyl.radial_segments = 16
			cyl.material = CharacterSkin._acc_mat(RevampTheme.color(part[4]), 0.45)
			mi.mesh = cyl
			mi.position = Vector3.UP * (part[0] + part[1] * 0.5)
			n.add_child(mi)
		CharacterSkin._attach(skel, bone, n, Transform3D(basis, base))

# Zari cloth: a grid laid on the hide behind the hump. Each point copies the skin
# weights of the hide point below it, so the cloth bends with the back.
static func _add_cloth(skel: Skeleton3D, body: MeshInstance3D) -> void:
	if body == null:
		return
	if _cloth_mesh == null:
		_cloth_mesh = _build_cloth(body)
	if _cloth_mesh == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "ZariCloth"
	mi.mesh = _cloth_mesh
	mi.skin = body.skin
	skel.add_child(mi)
	mi.skeleton = NodePath("..")
	for s in 2:
		var m := CharacterSkin._acc_mat(RevampTheme.color("crimson" if s == 0 else "gold"), 0.8)
		mi.set_surface_override_material(s, m)

static func _build_cloth(body: MeshInstance3D) -> ArrayMesh:
	var a := body.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	const NZ := 14
	const NA := 25
	const Z0 := -0.62
	const Z1 := -0.13
	const A := 1.42
	const AXIS_Y := 0.74
	var near: Array[int] = []
	near.resize((NZ + 1) * (NA + 1))
	near.fill(-1)
	var score := PackedFloat32Array()
	score.resize(near.size())
	score.fill(INF)
	for i in verts.size():
		var v := verts[i]
		if v.z < Z0 - 0.04 or v.z > Z1 + 0.04 or v.y < 0.45:
			continue
		var ang := atan2(v.x - 0.01, v.y - AXIS_Y)
		if absf(ang) > A + 0.1:
			continue
		var gz := (v.z - Z0) / (Z1 - Z0) * NZ
		var ga := (ang + A) / (2.0 * A) * NA
		for dz in [0, 1]:
			for da in [0, 1]:
				var cz := int(floor(gz)) + int(dz)
				var ca := int(floor(ga)) + int(da)
				if cz < 0 or cz > NZ or ca < 0 or ca > NA:
					continue
				var k := cz * (NA + 1) + ca
				var d := Vector2(gz - cz, ga - ca).length_squared()
				if d < score[k]:
					score[k] = d
					near[k] = i
	if near.has(-1):
		return null
	var radius := PackedFloat32Array()
	radius.resize(near.size())
	for k in near.size():
		var v := verts[near[k]]
		radius[k] = Vector2(v.x - 0.01, v.y - AXIS_Y).length()
	# Two smoothing passes, never below the hide.
	for pass_i in 2:
		var next := radius.duplicate()
		for z in NZ + 1:
			for q in NA + 1:
				var sum := 0.0
				var n := 0
				for off in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
					var zz: int = z + off[0]
					var qq: int = q + off[1]
					if zz >= 0 and zz <= NZ and qq >= 0 and qq <= NA:
						sum += radius[zz * (NA + 1) + qq]
						n += 1
				next[z * (NA + 1) + q] = maxf(radius[z * (NA + 1) + q], sum / n)
		radius = next
	var pos := PackedVector3Array()
	var ob := PackedInt32Array()
	var ow := PackedFloat32Array()
	for z in NZ + 1:
		for q in NA + 1:
			var k := z * (NA + 1) + q
			var ang := -A + 2.0 * A * q / NA
			var r := radius[k] + 0.017
			pos.append(Vector3(0.01 + sin(ang) * r, AXIS_Y + cos(ang) * r, lerpf(Z0, Z1, float(z) / NZ)))
			for w in 4:
				ob.append(bones[near[k] * 4 + w])
				ow.append(weights[near[k] * 4 + w])
	var field := PackedInt32Array()
	var border := PackedInt32Array()
	for z in NZ:
		for q in NA:
			var i0 := z * (NA + 1) + q
			var quad := PackedInt32Array([i0, i0 + 1, i0 + NA + 1, i0 + 1, i0 + NA + 2, i0 + NA + 1])
			if z == 0 or z == NZ - 1 or q <= 1 or q >= NA - 2:
				border.append_array(quad)
			else:
				field.append_array(quad)
	var all := field.duplicate()
	all.append_array(border)
	var normals := CharacterSkin._welded_normals(pos, all)
	for i in normals.size():
		if normals[i].dot(pos[i] - Vector3(0.01, AXIS_Y, pos[i].z)) < 0.0:
			normals[i] = -normals[i]
	var mesh := ArrayMesh.new()
	for part in [field, border]:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pos
		arr[Mesh.ARRAY_NORMAL] = normals
		arr[Mesh.ARRAY_BONES] = ob
		arr[Mesh.ARRAY_WEIGHTS] = ow
		arr[Mesh.ARRAY_INDEX] = part
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

static func _add_sash(skel: Skeleton3D) -> void:
	var n := Node3D.new()
	n.name = "Sash"
	var mat := CharacterSkin._acc_mat(RevampTheme.color("warm"), 0.85)
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.138
	t.outer_radius = 0.182
	t.rings = 40
	t.ring_segments = 10
	t.material = mat
	ring.mesh = t
	ring.scale = Vector3(1.0, 1.5, 0.80)
	n.add_child(ring)
	for k in 2:
		var tail := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.06, 0.24, 0.012)
		box.material = mat
		tail.mesh = box
		tail.position = Vector3(0.12 + 0.035 * k, -0.13, 0.115 - 0.03 * k)
		tail.rotation = Vector3(-0.12, 0.5, 0.1 - 0.22 * k)
		n.add_child(tail)
	# The vest of the new player is wider than the old body.
	var fit := Basis.from_scale(Vector3(1.17, 1.0, 1.24)) if skel.has_meta("palm") else Basis.IDENTITY
	CharacterSkin._attach(skel, "pelvis", n, Transform3D(fit, Vector3(0, 1.0, 0.005)))

static func _add_wraps(skel: Skeleton3D) -> void:
	for side in ["_l", "_r"]:
		var from := skel.get_bone_global_rest(skel.find_bone("lowerarm" + side)).origin
		var to := skel.get_bone_global_rest(skel.find_bone("hand" + side)).origin
		var n := Node3D.new()
		n.name = "Wraps"
		var up := (from - to).normalized()
		for k in 4:
			var mi := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.height = 0.021
			cyl.bottom_radius = 0.0375 + 0.0015 * k
			cyl.top_radius = 0.0385 + 0.0015 * k
			cyl.radial_segments = 18
			cyl.material = CharacterSkin._acc_mat(RevampTheme.color("accent" if k % 2 == 0 else "base"), 0.9)
			mi.mesh = cyl
			mi.position = Vector3.UP * (0.012 + 0.021 * k)
			n.add_child(mi)
		CharacterSkin._attach(skel, "lowerarm" + side, n, Transform3D(Basis(Quaternion(Vector3.UP, up)), to))

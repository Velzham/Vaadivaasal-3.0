class_name Ornaments
extends RefCounted
## கயிறுகள் and கொம்பு அலங்காரம்: ropes and horn paint on the player's own bull. For the look only.
## Drawn on the menu stage. The model, rig and Wardrobe stay as they are.

const ROPE_AT := Vector3(0.0, 0.885, 0.532)         # just above the garland, rest space
const ROPE_DIR := Vector3(0.0, 0.62, 0.78)

static var _loop := PackedVector3Array()

static func dress(root: Node3D, b: Dictionary) -> void:
	var skel: Skeleton3D = root.find_child("Skeleton3D", true, false) if root else null
	var body := skel.get_node_or_null("Bull") as MeshInstance3D if skel else null
	if body == null:
		return
	var rope := {}
	var paint := {}
	for id in b.get("worn", []):
		var x := Career.gear(id)
		if x.get("slot", "") == "rope":
			rope = x
		elif x.has("paint"):
			paint = x
	_swap(skel, "vv_rope", rope, func() -> void: _add_rope(skel, body, rope))
	_swap(skel, "vv_paint", paint, func() -> void: _add_paint(skel, body, paint))

## Replaces the parts of one kind when the item changed.
static func _swap(skel: Skeleton3D, key: String, item: Dictionary, make: Callable) -> void:
	var want: String = item.get("id", "")
	var same := false
	for n in skel.get_children():
		if n.has_meta(key):
			if n.get_meta(key) == want:
				same = true
			else:
				n.queue_free()
	if want == "" or same:
		return
	var before := skel.get_child_count()
	make.call()
	for i in range(before, skel.get_child_count()):
		skel.get_child(i).set_meta(key, want)

## The outline of the neck, measured once on the hide, so the rope lies on it.
static func _outline(body: MeshInstance3D) -> PackedVector3Array:
	if not _loop.is_empty():
		return _loop
	const N := 24
	var up := ROPE_DIR.normalized()
	var side := Vector3.RIGHT
	var fore := up.cross(side)
	var far := PackedFloat32Array()
	far.resize(N)
	for v in body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		var d := v - ROPE_AT
		if absf(d.dot(up)) > 0.03:
			continue
		var q := Vector2(d.dot(side), d.dot(fore))
		if q.length() > 0.29:
			continue
		var k := wrapi(int(round(q.angle() / TAU * N)), 0, N)
		far[k] = maxf(far[k], q.length())
	for k in N:   # a gap takes the value beside it
		if far[k] < 0.05:
			far[k] = maxf(far[wrapi(k - 1, 0, N)], far[wrapi(k + 1, 0, N)])
	for k in N:
		var r := (far[wrapi(k - 1, 0, N)] + 2.0 * far[k] + far[wrapi(k + 1, 0, N)]) / 4.0
		r = maxf(r, far[k]) + 0.010
		_loop.append(side * cos(TAU * k / N) * r + fore * sin(TAU * k / N) * r)
	return _loop

static func _add_rope(skel: Skeleton3D, body: MeshInstance3D, x: Dictionary) -> void:
	var loop := _outline(body)
	var mats := [CharacterSkin._acc_mat(RevampTheme.color(x.color), 0.9), CharacterSkin._acc_mat(RevampTheme.color(x.color2), 0.9)]
	var n := Node3D.new()
	n.name = "NeckRope"
	var strand := CapsuleMesh.new()   # short slanted strands read as a twisted rope
	strand.radius = 0.016
	strand.height = 0.058
	strand.radial_segments = 10
	strand.rings = 3
	const STEPS := 3
	for k in loop.size() * STEPS:
		var a := loop[k / STEPS]
		var b := loop[(k / STEPS + 1) % loop.size()]
		var along := (b - a).normalized()
		var p := a.lerp(b, float(k % STEPS) / STEPS)
		var axis := along.rotated(p.normalized(), 0.6)
		var m := MeshInstance3D.new()
		m.mesh = strand
		m.material_override = mats[k % 2]
		m.transform = Transform3D(Basis(Quaternion(Vector3.UP, axis)), p)
		n.add_child(m)
	CharacterSkin._attach(skel, "neck2", n, Transform3D(Basis.IDENTITY, ROPE_AT))

## paint "tips": the whole tip in one colour. paint "rings": three rings.
static func _add_paint(skel: Skeleton3D, body: MeshInstance3D, x: Dictionary) -> void:
	Wardrobe._measure_horns(skel, body)
	var tips: Array = [[0.0, 0.123, 1.14, 0.26, x.color], [0.0, 0.014, 1.22, 1.20, x.color2]]
	var rings: Array = [[0.0, 0.020, 1.18, 1.10, x.color], [0.036, 0.018, 1.02, 0.94, x.color2], [0.070, 0.016, 0.82, 0.72, x.color]]
	for bone in Wardrobe._horn_data:
		var h: Array = Wardrobe._horn_data[bone]
		var up: Vector3 = (h[0] - h[1]).normalized()
		var n := Node3D.new()
		n.name = "HornPaint"
		for part in (tips if x.paint == "tips" else rings):
			var mi := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.height = part[1]
			cyl.bottom_radius = h[2] * part[2] + 0.003
			cyl.top_radius = h[2] * part[3] + 0.002
			cyl.radial_segments = 20
			cyl.material = CharacterSkin._acc_mat(RevampTheme.color(part[4]), 0.5)
			mi.mesh = cyl
			mi.position = Vector3.UP * (part[0] + part[1] * 0.5)
			n.add_child(mi)
		CharacterSkin._attach(skel, bone, n, Transform3D(Basis(Quaternion(Vector3.UP, up)), h[1]))

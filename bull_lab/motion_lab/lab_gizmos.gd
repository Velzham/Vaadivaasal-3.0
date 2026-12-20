class_name LabGizmos
extends Node3D
## 3D visualization overlays for Bull Motion Lab:
## skeleton bones, joint selection highlight, IK handles, COM plumb line,
## support polygon, hoof contacts, and anatomical violation markers.

var mesh := ImmediateMesh.new()
var mi := MeshInstance3D.new()

func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = true
	mat.render_priority = 12
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func draw_overlays(
	sk: Skeleton3D,
	solver: BullConstraintSolver,
	pose: BullPose,
	validation: Dictionary,
	ik_handles: Array[Dictionary],
	selected_bone: String,
	selected_handle: String,
	show_skeleton: bool,
	show_contacts: bool,
	ground_fn: Callable
) -> void:
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var any := false
	var X := sk.global_transform
	var fk: Array = validation.get("fk", [])

	if show_skeleton and not fk.is_empty():
		for bnm in solver.get_anatomical_bones():
			var id := solver.get_bone_id(bnm)
			var pid := sk.get_bone_parent(id)
			if pid < 0:
				continue
			var p_pos: Vector3 = X * fk[pid].origin
			var c_pos: Vector3 = X * fk[id].origin
			var sel := (bnm == selected_bone)
			var col := Color(1.0, 0.85, 0.2) if sel else Color(0.28, 0.88, 1.0, 0.9)
			mesh.surface_set_color(col)
			mesh.surface_add_vertex(p_pos)
			mesh.surface_set_color(Color.WHITE if sel else col)
			mesh.surface_add_vertex(c_pos)
			if sel:
				_draw_cross(c_pos, 0.045, Color(1.0, 0.85, 0.2))
			any = true

	if show_contacts:
		# Support polygon
		var hull: PackedVector2Array = validation.get("support_hull", PackedVector2Array())
		var margin: float = float(validation.get("com_margin", 0.0))
		var hull_col := Color(0.25, 0.95, 0.4) if margin >= 0.02 else (Color(1.0, 0.78, 0.2) if margin >= -0.035 else Color(1.0, 0.25, 0.25))
		if hull.size() >= 2:
			for i in hull.size():
				var a := hull[i]
				var b := hull[(i + 1) % hull.size()]
				var ya: float = ground_fn.call(a.x, a.y) + 0.014
				var yb: float = ground_fn.call(b.x, b.y) + 0.014
				mesh.surface_set_color(hull_col)
				mesh.surface_add_vertex(Vector3(a.x, ya, a.y))
				mesh.surface_set_color(hull_col)
				mesh.surface_add_vertex(Vector3(b.x, yb, b.y))
			any = true

		# Hoof contact rings
		var soles: Array = validation.get("hoof_soles", [])
		for j in mini(4, soles.size()):
			var s: Vector3 = soles[j]
			var planted := pose.hoof_contacts[j]
			var col := Color(0.25, 1.0, 0.35) if planted else Color(1.0, 0.6, 0.15)
			var gy: float = ground_fn.call(s.x, s.z) + 0.01
			_draw_circle_xz(Vector3(s.x, gy if planted else s.y, s.z), 0.10 if planted else 0.06, col)
			any = true

		# COM sphere & plumb line
		if validation.has("com_world") and validation.has("com_proj"):
			var cw: Vector3 = validation.com_world
			var cp: Vector3 = validation.com_proj
			_draw_cross(cw, 0.075, Color(1.0, 0.35, 0.95))
			mesh.surface_set_color(Color(1.0, 0.35, 0.95))
			mesh.surface_add_vertex(cw)
			mesh.surface_set_color(hull_col)
			mesh.surface_add_vertex(cp)
			_draw_circle_xz(cp, 0.065, hull_col)
			any = true

	# IK handles
	for h in ik_handles:
		var pos: Vector3 = h.world_pos
		var sel: bool = (str(h.id) == selected_handle)
		var col: Color = Color(1.0, 0.95, 0.25) if sel else Color(h.color)
		_draw_cross(pos, 0.07 if sel else 0.05, col)
		_draw_circle_xz(pos, 0.07 if sel else 0.045, col)
		any = true

	# Violation markers
	var violations: Array = validation.get("violations", [])
	for v in violations:
		if v.has("world_pos"):
			var wp: Vector3 = v.world_pos
			var vcol := Color(1.0, 0.2, 0.2) if v.get("severity", "error") == "error" else Color(1.0, 0.75, 0.15)
			_draw_cross(wp, 0.11, vcol)
			any = true

	if not any:
		mesh.surface_add_vertex(Vector3.ZERO)
		mesh.surface_add_vertex(Vector3.ZERO)
	mesh.surface_end()

func _draw_circle_xz(center: Vector3, r: float, col: Color) -> void:
	for k in 16:
		var a0 := TAU * float(k) / 16.0
		var a1 := TAU * float(k + 1) / 16.0
		mesh.surface_set_color(col)
		mesh.surface_add_vertex(center + Vector3(cos(a0) * r, 0.0, sin(a0) * r))
		mesh.surface_set_color(col)
		mesh.surface_add_vertex(center + Vector3(cos(a1) * r, 0.0, sin(a1) * r))

func _draw_cross(c: Vector3, r: float, col: Color) -> void:
	for axis in [Vector3(r, 0, 0), Vector3(0, r, 0), Vector3(0, 0, r)]:
		mesh.surface_set_color(col)
		mesh.surface_add_vertex(c - axis)
		mesh.surface_set_color(col)
		mesh.surface_add_vertex(c + axis)

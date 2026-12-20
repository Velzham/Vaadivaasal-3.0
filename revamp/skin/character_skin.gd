class_name CharacterSkin
extends RefCounted
## Procedural stylised reskin for bull + player (docs/ART_BIBLE.md,
## docs/RIG_AUDIT.md). Applied at load in arena, bull preview and bull lab.
##
## Why vertex-colour repaint: both GLBs are single-surface bodies (bull body
## is one textured surface, player one vertex-painted surface), and shader
## VERTEX is post-skinning model space, so position zones in a shader would
## swim during animation. Repainting rest-pose vertex colours (zones from
## rest position + dominant bone) keeps markings glued to the body, drops
## the photoreal texture, and preserves the 62-bone rig, Bull Engine and all
## 36 bull blend shapes (verified: surface_get_blend_shape_arrays round-trip).
## Vertex alpha encodes roughness for stylised_skin.gdshader.
##
## All colours come from RevampTheme palette tokens (no hardcoded palette).

const SKIN_SHADER := "res://revamp/skin/stylised_skin.gdshader"
const ZEBRA_SHADER := "res://revamp/skin/zebra_cloth.gdshader"

static func _pal() -> VVPaletteTokens:
	# Autoload lookup via tree (bare identifier fails to compile in some
	# --script harness contexts); fall back to the default palette.
	var loop := Engine.get_main_loop() as SceneTree
	if loop and loop.root and loop.root.has_node("RevampTheme"):
		return loop.root.get_node("RevampTheme").tokens
	return VVPaletteTokens.sunrise_crimson()

static func _mat(rim_amount: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SKIN_SHADER)
	m.set_shader_parameter("rim_color", _pal().color("warm"))
	m.set_shader_parameter("rim_amount", rim_amount)
	return m

static func _std(c: Color, rough: float, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metallic
	return m

# Deterministic 0..1 hash from rest position: subtle coat/cloth breakup and
# dust speckle that stays glued to the surface (baked, never swims).
static func _hash(p: Vector3, scale: float) -> float:
	var q := (p * scale).floor()
	var h := sin(q.x * 127.1 + q.y * 311.7 + q.z * 74.7) * 43758.5453
	return h - floor(h)

static func _dominant_bone(bones: PackedInt32Array, weights: PackedFloat32Array, v: int, per: int) -> int:
	var best := -1
	var best_w := -1.0
	for k in per:
		var w := weights[v * per + k]
		if w > best_w:
			best_w = w
			best = bones[v * per + k]
	return best

# Rebuild a mesh with new vertex colours, preserving surfaces, blend shapes
# (names/order/mode) and skinning arrays. Returns the new ArrayMesh.
static func _repaint(mi: MeshInstance3D, painter: Callable) -> void:
	var src := mi.mesh as ArrayMesh
	if src == null:
		return
	var out := ArrayMesh.new()
	out.blend_shape_mode = src.blend_shape_mode
	for i in src.get_blend_shape_count():
		out.add_blend_shape(src.get_blend_shape_name(i))
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES] if arrays[Mesh.ARRAY_BONES] else PackedInt32Array()
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS] if arrays[Mesh.ARRAY_WEIGHTS] else PackedFloat32Array()
		var orig: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] else PackedColorArray()
		var per := 0
		if verts.size() > 0 and bones.size() >= verts.size():
			per = bones.size() / verts.size()
		var cols := PackedColorArray()
		cols.resize(verts.size())
		for v in verts.size():
			var bone := _dominant_bone(bones, weights, v, per) if per > 0 else -1
			var oc := orig[v] if v < orig.size() else Color.WHITE
			cols[v] = painter.call(verts[v], bone, oc)
		arrays[Mesh.ARRAY_COLOR] = cols
		# Drop unused extra UV/custom channels (Veeran TEXCOORD_1..3 import as
		# ARRAY_TEX_UV2/CUSTOM0); add_surface_from_arrays cannot infer their
		# format and our shader does not read them.
		arrays[Mesh.ARRAY_TEX_UV2] = null
		for ci in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
			arrays[ci] = null
		var bs: Array = src.surface_get_blend_shape_arrays(s) if src.get_blend_shape_count() > 0 else []
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, bs)
		if src.surface_get_material(s):
			out.surface_set_material(s, src.surface_get_material(s))
	mi.mesh = out

static func _bone_names(skel: Skeleton3D) -> Dictionary:
	var names := {}
	if skel:
		for i in skel.get_bone_count():
			names[i] = skel.get_bone_name(i)
	return names

# Attach `node` under a BoneAttachment3D on `bone`, positioned by its desired
# rest-pose transform in skeleton/mesh space (GLB rest geometry space).
static func _attach(skel: Skeleton3D, bone: String, node: Node3D, rest_xform: Transform3D) -> bool:
	if skel == null:
		return false
	var idx := skel.find_bone(bone)
	if idx < 0:
		return false
	var att := BoneAttachment3D.new()
	att.name = "VV_" + node.name
	att.bone_name = bone
	skel.add_child(att)
	att.add_child(node)
	node.transform = skel.get_bone_global_rest(idx).affine_inverse() * rest_xform
	return true

static func _sphere(r: float, mat: Material, pos: Vector3, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 20
	sm.rings = 12
	sm.material = mat
	mi.mesh = sm
	mi.position = pos
	mi.scale = scl
	return mi

# ---------------------------------------------------------------- bull ----

static func apply_bull(root: Node3D) -> void:
	if root == null or root.has_meta("vv_skin_bull"):
		return
	root.set_meta("vv_skin_bull", true)
	var pal := _pal()
	var skel: Skeleton3D = root.find_child("Skeleton3D", true, false)
	var names := _bone_names(skel)
	var hide := pal.color("bull_hide")
	var hide_dark := pal.color("bull_hide_dark")
	var hide_light := pal.color("bull_hide_light")
	var horn_c := pal.color("bull_horn")
	var gold := pal.color("gold")
	var red := pal.color("accent")
	var dust := pal.color("dust")
	var mat := _mat(0.20)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_i := mi as MeshInstance3D
		if mesh_i.name.begins_with("Eye"):
			_reskin_eye(mesh_i, pal)
			continue
		_repaint(mesh_i, func(p: Vector3, bone: int, _oc: Color) -> Color:
			var bn: String = names.get(bone, "")
			var c: Color
			var rough := 0.52
			if bn.begins_with("horn"):
				# Bone horn, painted gold tip with a signal-red band (bible:
				# painted horn accents in palette signal colours). Dark base
				# gradient: horn-bone weights also cover the skull cap.
				c = hide_dark.lerp(horn_c, clampf((p.y - 1.07) / 0.11, 0.0, 1.0))
				rough = 0.34
				if p.y > 1.275:
					c = gold
				elif p.y > 1.225:
					c = red.lerp(horn_c, 0.25)
				elif p.y > 1.16:
					c = horn_c.lerp(gold, 0.35)
			elif bn.ends_with("_hoof"):
				c = hide_dark.darkened(0.35)
				rough = 0.38
			elif bn.begins_with("ear"):
				c = hide.lerp(hide_light, 0.35)
			elif bn == "head":
				c = hide_dark
				if p.z > 0.76: # muzzle: lighter, warm
					c = hide_dark.lerp(hide_light, clampf((p.z - 0.76) / 0.16, 0.0, 1.0) * 0.62)
				elif p.y > 1.0 and p.z > 0.52: # forehead patch
					c = hide_dark.lerp(hide_light, 0.14)
			elif bn.begins_with("tail") and p.y < 0.48:
				c = hide_dark.darkened(0.15) # tail tuft
				rough = 0.72
			else:
				# Body: dark cape over hump/shoulders fading to flank, pale
				# belly, darker leg points, dusty lower legs.
				c = hide
				var cape := clampf((p.y - 0.82) / 0.34, 0.0, 1.0) * clampf((p.z + 0.25) / 0.75, 0.0, 1.0)
				c = c.lerp(hide_dark, cape * 0.85)
				if p.y < 0.58 and absf(p.x) < 0.17 and p.z > -0.75 and p.z < 0.55:
					c = c.lerp(hide_light, clampf((0.58 - p.y) / 0.30, 0.0, 1.0) * 0.55)
				if p.y < 0.34:
					c = c.lerp(hide_dark, clampf((0.34 - p.y) / 0.34, 0.0, 1.0) * 0.45)
				if p.y < 0.16:
					c = c.lerp(dust, clampf((0.16 - p.y) / 0.16, 0.0, 1.0) * 0.35)
			var n := _hash(p, 46.0)
			c = c.lerp(c.lightened(0.10), n * 0.35)
			c.a = rough
			return c)
		mesh_i.material_override = mat
	_add_garland(root, skel, pal)

static func _reskin_eye(mi: MeshInstance3D, pal: VVPaletteTokens) -> void:
	# Eye.L/Eye.R: 7 named surfaces (Sable pupil, Amber iris, Limbus ring,
	# Lash, Lid, Brow, Fold). Stylised: glossy near-black pupil, bright gold
	# iris, hide-tone lid/brow. Geometry untouched (rig-safe).
	var by_name := {
		"Sable": _std(pal.color("text"), 0.12),
		"Amber": _std(pal.color("gold").lerp(pal.color("warm"), 0.35), 0.18),
		"Limbus": _std(pal.color("bull_hide_dark"), 0.20),
		"Lash": _std(pal.color("text"), 0.55),
		"Lid": _std(pal.color("bull_hide").lerp(pal.color("bull_hide_light"), 0.25), 0.55),
		"Brow": _std(pal.color("bull_hide_dark"), 0.65),
		"Fold": _std(pal.color("bull_hide_dark").lerp(pal.color("bull_hide"), 0.4), 0.65),
	}
	# Slight emissive lift so the iris reads expressive at gameplay distance.
	(by_name["Amber"] as StandardMaterial3D).emission_enabled = true
	(by_name["Amber"] as StandardMaterial3D).emission = pal.color("warm")
	(by_name["Amber"] as StandardMaterial3D).emission_energy_multiplier = 0.22
	if mi.mesh == null:
		return
	for s in mi.mesh.get_surface_count():
		var orig := mi.mesh.surface_get_material(s)
		var key := orig.resource_name if orig else ""
		if by_name.has(key):
			mi.set_surface_override_material(s, by_name[key])

static func _add_garland(root: Node3D, skel: Skeleton3D, pal: VVPaletteTokens) -> void:
	if skel == null or root.find_child("VV_Garland", true, false):
		return
	var garland := Node3D.new()
	garland.name = "Garland"
	# Ring around the neck: centre/axis from rest geometry (head z 0.70..0.95,
	# neck z 0.40..0.65). Torus axis is +Y; tilt it onto the neck axis.
	var centre := Vector3(0.0, 0.86, 0.50)
	var neck_dir := Vector3(0.0, 0.62, 0.78).normalized()
	var basis := Basis(Quaternion(Vector3.UP, neck_dir))
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.285
	torus.outer_radius = 0.325
	torus.rings = 36
	torus.ring_segments = 10
	torus.material = _std(pal.color("bull_hide_dark"), 0.9)
	ring.mesh = torus
	garland.add_child(ring)
	var flower_mats := [
		_std(pal.color("marigold"), 0.75),
		_std(pal.color("gold"), 0.75),
		_std(pal.color("marigold").lerp(pal.color("warm"), 0.5), 0.75),
		_std(pal.color("warm"), 0.75),
		_std(pal.color("gold"), 0.75),
		_std(pal.color("accent").lerp(pal.color("warm"), 0.45), 0.75),
	]
	var count := 26
	for i in count:
		var a := TAU * float(i) / float(count)
		var pos := Vector3(cos(a) * 0.305, 0.0, sin(a) * 0.305)
		var f := _sphere(0.034, flower_mats[i % flower_mats.size()], pos, Vector3(1.0, 0.78, 1.0))
		garland.add_child(f)
	# Gold bells at the throat (bottom-front of the ring in rest space).
	var bell_mat := _std(pal.color("gold"), 0.30, 0.65)
	for dx in [-0.09, 0.0, 0.09]:
		var bell := _sphere(0.032, bell_mat, Vector3(dx, -0.015, 0.305))
		garland.add_child(bell)
	_attach(skel, "neck2", garland, Transform3D(basis, centre))

# -------------------------------------------------------------- player ----

# Veeran.glb vertex-paint keys (single surface, 8 flat colours, measured).
const _KEYS := {
	"skin": Color(0.35, 0.09, 0.03),
	"hair": Color(0.01, 0.01, 0.0),
	"cream": Color(1.0, 0.88, 0.63),   # vest + dhoti
	"towel": Color(0.55, 0.02, 0.01),   # shoulder towel
	"orange": Color(0.81, 0.35, 0.02),  # dhoti trim
	"tan": Color(0.81, 0.68, 0.45),     # dhoti panels
	"dark": Color(0.04, 0.01, 0.01),    # eyes / brows / moustache paint
	"belt": Color(0.27, 0.01, 0.0),
}

static func _nearest_key(c: Color) -> String:
	var best := "skin"
	var best_d := 1e9
	for k in _KEYS:
		var key: Color = _KEYS[k]
		var d := (Vector3(c.r, c.g, c.b) - Vector3(key.r, key.g, key.b)).length_squared()
		if d < best_d:
			best_d = d
			best = k
	return best

static func apply_player(root: Node3D) -> void:
	if root == null or root.has_meta("vv_skin_player"):
		return
	root.set_meta("vv_skin_player", true)
	var pal := _pal()
	var skel: Skeleton3D = root.find_child("Skeleton3D", true, false)
	var skin_c := pal.color("player_skin")
	var cloth := pal.color("player_cloth")
	var hair_c := pal.color("player_hair")
	var dust := pal.color("dust")
	var mat := _mat(0.22)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_i := mi as MeshInstance3D
		_repaint(mesh_i, func(p: Vector3, _bone: int, oc: Color) -> Color:
			var key := _nearest_key(oc)
			var c: Color
			var rough := 0.55
			match key:
				"skin":
					c = skin_c
					if p.y > 1.26 and p.y < 1.54 and absf(p.x) > 0.034 and absf(p.x) < 0.165:
						# Fill the jagged painted neckline: clean tank straps,
						# skin scoop only at centre chest/neck.
						c = cloth
						rough = 0.92
					rough = 0.50
					if p.y < 0.48: # dusty lower legs / bare feet
						c = c.lerp(dust, clampf((0.48 - p.y) / 0.48, 0.0, 1.0) * 0.38)
				"hair", "dark":
					c = hair_c
					rough = 0.62
					if p.y > 1.56 and p.y < 1.742 and p.z > 0.045 and absf(p.x) < 0.075:
						# Erase painted moustache/eye-slits; mesh features replace
						# them. Brows (y > 1.742) and hair stay.
						c = skin_c
						rough = 0.50
				"cream", "orange", "tan":
					# Black sleeveless tank (y > ~1.02) + black shorts below.
					# Dhoti geometry stays (documented in RIG_AUDIT.md); black
					# + dust reads as the reference outfit at game distance.
					c = cloth
					rough = 0.92
					if p.y < 1.02:
						c = cloth.lightened(0.03)
					var dust_amt := 0.05 + 0.20 * clampf((0.95 - p.y) / 0.6, 0.0, 1.0)
					c = c.lerp(dust, dust_amt * (0.35 + 0.65 * _hash(p, 30.0)))
				"towel":
					# Reference has no shoulder towel; paint it cloth-black so
					# it reads as part of the tank (geometry documented).
					c = cloth.darkened(0.12)
					rough = 0.92
					c = c.lerp(dust, 0.08 * _hash(p, 30.0))
				_:
					c = cloth.darkened(0.2)
					rough = 0.85
			var n := _hash(p, 52.0)
			c = c.lerp(c.lightened(0.08), n * 0.30)
			c.a = rough
			return c)
		mesh_i.material_override = mat
	_add_player_accessories(root, skel, pal)

static func _add_player_accessories(root: Node3D, skel: Skeleton3D, pal: VVPaletteTokens) -> void:
	if skel == null or root.find_child("VV_Bandana", true, false):
		return
	var hair_mat := _std(pal.color("player_hair"), 0.62)
	var zebra := ShaderMaterial.new()
	zebra.shader = load(ZEBRA_SHADER)
	zebra.set_shader_parameter("stripe_dark", pal.color("player_cloth"))
	zebra.set_shader_parameter("stripe_light", pal.color("base"))
	zebra.set_shader_parameter("rim_color", pal.color("warm"))

	# --- zebra bandana: ring + knot + two tails at the back ---
	var bandana := Node3D.new()
	bandana.name = "Bandana"
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.098
	torus.outer_radius = 0.124
	torus.rings = 40
	torus.ring_segments = 12
	torus.material = zebra
	ring.mesh = torus
	ring.scale = Vector3(1.0, 1.0, 1.14)
	bandana.add_child(ring)
	var knot := _sphere(0.036, zebra, Vector3(0.0, -0.01, -0.128), Vector3(1.15, 0.85, 0.9))
	bandana.add_child(knot)
	for side in [-1.0, 1.0]:
		var tail := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.040, 0.15, 0.010)
		box.material = zebra
		tail.mesh = box
		tail.position = Vector3(side * 0.026, -0.095, -0.130)
		tail.rotation = Vector3(deg_to_rad(14.0), 0.0, side * deg_to_rad(13.0))
		bandana.add_child(tail)
	var band_xform := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-6.0)), Vector3(0.0, 1.778, -0.004))
	_attach(skel, "Head", bandana, band_xform)

	# --- expressive eyes + moustache (painted features are tiny/dark) ---
	var face := Node3D.new()
	face.name = "Face"
	var white := _std(pal.color("base"), 0.20)
	var pupil := _std(pal.color("text"), 0.14)
	for side in [-1.0, 1.0]:
		# Dark glossy animated-film eyes + catchlight (white eyeball spheres
		# read googly on this mesh; reference eyes are dark).
		face.add_child(_sphere(0.0098, pupil, Vector3(side * 0.036, 1.716, 0.088), Vector3(1.0, 1.18, 0.55)))
		face.add_child(_sphere(0.0030, white, Vector3(side * 0.033, 1.721, 0.094)))
		var mo := _sphere(0.022, hair_mat, Vector3(side * 0.023, 1.650, 0.093), Vector3(1.55, 0.38, 0.50))
		mo.rotation.z = side * deg_to_rad(-16.0)
		face.add_child(mo)
	_attach(skel, "Head", face, Transform3D.IDENTITY)

	# --- thin necklace + gold pendant ---
	var neck := Node3D.new()
	neck.name = "Necklace"
	var cord := MeshInstance3D.new()
	var ct := TorusMesh.new()
	ct.inner_radius = 0.050
	ct.outer_radius = 0.0575
	ct.rings = 32
	ct.ring_segments = 8
	ct.material = _std(pal.color("bull_hide_dark"), 0.7)
	cord.mesh = ct
	cord.scale = Vector3(1.0, 1.0, 1.12)
	neck.add_child(cord)
	neck.add_child(_sphere(0.0135, _std(pal.color("gold"), 0.3, 0.6), Vector3(0.0, -0.052, 0.056)))
	var neck_xform := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(16.0)), Vector3(0.0, 1.518, 0.004))
	_attach(skel, "neck_01", neck, neck_xform)

	# --- wrist band (right wrist, per reference) ---
	var wrist := Node3D.new()
	wrist.name = "WristBand"
	var band := MeshInstance3D.new()
	var bt := TorusMesh.new()
	bt.inner_radius = 0.031
	bt.outer_radius = 0.040
	bt.rings = 24
	bt.ring_segments = 8
	bt.material = _std(pal.color("crimson").darkened(0.45), 0.8)
	band.mesh = bt
	band.rotation.z = deg_to_rad(90.0) # torus axis onto forearm (rest X axis)
	wrist.add_child(band)
	_attach(skel, "lowerarm_r", wrist, Transform3D(Basis.IDENTITY, Vector3(-0.655, 1.456, -0.065)))

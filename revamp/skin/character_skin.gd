class_name CharacterSkin
extends RefCounted
## Procedural stylised reskin for bull + player (docs/ART_BIBLE.md,
## docs/RIG_AUDIT.md). Applied at load in arena, bull preview and bull lab.
##
## Round 2 (Vi rejected round 1 as blocky / not close to reference texture).
## Measured root causes, and the fix for each:
## 1. NOT low-poly: bull 37,447 verts / 61,924 tris (edge median 1.2 cm,
##    smooth normals, 0 hard-edge positions); player 13,364 / 18,078
##    (head alone ~6,641 tris). Subdividing the bull would quadruple cost
##    for nothing and endanger its 36 blend shapes, so the bull is not
##    subdivided. The player IS midpoint-subdivided once (18k -> 72k tris,
##    weights/normals interpolated, cached) because of (2).
## 2. Hard vertex-paint boundaries at triangle resolution: player chest
##    edges run to ~4 cm, so the tank neckline was a 4 cm zigzag and the
##    hairline scalloped. Player UVs cannot carry a texture (measured UV
##    triangle area = 10.2x the atlas, massive overlap), so after
##    subdivision the paint is re-evaluated ANALYTICALLY per vertex
##    (scoop neckline curve, armhole curve, hairline, lips) with soft
##    smoothstep edges: boundaries become clean curves, not zigzags.
## 3. Bull lost all surface detail: round 1 dropped its texture for flat
##    vertex colour + floored-hash speckle (per-2cm-cell random mottling =
##    faceted clay). The bull UV atlas is proper (area sum 0.412), so zone
##    weights are now baked into bull_mask_a/b.png by
##    tools/gen_skin_masks.py and the shader mixes palette-token colours
##    by weight: smooth cape/muzzle/horn-band gradients + cavity AO +
##    roughness variation at ~3 mm texel resolution, palette still
##    one-file changeable.
## 4. Lighting flattened form: unlit fresnel emission rim + GGX streaks.
##    stylised_skin.gdshader now does wrap diffuse, backlight subsurface
##    approximation, broad matte sheen and light-gated rim.
## 5. Accessories read as primitives: thin zebra ring (reference is a wide
##    head cloth), bead eyes, slug moustache, candy-bead garland. Rebuilt:
##    wide ribbon bandana + knot + curved tails, almond eyes with iris/
##    pupil/catchlight/lid line, thick brows, single wide moustache,
##    scalloped marigold flowers + gold bells.
## 6. Geometry that fought the reference: shoulder towel (no counterpart)
##    is shrunk inside the torso in rest pose (single-bone weighted, so it
##    stays buried); dhoti skirt is tapered + hem lifted with a centre
##    notch so it reads as shorts; hair volume shrunk slightly; Taubin
##    smoothing (welded, masked) rounds silhouettes without volume loss;
##    normals are blended toward welded area-weighted smooth normals
##    (player cloth had 372 hard-edge positions, pleats faceted).
##
## Rig safety: 62-bone bull rig + 36 blend shapes untouched (repaint only
## blends normals, round-trips blend shape arrays); player 65 bones and
## arm-IK references untouched, weights interpolated + renormalised, no
## bone pose scale. All colours are RevampTheme palette tokens.

const SKIN_SHADER := "res://revamp/skin/stylised_skin.gdshader"
const ZEBRA_SHADER := "res://revamp/skin/zebra_cloth.gdshader"
const BULL_MASK_A := "res://revamp/skin/bull_mask_a.png"
const BULL_MASK_B := "res://revamp/skin/bull_mask_b.png"
const BULL_ALBEDO := "res://revamp/skin/textures/bull_albedo.png"
const BULL_ROUGH := "res://revamp/skin/textures/bull_roughness.png"
const PLAYER_ALBEDO := "res://revamp/skin/textures/veeran_albedo.png"
const PLAYER_ROUGH := "res://revamp/skin/textures/veeran_roughness.png"

# Built meshes are cached per palette: subdivision/Taubin run once per
# process, arena + preview + lab share the result.
static var _cache_key := ""
static var _bull_mesh: ArrayMesh
static var _player_mesh: ArrayMesh
static var _flower_mesh: ArrayMesh


static func _pal() -> VVPaletteTokens:
	var loop := Engine.get_main_loop() as SceneTree
	if loop and loop.root and loop.root.has_node("RevampTheme"):
		return loop.root.get_node("RevampTheme").tokens
	return VVPaletteTokens.sunrise_crimson()


static func _key_for(pal: VVPaletteTokens) -> String:
	var parts := []
	for tok in ["bull_hide", "bull_hide_dark", "bull_hide_light", "bull_horn",
			"player_skin", "player_skin_light", "player_cloth", "player_hair",
			"dust", "marigold", "gold", "accent", "warm", "base"]:
		parts.append(pal.color(tok).to_html())
	return ",".join(parts)


static func _skin_mat(pal: VVPaletteTokens, use_mask: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SKIN_SHADER)
	m.set_shader_parameter("use_mask", 1.0 if use_mask else 0.0)
	m.set_shader_parameter("sss_color", pal.color("warm"))
	m.set_shader_parameter("ambient_color", pal.color("base"))
	m.set_shader_parameter("ambient_amount", 0.22)
	if use_mask:
		m.set_shader_parameter("mask_a", load(BULL_MASK_A))
		m.set_shader_parameter("mask_b", load(BULL_MASK_B))
		m.set_shader_parameter("col_base", pal.color("bull_hide"))
		m.set_shader_parameter("col_dark", pal.color("bull_hide_dark"))
		m.set_shader_parameter("col_light", pal.color("bull_hide_light"))
		m.set_shader_parameter("col_horn", pal.color("bull_horn"))
		m.set_shader_parameter("col_gold", pal.color("gold"))
		m.set_shader_parameter("col_accent", pal.color("accent"))
		m.set_shader_parameter("col_dust", pal.color("dust"))
		m.set_shader_parameter("sss_amount", 0.18)
		m.set_shader_parameter("rim_amount", 0.09)
		m.set_shader_parameter("spec_amount", 0.10)
		m.set_shader_parameter("wrap_amount", 0.45)
	else:
		m.set_shader_parameter("sss_amount", 0.16)
		m.set_shader_parameter("rim_amount", 0.08)
		m.set_shader_parameter("spec_amount", 0.06)
		m.set_shader_parameter("wrap_amount", 0.42)
	return m



# Imported texture if available; raw-file fallback so a fresh checkout
# (textures not yet imported by the editor) still renders correctly.
static func _load_tex(path: String) -> Texture2D:
	var t: Texture2D = load(path) as Texture2D
	if t != null:
		return t
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img == null:
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# Blender-textured body material: keep baked albedo/roughness, apply only
# stylised wrap/SSS lighting. No vertex repaint (would misclassify the
# final Blender colours) and no mesh rebuild (rig/blend shapes untouched).
static func _tex_mat(pal: VVPaletteTokens, albedo: String, rough_tex: String,
		sss: float, rim: float, spec: float, wrap: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SKIN_SHADER)
	# Painterly vertex-colour albedo (art/paint_painterly_textures.py):
	# COLOR.rgb is the painted albedo, COLOR.a roughness. The baked-UV
	# texture path printed camo in Godot (tiny/fragmented UV islands +
	# dilation/mip bleed, measured 21 Dec 2026), so bodies use vertex
	# paint; baked PNGs remain in revamp/skin/textures as reference.
	m.set_shader_parameter("use_texture", 0.0)
	m.set_shader_parameter("sss_color", pal.color("warm").lerp(pal.color("player_skin_light"), 0.60))
	m.set_shader_parameter("ambient_color", pal.color("base"))
	m.set_shader_parameter("ambient_amount", 0.20)
	m.set_shader_parameter("painterly_amount", 0.22 if "veeran" in albedo else 0.20)
	m.set_shader_parameter("saturation_amount", 0.80 if "veeran" in albedo else 0.95)
	m.set_shader_parameter("sss_amount", sss)
	m.set_shader_parameter("rim_amount", rim)
	m.set_shader_parameter("spec_amount", spec)
	m.set_shader_parameter("wrap_amount", wrap)
	return m


# Accessory material: same wrap/SSS lighting as the body, token colour.
static func _acc_mat(c: Color, rough: float, spec: float = 0.16) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SKIN_SHADER)
	m.set_shader_parameter("albedo_tint", c)
	m.set_shader_parameter("roughness_override", rough)
	m.set_shader_parameter("sss_color", _pal().color("warm"))
	m.set_shader_parameter("sss_amount", 0.14)
	m.set_shader_parameter("rim_amount", 0.08)
	m.set_shader_parameter("ambient_color", _pal().color("base"))
	m.set_shader_parameter("ambient_amount", 0.22)
	m.set_shader_parameter("spec_amount", spec)
	return m


static func _std(c: Color, rough: float, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metallic
	return m


# Smooth 3D value noise (trilinear, smoothstepped): soft mottling that
# stays glued to the surface. Replaces round 1's floored hash cells.
static func _hash3(ix: int, iy: int, iz: int) -> float:
	var h := sin(float(ix) * 127.1 + float(iy) * 311.7 + float(iz) * 74.7) * 43758.5453
	return h - floor(h)


static func _noise3(p: Vector3) -> float:
	var i := Vector3i(floori(p.x), floori(p.y), floori(p.z))
	var f := p - Vector3(i)
	var u := f * f * (Vector3.ONE * 3.0 - f * 2.0)
	var out := 0.0
	for dx in 2:
		for dy in 2:
			for dz in 2:
				var w := (u.x if dx else 1.0 - u.x) * (u.y if dy else 1.0 - u.y) \
					* (u.z if dz else 1.0 - u.z)
				out += w * _hash3(i.x + dx, i.y + dy, i.z + dz)
	return out


static func _fbm(p: Vector3) -> float:
	return _noise3(p) * 0.68 + _noise3(p * 2.7 + Vector3(3.1, 1.7, 5.3)) * 0.32


static func _dominant_bone(bones: PackedInt32Array, weights: PackedFloat32Array, v: int, per: int) -> int:
	var best := -1
	var best_w := -1.0
	for k in per:
		var w := weights[v * per + k]
		if w > best_w:
			best_w = w
			best = bones[v * per + k]
	return best


static func _bone_names(skel: Skeleton3D) -> Dictionary:
	var names := {}
	if skel:
		for i in skel.get_bone_count():
			names[i] = skel.get_bone_name(i)
	return names


# Area-weighted smooth normals, welded by quantised position so UV-seam
# duplicates shade as one surface.
static func _welded_normals(verts: PackedVector3Array, index: PackedInt32Array) -> PackedVector3Array:
	var weld := {}
	var wid := PackedInt32Array()
	wid.resize(verts.size())
	for v in verts.size():
		var p := verts[v]
		var k := Vector3i(roundi(p.x * 20000.0), roundi(p.y * 20000.0), roundi(p.z * 20000.0))
		if not weld.has(k):
			weld[k] = weld.size()
		wid[v] = weld[k]
	var acc := PackedVector3Array()
	acc.resize(weld.size())
	for t in range(0, index.size() - 2, 3):
		var a := verts[index[t]]
		var fn := (verts[index[t + 1]] - a).cross(verts[index[t + 2]] - a)
		acc[wid[index[t]]] += fn
		acc[wid[index[t + 1]]] += fn
		acc[wid[index[t + 2]]] += fn
	var out := PackedVector3Array()
	out.resize(verts.size())
	for v in verts.size():
		var n := acc[wid[v]]
		out[v] = n.normalized() if n.length_squared() > 1e-12 else Vector3.UP
	return out


static func _index_of(arrays: Array, vert_count: int) -> PackedInt32Array:
	if arrays[Mesh.ARRAY_INDEX]:
		return arrays[Mesh.ARRAY_INDEX]
	var idx := PackedInt32Array()
	idx.resize(vert_count)
	for i in vert_count:
		idx[i] = i
	return idx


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


static func _sphere(r: float, mat: Material, pos: Vector3, scl: Vector3 = Vector3.ONE,
		radial: int = 24, rings: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = radial
	sm.rings = rings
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
	var mat := _tex_mat(pal, BULL_ALBEDO, BULL_ROUGH, 0.18, 0.09, 0.10, 0.45)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_i := mi as MeshInstance3D
		if mesh_i.name.begins_with("Eye"):
			_reskin_eye(mesh_i, pal)
			continue
		mesh_i.material_override = mat
	_add_garland(root, skel, pal)
	_add_bull_catchlights(skel, pal)


# Bull geometry is already dense + smooth-normalled; only blend normals
# 30% toward welded smooth (softens horn/hoof ridges) and whiten vertex
# colour (albedo now comes from the mask textures). Blend shapes and
# skinning arrays round-trip untouched.
static func _build_bull_mesh(src: ArrayMesh) -> ArrayMesh:
	if src == null:
		return null
	var out := ArrayMesh.new()
	out.blend_shape_mode = src.blend_shape_mode
	for i in src.get_blend_shape_count():
		out.add_blend_shape(src.get_blend_shape_name(i))
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var smooth := _welded_normals(verts, _index_of(arrays, verts.size()))
		var blended := PackedVector3Array()
		blended.resize(verts.size())
		var cols := PackedColorArray()
		cols.resize(verts.size())
		for v in verts.size():
			var n := normals[v].lerp(smooth[v], 0.15)
			blended[v] = n.normalized() if n.length_squared() > 1e-12 else normals[v]
			cols[v] = Color.WHITE
		arrays[Mesh.ARRAY_NORMAL] = blended
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_TANGENT] = null
		arrays[Mesh.ARRAY_TEX_UV2] = null
		for ci in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
			arrays[ci] = null
		var bs: Array = src.surface_get_blend_shape_arrays(s) if src.get_blend_shape_count() > 0 else []
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, bs)
		if src.surface_get_material(s):
			out.surface_set_material(s, src.surface_get_material(s))
	return out


static func _reskin_eye(mi: MeshInstance3D, pal: VVPaletteTokens) -> void:
	# Eye.L/Eye.R: 7 named surfaces. Glossy near-black pupil, bright gold
	# iris with emissive lift, hide-tone lid/brow. Geometry untouched.
	var by_name := {
		"Sable": _std(pal.color("text"), 0.10),
		"Amber": _std(pal.color("gold").lerp(pal.color("warm"), 0.30), 0.16),
		"Limbus": _std(pal.color("bull_hide_dark"), 0.18),
		"Lash": _std(pal.color("text"), 0.50),
		"Lid": _std(pal.color("bull_hide").lerp(pal.color("bull_hide_light"), 0.25), 0.55),
		"Brow": _std(pal.color("bull_hide_dark"), 0.65),
		"Fold": _std(pal.color("bull_hide_dark").lerp(pal.color("bull_hide"), 0.4), 0.65),
	}
	(by_name["Amber"] as StandardMaterial3D).emission_enabled = true
	(by_name["Amber"] as StandardMaterial3D).emission = pal.color("warm")
	(by_name["Amber"] as StandardMaterial3D).emission_energy_multiplier = 0.30
	if mi.mesh == null:
		return
	for s in mi.mesh.get_surface_count():
		var orig := mi.mesh.surface_get_material(s)
		var key := orig.resource_name if orig else ""
		if by_name.has(key):
			mi.set_surface_override_material(s, by_name[key])


static func _add_bull_catchlights(skel: Skeleton3D, pal: VVPaletteTokens) -> void:
	if skel == null or skel.find_child("VV_EyeGlints", true, false):
		return
	var glints := Node3D.new()
	glints.name = "EyeGlints"
	var white := _std(pal.color("base"), 0.15)
	white.emission_enabled = true
	white.emission = pal.color("base")
	white.emission_energy_multiplier = 0.6
	for side in [-1.0, 1.0]:
		glints.add_child(_sphere(0.0062, white,
			Vector3(side * 0.104, 1.008, 0.788), Vector3.ONE, 12, 8))
	_attach(skel, "head", glints, Transform3D.IDENTITY)


# Scalloped marigold head: UV sphere with 6-petal radial displacement,
# built once and shared by every flower instance.
static func _marigold_mesh() -> ArrayMesh:
	if _flower_mesh:
		return _flower_mesh
	var seg := 18
	var rings := 12
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for r in rings + 1:
		var phi := PI * float(r) / float(rings)
		for s in seg + 1:
			var theta := TAU * float(s) / float(seg)
			var petal := 1.0 + 0.09 * sin(theta * 6.0) * sin(phi) \
				+ 0.05 * sin(phi * 5.0 + theta * 3.0)
			var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
			verts.append(dir * petal)
			uvs.append(Vector2(float(s) / seg, float(r) / rings))
	for r in rings:
		for s in seg:
			var a := r * (seg + 1) + s
			var b := a + seg + 1
			idx.append_array(PackedInt32Array([a, b, a + 1, a + 1, b, b + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = _welded_normals(verts, idx)
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	_flower_mesh = ArrayMesh.new()
	_flower_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _flower_mesh


static func _add_garland(root: Node3D, skel: Skeleton3D, pal: VVPaletteTokens) -> void:
	if skel == null or root.find_child("VV_Garland", true, false):
		return
	var garland := Node3D.new()
	garland.name = "Garland"
	var centre := Vector3(0.0, 0.86, 0.50)
	var neck_dir := Vector3(0.0, 0.62, 0.78).normalized()
	var basis := Basis(Quaternion(Vector3.UP, neck_dir))
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.288
	torus.outer_radius = 0.316
	torus.rings = 48
	torus.ring_segments = 10
	torus.material = _acc_mat(pal.color("bull_hide_dark"), 0.9)
	ring.mesh = torus
	garland.add_child(ring)
	var flower_mats := [
		_acc_mat(pal.color("marigold"), 0.78),
		_acc_mat(pal.color("gold"), 0.78),
		_acc_mat(pal.color("marigold").lerp(pal.color("warm"), 0.45), 0.78),
		_acc_mat(pal.color("warm"), 0.78),
		_acc_mat(pal.color("base").lerp(pal.color("marigold"), 0.25), 0.78),
		_acc_mat(pal.color("accent").lerp(pal.color("warm"), 0.45), 0.78),
	]
	var flower := _marigold_mesh()
	var count := 38
	for i in count:
		var a := TAU * float(i) / float(count)
		var radial := Vector3(cos(a), 0.0, sin(a))
		var f := MeshInstance3D.new()
		f.mesh = flower
		f.material_override = flower_mats[i % flower_mats.size()]
		var r := 0.0295 + 0.0045 * _hash3(i, 7, 3)
		# Face the petal disc outward, squash along the ring tangent.
		var z_axis := radial
		var x_axis := Vector3(-sin(a), 0.0, cos(a))
		var y_axis := z_axis.cross(x_axis).normalized()
		f.transform = Transform3D(
			Basis(x_axis * r * 0.95, y_axis * r, z_axis * r * 0.88),
			radial * 0.304)
		f.rotate_object_local(Vector3.FORWARD, float(i) * 2.39996)  # golden-angle variety
		garland.add_child(f)
	# Gold bells hanging at the throat arc.
	var bell_mat := _std(pal.color("gold"), 0.28, 0.65)
	for k in 5:
		var a := PI * 0.5 + (float(k) - 2.0) * 0.30  # bottom-front of ring
		var pos := Vector3(cos(a) * 0.310, -0.042, sin(a) * 0.310)
		var bell := Node3D.new()
		bell.position = pos
		bell.add_child(_sphere(0.022, bell_mat, Vector3(0, 0.004, 0),
			Vector3(1.0, 1.08, 1.0), 18, 12))
		var skirt := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.010
		cone.bottom_radius = 0.021
		cone.height = 0.020
		cone.radial_segments = 18
		cone.material = bell_mat
		skirt.mesh = cone
		skirt.position = Vector3(0, -0.016, 0)
		bell.add_child(skirt)
		garland.add_child(bell)
	_attach(skel, "neck2", garland, Transform3D(basis, centre))


# -------------------------------------------------------------- player ----

# Veeran.glb vertex-paint keys (single surface, 8 flat colours, measured).
const _KEY_ORDER := ["skin", "hair", "cream", "towel", "orange", "tan", "dark", "belt"]
const _KEYS := {
	"skin": Color(0.35, 0.09, 0.03),
	"hair": Color(0.01, 0.01, 0.0),
	"cream": Color(1.0, 0.88, 0.63),
	"towel": Color(0.55, 0.02, 0.01),
	"orange": Color(0.81, 0.35, 0.02),
	"tan": Color(0.81, 0.68, 0.45),
	"dark": Color(0.04, 0.01, 0.01),
	"belt": Color(0.27, 0.01, 0.0),
}


static func _key_weights(c: Color) -> Array:
	# One-hot key weights as two Vector4s (skin,hair,cream,towel /
	# orange,tan,dark,belt), interpolated across subdivision midpoints.
	var best := 0
	var best_d := 1e9
	for i in _KEY_ORDER.size():
		var key: Color = _KEYS[_KEY_ORDER[i]]
		var d := (Vector3(c.r, c.g, c.b) - Vector3(key.r, key.g, key.b)).length_squared()
		if d < best_d:
			best_d = d
			best = i
	var a := Vector4.ZERO
	var b := Vector4.ZERO
	if best < 4:
		a[best] = 1.0
	else:
		b[best - 4] = 1.0
	return [a, b]


static func apply_player(root: Node3D) -> void:
	if root == null or root.has_meta("vv_skin_player"):
		return
	root.set_meta("vv_skin_player", true)
	if PlayerV3.dress(root):
		return
	var pal := _pal()
	var skel: Skeleton3D = root.find_child("Skeleton3D", true, false)
	# Free-service textured Veeran (21 Dec 2026): mesh carries its own
	# 1K painterly albedo + zebra band; use texture shader path, skip
	# vertex-paint appeal/accessories built for the MPFB clay head.
	var body_mi: MeshInstance3D = root.find_child("SuperHero_Male", true, false)
	if body_mi and body_mi.mesh and body_mi.mesh.surface_get_material(0) is StandardMaterial3D:
		var src := body_mi.mesh.surface_get_material(0) as StandardMaterial3D
		if src.albedo_texture:
			var tmat := _tex_mat(pal, PLAYER_ALBEDO, PLAYER_ROUGH, 0.20, 0.08, 0.05, 0.48)
			tmat.set_shader_parameter("use_texture", 1.0)
			tmat.set_shader_parameter("albedo_tex", src.albedo_texture)
			tmat.set_shader_parameter("roughness_override", 0.78)
			tmat.set_shader_parameter("saturation_amount", 0.95)
			body_mi.material_override = tmat
			return
	var mat := _tex_mat(pal, PLAYER_ALBEDO, PLAYER_ROUGH, 0.20, 0.08, 0.05, 0.48)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_i := mi as MeshInstance3D
		mesh_i.material_override = mat
		if mesh_i.mesh is ArrayMesh:
			mesh_i.mesh = _appeal_player_mesh(mesh_i.mesh as ArrayMesh, pal)
	_add_player_accessories(root, skel, pal)


# Face APPEAL round (Vi: improved but ugly clay, 21 Dec 2026).
# Runtime rest-pose sculpt + face repaint on the textured GLB mesh:
# weights/bones/actions untouched (65-bone rig preserved), cached once.
# Proportions toward docs/northstar/face-reference.jpg (handsome smiling
# Tamil player) with texture-reference.jpg painterly warmth: shorter,
# wider face, strong jaw/cheekbones, refined shorter nose, groomed hair
# under the wrap, peach/rose cheek gradients, soft welded normals (no
# clay facets). Accessory coordinates below are in sculpted space:
# eye line y=1.706 (pivot), mouth/teeth y~1.625, chin y~1.581.
static func _appeal_player_mesh(src: ArrayMesh, pal: VVPaletteTokens) -> ArrayMesh:
	var key := _key_for(pal) + "|appeal1"
	if _player_mesh != null and _cache_key == key:
		return _player_mesh
	var out := ArrayMesh.new()
	out.blend_shape_mode = src.blend_shape_mode
	for i in src.get_blend_shape_count():
		out.add_blend_shape(src.get_blend_shape_name(i))
	for s_i in src.get_surface_count():
		var arrays := src.surface_get_arrays(s_i)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] else PackedColorArray()
		var index := _index_of(arrays, verts.size())
		var sculpted := PackedVector3Array()
		sculpted.resize(verts.size())
		for v in verts.size():
			sculpted[v] = _appeal_sculpt(verts[v], cols[v] if v < cols.size() else Color.WHITE)
		var smooth := _welded_normals(sculpted, index)
		var out_nor := PackedVector3Array()
		var out_col := PackedColorArray()
		out_nor.resize(verts.size())
		out_col.resize(verts.size())
		for v in verts.size():
			var p := sculpted[v]
			# Soft forms: blend authored normals toward welded smooth,
			# strongest on the face (clay-facet killer), gentle on body.
			var blend := 0.12
			if p.y > 1.54:
				blend = 0.28
			elif p.y > 1.30:
				blend = 0.20
			var n := normals[v].lerp(smooth[v], blend) if v < normals.size() else smooth[v]
			out_nor[v] = n.normalized() if n.length_squared() > 1e-12 else smooth[v]
			var c := cols[v] if v < cols.size() else Color.WHITE
			out_col[v] = _appeal_paint(c, p, pal)
		arrays[Mesh.ARRAY_VERTEX] = sculpted
		arrays[Mesh.ARRAY_NORMAL] = out_nor
		arrays[Mesh.ARRAY_COLOR] = out_col
		arrays[Mesh.ARRAY_TANGENT] = null
		var bs: Array = src.surface_get_blend_shape_arrays(s_i) if src.get_blend_shape_count() > 0 else []
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, bs)
		if src.surface_get_material(s_i):
			out.surface_set_material(s_i, src.surface_get_material(s_i))
	_player_mesh = out
	_cache_key = key
	return out


static func _gauss(x: float, mu: float, sig: float) -> float:
	return exp(-pow((x - mu) / sig, 2.0))


static func _appeal_sculpt(p0: Vector3, c: Color) -> Vector3:
	# MPFB graft (art/build_mpfb_head.py): head proportions are authored
	# by MakeHuman targets; runtime sculpt would distort them. No-op.
	return p0
	var p := p0
	if p.y < 1.48:
		return p
	var w := smoothstep(1.50, 1.58, p.y)
	# Wider face: cheekbones + strong jaw, forehead barely changes.
	var prof := 0.020 + 0.085 * _gauss(p.y, 1.675, 0.045) \
			+ 0.120 * _gauss(p.y, 1.595, 0.042) + 0.050 * _gauss(p.y, 1.638, 0.030) \
			+ 0.060 * _gauss(p.y, 1.585, 0.026)
	p.x *= 1.0 + w * prof
	# Shorter lower face: compress toward the eye line (chin/mouth rise,
	# neck blends out below so the torso connection never tears).
	if p0.y < 1.708:
		p.y += w * (1.708 - p0.y) * 0.11
	# Cheekbones + chin come forward; smile cheeks lift a touch.
	var front := smoothstep(0.02, 0.06, p0.z)
	p.z += w * front * 0.007 * _gauss(absf(p0.x), 0.058, 0.028) * _gauss(p0.y, 1.678, 0.032)
	p.y += w * front * 0.004 * _gauss(absf(p0.x), 0.055, 0.026) * _gauss(p0.y, 1.662, 0.028)
	p.z += w * smoothstep(0.03, 0.07, p0.z) * 0.008 * _gauss(p0.x, 0.0, 0.030) * _gauss(p0.y, 1.585, 0.028)
	# Nose: shorter, softer tip, slightly wider nostril base (the long
	# rectangular nose was the biggest clay tell in profile/front).
	var nose := _gauss(p0.x, 0.0, 0.026) * _gauss(p0.y, 1.665, 0.045) * smoothstep(0.07, 0.10, p0.z)
	p.z -= w * nose * 0.010
	p.x *= 1.0 + w * 0.10 * _gauss(p0.y, 1.648, 0.014) * _gauss(absf(p0.x), 0.016, 0.012)
	# Forehead softens back under the wrap; no marking, plain skin.
	p.z -= w * 0.004 * _gauss(p0.y, 1.755, 0.030) * smoothstep(0.05, 0.09, p0.z)
	# Hair: groomed cap, not balls poking through the headband.
	if p0.y > 1.74 and c.r < 0.09:
		p.y = 1.74 + (p.y - 1.74) * 0.78
		var r := Vector2(p.x, p.z + 0.015).length()
		if r > 0.104:
			var f := lerpf(1.0, 0.104 / r, 0.75)
			p.x *= f
			p.z = -0.015 + (p.z + 0.015) * f
	return p


# Painterly appeal repaint of the face only (vertex colours, alpha =
# roughness preserved): warm brown base, peach/rose cheeks, golden
# forehead/nose/chin light, soft jaw + smile-crease shadow, light
# stubble on jaw/chin sides. Mouth band stays clean (single moustache).
static func _appeal_paint(c0: Color, p: Vector3, pal: VVPaletteTokens) -> Color:
	var c := c0
	if c.r < 0.07 or c.r < c.b * 1.35:
		return c
	if p.y < 1.54:
		# Neck/upper chest: lift the near-black shadow triangle only.
		if p.y > 1.36:
			var neck_c: Color = pal.color("player_skin_light").lightened(0.30)
			c = c.lerp(Color(neck_c.r, neck_c.g, neck_c.b, c.a),
					0.34 * smoothstep(1.36, 1.54, p.y))
		return c
	var skin: Color = pal.color("player_skin")
	var skin_l: Color = pal.color("player_skin_light")
	var warm: Color = pal.color("warm")
	# Desaturate the orange clay cast, lift toward warm brown gradient.
	var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
	c = c.lerp(Color(lum, lum, lum, c.a), 0.08)
	var grad := clampf(0.35 + 0.45 * smoothstep(1.56, 1.78, p.y) + 0.25 * smoothstep(0.0, 0.09, p.z), 0.0, 1.0)
	var target: Color = skin_l.lightened(0.02).lerp(skin_l.lightened(0.24).lerp(warm, 0.12), grad)
	c = c.lerp(Color(target.r, target.g, target.b, c.a), 0.32 * smoothstep(1.54, 1.60, p.y))
	var front := smoothstep(0.01, 0.06, p.z)
	# Peach/rose smiling cheeks (texture reference).
	var cheek := _gauss(absf(p.x), 0.056, 0.030) * _gauss(p.y, 1.672, 0.030) * front
	var cheek_c: Color = skin_l.lerp(warm, 0.42).lightened(0.24)
	c = c.lerp(Color(cheek_c.r, cheek_c.g, cheek_c.b, c.a), cheek * 0.50)
	# Golden light: forehead, nose bridge/tip, chin. Plain forehead.
	var fore := _gauss(p.x, 0.0, 0.052) * _gauss(p.y, 1.750, 0.026) * smoothstep(0.05, 0.085, p.z)
	var bridge := _gauss(p.x, 0.0, 0.013) * _gauss(p.y, 1.692, 0.032) * smoothstep(0.07, 0.095, p.z)
	var chin := _gauss(p.x, 0.0, 0.028) * _gauss(p.y, 1.592, 0.016) * front
	var light_c: Color = skin_l.lerp(warm, 0.22).lightened(0.32)
	c = c.lerp(Color(light_c.r, light_c.g, light_c.b, c.a),
			clampf(fore * 0.30 + bridge * 0.38 + chin * 0.32, 0.0, 0.55))
	# Soft painted shadow: temples, eye sockets, smile creases, jaw.
	var shadow_c: Color = skin.darkened(0.16).lerp(warm.darkened(0.45), 0.26)
	var temple := _gauss(absf(p.x), 0.088, 0.020) * _gauss(p.y, 1.732, 0.034)
	var sock := _gauss(absf(p.x), 0.040, 0.027) * _gauss(p.y, 1.714, 0.018) * front
	var crease := _gauss(absf(p.x), 0.044, 0.011) * _gauss(p.y, 1.648, 0.020) * front
	var jaw := _gauss(absf(p.x), 0.064, 0.026) * _gauss(p.y, 1.598, 0.024)
	c = c.lerp(Color(shadow_c.r, shadow_c.g, shadow_c.b, c.a),
			clampf(temple * 0.26 + sock * 0.20 + crease * 0.22 + jaw * 0.30, 0.0, 0.50))
	# Under-eye peach warmth (smiling eyes), ear rose (normal ears).
	var under := _gauss(absf(p.x), 0.041, 0.025) * _gauss(p.y, 1.694, 0.009) * front
	var ear := _gauss(absf(p.x), 0.104, 0.015) * _gauss(p.y, 1.700, 0.028)
	c = c.lerp(Color(cheek_c.r, cheek_c.g, cheek_c.b, c.a), clampf(under * 0.30 + ear * 0.35, 0.0, 0.45))
	# Light stubble: jaw/chin/lower cheeks, clean ellipse round the mouth.
	var stub := smoothstep(1.652, 1.622, p.y) * smoothstep(1.552, 1.582, p.y) * smoothstep(-0.045, 0.01, p.z)
	stub *= 1.0 - _gauss(p.x, 0.0, 0.048) * _gauss(p.y, 1.630, 0.026)
	var grain := 0.55 + 0.45 * _fbm(p * 95.0)
	var hair: Color = pal.color("player_hair")
	c = c.lerp(Color(hair.r, hair.g, hair.b, c.a), clampf(stub * grain * 0.34, 0.0, 0.40))
	return c


static func _build_player_mesh(src: ArrayMesh, names: Dictionary, pal: VVPaletteTokens) -> ArrayMesh:
	if src == null:
		return null
	var cols := {
		"skin": pal.color("player_skin"),
		"skin_light": pal.color("player_skin_light"),
		"cloth": pal.color("player_cloth"),
		"hair": pal.color("player_hair"),
		"dust": pal.color("dust"),
		"warm": pal.color("warm"),
		"accent": pal.color("accent"),
	}
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] else PackedVector2Array()
		var orig: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] else PackedColorArray()
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES] if arrays[Mesh.ARRAY_BONES] else PackedInt32Array()
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS] if arrays[Mesh.ARRAY_WEIGHTS] else PackedFloat32Array()
		var index := _index_of(arrays, verts.size())
		var per := bones.size() / verts.size() if verts.size() > 0 and bones.size() >= verts.size() else 0

		# Working vertex lists; subdivision appends edge midpoints.
		var pos: Array[Vector3] = []
		var nor: Array[Vector3] = []
		var uv: Array[Vector2] = []
		var keya: Array[Vector4] = []
		var keyb: Array[Vector4] = []
		var bone_name: Array[String] = []
		var cavity_attr: Array[float] = []
		var vbones: Array = []    # PackedInt32Array per vertex (4 influences)
		var vweights: Array = []  # PackedFloat32Array per vertex
		# Cavity (fold/crease AO) from authored-vs-smooth normal deviation
		# on the ORIGINAL mesh, interpolated to midpoints below. Computing
		# it after subdivision alternates original/midpoint values and
		# prints a herringbone pattern into the cloth (measured round 2).
		var orig_smooth := _welded_normals(verts, index)
		for v in verts.size():
			var dev := rad_to_deg(acos(clampf(normals[v].dot(orig_smooth[v]), -1.0, 1.0))) \
				if v < normals.size() else 0.0
			cavity_attr.append(clampf(dev / 48.0, 0.0, 1.0))
			pos.append(verts[v])
			nor.append(normals[v] if v < normals.size() else Vector3.UP)
			uv.append(uvs[v] if v < uvs.size() else Vector2.ZERO)
			var kw := _key_weights(orig[v] if v < orig.size() else Color.WHITE)
			keya.append(kw[0])
			keyb.append(kw[1])
			var dom := _dominant_bone(bones, weights, v, per) if per > 0 else -1
			bone_name.append(names.get(dom, ""))
			var bl := PackedInt32Array()
			var wl := PackedFloat32Array()
			for k in 4:
				if k < per:
					bl.append(bones[v * per + k])
					wl.append(weights[v * per + k])
				else:
					bl.append(0)
					wl.append(0.0)
			vbones.append(bl)
			vweights.append(wl)

		# Midpoint subdivision: one full level (18,078 -> 72,312 tris), then
		# two adaptive levels ONLY on triangles a paint boundary crosses.
		# Chest-front triangles run to 12 cm edge length (measured), so a
		# single level still left 6 cm neckline teeth; boundary triangles
		# at 3 levels resolve the scoop/armhole/hairline curves to ~1.5 cm
		# with soft edges, for a fraction of full 3-level cost.
		var state := {
			"pos": pos, "nor": nor, "uv": uv, "keya": keya, "keyb": keyb,
			"bone_name": bone_name, "cavity_attr": cavity_attr,
			"vbones": vbones, "vweights": vweights, "mid_cache": {},
		}
		var new_index := _subdivide_pass(state, index, false)
		new_index = _subdivide_pass(state, new_index, true)
		new_index = _subdivide_pass(state, new_index, true)

		# Rest-pose geometry tweaks toward the reference (weights untouched).
		for v in pos.size():
			var p := pos[v]
			var cloth_k := keya[v].z + keya[v].w + keyb[v].x + keyb[v].y + keyb[v].w
			if keya[v].w > 0.12:
				# Shoulder towel: no counterpart in the reference. It is
				# weighted 100% to spine_03 (measured), so shrinking it
				# inside the torso in rest pose keeps it buried in motion.
				var f := 0.80 * smoothstep(0.12, 0.65, keya[v].w)
				p.x = lerpf(p.x, 0.02, f)
				p.z = lerpf(p.z, -0.01, f)
			if keyb[v].w > 0.12:
				# Belt sash knot (front-right, protrudes 5 cm): reference
				# has a plain waistband, so bury it like the towel.
				var bf := 0.72 * smoothstep(0.12, 0.65, keyb[v].w)
				p.x = lerpf(p.x, 0.05, bf)
				p.z = lerpf(p.z, 0.02, bf)
			if cloth_k > 0.4 and p.y > 0.93 and p.y < 1.06:
				var ww := smoothstep(0.4, 0.9, cloth_k)
				p.x *= 1.0 - 0.11 * ww
				p.z *= 1.0 - 0.06 * ww
			if cloth_k > 0.4 and p.y < 1.0:
				# Dhoti skirt -> shorts read: taper the flare, lift the hem
				# above the knee, notch the centre panel between the legs.
				var cw := smoothstep(0.4, 0.9, cloth_k)
				var t := smoothstep(1.0, 0.58, p.y)
				p.x *= 1.0 - 0.16 * t * cw
				p.z *= 1.0 - 0.10 * t * cw
				var hem := smoothstep(0.78, 0.56, p.y)
				p.y += (0.050 * hem + 0.055 * hem * smoothstep(0.09, 0.02, absf(p.x))) * cw
			if keya[v].y > 0.4 and p.y > 1.66:
				# Hair-volume shrink: less helmet; stronger under the
				# bandana so clumps never poke through the cloth.
				var hf := 0.05 + 0.24 * smoothstep(1.72, 1.78, p.y)
				p = p.lerp(Vector3(0.0, 1.715, -0.012), hf * smoothstep(0.4, 0.9, keya[v].y))
			pos[v] = p

		_taubin_smooth(pos, new_index, keya, keyb, bone_name)

		var pos_packed := PackedVector3Array(pos)
		var smooth_n := _welded_normals(pos_packed, new_index)
		var out_nor := PackedVector3Array()
		var out_col := PackedColorArray()
		var out_uv := PackedVector2Array()
		var out_bones := PackedInt32Array()
		var out_weights := PackedFloat32Array()
		out_nor.resize(pos.size())
		out_col.resize(pos.size())
		out_uv.resize(pos.size())
		for v in pos.size():
			var cloth_k := keya[v].z + keya[v].w + keyb[v].x + keyb[v].y + keyb[v].w
			# Authored sculpt normals are the smooth ones here: welded
			# area-weighted normals zigzag with the retopology diagonal
			# flips and print a herringbone pattern (measured round 2,
			# blend 0 vs 1 captures). Blend only lightly, cloth most.
			var blend := 0.12
			if cloth_k > 0.5:
				blend = 0.30  # soften dhoti pleat / cloth facets
			elif keya[v].y > 0.5:
				blend = 0.20  # soften hair clump facets
			var n := nor[v].lerp(smooth_n[v], blend)
			n = n.normalized() if n.length_squared() > 1e-12 else smooth_n[v]
			out_nor[v] = n
			out_col[v] = _paint_player(pos[v], n, cavity_attr[v], keya[v], keyb[v], cols)
			out_uv[v] = uv[v]
			out_bones.append_array(vbones[v])
			out_weights.append_array(vweights[v])

		var arrays_out := []
		arrays_out.resize(Mesh.ARRAY_MAX)
		arrays_out[Mesh.ARRAY_VERTEX] = pos_packed
		arrays_out[Mesh.ARRAY_NORMAL] = out_nor
		arrays_out[Mesh.ARRAY_TEX_UV] = out_uv
		arrays_out[Mesh.ARRAY_COLOR] = out_col
		arrays_out[Mesh.ARRAY_BONES] = out_bones
		arrays_out[Mesh.ARRAY_WEIGHTS] = out_weights
		arrays_out[Mesh.ARRAY_INDEX] = new_index
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays_out)
	return out


# Signed distance-ish margin to the analytic tank garment (positive =
# inside cloth), or 999 outside the torso region. Shared by the paint
# and the adaptive-subdivision boundary test.
static func _tank_margin(p: Vector3) -> float:
	if p.y <= 0.96 or p.y >= 1.60 or absf(p.x) >= 0.24:
		return 999.0
	var front := clampf(p.z / 0.09 * 0.5 + 0.5, 0.0, 1.0)
	var neck_front := 1.508 - 0.084 * exp(-pow(p.x / 0.086, 2.0))
	var neck_back := 1.502 - 0.028 * exp(-pow(p.x / 0.080, 2.0))
	var neck_y := lerpf(neck_back, neck_front, front)
	var x_max := 0.208 - 0.078 * smoothstep(1.27, 1.50, p.y)
	return minf(neck_y - p.y, minf(x_max - absf(p.x), p.y - 0.982))


static func _is_boundary_tri(tri: Array, state: Dictionary) -> bool:
	var pos: Array[Vector3] = state.pos
	var keya: Array[Vector4] = state.keya
	var keyb: Array[Vector4] = state.keyb
	var cloth_min := 1.0
	var cloth_max := 0.0
	var hair_min := 1.0
	var hair_max := 0.0
	var margin_min := 999.0
	var margin_max := -999.0
	for v in tri:
		var cloth_k: float = keya[v].z + keya[v].w + keyb[v].x + keyb[v].y + keyb[v].w
		cloth_min = minf(cloth_min, cloth_k)
		cloth_max = maxf(cloth_max, cloth_k)
		hair_min = minf(hair_min, keya[v].y)
		hair_max = maxf(hair_max, keya[v].y)
		var m := _tank_margin(pos[v])
		if m < 900.0:
			margin_min = minf(margin_min, m)
			margin_max = maxf(margin_max, m)
	if cloth_max - cloth_min > 0.25 or hair_max - hair_min > 0.25:
		return true
	return margin_min < 0.0 and margin_max > 0.0


# One midpoint-subdivision pass over `index`; when boundary_only, only
# paint-boundary triangles split (others pass through). Midpoints are
# shared via state.mid_cache across passes. Weights merge top-4 +
# renormalise; key/cavity attributes interpolate.
static func _subdivide_pass(state: Dictionary, index: PackedInt32Array,
		boundary_only: bool) -> PackedInt32Array:
	var pos: Array[Vector3] = state.pos
	var nor: Array[Vector3] = state.nor
	var uv: Array[Vector2] = state.uv
	var keya: Array[Vector4] = state.keya
	var keyb: Array[Vector4] = state.keyb
	var bone_name: Array[String] = state.bone_name
	var cavity_attr: Array[float] = state.cavity_attr
	var vbones: Array = state.vbones
	var vweights: Array = state.vweights
	var mid_cache: Dictionary = state.mid_cache
	var out := PackedInt32Array()
	for t in range(0, index.size() - 2, 3):
		var tri := [index[t], index[t + 1], index[t + 2]]
		if boundary_only and not _is_boundary_tri(tri, state):
			out.append_array(PackedInt32Array(tri))
			continue
		var mids := []
		for e in 3:
			var a: int = tri[e]
			var b: int = tri[(e + 1) % 3]
			var ck := mini(a, b) * 1000003 + maxi(a, b)
			if mid_cache.has(ck):
				mids.append(mid_cache[ck])
				continue
			var mi_new := pos.size()
			mid_cache[ck] = mi_new
			mids.append(mi_new)
			pos.append((pos[a] + pos[b]) * 0.5)
			var mn := nor[a] + nor[b]
			nor.append(mn.normalized() if mn.length_squared() > 1e-12 else nor[a])
			uv.append((uv[a] + uv[b]) * 0.5)
			keya.append((keya[a] + keya[b]) * 0.5)
			keyb.append((keyb[a] + keyb[b]) * 0.5)
			bone_name.append(bone_name[a])
			cavity_attr.append((cavity_attr[a] + cavity_attr[b]) * 0.5)
			var merged := {}
			for src_v in [a, b]:
				var bl: PackedInt32Array = vbones[src_v]
				var wl: PackedFloat32Array = vweights[src_v]
				for k in 4:
					if wl[k] > 0.0:
						merged[bl[k]] = merged.get(bl[k], 0.0) + wl[k] * 0.5
			var pairs := []
			for bn in merged:
				pairs.append([merged[bn], bn])
			pairs.sort_custom(func(p, q): return p[0] > q[0])
			var bl2 := PackedInt32Array()
			var wl2 := PackedFloat32Array()
			var total := 0.0
			for k in 4:
				if k < pairs.size():
					bl2.append(pairs[k][1])
					wl2.append(pairs[k][0])
					total += pairs[k][0]
				else:
					bl2.append(0)
					wl2.append(0.0)
			if total > 0.0:
				for k in 4:
					wl2[k] /= total
			vbones.append(bl2)
			vweights.append(wl2)
		out.append_array(PackedInt32Array([
			tri[0], mids[0], mids[2],
			mids[0], tri[1], mids[1],
			mids[2], mids[1], tri[2],
			mids[0], mids[1], mids[2]]))
	return out


# Taubin lambda/mu smoothing on welded positions: rounds silhouettes
# without the volume loss of plain Laplacian. Masked: fingers/toes frozen
# (grip detail), face front gentle (features), cloth/hair freer.
static func _taubin_smooth(pos: Array[Vector3], index: PackedInt32Array,
		keya: Array[Vector4], keyb: Array[Vector4], bone_name: Array[String]) -> void:
	var weld := {}
	var wid := PackedInt32Array()
	wid.resize(pos.size())
	var wpos: Array[Vector3] = []
	var wmask := PackedFloat32Array()
	for v in pos.size():
		var p := pos[v]
		var k := Vector3i(roundi(p.x * 20000.0), roundi(p.y * 20000.0), roundi(p.z * 20000.0))
		if not weld.has(k):
			weld[k] = wpos.size()
			wpos.append(p)
			var bn := bone_name[v]
			var mask := 1.0
			if bn.contains("index") or bn.contains("middle") or bn.contains("pinky") \
					or bn.contains("ring") or bn.contains("thumb") or bn.contains("ball"):
				mask = 0.0
			elif p.y > 1.56 and p.z > 0.03 and absf(p.x) < 0.11:
				mask = 0.30
			elif keya[v].y > 0.5:
				mask = 0.60
			wmask.append(mask)
		wid[v] = weld[k]
	var neighbours: Array = []
	neighbours.resize(wpos.size())
	for i in wpos.size():
		neighbours[i] = {}
	for t in range(0, index.size() - 2, 3):
		for e in 3:
			var a := wid[index[t + e]]
			var b := wid[index[t + (e + 1) % 3]]
			if a != b:
				neighbours[a][b] = true
				neighbours[b][a] = true
	for step in [0.32, -0.34, 0.32, -0.34]:
		var next: Array[Vector3] = []
		next.resize(wpos.size())
		for i in wpos.size():
			var nb: Dictionary = neighbours[i]
			if nb.is_empty() or wmask[i] == 0.0:
				next[i] = wpos[i]
				continue
			var avg := Vector3.ZERO
			for j in nb:
				avg += wpos[j]
			avg /= float(nb.size())
			next[i] = wpos[i] + (avg - wpos[i]) * step * wmask[i]
		wpos = next
	for v in pos.size():
		pos[v] = wpos[wid[v]]


# Analytic player paint: zone weights from interpolated paint keys, then
# clean-curve overrides (tank scoop/armhole, hairline) evaluated from rest
# position, soft gradients everywhere. Alpha = roughness.
static func _paint_player(p: Vector3, n: Vector3, cavity: float,
		keya: Vector4, keyb: Vector4, C: Dictionary) -> Color:
	var skin_k := keya.x
	var hair_k := keya.y
	var cloth_k := keya.z + keya.w + keyb.x + keyb.y + keyb.w
	var dark_k := keyb.z

	var w_hair := smoothstep(0.25, 0.65, hair_k + dark_k * (0.9 if p.y > 1.735 else 0.0))
	# Scalp above the hairline is hair, even where the paint key says skin
	# (hair-volume shrink would otherwise expose a skin patch on top).
	w_hair = maxf(w_hair, smoothstep(1.785, 1.815, p.y))
	w_hair = maxf(w_hair, smoothstep(0.3, 0.7, hair_k) * smoothstep(0.055, 0.075, absf(p.x)))
	var w_cloth := smoothstep(0.25, 0.65, cloth_k)

	# Tank top as an analytic garment on the torso: scoop neckline in
	# front, higher back, armhole curve into wide straps, hem at waist.
	var tank_margin := _tank_margin(p)
	if tank_margin < 900.0 and hair_k < 0.5 and skin_k + cloth_k > 0.4:
		w_cloth = smoothstep(-0.032, 0.032, tank_margin)
		w_hair = 0.0

	var w_skin := clampf(1.0 - w_cloth - w_hair, 0.0, 1.0)
	var total := maxf(w_skin + w_cloth + w_hair, 1e-5)
	w_skin /= total
	w_cloth /= total
	w_hair /= total

	# --- skin: warm gradient (paler topline/front), soft mottling, dust
	# on lower legs/feet, cheek warmth, lips, socket/mouth shading.
	var skin: Color = C["skin"]
	var grad := clampf(0.40 + 0.40 * n.y + 0.20 * clampf(n.z, 0.0, 1.0), 0.0, 1.0)
	var c_skin: Color = skin.darkened(0.13).lerp(C["skin_light"], grad * 0.58)
	c_skin = c_skin.lerp(c_skin.lightened(0.08), _fbm(p * 5.0) * 0.16)
	if p.y > 1.56 and p.z > 0.03:
		var cheek := exp(-pow((absf(p.x) - 0.052) / 0.030, 2.0)) \
			* exp(-pow((p.y - 1.662) / 0.028, 2.0))
		c_skin = c_skin.lerp(C["warm"], cheek * 0.13)
		var lip := exp(-pow(p.x / 0.026, 2.0)) * exp(-pow((p.y - 1.620) / 0.0105, 2.0)) \
			* smoothstep(0.065, 0.095, p.z)
		var lip_c: Color = skin.lerp(C["accent"], 0.22).darkened(0.04)
		c_skin = c_skin.lerp(lip_c, lip * 0.38)
		var mouth_line := exp(-pow(p.x / 0.030, 2.0)) \
			* exp(-pow((p.y - 1.6185) / 0.0032, 2.0)) * smoothstep(0.07, 0.10, p.z)
		c_skin = c_skin.lerp(c_skin.darkened(0.40), mouth_line * 0.15)
		var socket := exp(-pow((absf(p.x) - 0.037) / 0.026, 2.0)) \
			* exp(-pow((p.y - 1.716) / 0.020, 2.0)) * smoothstep(0.04, 0.08, p.z)
		c_skin = c_skin.lerp(c_skin.darkened(0.20), socket * 0.5)
	if p.y < 0.52:
		var dust_w := smoothstep(0.52, 0.06, p.y) * (0.22 + 0.30 * _fbm(p * 7.0 + Vector3(9, 0, 0)))
		c_skin = c_skin.lerp(C["dust"], clampf(dust_w, 0.0, 0.5))
	c_skin = c_skin.lerp(c_skin.darkened(0.30), cavity * 0.02)

	# --- cloth: black tank/shorts with soft dust patches (reference),
	# fold AO, waistband + hem bands, faint topline lift.
	var cloth: Color = C["cloth"]
	var c_cloth: Color = cloth.lerp(cloth.lightened(0.12), clampf(n.y, 0.0, 1.0) * 0.28)
	var dust_patch := smoothstep(0.52, 0.86, _fbm(p * 4.4 + Vector3(4.7, 0.0, 1.3)))
	var dust_amt := dust_patch * (0.10 + 0.30 * smoothstep(1.05, 0.58, p.y))
	c_cloth = c_cloth.lerp(C["dust"], dust_amt * 0.55)
	var waist := exp(-pow((p.y - 1.002) / 0.016, 2.0))
	c_cloth = c_cloth.lerp(c_cloth.darkened(0.35), waist * 0.6)
	if p.y < 0.72:
		var hem := exp(-pow((p.y - 0.635) / 0.014, 2.0))
		c_cloth = c_cloth.lerp(c_cloth.darkened(0.30), hem * 0.45)
	c_cloth = c_cloth.lerp(c_cloth.darkened(0.42), cavity * 0.08)

	# --- hair: near-black with soft sheen gradient, never flat.
	var hair: Color = C["hair"]
	var c_hair: Color = hair.lerp(hair.lightened(0.38),
		clampf(n.y, 0.0, 1.0) * 0.38 + _fbm(p * 9.0) * 0.14)
	c_hair = c_hair.lerp(c_hair.darkened(0.35), cavity * 0.25)

	var c := c_skin * w_skin + c_cloth * w_cloth + c_hair * w_hair
	var skin_rough := 0.60 if p.y > 1.56 else 0.66
	c.a = w_skin * skin_rough + w_cloth * 0.88 + w_hair * 0.58
	return c


# Wide zebra head cloth as a ribbon following the head ellipse (reference:
# broad band covering forehead/top, knot + long tails at back). UV.x runs
# around the head, UV.y across the band height for zebra_cloth.gdshader.
static func _bandana_mesh() -> ArrayMesh:
	# Wrapped cloth (Vi face reference): follows the skull ellipse
	# measured on the head (forehead z=0.094, sides x=0.111, back
	# z=-0.13), diagonal wrap, fold wrinkles, top edge curving over
	# the crown so hair shows above. Not a cylinder floating off
	# the forehead (previous front sat 34 mm proud, measured).
	var seg := 96
	var rows := 9
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for r in rows:
		var v := float(r) / float(rows - 1)
		for s_i in seg + 1:
			var theta := TAU * float(s_i) / float(seg)
			var front := cos(theta)  # theta 0 = front (+Z)
			var side := sin(theta)
			# Diagonal wrap: lower edge dips at front-right, rises to
			# the knot side; height narrows toward the back.
			var y_bot := 1.736 + 0.002 * front - 0.010 * side - 0.011 * side * maxf(front, 0.0) + 0.003 * sin(theta * 2.0 + 0.6)
			var height := 0.064 + 0.008 * front - 0.006 * side
			# Skull curve: cloth hugs tighter as it climbs the crown.
			var shrink := 1.0 - 0.115 * v * v
			var rx := 0.1150 * shrink
			var rz := 0.1040 * shrink
			var cz := -0.006 - 0.004 * v
			# Fold wrinkles: radial ripples, stronger near lower edge.
			var fold := 0.0042 * sin(theta * 11.0 + v * 4.0) * (1.0 - v * 0.45) \
				+ 0.0022 * sin(theta * 23.0 - v * 7.0)
			var px := (rx + fold) * side
			var pz := cz + (rz + fold) * front
			var py := y_bot + height * v + 0.0022 * sin(theta * 9.0 + 1.3) * v \
				- 0.021 * absf(side) * v * v + 0.005 * front * v
			verts.append(Vector3(px, py, pz))
			var n := Vector3(side / rx, 0.38 * v, front / rz).normalized()
			normals.append(n)
			uvs.append(Vector2(float(s_i) / float(seg), v))
	for r in rows - 1:
		for s_i in seg:
			var a := r * (seg + 1) + s_i
			var b := a + seg + 1
			idx.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# Curved tapered ribbon tail hanging from the bandana knot.
static func _tail_mesh(side: float) -> ArrayMesh:
	# Ribbon tail hanging from the side knot beside the ear
	# (face reference), wavy cloth, tapered tip.
	var segs := 14
	var across := 3
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in segs + 1:
		var t := float(i) / float(segs)
		var centre := Vector3(
			-0.098 + side * 0.020 * t + 0.010 * sin(t * 5.0 + side),
			1.742 - 0.185 * t,
			-0.062 - 0.020 * sin(t * PI * 0.8) + 0.016 * t * t)
		var width := lerpf(0.042, 0.026, t)
		for j in across:
			var u := float(j) / float(across - 1) - 0.5
			var p := centre + Vector3(u * width * 0.55, u * width * 0.18,
				u * width * 0.82 - absf(u) * 0.010)
			verts.append(p)
			uvs.append(Vector2(0.62 + side * 0.10 + (1.0 - t) * 0.30, 0.5 + u))
	for i in segs:
		for j in across - 1:
			var a := i * across + j
			var b := a + across
			idx.append_array(PackedInt32Array([a, b, a + 1, a + 1, b, b + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = _welded_normals(verts, idx)
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# Tapered hair ribbon (brow / moustache / lash): a curved strip with
# thickness following the face, vertex-colour strand variation.
# Replaces scaled spheres, which read as slugs/sticks (Vi rejection).
static func _hair_ribbon(points: Array, half_widths: Array,
		thickness: float = 0.0035) -> ArrayMesh:
	var n := points.size()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var idx := PackedInt32Array()
	# front layer (0..2n-1: top,bottom per point), back layer after
	for layer in 2:
		for i in n:
			var p: Vector3 = points[i]
			var tang: Vector3
			if i == 0:
				tang = (points[1] - points[0]).normalized()
			elif i == n - 1:
				tang = (points[n - 1] - points[n - 2]).normalized()
			else:
				tang = (points[i + 1] - points[i - 1]).normalized()
			var nrm := Vector3(p.x * 2.4, 0.12, 1.0).normalized()
			var wdir := tang.cross(nrm).normalized()
			if wdir.y < 0.0:
				wdir = -wdir
			var off := nrm * (thickness * 0.5 if layer == 0 else -thickness * 0.5)
			var hw: float = half_widths[i]
			verts.append(p + wdir * hw + off)
			verts.append(p - wdir * hw + off)
			var nn := nrm if layer == 0 else -nrm
			normals.append(nn)
			normals.append(nn)
			# strand variation along length + darker root edge
			var strand := 0.52 + 0.30 * (0.5 + 0.5 * sin(float(i) * 12.9898))
			colors.append(Color(strand, strand, strand, 0.55))
			colors.append(Color(strand * 0.72, strand * 0.72, strand * 0.72, 0.55))
	for i in n - 1:
		var a := i * 2
		idx.append_array(PackedInt32Array([a, a + 2, a + 1, a + 1, a + 2, a + 3]))
		var b := 2 * n + i * 2
		idx.append_array(PackedInt32Array([b, b + 1, b + 2, b + 1, b + 3, b + 2]))
		# top and bottom side walls
		idx.append_array(PackedInt32Array([a, b, a + 2, a + 2, b, b + 2]))
		idx.append_array(PackedInt32Array([a + 1, a + 3, b + 1, a + 3, b + 3, b + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _ribbon_part(mesh: ArrayMesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	return mi


static func _add_player_accessories(root: Node3D, skel: Skeleton3D, pal: VVPaletteTokens) -> void:
	if skel == null or root.find_child("VV_Bandana", true, false):
		return
	var hair_mat := _acc_mat(pal.color("player_hair").darkened(0.25), 0.78, 0.06)
	var zebra := ShaderMaterial.new()
	zebra.shader = load(ZEBRA_SHADER)
	zebra.set_shader_parameter("stripe_dark", pal.color("player_cloth"))
	zebra.set_shader_parameter("stripe_light", pal.color("base"))
	zebra.set_shader_parameter("dust_color", pal.color("dust"))
	zebra.set_shader_parameter("rim_color", pal.color("warm"))

	# --- wide zebra bandana + knot + tails ---
	var bandana := Node3D.new()
	bandana.name = "Bandana"
	var band := MeshInstance3D.new()
	band.mesh = _bandana_mesh()
	band.material_override = zebra
	bandana.add_child(band)
	var knot := _sphere(0.024, zebra, Vector3(-0.099, 1.748, -0.060),
		Vector3(0.85, 0.95, 1.25), 24, 16)
	knot.rotation = Vector3(deg_to_rad(14.0), deg_to_rad(38.0), deg_to_rad(-22.0))
	bandana.add_child(knot)
	for side in [-1.0, 1.0]:
		var tail := MeshInstance3D.new()
		tail.mesh = _tail_mesh(side)
		tail.material_override = zebra
		bandana.add_child(tail)
	_attach(skel, "Head", bandana, Transform3D.IDENTITY)

	# --- face APPEAL (Vi: handsome smiling player, 21 Dec 2026) ---
	# Larger expressive almond eyes with sparkle, groomed arched brows,
	# ONE thick moustache with curled ends over a smiling mouth with
	# teeth (face reference). Coordinates are sculpted-mesh space
	# (_appeal_sculpt): eye line 1.706, teeth 1.625, chin 1.581.
	var face := Node3D.new()
	face.name = "Face"
	var white := _acc_mat(pal.color("base").lerp(pal.color("player_skin_light"), 0.28).darkened(0.06), 0.20, 0.45)
	var iris_mat := _acc_mat(pal.color("bull_hide_dark").lerp(pal.color("warm"), 0.10).darkened(0.42), 0.12, 0.65)
	var pupil_mat := _acc_mat(pal.color("text"), 0.08, 0.70)
	var glint := _std(pal.color("base"), 0.10)
	glint.emission_enabled = true
	glint.emission = pal.color("base")
	glint.emission_energy_multiplier = 1.1
	var lid_mat := _std(pal.color("player_skin").lerp(pal.color("player_skin_light"), 0.70).lightened(0.18), 0.60)
	for side in [-1.0, 1.0]:
		var ex: float = side * 0.0390
		# MPFB eyes/lashes are real geometry; add sparkle glints only.
		face.add_child(_sphere(0.0019, glint, Vector3(ex - side * 0.0024, 1.7098, 0.0835),
			Vector3.ONE, 12, 10))
		face.add_child(_sphere(0.0011, glint, Vector3(ex + side * 0.0032, 1.7028, 0.0830),
			Vector3.ONE, 10, 8))
		# Brow: groomed friendly arch over the MPFB brow line.
		var brow_pts: Array = [
			Vector3(side * 0.0130, 1.7175, 0.0840),
			Vector3(side * 0.0260, 1.7235, 0.0830),
			Vector3(side * 0.0400, 1.7255, 0.0800),
			Vector3(side * 0.0540, 1.7225, 0.0740),
			Vector3(side * 0.0660, 1.7165, 0.0660),
		]
		var brow_hw: Array = [0.0028, 0.0046, 0.0050, 0.0038, 0.0016]
		face.add_child(_ribbon_part(_hair_ribbon(brow_pts, brow_hw, 0.0040), hair_mat))
	# ONE moustache: thick groomed ribbon, two lobes with centre dip,
	# wings sweeping down then ends curling UP past the smile corners.
	var mo_pts: Array = [
		Vector3(-0.058, 1.6480, 0.0780),
		Vector3(-0.052, 1.6380, 0.0900),
		Vector3(-0.043, 1.6370, 0.0990),
		Vector3(-0.031, 1.6400, 0.1050),
		Vector3(-0.018, 1.6430, 0.1085),
		Vector3(0.0, 1.6418, 0.1095),
		Vector3(0.018, 1.6430, 0.1085),
		Vector3(0.031, 1.6400, 0.1050),
		Vector3(0.043, 1.6370, 0.0990),
		Vector3(0.052, 1.6380, 0.0900),
		Vector3(0.058, 1.6480, 0.0780),
	]
	var mo_hw: Array = [0.0010, 0.0029, 0.0051, 0.0068, 0.0076, 0.0069,
		0.0076, 0.0068, 0.0051, 0.0029, 0.0010]
	face.add_child(_ribbon_part(_hair_ribbon(mo_pts, mo_hw, 0.0052), hair_mat))
	# Smiling mouth with teeth (face reference grin): dark warm cavity
	# crescent, warm-white teeth band inside it, rose lower lip below.
	# Corners turn UP; clear skin gap under the single moustache.
	var cavity_mat := _std(pal.color("bull_hide_dark").lerp(pal.color("warm"), 0.16).darkened(0.18), 0.55)
	var teeth_mat := _std(pal.color("base").lerp(pal.color("gold"), 0.18).darkened(0.10), 0.36)
	teeth_mat.emission_enabled = true
	teeth_mat.emission = pal.color("base")
	teeth_mat.emission_energy_multiplier = 0.05
	var lip_mat := _std(pal.color("player_skin").lerp(
		pal.color("warm"), 0.20).darkened(0.06), 0.50)
	var cav_pts: Array = []
	var cav_hw: Array = []
	var teeth_pts: Array = []
	var teeth_hw: Array = []
	var lip_pts: Array = []
	var lip_hw: Array = []
	for k in 13:
		var t3 := float(k) / 12.0 * 2.0 - 1.0  # -1..1 across smile
		var cx := t3 * 0.037
		var curve := pow(absf(t3), 2.0)
		var cz := 0.0960 * sqrt(maxf(0.30, 1.0 - pow(cx / 0.082, 2.0)))
		cav_pts.append(Vector3(cx, 1.6228 + 0.0085 * curve, cz + 0.0018))
		cav_hw.append(0.0062 * (1.0 - 0.62 * curve))
		var tx := t3 * 0.033
		var tz := 0.0960 * sqrt(maxf(0.30, 1.0 - pow(tx / 0.082, 2.0)))
		teeth_pts.append(Vector3(tx, 1.6222 + 0.0075 * curve, tz + 0.0036))
		teeth_hw.append(0.0039 * (1.0 - 0.52 * curve))
		var lx3 := t3 * 0.032
		var lz := 0.0960 * sqrt(maxf(0.30, 1.0 - pow(lx3 / 0.082, 2.0)))
		lip_pts.append(Vector3(lx3, 1.6138 + 0.0060 * curve, lz + 0.0028))
		lip_hw.append(0.0026 * (1.0 - 0.66 * curve))
	face.add_child(_ribbon_part(_hair_ribbon(cav_pts, cav_hw, 0.0022), cavity_mat))
	face.add_child(_ribbon_part(_hair_ribbon(teeth_pts, teeth_hw, 0.0026), teeth_mat))
	face.add_child(_ribbon_part(_hair_ribbon(lip_pts, lip_hw, 0.0026), lip_mat))
	for part in face.get_children():
		(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_attach(skel, "Head", face, Transform3D.IDENTITY)

	# --- thin necklace + gold pendant (sits in the tank scoop) ---
	var neck := Node3D.new()
	neck.name = "Necklace"
	var cord := MeshInstance3D.new()
	var ct := TorusMesh.new()
	ct.inner_radius = 0.056
	ct.outer_radius = 0.0595
	ct.rings = 40
	ct.ring_segments = 8
	ct.material = _acc_mat(pal.color("bull_hide_dark"), 0.7)
	cord.mesh = ct
	cord.scale = Vector3(1.0, 1.0, 1.14)
	neck.add_child(cord)
	neck.add_child(_sphere(0.0115, _std(pal.color("gold"), 0.28, 0.65),
		Vector3(0.0, -0.054, 0.058), Vector3.ONE, 18, 12))
	var neck_xform := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(18.0)),
		Vector3(0.0, 1.532, 0.002))
	_attach(skel, "neck_01", neck, neck_xform)

	# --- wrist band (right wrist, per reference) ---
	var wrist := Node3D.new()
	wrist.name = "WristBand"
	var band2 := MeshInstance3D.new()
	var bt := TorusMesh.new()
	bt.inner_radius = 0.030
	bt.outer_radius = 0.039
	bt.rings = 32
	bt.ring_segments = 10
	bt.material = _acc_mat(pal.color("crimson").darkened(0.40), 0.8)
	band2.mesh = bt
	band2.rotation.z = deg_to_rad(90.0)
	wrist.add_child(band2)
	_attach(skel, "lowerarm_r", wrist, Transform3D(Basis.IDENTITY, Vector3(-0.655, 1.456, -0.065)))

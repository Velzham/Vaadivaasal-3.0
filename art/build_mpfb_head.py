"""Vaadivaasal player face: MPFB (MakeHuman) head graft.

Vi direction 21 Dec 2026: use open-source character generation for the
face instead of sculpting the clay base head. MPFB addon code is GPL-3.0
and is NOT vendored in this repo; it runs inside Blender at build time
only. Bundled/system assets (base mesh, targets, eyes, hair, brows,
lashes) are CC0 and output is unrestricted commercial use. See
docs/ASSET_LICENCES.md.

Pipeline order: art/paint_painterly_textures.py player (paints body,
saves art/veeran-texture.blend) -> this script (grafts MPFB head onto
the painted body, exports Veeran.glb). Body, 65-bone rig, weights and
13 actions are preserved; only head verts above the neck are replaced,
weighted to Head/neck_01.

Usage: Blender -b --python art/build_mpfb_head.py
Requires: MPFB extension installed in Blender; MakeHuman system assets
extracted at ~/VelzhamToolkit/mpfb-assets (eyes/brows/lashes/hair).
"""
import bpy, bmesh, math, os, shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "art")
ASSETS = os.path.expanduser("~/VelzhamToolkit/mpfb-assets")

# --- 1. Painted body (rig + actions live here)
bpy.ops.wm.open_mainfile(filepath=os.path.join(ART, "veeran-texture.blend"))
body = bpy.data.objects["SuperHero_Male"]
arm = bpy.data.objects["Armature"]
for o in list(bpy.context.scene.objects):
    if o.type in ("CAMERA", "LIGHT"):
        bpy.data.objects.remove(o, do_unlink=True)

# --- 2. Generate MPFB human (muscular young male, face-reference build)
bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.targetservice import TargetService
from bl_ext.user_default.mpfb.services.locationservice import LocationService

macro = TargetService.get_default_macro_info_dict()
macro.update({"gender": 1.0, "age": 0.36, "muscle": 0.90, "weight": 0.55,
              "proportions": 0.5, "height": 0.55,
              "race": {"asian": 0.55, "african": 0.35, "caucasian": 0.10}})
human = HumanService.create_human(macro_detail_dict=macro, scale=0.1,
                                  mask_helpers=False, detailed_helpers=False,
                                  extra_vertex_groups=False)
targets = {
    "head/head-square": 0.45, "head/head-scale-vert-decr": 0.25,
    "head/head-scale-horiz-incr": 0.20,
    "cheek/l-cheek-bones-incr": 0.65, "cheek/r-cheek-bones-incr": 0.65,
    "cheek/l-cheek-volume-incr": 0.30, "cheek/r-cheek-volume-incr": 0.30,
    "chin/chin-prominent-incr": 0.60, "chin/chin-width-incr": 0.45,
    "chin/chin-height-incr": 0.15,
    "eyes/l-eye-scale-incr": 0.45, "eyes/r-eye-scale-incr": 0.45,
    "eyes/l-eye-height2-incr": 0.30, "eyes/r-eye-height2-incr": 0.30,
    "eyebrows/eyebrows-angle-up": 0.20,
    "nose/nose-scale-vert-decr": 0.20, "nose/nose-width1-incr": 0.25,
    "nose/nose-flaring-incr": 0.20, "nose/nose-point-width-incr": 0.15,
    "nose/nose-hump-decr": 0.30,
    "mouth/mouth-angles-up": 0.70, "mouth/mouth-scale-horiz-incr": 0.30,
    "mouth/mouth-lowerlip-volume-incr": 0.25,
    "mouth/mouth-upperlip-volume-incr": 0.15,
    "mouth/mouth-dimples-out": 0.40, "mouth/mouth-laugh-lines-out": 0.30,
    "neck/measure-neck-circ-incr": 0.40, "neck/neck-scale-horiz-incr": 0.30,
    "ears/l-ear-scale-decr": 0.15, "ears/r-ear-scale-decr": 0.15,
    "forehead/forehead-temple-incr": 0.20,
}
tdir = LocationService.get_mpfb_data("targets")
for name, w in targets.items():
    TargetService.load_target(human, os.path.join(tdir, name + ".target.gz"), weight=w)
TargetService.bake_targets(human)
parts = [(human, "skin", 0.62)]
for rel, typ, kind, dec in [
        ("eyes/high-poly/high-poly.mhclo", "Eyes", "eyes", 1.0),
        ("eyebrows/eyebrow001/eyebrow001.mhclo", "Eyebrows", "hair", 1.0),
        ("eyelashes/eyelashes01/eyelashes01.mhclo", "Eyelashes", "hair", 1.0),
        ("hair/short01/short01.mhclo", "Hair", "hair", 0.55)]:
    obj = HumanService.add_mhclo_asset(os.path.join(ASSETS, rel), human,
                                       asset_type=typ, subdiv_levels=0)
    parts.append((obj, kind, dec))
    print("MPFB part", typ, len(obj.data.vertices))

# --- 3. Painterly paint helpers (match body palette, texture reference)
def srgb(h):
    h = h.lstrip("#")
    v = [int(h[i:i+2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in v)
SKIN, SKIN_L, SKIN_H = srgb("#7d5a40"), srgb("#a37d58"), srgb("#c4a37e")
CHEEK, ROSE, HAIR = srgb("#b07a58"), srgb("#6b463c"), srgb("#17120e")
def mix(a, b, t): return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))
def clamp(x, a=0.0, b=1.0): return max(a, min(b, x))
def gauss(x, mu, sig): return math.exp(-((x - mu) / sig) ** 2)

def paint(kind, p, n):
    """Vertex colour; p/n in Godot coords (x, y=height, z=front)."""
    x, y, z = p
    if kind == "hair":
        return mix(HAIR, srgb("#3a281a"), clamp(n[2] * 0.5 + n[1] * 0.3))
    if kind == "eyes":
        d = math.hypot(abs(x) - 0.039, y - 1.706)
        if z > 0.070 and d < 0.0035:
            return srgb("#0d0805")
        if z > 0.068 and d < 0.0075:
            return srgb("#3a2113")
        return srgb("#e8ded2")
    form = clamp(0.46 + 0.34 * n[1] + 0.26 * clamp(n[2]))
    c = mix(SKIN, SKIN_L, form)
    c = mix(c, SKIN_H, gauss(x, 0, 0.052) * gauss(y, 1.750, 0.026) * 0.35)
    c = mix(c, CHEEK, gauss(abs(x), 0.058, 0.030) * gauss(y, 1.672, 0.030) * 0.45)
    c = mix(c, SKIN_H, gauss(x, 0, 0.014) * gauss(y, 1.692, 0.034) * 0.35)
    c = mix(c, ROSE, gauss(abs(x), 0.066, 0.026) * gauss(y, 1.598, 0.024) * 0.30)
    c = mix(c, CHEEK, gauss(abs(x), 0.042, 0.025) * gauss(y, 1.694, 0.009) * 0.30)
    lip = gauss(x, 0, 0.026) * gauss(y, 1.618, 0.009) * clamp((z - 0.07) / 0.03)
    c = mix(c, srgb("#8a5540"), lip * 0.55)
    stub = clamp((1.650 - y) / 0.03) * clamp((y - 1.552) / 0.03)
    stub *= 1.0 - gauss(x, 0, 0.048) * gauss(y, 1.628, 0.026)
    c = mix(c, HAIR, clamp(stub * 0.18))
    return c

# --- 4. Cut old head (above neck), keep body/rig/actions
bm = bmesh.new(); bm.from_mesh(body.data); bm.verts.ensure_lookup_table()
kill = [v for v in bm.verts if v.co.z > 1.555 and abs(v.co.x) < 0.16]
bmesh.ops.delete(bm, geom=kill, context="VERTS")
bm.to_mesh(body.data); bm.free()
print("OLD HEAD removed verts", len(kill), "body verts now", len(body.data.vertices))

# --- 5. Graft MPFB head: transform, decimate, paint, weight, merge
# Landmarks: MPFB eye z=1.436 mouth z=1.364; Veeran eye 1.706 mouth 1.620.
S, OY = 1.21, 0.085
# Calibrate vertical offset from the actual eye mesh centre (MPFB human
# height varies with macro/scene; fixed offset landed eyes 51mm high).
_eye = [o for o, k, d in parts if k == "eyes"][0]
_eye_z = sum(((_eye.matrix_world @ v.co).z) for v in _eye.data.vertices) / len(_eye.data.vertices)
OZ = 1.706 - _eye_z * S
print("CALIBRATE eye_z", round(_eye_z, 4), "OZ", round(OZ, 4))
for obj, kind, dec in parts:
    # Delete MPFB helper/joint-cube geometry (masked in Blender,
    # exported as skin planes in GLB if kept - measured graft1).
    helper_idx = {g.index for g in obj.vertex_groups
                  if g.name in ("HelperGeometry", "JointCubes")}
    if helper_idx:
        bm = bmesh.new(); bm.from_mesh(obj.data); bm.verts.ensure_lookup_table()
        deform = bm.verts.layers.deform.active
        kill = []
        if deform:
            for v in bm.verts:
                if any(gi in helper_idx and w > 0.5 for gi, w in v[deform].items()):
                    kill.append(v)
        bmesh.ops.delete(bm, geom=kill, context="VERTS")
        bm.to_mesh(obj.data); bm.free()
        print("HELPERS removed", obj.name, len(kill))
    # keep head+neck only (skin part); accessories are head-only already
    if kind == "skin":
        bm = bmesh.new(); bm.from_mesh(obj.data); bm.verts.ensure_lookup_table()
        kill = [v for v in bm.verts if v.co.z < 1.255]
        bmesh.ops.delete(bm, geom=kill, context="VERTS")
        bm.to_mesh(obj.data); bm.free()
    # Apply object transform first: MPFB parts carry a location offset
    # that join() would otherwise re-add (eyes landed 51mm high, graft2).
    mw = obj.matrix_world.copy()
    zs = [(mw @ v.co).z for v in obj.data.vertices]
    print("PART BBOX", obj.name, kind, "loc", tuple(round(v,3) for v in obj.location),
          "z", round(min(zs),3), round(max(zs),3))
    for v in obj.data.vertices:
        w = mw @ v.co
        v.co = (w.x * S, w.y * S + OY, w.z * S + OZ)
    obj.location = (0, 0, 0); obj.rotation_euler = (0, 0, 0); obj.scale = (1, 1, 1)
    if kind == "hair" and "short01" in obj.name:
        for v in obj.data.vertices:
            v.co.x *= 0.96
            v.co.y = 0.01 + (v.co.y - 0.01) * 0.96
            if v.co.z > 1.80:
                v.co.z = 1.80 + (v.co.z - 1.80) * 0.82
    obj.data.update()
    if dec < 1.0:
        mod = obj.modifiers.new("dec", "DECIMATE"); mod.ratio = dec
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
    # vertex colours (VV_Albedo/VV_Rough/Color keys like painted body)
    mesh = obj.data
    for attr_name in ("VV_Albedo", "VV_Rough", "Color"):
        if attr_name not in mesh.color_attributes:
            mesh.color_attributes.new(name=attr_name, type="FLOAT_COLOR", domain="POINT")
    alb = mesh.color_attributes["VV_Albedo"]; rgh = mesh.color_attributes["VV_Rough"]
    key = mesh.color_attributes["Color"]
    key_col = (0.01, 0.01, 0.0, 1.0) if kind == "hair" else (0.35, 0.09, 0.03, 1.0)
    rough = 0.50 if kind == "hair" else (0.18 if kind == "eyes" else 0.52)
    for i, v in enumerate(mesh.vertices):
        p = (v.co.x, v.co.z, -v.co.y)          # Godot coords
        n = (v.normal.x, v.normal.z, -v.normal.y)
        c = paint(kind, p, n)
        alb.data[i].color = (c[0], c[1], c[2], 1.0)
        rgh.data[i].color = (rough, rough, rough, 1.0)
        key.data[i].color = key_col
    # weights: Head, blending to neck_01 down the neck
    obj.vertex_groups.clear()
    g_head = obj.vertex_groups.new(name="Head")
    g_neck = obj.vertex_groups.new(name="neck_01")
    for i, v in enumerate(mesh.vertices):
        t = clamp((v.co.z - 1.50) / 0.09)
        g_head.add([i], t, "REPLACE")
        g_neck.add([i], 1.0 - t, "REPLACE")
    for poly in mesh.polygons:
        poly.use_smooth = True
    print("GRAFT part", obj.name, kind, "verts", len(mesh.vertices))

bpy.ops.object.select_all(action="DESELECT")
for obj, kind, dec in parts:
    obj.select_set(True)
body.select_set(True)
bpy.context.view_layer.objects.active = body
bpy.ops.object.join()
print("MERGED verts", len(body.data.vertices), "polys", len(body.data.polygons))

# Strip MPFB materials/textures: Godot shades from vertex colours only.
plain = bpy.data.materials.new("Veeran_Painterly"); plain.use_nodes = True
for o in bpy.context.scene.objects:
    if o.type == "MESH":
        o.data.materials.clear(); o.data.materials.append(plain)
for img in list(bpy.data.images):
    bpy.data.images.remove(img)

# --- 6. Export GLB (vertex-colour albedo, alpha=roughness, like paint script)
for o in bpy.context.scene.objects:
    if o.type != "MESH":
        continue
    mesh = o.data
    alb = mesh.color_attributes.get("VV_Albedo")
    rgh = mesh.color_attributes.get("VV_Rough")
    if alb and rgh:
        for i in range(len(mesh.vertices)):
            c = alb.data[i].color
            alb.data[i].color = (c[0], c[1], c[2], rgh.data[i].color[0])
    for ca in list(mesh.color_attributes):
        if ca.name != "VV_Albedo":
            mesh.color_attributes.remove(ca)
    if alb:
        mesh.color_attributes.active_color = mesh.color_attributes["VV_Albedo"]
for o in bpy.context.scene.objects:
    if o.type == "ARMATURE":
        o.data.pose_position = "REST"
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART, "veeran-mpfb.blend"))
out = os.path.join(ART, "Veeran_textured.glb")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True,
                          export_animations=True, export_animation_mode="ACTIONS",
                          export_morph=True, export_skins=True, export_apply=False,
                          export_vertex_color="ACTIVE", export_normals=True,
                          export_tangents=False, export_image_format="AUTO")
shutil.copyfile(out, os.path.join(ROOT, "Veeran.glb"))
print("EXPORTED", out, os.path.getsize(out), "actions", [a.name for a in bpy.data.actions])

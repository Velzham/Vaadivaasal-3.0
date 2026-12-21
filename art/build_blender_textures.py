"""Vaadivaasal Blender texture pipeline (headless).

Usage:
  Blender -b --python art/build_blender_textures.py -- player|bull

Player: deletes stray Icosphere + shoulder-towel geometry, tapers dhoti
toward shorts, shrinks hair volume, smart-UVs (authored UVs overlap
10x and cannot carry a texture), paints analytic stylised zones as
vertex colours, bakes 2K albedo + roughness, exports rigged GLB.
Bull: paints hide/muzzle/horn/hoof/dust zones, bakes 2K albedo +
roughness on the authored UV atlas, exports rigged GLB (blend shapes
preserved). Accessories (bandana, moustache, eyes, garland, bells)
stay in revamp/skin/character_skin.gd.
"""
import bpy, bmesh, math, os, sys
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "art")
TEX = os.path.join(ART, "textures")
os.makedirs(TEX, exist_ok=True)
MODE = sys.argv[sys.argv.index("--") + 1]

def srgb(hexstr):
    h = hexstr.lstrip("#")
    vals = [int(h[i:i+2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in vals)

# Sunrise Crimson character tokens (revamp/theme/palette_tokens.gd)
C = {
    "skin": srgb("#5d3a22"), "skin_light": srgb("#6f4527"),
    "cloth": srgb("#171310"), "hair": srgb("#17120e"),
    "dust": srgb("#c99a63"), "warm": srgb("#f85525"),
    "accent": srgb("#e10600"), "gold": srgb("#d4af37"),
    "hide": srgb("#43301f"), "hide_dark": srgb("#241812"),
    "hide_light": srgb("#8a6844"), "horn": srgb("#e8dcc0"),
    "muzzle": srgb("#a87f57"),
}

def clamp(x, a=0.0, b=1.0): return max(a, min(b, x))
def sstep(a, b, x):
    t = clamp((x - a) / (b - a)) if a != b else 0.0
    return t * t * (3 - 2 * t)
def mix(c1, c2, t): return tuple(c1[i] + (c2[i] - c1[i]) * t for i in range(3))
def scale(c, f): return tuple(v * f for v in c)

def _hash3(ix, iy, iz):
    h = math.sin(ix * 127.1 + iy * 311.7 + iz * 74.7) * 43758.5453
    return h - math.floor(h)
def noise3(p):
    i = [math.floor(v) for v in p]; f = [p[k] - i[k] for k in range(3)]
    u = [f[k] * f[k] * (3 - 2 * f[k]) for k in range(3)]
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (u[0] if dx else 1-u[0]) * (u[1] if dy else 1-u[1]) * (u[2] if dz else 1-u[2])
                out += w * _hash3(i[0]+dx, i[1]+dy, i[2]+dz)
    return out
def fbm(p): return noise3(p) * 0.68 + noise3((p[0]*2.7+3.1, p[1]*2.7+1.7, p[2]*2.7+5.3)) * 0.32

KEYS = [("skin", (0.35, 0.09, 0.03)), ("hair", (0.01, 0.01, 0.0)),
        ("cream", (1.0, 0.88, 0.63)), ("towel", (0.55, 0.02, 0.01)),
        ("orange", (0.81, 0.35, 0.02)), ("tan", (0.81, 0.68, 0.45)),
        ("dark", (0.04, 0.01, 0.01)), ("belt", (0.27, 0.01, 0.0))]

def key_of(col):
    best, bd = "skin", 1e9
    for name, k in KEYS:
        d = sum((col[i] - k[i]) ** 2 for i in range(3))
        if d < bd: bd, best = d, name
    return best

def tank_margin(x, y, z):  # Godot coords: y up, z front
    if y <= 0.96 or y >= 1.60 or abs(x) >= 0.24: return 999.0
    front = clamp(z / 0.09 * 0.5 + 0.5)
    neck = (1.502 - 0.028 * math.exp(-(x/0.080)**2)) * (1-front) + \
           (1.508 - 0.084 * math.exp(-(x/0.086)**2)) * front
    xmax = 0.208 - 0.078 * sstep(1.27, 1.50, y)
    return min(neck - y, xmax - abs(x), y - 0.982)

def paint_player(p, n, key):
    """p, n in Godot coords. Returns (rgb_linear, roughness)."""
    x, y, z = p
    hair_k = 1.0 if key == "hair" else 0.0
    cloth_k = 1.0 if key in ("cream", "towel", "orange", "tan", "belt") else 0.0
    dark_k = 1.0 if key == "dark" else 0.0
    w_hair = sstep(0.25, 0.65, hair_k + dark_k * (0.9 if y > 1.735 else 0.0))
    w_hair = max(w_hair, sstep(1.785, 1.815, y))
    w_cloth = sstep(0.25, 0.65, cloth_k)
    m = tank_margin(x, y, z)
    if m < 900 and hair_k < 0.5:
        w_cloth = sstep(-0.032, 0.032, m); w_hair = 0.0
    w_skin = clamp(1 - w_cloth - w_hair)
    tot = max(w_skin + w_cloth + w_hair, 1e-5)
    w_skin, w_cloth, w_hair = w_skin/tot, w_cloth/tot, w_hair/tot
    # skin
    grad = clamp(0.40 + 0.40 * n[1] + 0.20 * clamp(n[2]))
    c_skin = mix(scale(C["skin"], 0.82), C["skin_light"], grad * 0.62)
    c_skin = mix(c_skin, scale(c_skin, 1.18), fbm((x*5, y*5, z*5)) * 0.18)
    if y > 1.56 and z > 0.03:
        cheek = math.exp(-((abs(x)-0.052)/0.030)**2) * math.exp(-((y-1.662)/0.028)**2)
        c_skin = mix(c_skin, C["warm"], cheek * 0.10)
        lip = math.exp(-(x/0.026)**2) * math.exp(-((y-1.620)/0.0105)**2) * sstep(0.065, 0.095, z)
        c_skin = mix(c_skin, mix(C["skin"], C["accent"], 0.22), lip * 0.38)
        sock = math.exp(-((abs(x)-0.037)/0.026)**2) * math.exp(-((y-1.716)/0.020)**2) * sstep(0.04, 0.08, z)
        c_skin = scale(c_skin, 1 - 0.16 * sock)
    if y < 0.52:
        dw = sstep(0.52, 0.06, y) * (0.22 + 0.30 * fbm((x*7+9, y*7, z*7)))
        c_skin = mix(c_skin, C["dust"], clamp(dw, 0, 0.5))
    # cloth: black tank/shorts, dust patches, waistband/hem
    c_cloth = mix(C["cloth"], scale(C["cloth"], 1.9), clamp(n[1]) * 0.30)
    dp = sstep(0.52, 0.86, fbm((x*4.4+4.7, y*4.4, z*4.4+1.3)))
    c_cloth = mix(c_cloth, C["dust"], dp * (0.03 + 0.10 * sstep(1.05, 0.58, y)))
    c_cloth = scale(c_cloth, 1 - 0.35 * math.exp(-((y-1.002)/0.016)**2))
    if y < 0.72:
        c_cloth = scale(c_cloth, 1 - 0.30 * math.exp(-((y-0.635)/0.014)**2))
    # hair
    c_hair = mix(C["hair"], scale(C["hair"], 2.2), clamp(n[1]) * 0.38 + fbm((x*9, y*9, z*9)) * 0.14)
    c = tuple(c_skin[i]*w_skin + c_cloth[i]*w_cloth + c_hair[i]*w_hair for i in range(3))
    rough = w_skin * (0.58 if y > 1.56 else 0.64) + w_cloth * 0.88 + w_hair * 0.55
    return c, rough

def paint_bull(p, n, bone):
    """p, n in Blender coords (z up, head at -y)."""
    x, y, z = p
    # base hide: dark cape/topline, mid flank, pale belly
    top = sstep(0.55, 1.15, z)
    c = mix(C["hide"], C["hide_dark"], top * 0.75)
    c = mix(c, C["hide_light"], sstep(0.55, 0.25, z) * 0.35)  # belly
    c = mix(c, scale(c, 1.22), fbm((x*6, y*6, z*6)) * 0.20)   # soft mottling
    c = mix(c, scale(c, 0.82), sstep(0.45, 0.85, fbm((x*3+7, y*3, z*3))) * 0.35)
    rough = 0.62
    if bone.startswith("horn") and z > 1.05 and abs(x) > 0.05:
        # bone horn, gold tip, signal-red band near base
        t = sstep(0.95, 1.32, z)
        c = mix(C["horn"], C["gold"], sstep(0.75, 1.0, t))
        c = mix(c, C["accent"], math.exp(-((z-0.98)/0.035)**2) * 0.85)
        rough = 0.42
    elif "hoof" in bone or z < 0.055:
        c = mix(C["hide_dark"], C["dust"], 0.25); rough = 0.5
    elif bone == "head" or y < -0.62:
        # pale muzzle / forehead blaze
        muz = sstep(-0.72, -0.92, y) * sstep(0.95, 0.72, z)
        c = mix(c, C["muzzle"], clamp(muz) * 0.8)
        blaze = math.exp(-(x/0.045)**2) * sstep(-0.55, -0.80, y) * sstep(0.85, 1.05, z)
        c = mix(c, C["hide_light"], clamp(blaze) * 0.12)
        rough = 0.58
    if z < 0.42 and not bone.startswith("horn"):
        dw = sstep(0.42, 0.05, z) * (0.18 + 0.30 * fbm((x*8, y*8+3, z*8)))
        c = mix(c, C["dust"], clamp(dw, 0, 0.26)); rough = 0.8
    if bone.startswith("tail") and z < 0.45:
        c = mix(c, C["hide_dark"], 0.7)
    if bone.startswith("ear"):
        c = mix(c, C["hide_light"], 0.25)
    return c, rough

def components(mesh):
    adj = [[] for _ in mesh.vertices]
    for e in mesh.edges:
        a, b = e.vertices; adj[a].append(b); adj[b].append(a)
    seen = [False] * len(mesh.vertices); comps = []
    for i in range(len(mesh.vertices)):
        if seen[i]: continue
        stack = [i]; seen[i] = True; comp = []
        while stack:
            v = stack.pop(); comp.append(v)
            for nb in adj[v]:
                if not seen[nb]: seen[nb] = True; stack.append(nb)
        comps.append(comp)
    return comps

def dominant_bone(obj, v):
    best, bw = "", -1
    for g in obj.data.vertices[v].groups:
        if g.weight > bw: bw, best = g.weight, obj.vertex_groups[g.group].name
    return best

def set_vertex_colors(obj, painter, use_key):
    mesh = obj.data
    src = None
    if use_key and mesh.color_attributes:
        src = mesh.color_attributes.active_color
    # per-vertex source key colour (average of loops)
    vcol = {}
    if src:
        acc = {}
        for loop in mesh.loops:
            c = src.data[loop.index].color
            a = acc.setdefault(loop.vertex_index, [0, 0, 0, 0])
            for i in range(3): a[i] += c[i]
            a[3] += 1
        vcol = {v: tuple(a[i]/a[3] for i in range(3)) for v, a in acc.items()}
    for name in ("VV_Albedo", "VV_Rough"):
        if name in mesh.color_attributes: mesh.color_attributes.remove(mesh.color_attributes[name])
    alb = mesh.color_attributes.new(name="VV_Albedo", type="FLOAT_COLOR", domain="POINT")
    rgh = mesh.color_attributes.new(name="VV_Rough", type="FLOAT_COLOR", domain="POINT")
    mesh.calc_loop_triangles()
    for v in mesh.vertices:
        p = v.co; n = v.normal
        if MODE == "player":
            pg = (p.x, p.z, -p.y); ng = (n.x, n.z, -n.y)
            c, r = painter(pg, ng, key_of(vcol.get(v.index, (0.35, 0.09, 0.03))))
        else:
            c, r = painter((p.x, p.y, p.z), (n.x, n.y, n.z), dominant_bone(obj, v.index))
        alb.data[v.index].color = (c[0], c[1], c[2], 1.0)
        rgh.data[v.index].color = (r, r, r, 1.0)
    return alb

def bake(obj, attr_name, img_name, size=2048, srgb_img=True, source=None):
    img = bpy.data.images.new(img_name, size, size, alpha=False, float_buffer=False)
    img.colorspace_settings.name = "sRGB" if srgb_img else "Non-Color"
    mat = bpy.data.materials.new("VV_Bake"); mat.use_nodes = True
    nt = mat.node_tree; nt.nodes.clear()
    vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = attr_name
    em = nt.nodes.new("ShaderNodeEmission")
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img
    nt.links.new(vc.outputs["Color"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    old = list(obj.data.materials)
    obj.data.materials.clear(); obj.data.materials.append(mat)
    if source is not None:
        source.data.materials.clear(); source.data.materials.append(mat)
    nt.nodes.active = tex
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    if source is not None: source.select_set(True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 1; scene.cycles.use_denoising = False
    scene.cycles.device = "CPU"
    scene.render.bake.use_pass_direct = False
    scene.render.bake.use_pass_indirect = False
    scene.render.bake.margin = 24
    if source is not None:
        scene.render.bake.use_selected_to_active = True
        scene.render.bake.cage_extrusion = 0.03
        scene.render.bake.max_ray_distance = 0.06
    bpy.ops.object.bake(type="EMIT")
    path = os.path.join(TEX, img_name + ".png")
    img.filepath_raw = path; img.file_format = "PNG"; img.save()
    obj.data.materials.clear()
    for m in old: obj.data.materials.append(m)
    bpy.data.materials.remove(mat)
    print("BAKED", path)
    return img

def highpoly_source(obj, levels, painter, use_key):
    dup = obj.copy(); dup.data = obj.data.copy(); dup.name = obj.name + "_HP"
    bpy.context.scene.collection.objects.link(dup)
    mod = dup.modifiers.new("Subdiv", "SUBSURF")
    mod.subdivision_type = "SIMPLE"; mod.levels = levels; mod.render_levels = levels
    bpy.context.view_layer.objects.active = dup
    bpy.ops.object.select_all(action="DESELECT"); dup.select_set(True)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    # remove armature modifier so bake sees rest geometry
    for m in list(dup.modifiers):
        if m.type == "ARMATURE": dup.modifiers.remove(m)
    set_vertex_colors(dup, painter, use_key)
    print("HIGHPOLY", dup.name, len(dup.data.vertices), len(dup.data.polygons))
    return dup

def final_material(obj, alb_img, rgh_img, name, sss=0.35):
    mat = bpy.data.materials.new(name); mat.use_nodes = True
    nt = mat.node_tree; nt.nodes.clear()
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    ta = nt.nodes.new("ShaderNodeTexImage"); ta.image = alb_img
    tr = nt.nodes.new("ShaderNodeTexImage"); tr.image = rgh_img
    tr.image.colorspace_settings.name = "Non-Color"
    nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
    bsdf.inputs["Subsurface Weight"].default_value = sss
    bsdf.inputs["Subsurface Radius"].default_value = (0.55, 0.22, 0.10)
    bsdf.inputs["Specular IOR Level"].default_value = 0.35
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    obj.data.materials.clear(); obj.data.materials.append(mat)
    return mat

def render_preview(objects, filepath, cam_loc, look, lens=55):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 900; scene.render.resolution_y = 900
    scene.render.resolution_percentage = 100
    scene.render.filepath = filepath
    scene.render.film_transparent = False
    world = bpy.data.worlds.new("W"); world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.92, 0.88, 0.80, 1); bg.inputs[1].default_value = 0.85
    scene.world = world
    cam_data = bpy.data.cameras.new("Cam"); cam_data.lens = lens
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam); cam.location = cam_loc
    direction = Vector(look) - Vector(cam_loc)
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    sun_data = bpy.data.lights.new("Sun", "SUN"); sun_data.energy = 3.2
    sun_data.angle = 0.35
    sun = bpy.data.objects.new("Sun", sun_data)
    scene.collection.objects.link(sun)
    sun.rotation_euler = (math.radians(52), math.radians(18), math.radians(-35))
    bpy.ops.render.render(write_still=True)
    print("RENDERED", filepath)

def set_rest():
    saved = {}
    for o in bpy.context.scene.objects:
        if o.type == "ARMATURE": o.data.pose_position = "REST"
        if o.type == "MESH" and o.data.shape_keys:
            saved[o.name] = [k.value for k in o.data.shape_keys.key_blocks]
            for k in o.data.shape_keys.key_blocks[1:]: k.value = 0.0
    return saved

def restore_shape(saved):
    for name, vals in saved.items():
        o = bpy.data.objects.get(name)
        if o and o.data.shape_keys:
            for k, v in zip(o.data.shape_keys.key_blocks, vals): k.value = v

def export_glb(filepath):
    bpy.ops.export_scene.gltf(
        filepath=filepath, export_format="GLB", export_yup=True,
        export_animations=True, export_animation_mode="ACTIONS",
        export_morph=True, export_skins=True, export_apply=False,
        export_vertex_color="MATERIAL", export_normals=True,
        export_tangents=False, export_image_format="AUTO")
    print("EXPORTED", filepath, os.path.getsize(filepath))

bpy.ops.wm.read_factory_settings(use_empty=True)

if MODE == "player":
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "Veeran.glb"))
    for o in list(bpy.context.scene.objects):
        if o.name == "Icosphere":
            bpy.data.objects.remove(o, do_unlink=True)
    obj = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]
    mesh = obj.data
    # delete shoulder towel: spine_03 components high on +x shoulder
    kill = set()
    for comp in components(mesh):
        cs = [mesh.vertices[v].co for v in comp]
        minx = min(c.x for c in cs); maxz = max(c.z for c in cs); minz = min(c.z for c in cs)
        bones = {dominant_bone(obj, v) for v in comp[:20]}
        miny = min(c.y for c in cs)
        if minx > 0.07 and 1.0 < minz and maxz < 1.60 and "spine_03" in bones:
            kill.update(comp); print("TOWEL component verts", len(comp))
        elif len(comp) < 100 and miny < -0.09 and 0.95 < minz and maxz < 1.10 and "pelvis" in bones:
            kill.update(comp); print("BELT KNOT component verts", len(comp))
    if kill:
        bm = bmesh.new(); bm.from_mesh(mesh); bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.verts[i] for i in kill], context="VERTS")
        bm.to_mesh(mesh); bm.free()
    print("PLAYER verts", len(mesh.vertices), "polys", len(mesh.polygons))
    # dhoti -> shorts taper + hair shrink (rest pose, weights untouched)
    src = mesh.color_attributes.active_color if mesh.color_attributes else None
    vkey = {}
    if src:
        acc = {}
        for loop in mesh.loops:
            c = src.data[loop.index].color
            a = acc.setdefault(loop.vertex_index, [0, 0, 0, 0])
            for i in range(3): a[i] += c[i]
            a[3] += 1
        vkey = {v: key_of(tuple(a[i]/a[3] for i in range(3))) for v, a in acc.items()}
    for v in mesh.vertices:
        p = v.co; key = vkey.get(v.index, "skin")
        if key in ("cream", "orange", "tan", "belt") and p.z < 1.0:
            t = sstep(1.0, 0.58, p.z)
            p.x *= 1 - 0.16 * t; p.y *= 1 - 0.10 * t
            hem = sstep(0.78, 0.56, p.z)
            p.z += 0.050 * hem + 0.055 * hem * sstep(0.09, 0.02, abs(p.x))
        if key == "hair" and p.z > 1.66:
            f = 0.10 + 0.38 * sstep(1.72, 1.78, p.z)
            centre = Vector((0.0, 0.012, 1.715))
            v.co = p.lerp(centre, f)
    for poly in mesh.polygons: poly.use_smooth = True
    set_vertex_colors(obj, paint_player, use_key=True)
    # fresh UVs (authored atlas overlaps ~10x)
    while mesh.uv_layers: mesh.uv_layers.remove(mesh.uv_layers[0])
    uv = mesh.uv_layers.new(name="VV_UV"); mesh.uv_layers.active = uv
    bpy.context.view_layer.objects.active = obj; obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.003)
    bpy.ops.object.mode_set(mode="OBJECT")
    alb = bake(obj, "VV_Albedo", "veeran_albedo")
    rgh = bake(obj, "VV_Rough", "veeran_roughness", srgb_img=False)
    final_material(obj, alb, rgh, "Veeran_Stylised", sss=0.25)
    saved = set_rest()
    render_preview([obj], os.path.join(ART, "veeran_preview.png"), (1.5, -3.6, 1.15), (0, 0, 0.92))
    render_preview([obj], os.path.join(ART, "veeran_face.png"), (0.32, -0.80, 1.70), (0, -0.02, 1.65), lens=70)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART, "veeran-texture.blend"))
    restore_shape(saved)
    export_glb(os.path.join(ART, "Veeran_textured.glb"))

elif MODE == "bull":
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "Stride03.glb"))
    for o in list(bpy.context.scene.objects):
        if o.name == "Icosphere": bpy.data.objects.remove(o, do_unlink=True)
    obj = bpy.data.objects["Bull"]
    mesh = obj.data
    print("BULL verts", len(mesh.vertices), "polys", len(mesh.polygons),
          "shape_keys", len(mesh.shape_keys.key_blocks) if mesh.shape_keys else 0)
    for poly in mesh.polygons: poly.use_smooth = True
    set_vertex_colors(obj, paint_bull, use_key=False)
    alb = bake(obj, "VV_Albedo", "bull_albedo")
    rgh = bake(obj, "VV_Rough", "bull_roughness", srgb_img=False)
    final_material(obj, alb, rgh, "Bull_Stylised", sss=0.25)
    # glossy expressive eyes: keep authored eye materials, boost gloss
    for o in bpy.context.scene.objects:
        if o.name.startswith("Eye"):
            for slot in o.material_slots:
                if slot.material and slot.material.use_nodes:
                    for node in slot.material.node_tree.nodes:
                        if node.type == "BSDF_PRINCIPLED":
                            node.inputs["Roughness"].default_value = 0.12
    saved = set_rest()
    render_preview([obj], os.path.join(ART, "bull_preview.png"), (2.7, -3.1, 1.45), (0, -0.05, 0.72))
    render_preview([obj], os.path.join(ART, "bull_head.png"), (0.85, -2.0, 1.2), (0, -0.68, 0.92), lens=65)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART, "bull-texture.blend"))
    restore_shape(saved)
    export_glb(os.path.join(ART, "Stride03_textured.glb"))
print("DONE", MODE)

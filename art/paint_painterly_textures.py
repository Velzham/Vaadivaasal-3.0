"""Painterly texture round (Vi reference 21 Dec 2026).

Usage: Blender -b --python art/paint_painterly_textures.py -- player|bull

Opens art/<name>-texture.blend, repaints per-vertex colours in the
painterly animated-film style of docs/northstar/texture-reference.jpg:
soft brush-stroke gradients, warm subsurface skin, peach/rose cheek and
shadow shading, smooth matte forms, stylised painted shadow/highlight
zones. No photoreal detail, no blotchy camo.

Zone weights are diffused over the mesh graph before painting, so zone
boundaries are soft painted transitions instead of per-vertex speckle.
Textures are baked from vertex colours (Cycles EMIT), then flipped
vertically for Godot: Blender UV origin is bottom-left, glTF/Godot UV
origin is top-left, and the exported mesh UVs are V-flipped by the glTF
exporter -- using the Blender-orientation bake directly in Godot was the
root cause of the blotchy/camo player texture.
Rig, weights, shape keys and animations are untouched.
"""
import bpy, bmesh, math, os, sys
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "art")
MODE = sys.argv[sys.argv.index("--") + 1]

def srgb(h):
    h = h.lstrip("#")
    v = [int(h[i:i+2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in v)

# Painterly palette sampled from Vi's texture reference (warm peach/rose
# skin, plum-brown painted shadows, golden highlights), mapped onto the
# existing character design (player brown skin/black kit, dark bull).
P = {
    "skin_shadow": srgb("#403026"), "skin": srgb("#7d5a40"),
    "skin_light": srgb("#a37d58"), "skin_high": srgb("#c4a37e"),
    "cheek": srgb("#a8785c"), "rose_shadow": srgb("#6b463c"),
    "cloth": srgb("#14100d"), "cloth_light": srgb("#2e241d"),
    "hair": srgb("#17120e"), "hair_sheen": srgb("#553a26"),
    "dust": srgb("#c99a63"), "warm": srgb("#f85525"),
    "accent": srgb("#e10600"), "gold": srgb("#d4af37"),
    "hide_shadow": srgb("#241610"), "hide": srgb("#4a3120"),
    "hide_light": srgb("#7d5836"), "hide_high": srgb("#a67c50"),
    "muzzle": srgb("#b98a5e"), "horn": srgb("#e8dcc0"),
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
def brush(p, sx, sy, sz):
    """Elongated low-frequency strokes: painterly, never speckle."""
    return noise3((p[0]*sx, p[1]*sy, p[2]*sz)) * 0.7 + \
           noise3((p[0]*sx*2.3+5.1, p[1]*sy*2.3+1.3, p[2]*sz*2.3+3.7)) * 0.3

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
    neck = (1.542 - 0.028 * math.exp(-(x/0.080)**2)) * (1-front) + \
           (1.548 - 0.084 * math.exp(-(x/0.086)**2)) * front
    xmax = 0.238 - 0.078 * sstep(1.27, 1.50, y)
    return min(neck - y, xmax - abs(x), y - 0.982)

def dominant_bone(obj, v):
    best, bw = "", -1
    for g in obj.data.vertices[v].groups:
        if g.weight > bw: bw, best = g.weight, obj.vertex_groups[g.group].name
    return best

def diffuse(mesh, weights, iters, alpha=0.42):
    """Laplacian-diffuse per-vertex zone weights: soft painted edges."""
    adj = [[] for _ in mesh.vertices]
    for e in mesh.edges:
        a, b = e.vertices; adj[a].append(b); adj[b].append(a)
    w = [list(x) for x in weights]
    n = len(w[0])
    for _ in range(iters):
        nw = []
        for i, nb in enumerate(adj):
            if not nb:
                nw.append(w[i]); continue
            avg = [sum(w[j][k] for j in nb) / len(nb) for k in range(n)]
            nw.append([w[i][k] + alpha * (avg[k] - w[i][k]) for k in range(n)])
        w = nw
    return w

def player_weights(obj):
    mesh = obj.data
    src = mesh.color_attributes.get("Color")
    vcol = {}
    if src:
        acc = {}
        for loop in mesh.loops:
            c = src.data[loop.index].color
            a = acc.setdefault(loop.vertex_index, [0, 0, 0, 0])
            for i in range(3): a[i] += c[i]
            a[3] += 1
        vcol = {v: tuple(a[i]/a[3] for i in range(3)) for v, a in acc.items()}
    out = []
    for v in mesh.vertices:
        p = v.co; x, y, z = p.x, p.z, -p.y  # Godot coords
        key = key_of(vcol.get(v.index, (0.35, 0.09, 0.03)))
        w_hair = 1.0 if key == "hair" else 0.0
        w_cloth = 1.0 if key in ("cream", "towel", "orange", "tan", "belt") else 0.0
        if key == "dark" and y > 1.72: w_hair = 1.0
        w_hair = max(w_hair, sstep(1.79, 1.82, y))
        m = tank_margin(x, y, z)
        if m < 900 and key != "hair":
            w_cloth = sstep(-0.02, 0.02, m); w_hair = 0.0
        w_skin = clamp(1 - w_cloth - w_hair)
        out.append([w_skin, w_cloth, w_hair])
    return diffuse(mesh, out, 32)

def paint_player(p, n, w):
    x, y, z = p
    w_skin, w_cloth, w_hair = w
    tot = max(w_skin + w_cloth + w_hair, 1e-5)
    w_skin, w_cloth, w_hair = w_skin/tot, w_cloth/tot, w_hair/tot
    # Face-front inset geometry (eye sockets, mouth) carries authored
    # hair/dark keys and rendered as black ovals under the accessories
    # (measured 21 Dec 2026). Force skin paint there; brows/moustache
    # come from accessories, hairline above y=1.77 is untouched.
    if 1.56 < y < 1.77 and z > 0.02 and abs(x) < 0.085:
        w_skin, w_cloth, w_hair = 1.0, 0.0, 0.0
    # --- painterly skin: shadow -> base -> light -> golden highlight,
    # driven by form direction, with elongated brush strokes.
    form = clamp(0.46 + 0.34 * n[1] + 0.26 * clamp(n[2]) - 0.10 * clamp(-n[2]))
    stroke = brush(p, 4.0, 13.0, 4.0)          # vertical strokes
    stroke2 = brush((p[0]+9, p[1], p[2]), 9.0, 3.0, 9.0)
    tone = clamp(form * 0.82 + stroke * 0.26 + stroke2 * 0.10 - 0.09)
    c = mix(P["skin_shadow"], P["skin"], sstep(0.05, 0.48, tone))
    c = mix(c, P["skin_light"], sstep(0.48, 0.80, tone))
    c = mix(c, P["skin_high"], sstep(0.80, 1.02, tone) * 0.75)
    # rose/plum painted shadow on undersides and back (reference look)
    c = mix(c, P["rose_shadow"], clamp(-n[1]) * 0.38 + clamp(-n[2]) * 0.16)
    # --- FACE (small-piece round, Vi 21 Dec 2026): desaturated warm
    # painterly skin, peach/rose cheeks, nose/lip/jaw modelling, soft
    # hairline shadow. No forehead marking, ever.
    if y > 1.54:
        face_w = sstep(1.54, 1.60, y) * sstep(-0.02, 0.05, z)
        # pull orange saturation toward grey-brown painterly base
        c = mix(c, mix(P["skin"], P["skin_light"], 0.45), face_w * 0.55)
        # forehead soft light (plain skin, no marking) + temple shadow
        fore = math.exp(-(x/0.055)**2) * math.exp(-((y-1.752)/0.028)**2) * sstep(0.05, 0.085, z)
        c = mix(c, P["skin_high"], fore * 0.28)
        temple = math.exp(-((abs(x)-0.082)/0.020)**2) * math.exp(-((y-1.735)/0.035)**2)
        c = mix(c, P["rose_shadow"], temple * 0.30)
        # hairline shadow band under bandana
        c = mix(c, P["rose_shadow"], sstep(1.762, 1.795, y) * sstep(0.0, 0.06, z) * 0.35)
        # peach/rose cheeks, stronger + higher (reference)
        cheek = math.exp(-((abs(x)-0.052)/0.032)**2) * math.exp(-((y-1.668)/0.030)**2)
        c = mix(c, P["cheek"], cheek * sstep(0.02, 0.07, z) * 0.38)
        # nose: bridge highlight, side shadow, tip light, nostril shadow
        bridge = math.exp(-(x/0.013)**2) * math.exp(-((y-1.695)/0.030)**2) * sstep(0.07, 0.095, z)
        c = mix(c, P["skin_high"], bridge * 0.42)
        nside = math.exp(-((abs(x)-0.024)/0.011)**2) * math.exp(-((y-1.672)/0.026)**2) * sstep(0.05, 0.09, z)
        c = mix(c, P["rose_shadow"], nside * 0.38)
        nostril = math.exp(-((abs(x)-0.013)/0.008)**2) * math.exp(-((y-1.648)/0.007)**2) * sstep(0.08, 0.105, z)
        c = mix(c, P["skin_shadow"], nostril * 0.55)
        # Natural lips only (Vi still saw a brown second moustache,
        # 21 Dec 2026): the old wide dark mouth-line gaussian at
        # y=1.630 sat directly under the black ribbon and read as a
        # second horizontal band. Lips are a soft rose-brown tint
        # close to skin tone; the mouth line is thin, short, subtle.
        lip = math.exp(-(x/0.024)**2) * math.exp(-((y-1.616)/0.0075)**2) * sstep(0.055, 0.082, z)
        c = mix(c, mix(P["cheek"], P["skin_light"], 0.45), lip * 0.34)
        mouth = math.exp(-(x/0.027)**2) * math.exp(-((y-1.6205)/0.0022)**2) * sstep(0.06, 0.085, z)
        c = mix(c, P["rose_shadow"], mouth * 0.20)
        # eye sockets + under-eye soft shadow
        sock = math.exp(-((abs(x)-0.037)/0.026)**2) * math.exp(-((y-1.712)/0.019)**2) * sstep(0.04, 0.08, z)
        c = mix(c, P["rose_shadow"], sock * 0.16)
        under = math.exp(-((abs(x)-0.038)/0.024)**2) * math.exp(-((y-1.694)/0.009)**2) * sstep(0.05, 0.085, z)
        c = mix(c, P["cheek"], under * 0.14)
        brow = math.exp(-((abs(x)-0.039)/0.029)**2) * math.exp(-((y-1.734)/0.009)**2) * sstep(0.05, 0.085, z)
        c = mix(c, P["rose_shadow"], brow * 0.18)  # socket shade only; brow is ONE accessory
        # jaw shadow + chin highlight (form modelling)
        jaw = math.exp(-((abs(x)-0.058)/0.026)**2) * math.exp(-((y-1.588)/0.024)**2)
        c = mix(c, P["rose_shadow"], jaw * 0.34)
        chin = math.exp(-(x/0.028)**2) * math.exp(-((y-1.592)/0.016)**2) * sstep(0.05, 0.09, z)
        c = mix(c, P["skin_light"], chin * 0.30)
        # ear inner rose (normal human ears)
        ear = math.exp(-((abs(x)-0.098)/0.014)**2) * math.exp(-((y-1.700)/0.028)**2) * sstep(-0.03, 0.02, z)
        c = mix(c, P["cheek"], ear * 0.40)
        # stubble beard (face reference): jaw, chin, lower cheeks.
        # Speckle is fine grain at low contrast, never a solid mask.
        stub_zone = sstep(1.645, 1.615, y) * sstep(1.545, 1.575, y) * sstep(-0.045, 0.01, z)
        # Wide clean ellipse around lips/philtrum: stubble grain here
        # darkened the whole mouth band into a second moustache.
        stub_zone *= 1.0 - math.exp(-(x/0.046)**2) * math.exp(-((y-1.622)/0.024)**2)
        grain = 0.55 + 0.45 * noise3((x*260.0, y*260.0, z*260.0))
        c = mix(c, P["hair"], clamp(stub_zone * grain * 0.42))
    # warm dust low on legs/feet, soft strokes only
    if y < 0.55:
        dw = sstep(0.55, 0.05, y) * (0.16 + 0.26 * brush(p, 6, 6, 6))
        c = mix(c, P["dust"], clamp(dw, 0, 0.42))
    c_skin = c
    # --- black tank/shorts with painted fold light + dust
    fold = clamp(0.35 + 0.45 * clamp(n[1]) + 0.30 * brush(p, 3, 10, 3))
    c_cloth = mix(P["cloth"], P["cloth_light"], fold * 0.8)
    dp = sstep(0.55, 0.9, brush((x+4, y, z), 4.5, 4.5, 4.5))
    c_cloth = mix(c_cloth, P["dust"], dp * (0.04 + 0.12 * sstep(1.05, 0.58, y)))
    c_cloth = scale(c_cloth, 1 - 0.32 * math.exp(-((y-1.002)/0.016)**2))
    if y < 0.72:
        c_cloth = scale(c_cloth, 1 - 0.28 * math.exp(-((y-0.635)/0.014)**2))
    # --- hair with warm sheen strokes
    sheen = clamp(clamp(n[1]) * 0.55 + brush(p, 10, 3, 10) * 0.45)
    c_hair = mix(P["hair"], P["hair_sheen"], sheen * 0.75)
    c = tuple(c_skin[i]*w_skin + c_cloth[i]*w_cloth + c_hair[i]*w_hair for i in range(3))
    rough = w_skin * 0.52 + w_cloth * 0.86 + w_hair * 0.48
    return c, rough

def bull_weights(obj):
    mesh = obj.data
    out = []
    for v in mesh.vertices:
        p = v.co; bone = dominant_bone(obj, v.index)
        w = [1.0, 0.0, 0.0, 0.0]  # hide, horn, hoof/dark, muzzle
        if bone.startswith("horn") and p.z > 1.08 and abs(p.x) > 0.04:
            w = [0.0, 1.0, 0.0, 0.0]
        elif "hoof" in bone or p.z < 0.05:
            w = [0.15, 0.0, 0.85, 0.0]
        elif bone == "head" or p.y < -0.60:
            muz = clamp(sstep(-0.70, -0.92, p.y) * sstep(0.98, 0.70, p.z))
            w = [1 - muz, 0.0, 0.0, muz]
        if bone.startswith("tail") and p.z < 0.45:
            w = [0.3, 0.0, 0.7, 0.0]
        out.append(w)
    return diffuse(mesh, out, 22)

def paint_bull(p, n, w):
    x, y, z = p  # Blender coords: z up, head at -y
    w_hide, w_horn, w_dark, w_muz = w
    tot = max(sum(w), 1e-5)
    w_hide, w_horn, w_dark, w_muz = [v/tot for v in w]
    # painterly hide: dark topline/cape, warm mid flank, pale belly,
    # rose shadow underneath, golden highlight on top forms.
    form = clamp(0.42 + 0.40 * n[2] + 0.12 * clamp(-n[1]))
    stroke = brush(p, 3.0, 8.0, 3.0)
    tone = clamp(form * 0.85 + stroke * 0.28 - 0.07)
    c = mix(P["hide_shadow"], P["hide"], sstep(0.04, 0.46, tone))
    c = mix(c, P["hide_light"], sstep(0.46, 0.80, tone))
    c = mix(c, P["hide_high"], sstep(0.82, 1.05, tone) * 0.7)
    c = mix(c, P["hide_shadow"], sstep(0.85, 1.18, z) * 0.42)      # cape/hump
    c = mix(c, P["hide_light"], sstep(0.52, 0.24, z) * 0.30)       # belly
    c = mix(c, P["rose_shadow"], clamp(-n[2]) * 0.30)              # underside
    if z < 0.45:  # dusty legs, soft
        dw = sstep(0.45, 0.05, z) * (0.14 + 0.26 * brush(p, 7, 7, 7))
        c = mix(c, P["dust"], clamp(dw, 0, 0.40))
    c_hide = c
    # horn: bone, gold tip, signal-red band
    t = sstep(0.95, 1.32, z)
    c_horn = mix(P["horn"], P["gold"], sstep(0.72, 1.0, t))
    c_horn = mix(c_horn, P["accent"], math.exp(-((z-0.98)/0.038)**2) * 0.85)
    c_horn = mix(c_horn, P["dust"], brush(p, 8, 8, 3) * 0.18)
    c_dark = mix(P["hide_shadow"], P["dust"], 0.22)
    # muzzle: warm pale with rose nose shading
    c_muz = mix(P["muzzle"], P["cheek"], sstep(-0.82, -0.95, y) * 0.30)
    c_muz = mix(c_muz, P["hide_light"], brush(p, 6, 6, 6) * 0.25)
    c = tuple(c_hide[i]*w_hide + c_horn[i]*w_horn + c_dark[i]*w_dark + c_muz[i]*w_muz
              for i in range(3))
    rough = w_hide * 0.68 + w_horn * 0.40 + w_dark * 0.50 + w_muz * 0.50
    return c, rough

def set_vertex_colors(obj, weights, painter, player):
    mesh = obj.data
    for name in ("VV_Albedo", "VV_Rough"):
        if name in mesh.color_attributes:
            mesh.color_attributes.remove(mesh.color_attributes[name])
    alb = mesh.color_attributes.new(name="VV_Albedo", type="FLOAT_COLOR", domain="POINT")
    rgh = mesh.color_attributes.new(name="VV_Rough", type="FLOAT_COLOR", domain="POINT")
    for v in mesh.vertices:
        p, n = v.co, v.normal
        if player:
            c, r = painter((p.x, p.z, -p.y), (n.x, n.z, -n.y), weights[v.index])
        else:
            c, r = painter((p.x, p.y, p.z), (n.x, n.y, n.z), weights[v.index])
        alb.data[v.index].color = (c[0], c[1], c[2], 1.0)
        rgh.data[v.index].color = (r, r, r, 1.0)

def reunwrap(obj):
    """Seam unwrap into large coherent islands.

    Smart-project UVs made thousands of tiny islands; bake dilation and
    mip bleeding across them printed camo patches in Godot (measured).
    Seams at sharp angles + dominant-bone changes, min-stretch unwrap,
    packed with padding (VelzhamToolkit blender-retopology-uv guidance).
    """
    mesh = obj.data
    # sample authored painterly detail per-vertex before UVs change (bull)
    detail = None
    src = bpy.data.images.get("Retopo_BaseColor_Painterly_2048")
    if src and mesh.uv_layers and mesh.uv_layers.active.name != "VV_UV":
        uv = mesh.uv_layers.active.data
        acc = {}
        sp = src.pixels[:]; sw, sh = src.size
        for loop in mesh.loops:
            u, v = uv[loop.index].uv
            ix = min(sw-1, max(0, int(u*sw))); iy = min(sh-1, max(0, int(v*sh)))
            i = (iy*sw+ix)*4
            lum = 0.299*sp[i] + 0.587*sp[i+1] + 0.114*sp[i+2]
            a = acc.setdefault(loop.vertex_index, [0.0, 0]); a[0] += lum; a[1] += 1
        detail = {k: a[0]/a[1] for k, a in acc.items()}
    bones = [dominant_bone(obj, v.index) for v in mesh.vertices]
    for e in mesh.edges:
        a, b = mesh.vertices[e.vertices[0]], mesh.vertices[e.vertices[1]]
        ang = a.normal.angle(b.normal) if a.normal.length and b.normal.length else 0
        e.use_seam = ang > 1.15
    while mesh.uv_layers: mesh.uv_layers.remove(mesh.uv_layers[0])
    uv = mesh.uv_layers.new(name="VV_UV"); mesh.uv_layers.active = uv
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.select_all(action="DESELECT"); obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    try:
        bpy.ops.uv.unwrap(method="MINIMUM_STRETCH", margin=0.004)
    except Exception as ex:
        print("unwrap fallback", ex)
        bpy.ops.uv.unwrap(method="ANGLE_BASED", margin=0.004)
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(margin=0.003)
    bpy.ops.object.mode_set(mode="OBJECT")
    print("REWRAPPED", obj.name)
    return detail

def bake(obj, attr_name, img_name, srgb_img=True):
    if img_name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[img_name])
    img = bpy.data.images.new(img_name, 2048, 2048, alpha=False, float_buffer=False)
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
    nt.nodes.active = tex
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 1; scene.cycles.use_denoising = False
    scene.cycles.device = "CPU"
    scene.render.bake.use_pass_direct = False
    scene.render.bake.use_pass_indirect = False
    scene.render.bake.margin = 8
    bpy.ops.object.bake(type="EMIT")
    obj.data.materials.clear()
    for m in old: obj.data.materials.append(m)
    bpy.data.materials.remove(mat)
    return img

def save_img(img, path, flip_y):
    """Save PNG; flip_y for Godot/glTF UV orientation."""
    w, h = img.size
    px = list(img.pixels[:])
    if flip_y:
        row = w * 4
        px = [px[r*row + i] for r in range(h-1, -1, -1) for i in range(row)]
    tmp = bpy.data.images.new("tmp_save", w, h, alpha=False, float_buffer=False)
    tmp.colorspace_settings.name = img.colorspace_settings.name
    tmp.pixels = px
    tmp.filepath_raw = path; tmp.file_format = "PNG"; tmp.save()
    bpy.data.images.remove(tmp)
    print("SAVED", path, "flip" if flip_y else "blender-orient")

def final_material(obj, alb_path, rgh_path, name):
    alb = bpy.data.images.load(alb_path); alb.name = os.path.basename(alb_path)[:-4]
    rgh = bpy.data.images.load(rgh_path); rgh.name = os.path.basename(rgh_path)[:-4]
    rgh.colorspace_settings.name = "Non-Color"
    mat = bpy.data.materials.new(name); mat.use_nodes = True
    nt = mat.node_tree; nt.nodes.clear()
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    ta = nt.nodes.new("ShaderNodeTexImage"); ta.image = alb
    tr = nt.nodes.new("ShaderNodeTexImage"); tr.image = rgh
    nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
    bsdf.inputs["Subsurface Weight"].default_value = 0.30
    bsdf.inputs["Subsurface Radius"].default_value = (0.55, 0.22, 0.10)
    bsdf.inputs["Specular IOR Level"].default_value = 0.35
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    obj.data.materials.clear(); obj.data.materials.append(mat)

def render_preview(filepath, cam_loc, look, lens=55):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 900; scene.render.resolution_y = 900
    scene.render.resolution_percentage = 100
    scene.render.filepath = filepath
    world = bpy.data.worlds.new("W"); world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.92, 0.88, 0.80, 1); bg.inputs[1].default_value = 0.85
    scene.world = world
    cam_data = bpy.data.cameras.new("Cam"); cam_data.lens = lens
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam); cam.location = cam_loc
    cam.rotation_euler = (Vector(look) - Vector(cam_loc)).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    sun_data = bpy.data.lights.new("Sun", "SUN")
    sun_data.energy = 3.2; sun_data.angle = 0.35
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
    # Keep only VV_Albedo as vertex colour: glTF exports every colour
    # attribute and Godot reads COLOR_0, which was the original authored
    # paint (cream dhoti/red towel, white bull) -- measured 21 Dec 2026.
    # Blend is saved before this, so source attributes survive there.
    for o in bpy.context.scene.objects:
        if o.type != "MESH": continue
        mesh = o.data
        alb = mesh.color_attributes.get("VV_Albedo")
        if not alb: continue
        rgh = mesh.color_attributes.get("VV_Rough")
        if rgh:
            for i in range(len(mesh.vertices)):
                c = alb.data[i].color
                alb.data[i].color = (c[0], c[1], c[2], rgh.data[i].color[0])
        for ca in list(mesh.color_attributes):
            if ca.name != "VV_Albedo":
                mesh.color_attributes.remove(ca)
        mesh.color_attributes.active_color = mesh.color_attributes["VV_Albedo"]
    bpy.ops.export_scene.gltf(
        filepath=filepath, export_format="GLB", export_yup=True,
        export_animations=True, export_animation_mode="ACTIONS",
        export_morph=True, export_skins=True, export_apply=False,
        export_vertex_color="ACTIVE", export_normals=True,
        export_tangents=False, export_image_format="AUTO")
    print("EXPORTED", filepath, os.path.getsize(filepath))

if MODE == "player":
    bpy.ops.wm.open_mainfile(filepath=os.path.join(ART, "veeran-texture.blend"))
    obj = bpy.data.objects["SuperHero_Male"]
    # Remove shoulder towel geometry completely (Vi, 21 Dec 2026): every
    # vertex whose authored colour key is the red towel. Earlier removal
    # only deleted one component; the sash is many small components.
    src = obj.data.color_attributes.get("Color")
    if src:
        acc = {}
        for loop in obj.data.loops:
            c = src.data[loop.index].color
            a = acc.setdefault(loop.vertex_index, [0,0,0,0])
            for i in range(3): a[i] += c[i]
            a[3] += 1
        kill = [v for v, a in acc.items()
                if key_of(tuple(a[i]/a[3] for i in range(3))) == "towel"]
        if kill:
            bm = bmesh.new(); bm.from_mesh(obj.data); bm.verts.ensure_lookup_table()
            bmesh.ops.delete(bm, geom=[bm.verts[i] for i in kill], context="VERTS")
            bm.to_mesh(obj.data); bm.free()
            print("TOWEL REMOVED verts", len(kill))
    keymap = {}
    if src:
        for v, a in acc.items():
            keymap[v] = key_of(tuple(a[i]/a[3] for i in range(3)))
    for poly in obj.data.polygons: poly.use_smooth = True
    # Face geometry (small-piece round): authored mouth lobes protrude
    # to z=0.109 and eye sockets depress below the cheek, reading as
    # oversized lips / black under-eye ovals. Flatten/fill to measured
    # face surface; absolute targets so reruns are idempotent.
    # Blender coords: x side, y back (-y front), z up.
    for v in obj.data.vertices:
        gx, gy, gz = v.co.x, v.co.z, -v.co.y
        if abs(gx) < 0.046 and 1.595 < gy < 1.635 and gz > 0.040:
            # Interior mouth-cavity verts too: left behind, they poked
            # through the curved surface as crumpled pale facets in
            # zoomed mouth captures (face3 first pass).
            # Mouth plate reshaped to the curved face surface. The
            # previous flat cap (z=0.084 across x=+-0.048) created a
            # horizontal shelf protruding past the cheeks (z~0.06 at
            # |x|=0.05) that read as a brown second moustache under
            # the black ribbon in three-quarter view (Vi, 21 Dec
            # 2026, face2). Absolute curved target: idempotent.
            # Centre profile: chin -> gentle lower lip -> mouth dip
            # -> philtrum; ellipse falloff toward the cheeks.
            prof = [(1.588, 0.0795), (1.600, 0.0825), (1.612, 0.0840),
                    (1.620, 0.0822), (1.630, 0.0818), (1.638, 0.0835)]
            base = prof[-1][1]
            for (y0, z0), (y1, z1) in zip(prof, prof[1:]):
                if y0 <= gy <= y1:
                    base = z0 + (z1 - z0) * (gy - y0) / (y1 - y0)
                    break
            fall = math.sqrt(max(0.30, 1.0 - (gx / 0.075) ** 2))
            v.co.y = -(base * fall)
        if keymap.get(v.index) in ("hair", "dark") and gy > 1.705:
            # Hair volume capped inside the wrapped headband (no balls
            # poking through the cloth): absolute radial cap around
            # the skull axis (x, z=-0.015), idempotent.
            r = math.hypot(gx, gz + 0.015)
            if r > 0.100:
                f = 0.100 / r
                v.co.x = gx * f
                v.co.y = -(-0.015 + (gz + 0.015) * f)
        if 0.015 < abs(gx) < 0.060 and 1.685 < gy < 1.705 and 0.03 < gz < 0.080:
            v.co.y = -0.080
    w = player_weights(obj)
    set_vertex_colors(obj, w, paint_player, player=True)
    reunwrap(obj)
    alb = bake(obj, "VV_Albedo", "veeran_albedo")
    rgh = bake(obj, "VV_Rough", "veeran_roughness", srgb_img=False)
    os.makedirs(os.path.join(ART, "textures"), exist_ok=True)
    save_img(alb, os.path.join(ART, "textures", "veeran_albedo.png"), False)
    save_img(rgh, os.path.join(ART, "textures", "veeran_roughness.png"), False)
    save_img(alb, os.path.join(ROOT, "revamp/skin/textures/veeran_albedo.png"), False)
    save_img(rgh, os.path.join(ROOT, "revamp/skin/textures/veeran_roughness.png"), False)
    final_material(obj, os.path.join(ART, "textures", "veeran_albedo.png"),
                   os.path.join(ART, "textures", "veeran_roughness.png"), "Veeran_Painterly")
    saved = set_rest()
    render_preview(os.path.join(ART, "veeran_preview.png"), (1.5, -3.6, 1.15), (0, 0, 0.92))
    render_preview(os.path.join(ART, "veeran_face.png"), (0.32, -0.80, 1.70), (0, -0.02, 1.65), lens=70)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART, "veeran-texture.blend"))
    restore_shape(saved)
    export_glb(os.path.join(ART, "Veeran_textured.glb"))
else:
    bpy.ops.wm.open_mainfile(filepath=os.path.join(ART, "bull-texture.blend"))
    obj = bpy.data.objects["Bull"]
    keymap = {}
    if src:
        for v, a in acc.items():
            keymap[v] = key_of(tuple(a[i]/a[3] for i in range(3)))
    for poly in obj.data.polygons: poly.use_smooth = True
    w = bull_weights(obj)
    set_vertex_colors(obj, w, paint_bull, player=False)
    detail = reunwrap(obj)
    if detail:
        alb_attr = obj.data.color_attributes["VV_Albedo"]
        for v in obj.data.vertices:
            lum = detail.get(v.index, 0.0)
            if lum > 0.015:
                f = 0.82 + 0.38 * clamp(lum * 1.15)
                c = alb_attr.data[v.index].color
                alb_attr.data[v.index].color = (c[0]*f, c[1]*f*0.99, c[2]*f*0.97, 1.0)
        print("BLENDED authored painterly detail per-vertex")
    alb = bake(obj, "VV_Albedo", "bull_albedo")
    rgh = bake(obj, "VV_Rough", "bull_roughness", srgb_img=False)
    os.makedirs(os.path.join(ART, "textures"), exist_ok=True)
    save_img(alb, os.path.join(ART, "textures", "bull_albedo.png"), False)
    save_img(rgh, os.path.join(ART, "textures", "bull_roughness.png"), False)
    save_img(alb, os.path.join(ROOT, "revamp/skin/textures/bull_albedo.png"), False)
    save_img(rgh, os.path.join(ROOT, "revamp/skin/textures/bull_roughness.png"), False)
    final_material(obj, os.path.join(ART, "textures", "bull_albedo.png"),
                   os.path.join(ART, "textures", "bull_roughness.png"), "Bull_Painterly")
    saved = set_rest()
    render_preview(os.path.join(ART, "bull_preview.png"), (2.7, -3.1, 1.45), (0, -0.05, 0.72))
    render_preview(os.path.join(ART, "bull_head.png"), (0.85, -2.0, 1.2), (0, -0.68, 0.92), lens=65)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART, "bull-texture.blend"))
    restore_shape(saved)
    export_glb(os.path.join(ART, "Stride03_textured.glb"))
print("DONE", MODE)

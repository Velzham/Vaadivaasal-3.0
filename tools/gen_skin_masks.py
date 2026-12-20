#!/usr/bin/env python3
"""Generate bull zone-mask textures for the stylised reskin (round 2).

Why: Stride03.glb body is a single surface with a proper non-overlapping
UV atlas (measured: UV triangle area sum 0.412 of the atlas, 37,447 verts /
61,924 tris, smooth normals, 0 hard-edge positions). Round 1 painted flat
per-vertex colours + per-cell hash speckle, which read as blocky clay and
threw away all surface detail. Instead we bake *zone weights* (not colours)
into two RGBA masks; revamp/skin/stylised_skin.gdshader mixes Sunrise
Crimson palette-token colours by these weights, so the palette stays a
one-file change (docs/ART_BIBLE.md) while zone boundaries (cape, muzzle,
horn paint bands, dust socks) become smooth at texel resolution (~3 mm).

Mask A: R=hide_dark  G=hide_light  B=horn bone  A=gold (horn tip)
Mask B: R=signal red (horn band)  G=dust  B=detail/AO multiplier
        (0.5 = neutral)  A=roughness
Base colour (weight 1 - zones) is the flank hide token.

Player (Veeran.glb) cannot use this: measured UV triangle area sum is
10.2x the atlas (massive overlap/tiling, 1,440 zero-area UV tris), so the
player gets midpoint subdivision + analytic vertex paint instead
(revamp/skin/character_skin.gd).

Usage: python3 tools/gen_skin_masks.py [repo_root]
Writes revamp/skin/bull_mask_a.png and bull_mask_b.png (1024x1024).
Requires numpy + Pillow (offline tool only; not shipped in the game).
"""
import collections
import json
import math
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

SIZE = 1024


def load_glb(path):
    data = Path(path).read_bytes()
    assert data[:4] == b"glTF", path
    ln = struct.unpack("<I", data[12:16])[0]
    gltf = json.loads(data[20:20 + ln])
    off = 20 + ln
    bln = struct.unpack("<I", data[off:off + 4])[0]
    return gltf, data[off + 8:off + 8 + bln]


def accessor(gltf, buf, idx):
    a = gltf["accessors"][idx]
    bv = gltf["bufferViews"][a["bufferView"]]
    comp = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    dt = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "<u1", 5122: "<i2"}[a["componentType"]]
    arr = np.frombuffer(buf, dtype=np.dtype(dt), count=a["count"] * comp,
                        offset=bv.get("byteOffset", 0) + a.get("byteOffset", 0))
    # bufferViews here are tightly packed for the attributes we read.
    return arr.reshape(a["count"], comp).astype(np.float64) if comp > 1 else arr.astype(np.int64)


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def hash3(ix, iy, iz):
    h = np.sin(ix * 127.1 + iy * 311.7 + iz * 74.7) * 43758.5453
    return h - np.floor(h)


def value_noise(p):
    """Smooth trilinear value noise, p: (N,3) -> (N,) in 0..1. No cells,
    no speckle: this replaces round 1's floored-hash mottling."""
    i = np.floor(p)
    f = p - i
    u = f * f * (3.0 - 2.0 * f)
    out = np.zeros(len(p))
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = ((u[:, 0] if dx else 1 - u[:, 0]) *
                     (u[:, 1] if dy else 1 - u[:, 1]) *
                     (u[:, 2] if dz else 1 - u[:, 2]))
                out += w * hash3(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz)
    return out


def zone_weights(pos, nor, bone_name, cavity):
    """Per-vertex soft zone weights. Returns (maskA (N,4), maskB (N,4))."""
    x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]
    n = len(pos)
    dark = np.zeros(n); light = np.zeros(n); horn = np.zeros(n)
    gold = np.zeros(n); red = np.zeros(n); dust = np.zeros(n)
    rough = np.full(n, 0.68)

    def bone_is(prefix):
        return np.array([b.startswith(prefix) for b in bone_name])

    def bone_eq(name):
        return np.array([b == name for b in bone_name])

    # Body: dark cape over hump/shoulders fading into flank, pale belly,
    # darker leg points, dusty socks. All gradients, no hard steps.
    cape = smoothstep(0.70, 1.25, y) * smoothstep(-0.55, 0.65, z)
    dark = np.maximum(dark, cape * 0.88)
    rough -= cape * 0.06  # soft sheen on the dark cape
    belly = smoothstep(0.64, 0.30, y) * smoothstep(0.24, 0.10, np.abs(x)) \
        * smoothstep(-0.85, -0.55, z) * smoothstep(0.68, 0.38, z)
    light = np.maximum(light, belly * 0.42)
    light = np.maximum(light, smoothstep(0.78, 0.42, y) * 0.08)  # flank falloff
    leg = bone_is("fF_") | bone_is("fN_") | bone_is("hF_") | bone_is("hN_")
    dark = np.maximum(dark, leg * smoothstep(0.45, 0.08, y) * 0.70)
    dust = np.maximum(dust, smoothstep(0.16, 0.02, y) * 0.20)
    # Dust patches low on the flank (large, soft).
    patch = smoothstep(0.58, 0.85, value_noise(pos * 3.2 + 7.0))
    dust = np.maximum(dust, patch * smoothstep(0.72, 0.30, y) * 0.30)
    rough += dust * 0.28

    # Dewlap / brisket slightly darker.
    dew = bone_is("dew") | bone_eq("brisket")
    dark = np.maximum(dark, dew * 0.35)

    # Head: dark, warm pale muzzle, subtle forehead patch, dark eye rings.
    head = bone_eq("head")
    dark = np.maximum(dark, head * 0.86)
    muzzle = head * smoothstep(0.72, 0.93, z)
    light = np.maximum(light, muzzle * 0.38)
    dark = dark * (1.0 - muzzle * 0.55)
    rough = np.where(muzzle > 0.3, 0.44, rough)  # moist muzzle sheen
    forehead = head * smoothstep(0.98, 1.10, y) * smoothstep(0.44, 0.60, z) \
        * smoothstep(0.80, 0.64, z)
    light = np.maximum(light, forehead * 0.06)
    for ex in (0.10, -0.10):  # eye centres from Eye_L/R bounds
        d = np.sqrt((x - ex) ** 2 + (y - 0.995) ** 2 + (z - 0.77) ** 2)
        dark = np.maximum(dark, smoothstep(0.13, 0.05, d) * 0.85)

    # Ears: lighter inner, dark rim via cavity detail below.
    ear = bone_is("ear")
    light = np.maximum(light, ear * 0.30)
    dark = np.maximum(dark, ear * 0.18)

    # Horns: bone gradient, signal-red band, gold tip (art bible painted
    # horn accents), all soft-edged. Horn-bone weights also cover the
    # skull cap, hence the height ramp into bone colour.
    hb = bone_is("horn")
    t = smoothstep(1.06, 1.19, y)
    horn = np.maximum(horn, hb * t)
    dark = np.maximum(dark, hb * (1.0 - t) * 0.85)
    red = np.maximum(red, hb * smoothstep(1.208, 1.232, y)
                     * smoothstep(1.282, 1.258, y))
    gold = np.maximum(gold, hb * smoothstep(1.272, 1.305, y))
    horn = horn * (1.0 - np.maximum(red, gold))
    rough = np.where(hb & (t > 0.5), 0.34, rough)

    # Hooves + tail tuft.
    hoof = np.array([b.endswith("_hoof") for b in bone_name])
    dark = np.maximum(dark, hoof * 0.88)
    dust = dust * (1.0 - hoof * 0.6)
    rough = np.where(hoof, 0.40, rough)
    tuft = bone_is("tail") & (y < 0.50)
    dark = np.maximum(dark, tuft * smoothstep(0.50, 0.34, y) * 0.82)
    rough = np.where(tuft, 0.80, rough)

    # Detail/AO multiplier: large soft mottling + crease cavity + form
    # gradient (paler topline, shaded underside). Deliberately subtle:
    # smooth matte animated-film hide, no pores/grit.
    detail = 0.5
    detail += (value_noise(pos * 3.5) - 0.5) * 0.17
    detail += (value_noise(pos * 10.0 + 3.0) - 0.5) * 0.07
    detail -= np.clip(-cavity / 0.004, 0.0, 1.0) * 0.20  # concave creases
    detail += np.clip(cavity / 0.004, 0.0, 1.0) * 0.05   # convex ridges
    detail += smoothstep(0.25, 0.95, nor[:, 1]) * 0.055
    detail -= smoothstep(0.15, -0.65, nor[:, 1]) * 0.10

    mask_a = np.stack([dark, light, horn, gold], axis=1)
    mask_b = np.stack([red, dust, np.clip(detail, 0.05, 0.95),
                       np.clip(rough, 0.08, 1.0)], axis=1)
    return np.clip(mask_a, 0, 1), np.clip(mask_b, 0, 1)


def rasterize(uv, idx, values):
    """Barycentric-rasterize per-vertex values (N,C) into a SIZE^2 image.
    Returns (image (SIZE,SIZE,C) float, coverage bool)."""
    img = np.zeros((SIZE, SIZE, values.shape[1]), dtype=np.float64)
    cov = np.zeros((SIZE, SIZE), dtype=bool)
    px = uv * (SIZE - 1)
    for t in range(0, len(idx) - 2, 3):
        ia, ib, ic = idx[t], idx[t + 1], idx[t + 2]
        a, b, c = px[ia], px[ib], px[ic]
        minx = max(int(math.floor(min(a[0], b[0], c[0]))), 0)
        maxx = min(int(math.ceil(max(a[0], b[0], c[0]))), SIZE - 1)
        miny = max(int(math.floor(min(a[1], b[1], c[1]))), 0)
        maxy = min(int(math.ceil(max(a[1], b[1], c[1]))), SIZE - 1)
        if maxx < minx or maxy < miny:
            continue
        xs, ys = np.meshgrid(np.arange(minx, maxx + 1), np.arange(miny, maxy + 1))
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-9:
            continue
        wa = ((b[1] - c[1]) * (xs - c[0]) + (c[0] - b[0]) * (ys - c[1])) / den
        wb = ((c[1] - a[1]) * (xs - c[0]) + (a[0] - c[0]) * (ys - c[1])) / den
        wc = 1.0 - wa - wb
        inside = (wa >= -0.02) & (wb >= -0.02) & (wc >= -0.02)
        if not inside.any():
            continue
        vals = (wa[..., None] * values[ia] + wb[..., None] * values[ib]
                + wc[..., None] * values[ic])
        sub_img = img[miny:maxy + 1, minx:maxx + 1]
        sub_cov = cov[miny:maxy + 1, minx:maxx + 1]
        sub_img[inside] = vals[inside]
        sub_cov[inside] = True
    return img, cov


def dilate_and_blur(img, cov, blur_radius=1.6):
    """Fill ALL background with nearest island colour (so mip sampling at
    island edges never pulls in black), then a gentle blur to erase any
    triangle stepping. Nearest fill via scipy EDT when available."""
    try:
        from scipy import ndimage
        _, inds = ndimage.distance_transform_edt(~cov, return_indices=True)
        out = img[inds[0], inds[1]]
    except ImportError:
        filled = cov.copy()
        out = img.copy()
        for _ in range(400):
            if filled.all():
                break
            acc = np.zeros_like(out)
            cnt = np.zeros(filled.shape)
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                sh_f = np.roll(filled, (dy, dx), axis=(0, 1))
                sh_v = np.roll(out, (dy, dx), axis=(0, 1))
                acc += sh_v * sh_f[..., None]
                cnt += sh_f
            grow = (~filled) & (cnt > 0)
            out[grow] = acc[grow] / cnt[grow][:, None]
            filled |= grow
    pil = Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA")
    return pil.filter(ImageFilter.GaussianBlur(blur_radius))


def main():
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent
    gltf, buf = load_glb(root / "Stride03.glb")
    prim = gltf["meshes"][2]["primitives"][0]  # Bull body, single surface
    at = prim["attributes"]
    pos = accessor(gltf, buf, at["POSITION"])
    nor = accessor(gltf, buf, at["NORMAL"])
    uv = accessor(gltf, buf, at["TEXCOORD_0"])
    idx = accessor(gltf, buf, prim["indices"])
    # Dominant bone per vertex across JOINTS_0..2 / WEIGHTS_0..2.
    joints = np.concatenate([accessor(gltf, buf, at[f"JOINTS_{i}"]) for i in range(3)], axis=1)
    weights = np.concatenate([accessor(gltf, buf, at[f"WEIGHTS_{i}"]) for i in range(3)], axis=1)
    skin = gltf["skins"][0]
    names = [gltf["nodes"][i].get("name", "") for i in skin["joints"]]
    dom = joints[np.arange(len(pos)), np.argmax(weights, axis=1)].astype(int)
    bone_name = [names[d] for d in dom]
    print("verts", len(pos), "tris", len(idx) // 3,
          "bones", collections.Counter(bone_name).most_common(5))

    # Cavity: signed Laplacian offset dot normal (concave creases < 0,
    # convex ridges > 0), welded by position -> soft AO in detail channel.
    # (Authored normals are already smooth: 0 hard edges, so normal-based
    # cavity is identically ~0 on this mesh; measured round 2.)
    key = np.round(pos, 5)
    uniq, inv = np.unique(key, axis=0, return_inverse=True)
    tris = inv[idx].reshape(-1, 3)
    edges = np.concatenate([tris[:, [0, 1]], tris[:, [1, 2]], tris[:, [2, 0]]])
    edges = np.unique(np.sort(edges, axis=1), axis=0)
    nbr_sum = np.zeros_like(uniq)
    nbr_cnt = np.zeros(len(uniq))
    np.add.at(nbr_sum, edges[:, 0], uniq[edges[:, 1]])
    np.add.at(nbr_sum, edges[:, 1], uniq[edges[:, 0]])
    np.add.at(nbr_cnt, edges[:, 0], 1)
    np.add.at(nbr_cnt, edges[:, 1], 1)
    lap = uniq - nbr_sum / np.maximum(nbr_cnt, 1)[:, None]
    cavity = np.sum(lap[inv] * nor, axis=1)
    print("cavity m median %.5f p10 %.5f p90 %.5f"
          % (np.median(cavity), np.percentile(cavity, 10), np.percentile(cavity, 90)))

    mask_a, mask_b = zone_weights(pos, nor, bone_name, cavity)
    for name, vals in (("bull_mask_a", mask_a), ("bull_mask_b", mask_b)):
        img, cov = rasterize(uv, idx, vals)
        print(name, "coverage %.3f" % cov.mean())
        out = dilate_and_blur(img, cov)
        path = root / "revamp" / "skin" / (name + ".png")
        out.save(path, optimize=True)
        print("wrote", path, path.stat().st_size, "bytes")


if __name__ == "__main__":
    main()

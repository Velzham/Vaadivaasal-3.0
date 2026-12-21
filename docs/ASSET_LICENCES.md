# Asset licences

## Player face/head — MPFB (MakeHuman) — added 21 Dec 2026

Vi approved trying open-source character generation for the player face.
Decision: **MPFB head graft** (`art/build_mpfb_head.py`) onto the existing
muscular body, preserving the 65-bone rig and all 13 actions. Whole-body
replacement was rejected: it would need animation retargeting and new
tank/shorts modelling for no face gain. Quaternius CC0 base characters
were the fallback and were not needed.

| Part | Source | Licence | Use in repo |
|---|---|---|---|
| MPFB addon code 2.0.18 | Blender Extensions https://extensions.blender.org/add-ons/mpfb/ | GPL-3.0-or-later | Build-time only, installed in Blender on Katana. **Not vendored into this repo.** |
| MPFB bundled assets (base mesh, macro/detail targets) | https://github.com/makehumancommunity/mpfb2/blob/master/LICENSE.md | CC0 1.0 | Head geometry derived from base mesh + targets is committed in `Veeran.glb`. |
| MakeHuman system assets pack (`makehuman_system_assets_cc0.zip`) | https://files.makehumancommunity.org/asset_packs/makehuman_system_assets/makehuman_system_assets_cc0.zip | CC0 1.0 (pack name + asset-packs page: system assets shared under CC0) | Eyes (`eyes/high-poly`), eyebrows (`eyebrow001`), eyelashes (`eyelashes01`), hair (`hair/short01`) geometry merged into `Veeran.glb`. No skin textures used; face is our painterly vertex paint. |
| MPFB output | LICENSE.md section D | No limitation; MakeHuman team claims no rights over output, commercial use included | Game may ship commercially. |

Notes:
- Extra/community asset packs were **not** used. Some are CC-BY; check
  each pack's licence separately before use and record it here first.
- Download hashes (21 Dec 2026): MPFB extension zip sha256
  `c075b3e9b94b8e5556a5f03f4653602d02ea306de08126e8f55ed6dee28a2dad`
  (matches Blender Extensions API archive_hash). System assets pack
  268 MB, extracted subset at `~/VelzhamToolkit/mpfb-assets` on Katana
  (not in repo).
- Rebuild order: `Blender -b --python art/paint_painterly_textures.py -- player`
  then `Blender -b --python art/build_mpfb_head.py`.

## Player whole character — 3D Valley TRELLIS.2 free — added 21 Dec 2026

Vi authorised a free service after Meshy/Tripo rigged downloads proved
paywalled (no payment made). Source image: Vi reference turnaround
(muscular Tamil man, zebra headband, moustache, black tank/shorts,
barefoot), single front crop. Service: 3D Valley, TRELLIS.2
open-weights; licence page stated free, model yours, no claim by
service. Downloaded GLB 6.9 MB, 187,918 tris, textured PBR, unrigged
(`art/veeran-free-source.glb`). Processing (`art/build_free_veeran.py`):
decimated to ~28k tris, 1K painterly albedo, zebra headband band,
65-bone rig fitted to A-pose, 13 actions retargeted/baked from
main-branch Veeran.glb (later MPFB-era exports had static actions).
Meshy/Tripo models remain in Vi accounts, unused, unpaid.

## Standard asset pipeline (Vi-approved, 21 Dec 2026)

Vi approved the standard pipeline for all future assets: reference
image -> TRELLIS.2 mesh -> Mesh2Motion (MIT code, CC0 rigs/
animations) + Blender (GPL, build-time) rig/skin/anatomy/animate
-> Godot 4 .glb. Every asset generated this way gets its own entry
above/in this file: source image, service + model, licence terms
shown, date, download size/triangles, processing script, rig and
actions. Meshy/Tripo models in Vi's accounts remain unused/unpaid
(free-tier export paywalled, verified 21 Dec 2026).

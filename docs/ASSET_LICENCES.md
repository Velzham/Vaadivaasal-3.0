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

## Fresh Kangayam bull — copied from VaadiVaasal-2.0 — added 21 Dec 2026

Vi directed: copy the fresh bull asset and use it, do not change anything
in the actual (source) file. Source repo (read-only, untouched):
`/Volumes/ViKiSSD/VELAPPS/VaadiVaasal-2.0`, branch `m1c-blockout`,
commits de50b1c, b39d6d9, 4497e17. Byte-identical copies (sha256 verified
source = copy, source git status unchanged before/after):

| Copy in this repo | Source | sha256 |
|---|---|---|
| `bull/kangayam_bull_fresh.glb` (17 MB) | `runtime/bull/kangayam_bull.glb` | 9feded243a568d0f5e126ea35cfb737d06a5859248dc04d5a044bf75cf3a88fc |
| `bull/kangayam_eye_fresh.png` | `assets/source/texture/Kangayam_Eye.png` (untracked in source) | a6091b66452303ea56d5fc626b6c433514365d2d934c7e588932e092a4e1b23b |
| `art/clips_m1c_meta.json` | `assets/source/reports/clips_m1c_meta.json` | 55cf44e65d2521afc766dee18f6c9d26e62db39669f2cd4b091c178ad3687c5c |

Asset: same 62-bone Kangayam rig and 63,452-tri mesh as Stride03.glb,
2 embedded images, 8 materials, 26 actions including 7 new defensive
blockout clips: buck, hind_kick_left, hind_kick_right, rear,
horn_hook_left, horn_hook_right, stomp. Internal project asset (Vi
studio work in 2.0, DeepSeek/OpenCode session per screenshot); no
external licence claimed or needed. Integration: arena CLIP_FILES loads
it last (existing gait/display clips win name clashes, Stride03 remains
hero mesh with charge/run/master clips the fresh file lacks); stomp/rear
added to display picks, horn_hook_left/right used in carry hook event.
hind_kick_left/right are in the library but brain kick timing stays on
tuned kick_hind until hoof timing is verified.

## Vi-uploaded player candidate (21 Dec 2026)

Source: GLB uploaded by Vi in chat (`tmpru1ud0ip.glb`, 2.3 MB, trimesh
generator, 1 mesh/40,148 tris, textured, no rig/anims) — slim player in
yellow jersey 07 + shorts, barefoot, moustache. Licence/source: Vi
upload, provenance as provided by Vi; no external licence claimed.
Copied to `art/veeran-upload-source.glb`; fine-tuned candidate
`art/Veeran_upload.glb` built by `art/build_upload_veeran.py`
(1.78 m, T-pose rest, 65-bone rig, 13 actions delta-retargeted,
1K painterly albedo `art/veeran_upload_albedo.png`). NOT wired into
arena: outfit diverges from art-bible reference (black tank/zebra
headband) and armpit webbing remains in deformation; current Veeran
kept as fallback pending Vi verdict.

## New player Veeran v2 — TRELLIS on Hugging Face — added 22 Dec 2026

Status: CANDIDATE. Not in the game. Vi has not approved the mesh.

- Source images: four Veeran views supplied by Vi. Only the cut-outs in
  `art/veeran_v2/refs/` were uploaded, with Vi's approval.
- Service: Hugging Face Space `trellis-community/TRELLIS` (Space licence MIT),
  anonymous, no payment, no account. 22 Dec 2026.
- `microsoft/TRELLIS.2` received the front view only. It refused the job
  (GPU time above the free limit). It made no mesh.
- Results, seed 7: `gen1_front_back.glb` (front and back views, 11,507 tris) and
  `gen2_front.glb` (front view, 11,526 tris). A third job was refused: daily limit.
  That job also uploaded the side view. The three-quarter view was not uploaded.

Licences read from the source repositories on 22 Dec 2026:

| Tool | Use | Licence |
|---|---|---|
| TRELLIS code and `TRELLIS-image-large` model | generation | MIT |
| FlexiCubes (modified) | mesh extraction | Apache 2.0 |
| DINOv2 | image features | Apache 2.0 |
| spconv | sparse network | Apache 2.0 |
| rembg | background removal (images already had alpha) | MIT |
| nvdiffrast | rendering, texture bake | NVIDIA Source Code License: **non-commercial use only** |
| diff-gaussian-rasterization (Inria / MPII) | texture bake, preview | Gaussian-Splatting License: **non-commercial use only** |
| diffoctreerast | octree renderer, part of TRELLIS | derived from the Inria code: **non-commercial use only** |

OPEN RISK: the last three licences limit how the software is used. They do not
state clearly what applies to a mesh or texture made with it. This is not legal
advice. Get a decision before a commercial release. The texture has the largest
exposure, because the Gaussian renderer and nvdiffrast bake it.

DECISION (Vi, 22 Dec 2026): the game will earn money. The two TRELLIS meshes and
their textures are REJECTED for the game. No more TRELLIS generations.

## New player Veeran v3 — MPFB body — added 22 Dec 2026

Status: CANDIDATE. Not in the game. Vi has not approved the mesh.

| Part | Source | Licence |
|---|---|---|
| Head, body, hands, feet (one mesh) and its UV map | MPFB 2.0.18 base mesh | CC0 1.0 |
| Shape changes | MPFB core targets | CC0 1.0 |
| Pose of arms and legs (build only) | MPFB core rig `game_engine` | CC0 1.0 |
| Eyes, brows, hair, headband | made for this project, `art/veeran_v3/build.py` | own work |
| All textures | made for this project, `art/veeran_v3/paint.py` | own work |
| Vest, shorts, bracelet, scarf tails | made for this project, `art/veeran_v3/step2/cloth.py` and `join.py` | own work |
| Animation clips | the 13 clips of the current player file, `rigs/player_rig.glb`; arm roll corrected | same source as the current player |

- Licence source: https://github.com/makehumancommunity/mpfb2, `LICENSE.md`, read 22 Dec 2026.
  It makes no claim on output and permits commercial use.
- The MPFB program code is GPLv3. It is a build tool only. It is not in the game.
- No MPFB skins, clothes, hair or community assets are used. No TRELLIS mesh or texture is used.
- The reference images of Vi gave measurements only. No image pixels are in the textures.

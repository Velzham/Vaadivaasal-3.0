# Rig Audit — Bull + Player (21 Dec 2026)

Scope: verify the existing rigs before the stylised reskin
(`revamp/skin/character_skin.gd`), fix only safe issues, document the rest.
Method: GLB JSON/accessor inspection + in-engine probes (Godot 4.8,
gl_compatibility) + `tests/character_skin.gd`.

## Bull — `Stride03.glb` (the loaded bull; `Kangayam.glb` is not referenced)

- **Skeleton: 62 bones**, names verified in-engine:
  `ctl_* / Cannon.* / IK.*` (12 control bones), `root, com, pelvis, groin`,
  hind legs `hF_/hN_ fem/tib/mt/pas/hoof`, `spine1, spine1b, spine2,
  spine2b, chest, chestb, brisket`, front legs `fF_/fN_ scap/hum/rad/can/
  pas/hoof`, `neck1, dew1-3, neck2, head, ear_L, ear_R, horn_L, horn_R,
  hump, tail1-6`. The 62-bone Kangayam rig is intact; nothing renamed.
- **Meshes:** body `Bull` 37,447 verts, **single surface**, photoreal
  `Retopo_Mat` texture (COLOR_0 is plain white; the real coat paint lives in
  COLOR_1/COLOR_2, which Godot does not import). Eyes `Eye_L`/`Eye_R` are
  separate skinned meshes, 7 named surfaces each (Sable, Amber, Limbus,
  Lash, Lid, Brow, Fold).
- **Weights:** 8 influences/vertex on the body, weight sums 0.755–1.0, no
  zero-weight vertices, max joint index 61 (in range). Sums below 1.0 on
  some verts are a (pre-existing) authoring quirk; Godot normalises, and
  the Bull Engine is tuned around current behaviour — left alone.
- **Blend shapes: 36** (Flank expansion, Triceps bearing, C/R Load …),
  driven by `arena.gd morph_tracks`. The reskin repaint round-trips them
  (`surface_get_blend_shape_arrays` → `add_surface_from_arrays`, names and
  order preserved); regression-tested in `tests/character_skin.gd`.
- **IK/grip references intact:** `hump` (arena grip target, parent
  `spine2b`), `horn_L/R`, `ear_L/R` all present; `arm_ik.gd` and Bull
  Engine bone lookups unchanged. Reskin touches materials + one garland
  BoneAttachment on `neck2` only.
- **Shader note (measured):** spatial-shader `VERTEX` is post-skinning
  model space, so position-based paint zones in a shader would swim during
  animation. Hence rest-pose vertex-colour repaint in `CharacterSkin`.

## Player — `Veeran.glb`

- **Skeleton: 65 bones** (`root, pelvis, spine_01-03, clavicle/upperarm/
  lowerarm/hand + 20 finger bones per side, neck_01, Head, thigh/calf/
  foot/ball per side`). Arm IK (`arm_ik.gd`) references
  `upperarm/lowerarm/hand_l/r`, `middle_01_*`, `thumb_01_*`, `spine_03`,
  `pelvis`, `thigh/calf/foot_*` — all present.
- **Mesh:** `SuperHero_Male` 13,365 verts, **single surface**, vertex
  painted with 8 flat colours (skin, hair, cream vest+dhoti, red towel,
  orange/tan dhoti trim, dark face paint, belt). Weights sum to exactly
  1.0, no zero-weight verts. No blend shapes.
- **Proportions:** already a muscular adult (1.85 m, broad shoulders,
  sleeveless vest, barefoot, curly hair, painted moustache) — close to
  Vi's 21 Dec 2026 reference (`docs/northstar/player-reference.jpg`).
  Ears are normal human ears; no forehead marking in the paint.
- Muscle emphasis via bone pose scale was tried and **rejected**: scaled
  bone bases make arm IK cast non-normalised Bases to quaternions (error
  spam in grip/moves tests). The mesh is already muscular; proportions are
  left as authored.

## Known asset gaps (need new/edited mesh, not fixable by materials)

1. **Player shorts:** the lower garment geometry is a pleated dhoti/skirt,
   not shorts. Painted black + dust it reads as dark shorts at gameplay
   distance, but close-up the pleats show. A shorts mesh (or dhoti
   retopology) is the proper fix.
2. **Shoulder towel:** red towel geometry over the left shoulder has no
   counterpart in the reference. Painted cloth-black so it reads as part
   of the tank; removing it needs a mesh edit.
3. **Face detail:** eyes/brows/moustache are flat paint. Procedural eye
   spheres + moustache mesh on the `Head` bone improve read; blink/look-at
   (art bible) still needs eyelid geometry or a shader blink.
4. **Bull coat zones** are procedural (cape/muzzle/belly/horn paint from
   rest geometry + dominant bone) because the body is one surface. Seeded
   per-bull coat variation (bible) can now be done by varying token blends
   in `CharacterSkin.apply_bull` — not yet wired to the bull seed.
5. **`Kangayam.glb`** (16 MB, 68-bone variant, no eye meshes) remains
   unreferenced by code; `Stride03.glb` is the production bull. Decide its
   fate separately — do not swap without retarget checks (68 vs 62 bones).

## What the reskin changed (21 Dec 2026)

- `revamp/skin/character_skin.gd` — `CharacterSkin.apply_bull/apply_player`,
  called from arena (`skin_fix`), `ui/bull_preview_3d.gd`, bull lab.
  Idempotent per instance; rig/Bull Engine/blend shapes untouched.
- Vertex-colour repaint (zones above), vertex alpha = roughness;
  `revamp/skin/stylised_skin.gdshader` = matte wrap lighting + warm fresnel
  rim (subsurface approximation; gl_compatibility has no true SSS).
- Bull: dark hide + darker cape/head, pale muzzle/belly, bone horns with
  gold tip + signal-red band, dark hooves/tail tuft, glossy gold-iris eyes,
  procedural marigold garland + gold bells on `neck2`.
- Player (reference look): warm brown skin, black tank + black shorts
  (dust-speckled), zebra bandana with knot/tails on `Head`, mesh
  moustache, expressive eyes, thin necklace + gold pendant, wrist band.
- Character colours are palette tokens in
  `revamp/theme/palette_tokens.gd` (`bull_hide*`, `bull_horn`,
  `player_skin/cloth/hair`, `dust`, `marigold`) — no hardcoded palette.
- Legacy `skin.gdshader` is no longer referenced by arena/bull lab.

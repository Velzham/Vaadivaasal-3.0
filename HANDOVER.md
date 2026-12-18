# Vaadivaasal · 18 Dec · Claude / agy
Continue the working Godot 4.8 Compatibility prototype here. Godot is proposed for production. Leave Phaser 668c536 and the reference projects untouched. No new rigs, engine changes, labs or installs. Preserve camera, lighting and gameplay.

Run `godot --path /Volumes/ViKiSSD/VELAPPS/VaadiVaasal-Godot4`. Space starts. After lock, move 35–88 world units off the stripe (~0.26 s with W/S), hold Space beside the hump for 0.65 s. Shift dodge, P pause, R retry, Esc quit. Three holds win in five passes. arena.gd owns the scene, two AnimationTrees, UI and 120 Hz simulation.

## Identity
Read-only master /Volumes/Velzham/VELAPPS/VaadiVaasal/production/kangayam-stride-03/Kangayam.blend. Blender verified 62 bones, 30,964 body vertices, separate Eye.L/R. SHA-256 8f98539339fa0fcd9888b9c54bfb1a8dcedc87468f2588f4ad68d2936859e76d matches review/manifest.json and source.sha256. Reference Git f9a678b src/debug/bullLab/main.ts lines 32,379–386 binds stride=03. See HANDOVER.md line 72, docs/BULL_PROVENANCE_AUDIT.md and commits e10458e, a31ce85.

Use Stride03.glb ONLY. Master idle 61–138, pose2-ready_stance (36), step8-charge (15), step8-run (18), all 30 fps from /Volumes/ViKiSSD/REF/VAADIVAASAL/stride03-five-dir-20261218. Verified game/lib/*/clip.json digests. Old Kangayam.glb, idle/, run/ and manifest.sha256 are inactive legacy files. Never mix the 68-bone TRELLIS clips from bull-anim-lib-20261218/blends/charge.blend. OI-21 provenance remains open for release.

## Continue
Durable sources, checksums, rollback and captures in /Volumes/ViKiSSD/REF/VAADIVAASAL/Godot-Stride03-20261218. side.png shows old left, Codex right. s2.png shows grip. Use a fresh external staging path in the saved Blender scripts and Godot checks, replacing /tmp/vvstrideg before rerunning. bull.py runs with Blender --factory-startup -b MASTER -P script. h3.py builds Veeran from Base.glb and UAL.glb with Blender --factory-startup -b -P script. Never save over master. Follow ~/VelzhamToolkit/AGENTS.md. No production import/release before owner review.

Veeran uses Quaternius CC0 Superhero Male (github.com/programasweights/avatar public/assets/character.glb, License.txt) and UAL1_Standard.glb (github.com/WaviestSun/atelier-packs releases/characters-1), existing 65-bone rig. Joined vertex-painted garments, hair and moustache. MPFB evaluated as CC0 fallback only. Push upper body over Jog legs approximates hold. Check far-side hand clearance and vest/veshti clipping in motion.

First outstanding fidelity check: bull.py exports skeletal animation with export_morph=False. Preserve this performant baseline. Test the original paired idle respiration and step8 load shape tracks on an isolated export if feasible. Do not remodel or alter the rig. Confirm eye tracking, skin and hoof contact vs archived frames, compare FPS before adopting. Review with owner.

PASS staged graphical M3 8 GB run via play.gd, 3 holds, 121.2 FPS average after warm-up, 57 MiB Godot static allocation (not RSS). rails.gd scored at 0.65 s both rails and idle lost 0/5. Physical-device checks and release clearance pending.

## Checkpoint C1 · 18 Dec (Claude)
Completed: skin.gdshader remaps only Veeran skin vertex colour (red → natural brown, soft rim). Per-pair xfade table with ease curve in arena.gd (FADE). Forward lean per action. GPU dust: bull trail, dodge puff, grip burst, release puff. Impact and grip-strain shake via camera h/v offset. Bull and gameplay unchanged.
Verified: PASS play.gd run, 3 holds win, 81 FPS avg (baseline 84), 58 MiB static. PASS close-up and grip captures in REF/.../checkpoint-c1 (arena.before.gd = rollback). NOT RUN: M3 hardware, owner visual review.
Defects: CPUParticles3D rendered a black ball at the emitter. Use GPUParticles3D only. Dome-hands over hump still approximate. This folder is not a git repo, so no commit exists.
Next: owner reviews skin tone (skin_tone in skin.gdshader). Then hold-pose hand contact and bull respiration tracks.

## C2 · Stride 03 corrective shape keys
Git repo started (tag godot-c1 = baseline). Stride03.glb re-exported by bull_c2.py (ext.py samples weights; both in REF/.../Godot-Stride03-20261218) with 36 morph targets (no normals): Flank expansion, Triceps bearing N/F (idle), C Load 01–15 (charge), R Load 01–18 (run). morph.json holds 30 fps weights. arena.gd morph_tracks() injects them as blend-shape tracks. Master never saved.
Verified: PASS 3-hold run, 80 FPS avg (C1 81), morph values seen live in idle and charge. Run-clip loads not observed live. glb 15→30 MB. Owner visual review pending.
Pending (priority order): speed-driven locomotion blend and foot planting; hand-to-hump grip contact (IK); bull behaviours; secondary motion. Reference clips exist only for idle, ready_stance, charge and run, so pawing, head toss, buck and jump need new source motion.

## C3 · Speed-driven locomotion
Veeran.glb rebuilt by h3_c3.py (adds Walk_Loop; same rig). arena.gd: "loco" state = BlendSpace1D Idle 0 / Walk 1.6 / Jog 4.2 m/s plus TimeScale. vis_v follows the player with 22 m/s² acceleration and 34 m/s² braking. Pace = speed ÷ native clip speed (Jog 5.25, Walk about 1.1 m/s, estimated from clips). Dodge Sprint ×1.6. Hold legs ×0.55 to match the 2.9 m/s carry. Gameplay and positions unchanged.
Verified: PASS 3-hold run, 79 FPS avg. Foot slip (slip.gd, stance foot world speed at 4.2 m/s): about 0.4–1.0 m/s, was about 1.9. Small sample, noisy. PASS 8-frame run strip (checkpoint-c1/run-strip-c3.png) shows no clipping. NOT RUN: slow-motion review against reference footage, owner review, M3 hardware.
Known limits: Walk/Jog blend is not phase-matched (only used during ramps). Native speeds are estimates. Turn speed is still the old 0.21 lerp.
Pending: hand-to-hump IK, bull behaviour clips (only idle, ready_stance, charge, run exist), ear/tail/dewlap/towel secondary motion.

## C4 · Hand-to-hump IK
Godot 4.8 has TwoBoneIK3D, SpringBoneSimulator3D and others. TwoBoneIK3D did not move the Veeran arms in tests (no warning, no effect; cause not found). arm_ik.gd is a small SkeletonModifier3D with an analytic two-bone solver instead. Targets ride the Bull "hump" bone: one hand on the near flank, one on the crest, pairing chosen at catch. Influence ramps in over 0.16 s, out over 0.14 s. A small strain tremor grows with hold time.
Verified: PASS 3-hold run, 75 FPS avg. Hold and release sequences in REF/.../checkpoint-c1 (grip-ik-hold.png, grip-ik-release.png): arms reach the hump, no lingering reach on release. NOT RUN: slow-motion review, side-on view (game camera is top-down), owner review.
Limits: hand and finger orientation not solved. Pole hint is fixed. No body balance response yet beyond the lean.
SpringBoneSimulator3D exists in 4.8: use it for bull ears (ear_L/R), dewlap (dew1–3) and tail (tail1–6). Veeran has no towel bone, so a towel needs a rig change or a skinned-cloth sim.
Pending: phase-matched walk/jog and measured stride calibration, bull behaviour clips (no source motion yet), secondary motion, run-clip shape-key check.

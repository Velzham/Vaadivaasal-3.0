## Living bull engine · feature/bull-engine-living · 20 December 2026

Goal: the most believable bull within the hardware budget. Improve the engine; do not rebuild it. Phases A (performance) and B (readable behaviour) only. Phases C (hump weight shift) and D (advanced AI) are not started. Preserve the uncommitted `data/bull_m1.tres`.

### Commits
- `9dcb438` rig sinking fix and `tests/bull_ground.gd`.
- `669fac2` rig owns the grounded bull; move data, tactics, F3 overlay, `tests/bull_moveset.gd`, `tests/bull_tactics.gd`, `tests/bull_turn_legs.gd`.
- `8d36eef` `bull_perf.gd` section timer (`VV_PROFILE=1`), `tests/perf_baseline.gd`, baselines in `tests/perf/`.
- Phase B commit: data-driven tells, delayed charge steering, `tests/bull_pacing.gd`.

### Phase A · performance (Mac M3 8 GB, 1280×720, compatibility renderer)
Run: `VV_NO_SAVE=1 VV_PROFILE=1 MODE=key PERF_OUT=/path/out.json godot --path . -s tests/perf_baseline.gd`. `VSYNC=0` uncaps the frame rate. The run plays the scripted catch round (about 15 s, foot and hump).

| Measure | 06f63c5 | 669fac2 | Phase B |
|---|---|---|---|
| FPS mean (vsync) | 59.5 | 59.4 | 59.3 |
| Frame p99 ms | 20.4 | 22.0 | 20.9 |
| Render CPU ms | 6.4 | 6.5 | 6.4 |
| Physics ms per frame | 0.79 | 0.81 | 0.89 |
| Draw calls | 72 | 75 | 74 |
| Static memory MB | 194 | 195 | 195 |
| Process RSS MB | — | 314–463 | — |

Section cost per call: arena physics 0.15 ms, brain tick 0.03 ms, rig modify 0.16 ms, decision 0.16 ms. The bull is not a bottleneck. The only measured defect is 3–4 first-use hitches of 50–70 ms per round at brake, assess and display. Cause: shader and particle compile on first draw. A warm-up pass that draws every effect once removed them in two runs of three; the third run still hitched. Reverted as unreliable. Next options: Godot ubershader / pipeline cache settings, or a hidden warm-up during the gate countdown. Update frequencies were not split: the AI costs under 0.1 ms, so the change has no measured benefit. Device numbers for Android are NOT RUN.

### Phase B · readable behaviour
- Tells: `tell` block in `data/bull_moveset.json`. Tell = windup × lerp(1, 0.7, aggression) × difficulty (easy 1.3, normal 1.0, hard 0.85), floor 0.2 s. Chained charge ×0.5, after a circle the full calm tell. Hook horns go live only after the hook tell (was 0.13 s, now 0.2 s). Hump moves still use the fixed `BullBrain.TELE` 0.5 s (Phase C).
- Perception: `BullTactics.observe` keeps player positions; the charge steers at `seen_p` (one reaction time old: 0.18–0.36 s by arivu) plus the learned dodge-side lead. The bull cannot follow an input it has not yet seen; it can still predict a habit.
- `tests/bull_pacing.gd` (PROFILE=bold|cunning|calm, SEED, DODGE_M, MIX) plays 60 s against a circling, sidestepping player with gates: tell ≥ floor, attack share ≤ 35%, gap ≥ 2 s, non-attack behaviour between attacks, a 2.5 m sidestep beats most charges.

| Profile (seeds 3, 9) | Charge tell before → after | Attacks/min | Attack share | Hits on a timed dodge before → after |
|---|---|---|---|---|
| bold | 0.28 → 0.37 s | 5–6 | 0.15–0.25 | 1 → 2 |
| cunning | 0.55 → 0.55 s | 4–5 | 0.09–0.14 | 3 → 1 |
| calm | 0.42 → 0.46 s | 4–5 | 0.16 | 0 → 1 |

Dodge timing against a bold bull (hits/charges): 1.5 m 2/7, 2.5 m 0/6, 4.2 m 4/7. Too early is tracked, too late is caught, the window works.

### Tests (Phase B tree)
PASS: arena_rig (60 fps), moves natural/toss/kick/kick_dodge/circle/intimidate, arena_escape, evolution, grip ±1 (30 fps, 468 samples), bull_ground 7/23, bull_turn_legs 7/23, bull_moveset, bull_tactics, round_catch key, bull_pacing ×6.
FAIL: `tests/bull_engine.gd` check 5. Late charges now reach the fatigue cap (7.40 m/s); the check needs < 95% of early tops (7.41). Cause: dodged charges run their full length; early charges are held by the per-charge ramp `310+26*charges`. Fatigue already lowers acceleration and top speed (12 m sprint 2.09 → 2.45 s). Options: raise `fatigue_speed` 0.38 → 0.45, or cap the per-charge ramp. Owner decision.
Note: run grip at `--fixed-fps 30`; at 60 or 120 it reports too few samples on every commit including `06f63c5`.

### Known limits
- Human play NOT RUN. Reactive leans may be recorded as habits. Difficulty is set only in data (`tactics.difficulty`), not from the menu. Intimidate and root choices are still random draws. Carry still clips.

## Playable arena checkpoint · 20 December 2026

Gameplay is frozen at `c04624a` on `feature/bull-engine-m1` (docs at `af701f5`). Keep this branch intact. No worktree has it checked out. `/Volumes/ViKiSSD/VELAPPS/VaadiVaasal-Godot4-kangayam` is on `feature/kangayam-live` at the same commit and holds the local tuning. The `-scaffolding` worktree now holds newer work on `feature/kangayam-bull-arena` (`5e9565d`); do not use it for this checkpoint. No merge or production acceptance. The dated Lab notes below predate the arena integration.

### Play and inspect

Use Godot 4.8 with ViKiSSD mounted. Run one command after changing directory.

```sh
cd /Volumes/ViKiSSD/VELAPPS/VaadiVaasal-Godot4-kangayam
git log --oneline -1   # expect af701f5
VV_NO_SAVE=1 godot --path . res://arena.tscn
VV_NO_SAVE=1 godot --path .
VV_NO_SAVE=1 godot --path . res://bull_lab/bull_lab.tscn
```

These open the arena directly, the normal menu and the isolated Bull Lab respectively. Space starts a round. Use WASD or arrows to move, Shift to sprint, E to dodge and P or Esc to pause. Approach the shoulder, hold Space to catch, then follow the lean and tap prompts. On touch use the movement and hold controls.

The verified debug APK is `/tmp/m1arena.dbDfBE/VaadiVaasal-M1.apk` (123 MB). Use that filename. The earlier `m1.apk` omitted the actions. The temporary folder holds ten PNGs including `paw.png`, `snort.png`, `rear.png` and `buck.png`, logs and `manifest.sha256`. Temporary files may expire: copy the APK to durable storage before you rely on it. APK SHA-256 is `061dfd7c28681910681aef9f3b65512a97569aa5a392ce7d75f7648e185a2b4c`.

Preserve the uncommitted `data/bull_m1.tres` overrides (`trot_period_slow = 0.81`, `duty_walk = 0.69`) in the `-kangayam` worktree and the untracked `tests/bull_personality.gd.uid` in the `-scaffolding` worktree. The APK used those overrides. A clean checkout can differ.

### Continue with Claude Code or Antigravity

Read STATUS.md and this section first. Verify the worktree, branch, HEAD and local changes. For authorised follow-up work use a separate branch and worktree per agent from the checkpoint. Keep reference projects read-only.

- Trace decisions from `bull_ai.gd` and `bull_brain.gd` through `bull_moves.gd` into `arena.gd` functions `acting_for` and `drive_bull_rig`. Keep hit windows and resistance clocks in gameplay. Use the existing Stride03 skeleton and `bull_lab/bull_rig.gd` for motion. Tune via `bull_lab/bull_params.gd` and the local resource. Lab encounter logic is isolated from arena AI.
- Free grounded walk, trot and dash use velocity-driven gaits. Display and intimidation map to paw, snort, toss, hook and rear (restless step). Rest uses sniff. Toss follows the toss state. A kick locks its side at entry. Carry uses shake and buck. Scrape, breath and landing events drive effects.
- Reset contacts on handoff. Only one pose driver should own the skeleton at a time. AnimationTree and BullEmphasis handle other clips. Preserve export inclusion of `bull_lab/review/stride.json`, `data/gait_curves/gallop_C16515.json` and `morph.json`. A folder-level .gdignore previously blocked action data.
- For future asset work read `~/VelzhamToolkit/AGENTS.md` and `README.md`, inspect `/usr/bin/python3 ~/VelzhamToolkit/scripts/velzham.py --help` and the chosen command help. Reuse native video extraction, validation and existing motion tools. Keep originals, timing, precision, dimensions and alpha. Use a fresh external output directory per run and retain source hashes, settings, manifests and previews.
- For local AI inspect `/Volumes/ViKiSSD/VelzhamAI/README.md`, its models directory and `~/VelzhamToolkit/scripts/velzham-ai status`. Check subcommand help and licence limits before use. Available workflows include Qwen via code, Draw Things SD 1.5 via image and Kokoro-82M via voice. Use deterministic tools where sufficient. Run heavy jobs sequentially on the 8 GB M3. No automatic installs, downloads or external generation.
- For motion analysis reuse `tools/motion/ref_pose.py` and `tools/motion/gait_curves.py` with `/Volumes/ViKiSSD/VelzhamAI/runtimes/motion/venv311/bin/python` and `models/motion/rtmpose-ap10k` under VelzhamAI. Inspect script help first. Retain the model version, parameters and confidence flags. Check foot contact against the catalogue by eye. See the calibration notes below.

### Evidence and acceptance

Prior PASS results only. No tests repeated for this documentation checkpoint.

- `tests/arena_rig.gd` at 60 fps passed headless and rendered for ten actions, cues, gaits and handoff. `tests/grip.gd` at 30 fps passed both sides with 468 samples each.
- `tests/moves.gd` at 120 fps passed toss, kick, kick_dodge, circle, intimidate and natural. Each requires its own MODE value. An invocation without MODE timed out.
- `bull_engine.gd`, `arena_escape.gd` and `round_catch.gd` under tests passed. The scripted win survived six resistance events. Android debug signing and verification passed. All three exported data files matched their sources. The headless exporter reported missing Blender configuration.
- **Pending owner review** of real-time walk, trot, gallop, braking and turns, all ten actions, kick timing and both rider flanks through buck, shake and recovery. Watch for sliding, pose jumps, horn or hump separation and missing cues. Prior Lab turn contact error peaked at 0.69 m. The eight Lab defects below remain open. Scripted captures alone do not establish visual acceptance.
- **NOT RUN** human play and physical Android performance, touch and motion review. Record device, frame rate, observations and owner decisions before production acceptance. No merge or release at this checkpoint.

## Bull Engine M1 · Bull Lab and RTMPose gallop · feature/bull-engine-m1 · 19 December 2026
Branch from feature/bull-engine 2863e73. Lab checkpoint 7dcf546. Arena, BullBrain and Phase A code unchanged. Not merged. WAITING FOR VISUAL APPROVAL.

**Bull Lab** `godot --path . res://bull_lab/bull_lab.tscn`. Keys on screen. Stride03 (Kangayam) rig only.
- Review only. LAB_SCENARIO=acting LAB_SECONDS=22.3 for ten clips or LAB_SCENARIO=power LAB_SECONDS=9.8 for J left kick, L right kick, V buck, Y rear. Camera 7 shows the opposite side. Data in bull_lab/review/stride.json. Blender and movies in /Volumes/ViKiSSD/Production/builds/StrideAct.x5Xzsd/power2/aligned.
- Godot movie capture reports two WAV objects on exit. Walk remains unapproved.
- bull_rig.gd: procedural SkeletonModifier3D. One phase clock, walk/trot/gallop footfall offsets that blend, hooves held at world points in stance, landing predicted at mid-stance, analytic leg IK (hind pantograph, fore carpus fold), girdle springs, gaze with refixation, ears, tail, dewlap, breathing (Flank expansion and Triceps bearing shape keys), gestures paw/toss/snort/shake/sniff/hook.
- bull_motor.gd: Phase A physics in metres. bull_mind.gd: perception and states calm, notice, orient, assess, threaten, charge, brake, retreat, recover. Temperament, fatigue and arousal in bull_params.gd (all Lab sliders; Save writes data/bull_m1.tres).
- Scripted runs: LAB_SCENARIO idle|walk|trot|gallop|charge|transitions|brake|turn|terrain|encounter|encounter_retreat|bake, LAB_SECONDS, LAB_CAM side|front|hooves|head|wide|rear|ref_high, LAB_OUT json.

**RTMPose AP-10K** (VelzhamAI runtimes/motion/venv311, model models/motion/rtmpose-ap10k). No detector installed: first box given, later boxes from the previous frame's keypoints, drift guard 30% of box width. Joints below 0.5 or 15% of body length off their 5-frame median are flagged and never filled.
- tools/motion/ref_pose.py: annotated.mp4, keypoints.json (raw, smoothed, flags), joints.csv, manifest with hashes. C16515: 60/60 frames tracked, mean score 0.977, 23 of 1020 points flagged (far hind hoof 8).
- tools/motion/gait_curves.py: stride period by harmonic fit, swing profiles, shoulder/hip/head rise and fall, neck and trunk oscillation. data/gait_curves/gallop_C16515.json. Stride 0.472 s (catalogue 0.43 to 0.50).
- Rig uses the curves at gallop (curve_weight, curve_bob_gain, curve_phase). Footfall offsets from the catalogue's hand-marked contacts, not from pose: reach extremes do not mark contact reliably on panning footage.

**Closed-loop check** (same pipeline on the Lab render). Hind hip-hock-hoof 110-149 deg (ref 110-150). Far hind 117-145 (ref 119-146). Fore 128-161 (ref 132-173). Stride 0.465 s. Shoulder bob +-0.04 body (ref +-0.037), hip +-0.03 (ref +-0.037).

**Clip.** build/review/gallop-clip: gallop_ref_C16515.res (Godot, also bull/), .glb, .blend (Blender 5.3, action gallop_ref_C16515 on Rig, 62 bones), Blender renders. Baked from the live rig: one stride, 0.483 s at 5.2 m/s, in place, loops. Not wired into the arena. Comparison: build/review/gallop-sbs/sbs_normal.mp4 and sbs_quarter.mp4 (Lab mirrored, high camera). build/ is git-ignored: keep a copy.

**Verified.** PASS: Lab scenarios run headless without script errors. Stance slide <0.002 m/s in walk, trot, gallop, brake. Encounter completes notice-orient-assess-threaten-charge-brake-recover-calm against a scripted human. NOT RUN: play by a person, arena, Android.

**Defects.**
1. Turn scenario: a planted hoof reaches 0.69 m contact error during the pivot (IK cannot reach). Must fix before the turn review.
2. Hip and shoulder rise and fall are in phase in the Lab, antiphase in the reference. Trunk pitch +-1 deg vs +-4.
3. Head bob +-0.085 body vs +-0.02: the reference holds its head steadier.
4. Gallop contact error up to 2.2 cm when measured bob meets the leg reach limit.
5. AP-10K left/right on far legs is unreliable on side views. Lead legs follow the catalogue.
6. Tail: AP-10K has only the tail root. Tail motion is not measured.
7. Walk, trot, braking and turning have no measured curves yet (B35217, C17442 are the next clips).
8. Corrective shape keys (C Load, R Load) are not driven by the procedural rig.

**Astra.** Judge sbs_quarter.mp4 and the Lab gallop at 0.25x. Tune curve_bob_gain, curve_phase, gallop_crouch, hind_fold, head_stabilise in the Lab.

## Locomotion and personalities · feature/bull-engine · 19 December 2026
Three tasks on top of the Phase A review. Not merged. Phase B not started. No rig, model or asset was replaced or downloaded. WAITING FOR VISUAL APPROVAL: nobody has judged the motion by eye in play. Evidence: build/review/bull-engine-locomotion (git-ignored, keep a copy): clips_before (12c67f1), clips_after, headless JSON for baseline 1301169, before and after, personality tables.

**1. Locomotion.** All in the existing leg modifier (bull_emphasis.gd), the gait chooser and clip pacing.
- Stance lock: a hoof whose stride cancels the body's travel is held at its world position. Body rotation is left out of the test, so hooves stay planted through a turn. A standing bull holds low hooves through a change of stance. The hoof lets go on lift, on forward swing or at the reach limit (fore 0.42 m, hind 0.32 m).
- Gait follows the commanded cruise speed. A braking bull keeps one stride and slows it. No clip plays outside the speed its stride can match. Standing clips (brake, load, scan, escape start) no longer play while the body travels above 1.1 m/s.
- Charge launch: the gallop now starts at matching pace from standstill (was clamped to 3.1 m/s stride speed).
- Step-in-place turning applies only below 0.6 m/s.

**Measure.** Stance = hoof within 2.5 cm of its ground level, vertical speed under 0.35 m/s, and not swinging forward under the body. Stance travel is slide. All other hoof travel is swing. Headless 120 Hz, seed 42, same rider, 60 s. m/s mean.
| Bull | Stance slide moving: baseline 1301169 | Review 12c67f1 | Now | Change vs baseline | Standing: baseline | Now |
|---|---|---|---|---|---|---|
| fierce | 1.02 | 1.15 | 0.49 | -52% | 0.20 | 0.11 |
| cunning | 1.62 | 1.22 | 0.41 | -75% | 0.17 | 0.10 |
| loyal | 2.25 | 1.21 | 0.40 | -82% | 0.14 | 0.27 |
| iron | 1.32 | 1.34 | 0.44 | -67% | 0.09 | 0.05 |
| balanced | 1.47 | 1.25 | 0.52 | -64% | 0.13 | 0.07 |
| calm | 1.34 | 1.19 | 0.49 | -63% | 0.15 | 0.10 |
| bold | 2.15 | 1.31 | 0.59 | -72% | 0.18 | 0.08 |
| mean | 1.60 | 1.24 | 0.48 | -70% | | |
Target 70%: met on the mean of seven, met by three bulls, NOT met by fierce, iron, balanced and calm singly. Per gait now: gallop 0.34 to 0.87 (baseline 1.45 to 2.38), trot 0.17 to 0.50, walk 0.43 to 0.79, brake 0.29 to 0.85 (baseline 1.58 to 2.84). Swing travel 2.7 to 3.6 m/s, unchanged in kind. Locked hooves move about 0.1 to 0.3 m/s. Looser height-only measure (any low hoof) fell 50 to 83%.

**2. Personalities.** One decision model. BullTuning.styles holds weights per style: utility offset per action, patience, charge gating, commitment, energy thrift, pause between charges, tolerance for a long hunt, learning rate, scouting. No scripted sequences.
tests/bull_personality.gd, 12 seeds x 2 rider habits, 60 s, mean:
| Style | First charge s | Charges | Watches | Feints | Circles | Rest s | Bout s | Learned |
|---|---|---|---|---|---|---|---|---|
| fierce before | 6.7 | 3.5 | 2.8 | 0.3 | 1.8 | 2.1 | 39 | 0.09 |
| fierce now | 5.5 | 4.2 | 0.0 | 0.0 | 1.9 | 0.0 | 39 | 0.07 |
| cunning before | 7.5 | 2.0 | 2.7 | 0.4 | 1.0 | 0.0 | 23 | 0.10 |
| cunning now | 9.9 | 2.0 | 7.0 | 2.8 | 2.0 | 0.2 | 33 | 0.12 |
| iron before | 6.6 | 3.0 | 1.7 | 0.7 | 1.0 | 0.0 | 38 | 0.10 |
| iron now | 7.3 | 4.6 | 1.9 | 0.0 | 1.8 | 3.0 | 56 | 0.10 |
| balanced (unchanged) | 6.6 | 2.0 | 2.7 | 0.0 | 1.0 | 0.0 | 23 | 0.09 |
| loyal (unchanged) | none | 0 | 0 | 0 | 0 | 0 | 3.6 | 0 |
Weakest pair of styles differed on 2 of 12 measures before, 5 now. With identical attributes (60,60,60,60) for every style: 0 before, 3 now. Fierce charges early and often, never watches, never rests. Cunning watches, scouts in a circle, feints, then picks two charges. Iron takes its time, rests, never feints and stays longest.
Fairness after the change (12 seeds, hits per dodge when the rider repeats one side / next bout / after the rider varies): keen cunning 56% / 40% / 11% (was 48 / 38 / 7 on the old weights), keen fierce 34 / 22 / 10, bold fierce 9 / 9 / 8, iron 1 / 0 / 3. Learned values stay inside 0.25.

**3. Verification.** PASS: 12 engine checks, grip both flanks, catch key and touch, six moves modes, evolution, arena_escape, scaffolding, cam, personality. Peak drive 6.8 to 8.2 m/s2, braking 8.5, lateral 6.3 to 7.2: unchanged. Capture freeze fix now VERIFIED: clips with 964 to 1129 undrawable frames kept changing picture (60 distinct frames of 60). NOT RUN: Android export of this state, device test, play by a person.

**Remaining defects.**
1. 70% is met on average, not for every bull (fierce 52%, calm 63%, balanced 64%, iron 67%).
2. Largest remaining slide: low hooves in a tight circle at speed, the last 0.1 s of braking under 1.1 m/s, and the escape start.
3. Shortest gait clip fell to 0.15 to 0.19 s (0.28 at the review). Cause: a stride is now dropped the moment it cannot match speed. Fewer changes per bout (2 to 6, was up to 13).
4. Hind legs follow a planted hoof by swinging from the hip. At full reach the hoof can lift about 4 cm. Not checked by eye in motion.
5. Hooves hold through paw and scrape displays until the reach limit. Check that pawing still reads.
6. Loyal still runs straight out and never uses the decision model (existing entrance rule). Its weights only act if that rule changes.
7. Cunning flutters between stalk and search every 0.5 s for about 4 s while it watches from range (alert near its threshold).
8. Balanced equals the old behaviour and is close to fierce when attributes are equal (3 measures).
9. Keen cunning bulls hit a rider who never varies 56% of the time. Fair by the variation test, harsh for a beginner.
10. Walk slide rose for iron and balanced (0.35 to 0.43, 0.25 to 0.70): short walk phases between states.
11. Earlier defects still open: grip fight cliff, bond values unused, no device test.

## Bull Engine review · feature/bull-engine · 19 December 2026
Review of Phase A at 921eb16. Corrections in 56782fc. Not merged. Phase B not started. Evidence in build/review/bull-engine-review (git-ignored, keep a copy). "Before" clips are build/review/bull-engine/after (Phase A). "After" clips are build/review/bull-engine-review/clips.

**Owner decisions applied.** Exit boundary stays data (exit_x). Acceleration-based locomotion stays. Calm bulls disengage by utility. Learning carry-over stays 50%, provisional. Hard limits are now safety stops only: the bout is forced to end at 1.75 x the bull's own time or charge limit (safety_factor). No safety stop fired in any review run.

**Corrections made.**
1. Hard time and charge limits no longer end the hunt. The utility model does.
2. One helper (move_clip) chooses walk, trot or gallop for stalk, search, circle and evade, with overlapping bands and a 0.45 s hold. Shortest gait clip went from 0.08 s to 0.28 s.
3. Review harness measures hoof slide per gait, gait dwell, braking distance and window draw state. Catch harness takes LEAN_DELAY.

**Measured, headless 120 Hz, seed 42, same dummy.** Hoof slide = horizontal speed of a hoof within 3 cm of its ground level, after IK, m/s, mean / 95th percentile.
| Bull | Baseline 1301169 moving | Now moving | Now walk | trot | gallop | brake |
|---|---|---|---|---|---|---|
| bold | 3.26 / 9.52 | 2.00 / 6.67 | 1.88 | 2.18 | 1.73 | 2.84 |
| calm | 2.20 / 8.40 | 1.64 / 4.93 | 1.50 | 1.61 | 1.43 | 2.48 |
Braking after a charge, measured against v2/(2a): 7.36 m/s stops in 3.03 m (formula 3.18), 6.39 in 2.38 (2.40), 8.95 in 4.67 (4.71). Baseline stopped from 9.37 m/s in 1.09 m. Peak drive 6.8 to 8.2 m/s2, braking 8.5, lateral 6.3 to 7.2, by profile.

**Profiles, 60 s limit.**
| Bull (udal,iyal,arivu,uravu) | First charge | Charges | Leaves at | Notable choices |
|---|---|---|---|---|
| fierce 55,90,45,20 | 7.3 s | 3 | 34 s | 3 pivots, 1 circle |
| cunning 55,45,90,40 | 7.6 s | 2 | 27 s | feint, circle |
| loyal 50,35,45,90 | none | 0 | 5 s | runs straight out (existing design) |
| iron 92,55,45,35 | 7.3 s | 4 | 46 s | 2 circles, feint |
| balanced 60,60,60,60 | 7.3 s | 2 | 28 s | observe, feint |
| calm 45,20,85,70 | 12.6 s | 2 | 30 s | 4 observes |
| bold 85,92,40,15 | 7.3 s | 4 | 42 s | 2 circles |
Finding: calm and loyal are distinct. Fierce, cunning, iron and balanced open the same way (first charge 7.3 to 7.6 s) and differ mainly in count and length.

**Grip difficulty** (tests/round_catch.gd, keyboard, default bull). Baseline and now are equal: lowest grip 0.53 at 0 s rider delay, 0.50 at 0.3 s, 0.49 at 0.5 s, 0.45 at 0.7 s, 0.42 at 0.9 s, all won with six moves. At 1.0 s delay or no lean the rider is thrown after two moves. Phase A did not change grip difficulty. The fight is a cliff: any lean inside 0.9 s wins. STYLE and UYIR did not take effect in this harness, so profiles were not compared in the grip.

**Fairness of learning** (12 seeds per bull, brain level, hits per dodge).
| Bull | Rider repeats one side | Next bout, 50% carry-over | Rider changes habit | Fresh bull, mixed dodges |
|---|---|---|---|---|
| keen 60,60,80,40 | 48% (worst bout 62%) | 38% | 7% | 0% |
| bold | 14% | 8% | 4% | 9% |
| calm | 2% | 5% | 2% | 0% |
Largest learned value 0.209 of the 0.25 bound. Varying the dodge beats the learned aim. Only alert bulls punish a repeated habit.

**Recording freeze: cause found.** Not a gameplay defect. In frozen captures DisplayServer.window_can_draw() was false for 233 and 327 of 360 frames; in good captures 0 to 14. macOS stops drawing a covered or off-Space window and Movie Maker repeats the stale frame while the simulation continues. Raising the window did not help and was removed. The harness now forces a draw on such frames in movie mode. That fix is NOT VERIFIED: the condition did not recur in the 17 captures after it. Every capture reports no_draw and forced_draws; reject a clip with no_draw above about 5% unless the picture changes.

**Android.** Debug export PASS: 68.6 MB, archive test clean, arm64-v8a, engine files present. No device on ADB: install, real touch, frame pacing NOT RUN. Simulated touch catch PASS.

**Regressions.** PASS 12 engine checks, grip both flanks, catch key and touch, six moves modes, evolution, arena_escape, scaffolding, cam.

**NOT DONE.** A person did not play the arena in this review. All arena evidence is scripted runs, measurements and stills. Motion feel and expressiveness need the owner's eyes on the five clips.

**Remaining defects.**
1. Hoof slide is still 1.4 to 2.5 m/s mean while moving, 5 to 7 m/s at the 95th percentile. Better than baseline, not production quality. Worst: braking (2.5 to 3.0) and trot in circles. Astra.
2. Gait hysteresis raised bold moving slide from 1.74 to 2.00 m/s (walk clip held while the circle accelerates). Trade against flicker. Astra to tune gait_band and gait_hold.
3. Standing hooves creep 0.5 to 0.65 m/s mean, was 0.37 to 0.39. Displays and rest shift weight more. Astra.
4. Charge plays the gallop clip from standstill at slow playback. No run-up blend.
5. Four of seven profiles open alike. Entrance style and patience give most of the contrast. Tuning task, not a rebuild.
6. Grip fight is a cliff (see above). Pre-existing. Belongs to Phase B.
7. Harness GRIP=1 path reaches only two of six moves at every skill. Harness fault, use round_catch.gd.
8. Forced-draw capture fix unverified.
9. Bond, trust and familiarity are stored and unused in the arena.
10. No device test of touch or performance.

## Bull Engine · Phase A · feature/bull-engine · 19 December 2026
Branch feature/bull-engine from 1301169 (tag checkpoint/pre-bull-engine-1301169). Commit 447aa7c plus this record. Not merged. Stop here for owner approval before Phase B (Veeran Engine).

**Completed.** One engine for all bulls in bull_brain.gd. Speed changes only in drive(). Heading changes only in face(). Stalk decisions come from decide() at 10 Hz. Movement runs at 120 Hz. Energy, stress, balance and confidence live per encounter. Learned values and history persist through BullProfile into the bull record (key "engine") at match end. BullMoves, grip fight, IK, rigs and clips are reused unchanged. New states: rest (recover) and evade.

**Models.** Units px, 50 px = 1 m. a = dv/dt capped at 7.0 m/s2 x strength, less when tired or off balance. Braking capped at 8.5 m/s2. Braking distance d = v2/(2a) limits speed before every rail and sets the gate stop mark. Turn rate = min(planted pivot rate, a_lat/v), so radius r = v2/a_lat at pace, a_lat 7.0 m/s2 x agility. Angular acceleration capped at 26 rad/s2. Momentum p = m v is exposed (momentum()). Utility U_a = sum(w_i f_i) - C_a - R_a + L_a with hysteresis, commitment time and a minimum variation. Learning is a bounded EWMA: dodge side, repeat rate, engage distance, grip side, and L_a per action and per grip-resistance move, limit 0.25, with decay. The charge line shifts at most 85 px toward the rider's habitual dodge side.

**Action map.** observe = assess state. assess = display. approach and pursue = stalk gaits. circle, feint, charge (rooting or intimidation warning kept), horn = hook, brake and pivot after a miss, evade, buck = hind kick, escape grip = carry fight, recover = rest, disengage = escape.

**Acceptance, item by item** (tests/bull_engine.gd, 12 checks PASS, output in build/review/bull-engine/acceptance.txt).
1. PASS — enters by the gate, closes to 1.5 m, charges.
2. PASS — a charge ends when the bull passes the rider. Every new charge followed a slow-down below 1.2 m/s. Recover and pivot states occur.
3. PASS — peak 8.0 m/s2 drive, 8.5 m/s2 braking, 6.3 m/s2 lateral, 3.7 rad/s planted turn, 0.071 m per tick, no reversal at speed. Baseline was 1008 m/s2 and 20.6 m/s2 lateral.
4. PASS functional — walk, trot and gallop clips switch on speed with playback scaled to speed. Foot sliding NOT MEASURED this session. Motion quality NOT REVIEWED in motion by Claude.
5. PASS — 12 m sprint 2.09 s fresh, 2.45 s tired. Charge top speed 8.1 to 6.9 m/s over a 150 s bout. Charges per 50 s 4, 4, 3. Minimum charge gap 2.2 s fresh, 7.5 s tired. Rest lasts 1.2 s fresh, 3.2 s tired.
6. PASS — six equal dodges: dodge-side estimate 0.79, repeat 0.72, aim shift 48 px, L_charge changed by 0.17. Hits 3 of 6 on the repeated side, 1 of 5 after the dummy changed habit. Beatable.
7. PASS — calm/alert (45,20,85,70): first charge 16.6 s, 2 charges, 6 observes. Aggressive/bold (85,92,40,15): first charge 7.3 s, 3 charges, more circling. Same seed and dummy.
8. PASS — profile 591 bytes, limit 5120. Reload equal. Learned values load into the next encounter.
9. PASS — same seed and script give identical end state, in one process, across processes and in the arena harness (identical CSV).
10. PASS — build/review/bull-engine/: before and after MP4 for bold_left and calm_left (640x360, 30 fps, 30 s, seed 42, same dummy script, camera, timestep), CSV, JSON, eight-frame sheets, manifest.sha256. The folder is git-ignored. Keep a copy.

Arena table, same script. Bold before: 4 charges, 2 hits, 1008 m/s2. Bold after: 3 charges, 0 hits, 8.0 m/s2. Calm before: 3 charges, escaped. Calm after: 2 charges, escaped.

Regressions PASS: grip both flanks, round_catch key and touch (won, six moves), moves toss, kick, kick_dodge, circle, intimidate, natural, evolution, arena_escape, scaffolding_checks, cam, save_persistence. NOT RUN: packed Mac export, Android, manual keyboard playthrough by a person.

**Test changes caused by the new physics.** evolution.gd iron check moved from frame 230 to 340. round_catch.gd presses on time to contact, not a fixed 179 px. moves.gd toss landing re-baselined from x 4.408 to 4.510 m. The gate stop mark is unchanged (x 340).

**Run.** `VV_NO_SAVE=1 godot --headless --path . -s tests/bull_engine.gd`. Arena dummy: `STYLE=fierce UYIR=85,92,40,15 DODGE=left SEED=42 SECONDS=30 OUT=/tmp/x VV_NO_SAVE=1 godot --path . --fixed-fps 30 --write-movie /tmp/x.avi -s tests/bull_review.gd`. Put a time limit on headless runs: a script error before quit() leaves Godot running. Tuning: scripts/data/bull_tuning.gd through data/bull_tuning.tres.

**Experimental parameters.** All of BullTuning is provisional and not verified cattle biomechanics: speeds, 7.0 and 8.5 m/s2 limits, energy rates, utility weights, action costs, patience 1.5 to 7 s, learning rate 0.30, aim shift 85 px, stand-off 170 px.

**Decisions for owner approval.**
1. Exit rule. No register exists. Implemented as data: exit_x 850 px, rule bull_wins_without_hold. The bull that crosses it without a qualifying hold wins. This matches the earlier escape behaviour. Confirm.
2. Charges now accelerate at 7 m/s2 instead of reaching speed at once. First contact comes about 1 s later and slower. Confirm the feel.
3. A calm bull may watch for up to 7 s and can leave after one or two charges. A tired or stressed bull with low courage can leave early. Confirm.
4. Learned values persist per bull across bouts at 50% carry-over. Confirm before online use.
5. Hard limits hunt_limit and max_charges still force the escape. Keep or let utility alone decide.

**Functional defects and limits.**
- Movie capture stalled in about half of the recording runs (picture frozen, simulation continued). Seen on the old and new code. Cause not established; suspected window occlusion. The delivered clips passed a 10-sample distinct-frame check. Watch for a frozen picture in manual play.
- The grip "stop" move now sheds speed at 8.5 m/s2, was 18 m/s2. Arena grip strain from that move is lower. Retune strain if the hold feels easy.
- Accumulated fatigue reaches 1.0 near 150 s. Bouts end by 38 s, so this shows only in long test runs.
- No Chellappa literature notes or decision register on disk. Behaviours follow the approved existing set. No literary reference was invented.
- BullMoves.prelude() is no longer called. The utility model chooses circle and intimidation.
- Relationship values (bond, trust, familiarity) are stored but do not yet change arena behaviour.

**Visual and IK tasks for Astra.**
- Review the slower charge run-up: dash clip plays from low speed. A trot-to-gallop blend may read better.
- New rest state uses weight_shift. New evade state uses trot. Check both transitions and hooves.
- Gallop clip now plays in stalk above 4.8 m/s (pursue). Check the trot-to-dash fade.
- Hind kick, pivot and windup now decelerate over a few frames instead of stopping at once. Check planted feet.
- Gate brake compression in arena.gd now reads the tuning brake value. Check the burst landing.
- Carry at a rail now slides and steers off, no mirrored heading. Check rider IK there.
- Foot sliding and deformation were not re-measured. Earlier figures in the sections below still stand.

## Manual playtest · feature/arena-evolution · b99d2e5
Preserve b99d2e5. Godot 4.8 stable, Android preset, ARM64, API 24+. PASS M3 desktop splash, packed splash and arena with touch UI, debug export and APK v2/v3 signatures. ADB listed no device. No confirmed startup blocker. Hold release for real-device touch, frame pacing, pause/resume, save reload and visual review. Debug signing is for testing only.

Run from this worktree. Omit VV_NO_SAVE for persistence testing with an isolated VV_SAVE_PATH.

```sh
VV_NO_SAVE=1 godot --path .
out=$(mktemp -d /tmp/vaadi.XXXXXX)
godot --headless --path . --export-debug Android "$out/game.apk"
adb devices
adb install -r "$out/game.apk"
adb shell am start -n studio.velzham.vaadivaasal/com.godot.game.GodotAppLauncher
```

Claude and Agy — keep changes scoped. Check pivot drift in bull_emphasis.gd, grip and release in arm_ik.gd and arena.gd, counter choice and recovery in bull_brain.gd and bull_moves.gd. Measure after skeleton_updated. Rear hoof transition peaked at 9.66 cm per frame. Iron had 9/284 high-ankle frames and 14 twist proximity flags. Verify against moving ribs. Watch GLES3 particle cleanup on exit and unnamed blend-point warnings. Keep assignment and rewards in game_state.gd independent of roster browsing.

```sh
for side in 1 -1; do SIDE=$side VV_NO_SAVE=1 godot --headless --path . --fixed-fps 30 -s tests/grip.gd; done
for mode in key touch; do MODE=$mode VV_NO_SAVE=1 godot --headless --path . --fixed-fps 120 -s tests/round_catch.gd; done
for test in evolution arena_escape scaffolding_checks; do VV_NO_SAVE=1 godot --headless --path . --fixed-fps 120 -s tests/$test.gd; done
```

Check logs for script errors and six survived moves in both catches. Prior reviews follow.

## Contact review · 837fd5a → 89776e3
Five matching scripted replays and measurements in /tmp/vvfix837/Vaadi-compare.zip (temporary, keep a copy). Open index.html after extraction. Seeds 42 except iron 13, cunning 7 and balanced 19. Same cameras, 30 fps and state-driven input. No save changes.
Use Skeleton3D.skeleton_updated for final joint positions. The earlier 89 cm was pre-IK travel across two lifts. Near-ground front hoof peak step fell from 12.2 to 1.86 cm during the first fierce pivot. Worst rear transition remains 9.66 cm. Iron still has 9/284 non-buck grip frames with both ankles high and 14 centreline proximity flags during twist. Check against moving ribs before further tuning.
Both flank tests, five replays and gameplay regressions passed. Check GLES3 particle shader cleanup at exit. Device QA and visual approval pending.

## Arena evolution · feature/arena-evolution · 19 December 2026
Continue here from Agy’s 558c971. The least-played bull is assigned with ID breaking ties. Changing the management selection leaves the bout intact. Next bout returns through pre-match. Bull reputation gains 3 for escape and 1 for being held. Legacy wins still count Veeran wins. No main merge.
Gate timing, grip, flight and career checks passed. Use VV_NO_SAVE=1 godot --headless --path . --fixed-fps 120 -s tests/arena_escape.gd and tests/evolution.gd. Run tests/grip.gd at 30 fps for SIDE=1 and -1. The pose harness supplies taps. tests/round_catch.gd exercises input separately with MODE=key or touch. Use an isolated VV_SAVE_PATH for save_persistence.gd.
Review sliding and intersections across builds and devices. Runtime rig changes only. Gate staff use the gallery mesh. Announcements are captions and music cues are synthesized. Reviewed existing footage annotations and rendered gameplay, no new source footage pass or production art approval.

## Game Scaffolding & Career Loop · feature/game-scaffolding
Launch on macOS from this worktree: `godot --path /Volumes/ViKiSSD/VELAPPS/VaadiVaasal-Godot4-scaffolding` (launches `res://screens/splash.tscn`).
All 17 screens (A–Q) are implemented, connected, and verified on macOS M3 (`1280×720` OpenGL Compatibility). Existing arena gameplay, camera, controls, IK, animations, and balance remain intact (`arena.gd` adds only event/bull integration, real match telemetry counters, pause overlay hook, settings scale hooks, and `MatchResultOverlay`).

### New Data Structures
- `GameConfig` (`scripts/data/game_config.gd`, `data/game_config.tres`): central editable Resource for starter coins (600), daily care/train points (3/3), 5-bull roster cap, market slots/pricing, XP formula (`100 * level`), tier thresholds, care actions (Feed/Groom/Rest/Treat/Bond), training drills, and daily condition decay.
- `EventDef` (`scripts/data/event_def.gd`, `data/events/*.tres`): 8 editable events across Village, District, and State tiers with day recurrence, eligibility checks (`min_level`, `min_reputation`, `min_wins`, `entry_fee`, `min_bull_health`, `min_bull_uyir_avg`), bonuses, and `difficulty_mult`.
- `AchievementDef` (`scripts/data/achievement_def.gd`, `data/achievements/*.tres`): 10 data-driven achievements (`first_grab`, `first_victory`, `first_care`, `first_training`, `first_purchase`, `perfect_hold`, `horn_counter`, `bond_milestone`, `tier_district`, `tier_state`) evaluated against real `GameState` stats.
- `BullData` (`scripts/data/bull_data.gd`): bull dictionary normalization/migration (`breed`, `age_years`, `appearance`, `personality`, `history`, `achievements`, `matches`, `wins`, `best_hold_pct`).
- Save Schema v2 (`game_state.gd`): `schema_version = 2`, backward-compatible v1->v2 migration, atomic writes (`.tmp` parse verification + `.bak` backup + rename), corrupt-save recovery, `VV_SAVE_PATH` test override, `VV_NO_SAVE=1` guard.

### Provisional Design Decisions (Missing V1.2 Design Doc & Decision Register)
- Starter presets: Karuppan (`45/50/40/40`), Sengodan (`55/60/35/25`), Mayil (`40/30/50/55`).
- Tier thresholds: Village Ring (`Lv 1, Rep 0, Wins 0`), District Festival (`Lv 3, Rep 15, Wins 1`), State Championship (`Lv 5, Rep 40, Wins 3`).
- Tholuvam actions: Feed (`30 coins, +40 Fed, +5 Mood, 50% +1 Bond`), Groom (`1 pt, +8 Health, +12 Mood, +2 Bond`), Rest (`1 pt, +25 Health, +6 Mood`), Treat (`45 coins, 1 pt, +38 Health, +10 Mood, +1 Bond`), Bond (`1 pt, +14 Mood, +4 Bond`).
- Training drills keep exact base math (`max(1, round(4 * (health+hunger)/200))`, `-10 Fed`, `+6 XP`) inside reusable `TrainingActivityPanel`.
- Sandhai: 4 daily offerings avoiding owned bull names; sell value `60%` of buy price; last bull cannot be sold; 5-bull max roster.

### Tamil Wording Needing Owner Review (`localization/translations.csv`)
- Cultural terms kept: `வாடிவாசல்` (Vaadivaasal), `உயிர்` (Uyir), `உடல்` (Udal), `இயல்பு` (Iyalbu), `அறிவு` (Arivu), `உறவு` (Uravu), `தொழுவம்` (Tholuvam), `சந்தை` (Sandhai), `வாகை` (Vaagai).
- Review translated labels: `வாடிவாசல் செல்` (Enter Arena), `மாவட்டத் திருவிழா` (District Festival), `மாநில சாம்பியன்ஷிப்` (State Championship), `துடைத்து பராமரி` (Groom), `பிணைப்புப் பயிற்சி` (Handler Bonding), `வீரப் பயிற்சி` (Temper Trial), `களப் பயிற்சி` (Lane Tracking), `நன்றி & விவரம்` (Credits). Secondary body descriptions currently stay in English and fall back cleanly when locale is `ta`.

### Artwork & Audio Still Needed
- Per-bull visual differentiation (coat tints, horn styles, nose ropes/garlands) — currently all bulls render `Stride03.glb` with subtle Udal scale variation.
- Illustrated Tamil village backdrops, temple torana/kolam art textures, Veeran & announcer portraits, festival/trophy icons.
- Dedicated per-drill interactive mini-game visuals beyond the starter `TrainingActivityPanel` rhythm bar.
- Recorded/licensed Tamil folk percussion (parai/thavil/nadaswaram) & bull audio stems replacing procedural `AudioManager` PCM tones.
- Optional bundled OFL Tamil display font (currently uses macOS `SystemFont` fallback: `Avenir Next` / `Tamil Sangam MN` / `Noto Sans Tamil`).

### Known Issues & Scope Limits
- Android export, physical mobile touch testing, and mobile device performance were NOT RUN (excluded per macOS desktop task scope; touch controls marked "coming later" in How to Play).
- Secondary long-form descriptions (events, achievements, settings labels, how-to-play body) are English-only with automatic fallback in Tamil mode.
- Existing `arena.gd` `AnimationNodeBlendSpace1D::add_blend_point` empty-name warnings from `main` remain unchanged.

---

## Gallery grip · gameplay/gallery-grip
Built on 811c82a. Veeran now clasps the trailing wrist over the crest. Torso and palms follow the final bull pose. The gallery, broadcast camera, controls and bull moves are unchanged.
PASS on Mac for both flanks, all seven move modes, camera, normal, late and simulated touch wins, and Android debug export. Physical Android NOT RUN. Owner review pending.

Run `SIDE=1 VV_NO_SAVE=1 godot --headless --path . --fixed-fps 30 --script res://tests/grip.gd` and repeat with SIDE=-1. The test forces six resistance moves and two horn transfers per flank. Across 936 settled arm samples the elbow bent 40–63 degrees and the wrist up to 36 degrees. These are joint measurements. Finger contact is posed and can vary in transitions.
Review /Volumes/ViKiSSD/Production/builds/gallery-grip.OnLcT4/clench.mp4 and clench.jpg. The external close.gd overrides the lens only for the review. Logs, checksums and gallery-grip.apk are in the same folder. No merge from feature/aaa-moves or gameplay/round3-review.

## Telecast polish · feature/gallery-framing
From a45c52b. Rail cuts slide along the field, lens protects framing, gate includes Tamil sign. Toss offset is visual only. Touch controls fade in flight. Four ghosts, 38 m shadows, one crowd MultiMesh. Gameplay timing unchanged.
PASS all 11 runs after each batch. Seed 7 grace observed 3.75 s. Godot 4.8 Compatibility on M3, 800×450 window, 1280×720 viewport, VSync off, power harness. Baseline vs final median/p95 ms 15.20/21.42 → 9.88/18.76, median/peak calls 83/94 → 83/101. Short samples vary. Investigate peak and frame pacing. Review stills, hashes, logs and harness in /Volumes/ViKiSSD/Production/builds/vv-polish.sAinKD. Pending owner review, human play and Android. No merge.

## Gallery, crowd and framing · feature/gallery-framing
Both long sides now come from one mirrored layout (gallery.gd): low rail at z=±5.9, three tiers, back wall, bunting. Play area is z ±4.9, so the sand margin is wide. People are placeholders: one MultiMesh (about 130 per side, one draw call, no shadows, no textures), crowd.gdshader bounces them and waves raised arms. Replace person_mesh() later. Layout and shader hooks stay.
Camera: BroadcastCam.fit_fov() widens the lens until Veeran and the bull are both inside the safe frame (88% width, 76% height). It drops the player only in state "escape". The iso cut camera stays inside the rails. tests/cam.gd checks both rules.
Mobile cost: crowd 1 draw call, gallery boxes batch by material. NOT RUN on a device. Visual approval pending.
Storage: captures now go to /Volumes/ViKiSSD/Production via ~/VelzhamToolkit/STORAGE.md.

## Tower at the south-east, facing west · feature/tower-top-center
Owner: when the bull runs east, the tower faces west from the south edge. TOWER is now (16, 11.5, 8.5): beyond the open east end, beside the south wall, looking west down the run at the gate. Charges come toward the camera. Screen up is west-north-west, screen right is north. Move it with BroadcastCam.TOWER. NOT RUN: device. Visual approval pending.

## Tower moved to top centre · feature/tower-top-center
Owner marked the tower at the top centre of the corner view. TOWER is now (-3, 11.5, 15.5): above the middle of the +z rail, turned slightly toward the gate. The +z rail is the low plinth and the crowd stands moved to -z. Everything else is unchanged. Change BroadcastCam.TOWER to try other spots: rails, stands, iso side and controls follow the sign of TOWER.z. NOT RUN: device. Visual approval pending.

## Broadcast camera, gate and bull power · branch feature/broadcast-cam-vfx (from feature/bull-moves d8e7c83)
Camera: fixed tower camera at the top-left corner (BroadcastCam.TOWER) with a perspective lens. It pans and zooms like a TV telecast: wide while stalking, medium on windup, tight on holds, a tracking lens on charges, a gate establishing shot on release. Impacts (toss, hook hit, kick) cut to a low iso camera for 1.2-1.5 s with 0.35x slow motion on gore, plus a lower-third banner. Tunables at the top of broadcast_cam.gd.
Controls are now screen relative: up is away from the tower. BroadcastCam.screen_to_world maps keys and stick. lean_word() converts back for prompts. Brain and arena logic stay in world space.
Set dressing: camera-side rail is a low plinth (no more wall over the bottom of the screen). New gopuram-style Vaadivaasal gate, 3.8 m door, name board in Tamil and Latin on both faces, a chute behind the door, crowd stands on the far side, procedural sky.
Bull power (bull_power.gd, power_aura.gdshader, power_ring.gdshader). Visual only: charge (aura and contracting rings through display and windup), release (shockwave, dust, lens punch at charge start), after-image (5 frozen skeleton clones sharing the mesh, trailing a fast charge), power up (gore: band of light rising through the body, embers, flash, lens punch; level 1-3 leaves an idle glow).
Tests: tests/moves.gd MODE=power (new), tests/cam.gd, tests/round_catch.gd (Astra's catch harness, lean input converted to screen space). Stills are local only.
Integration dependencies for Astra:
- arena.gd: field() camera and set dressing, make_gate(), make_doors(), draw_game camera block (replaced), input remap line after touch.move, lean_word(), events loop (dust_burst now calls power.release), gore and kick branches call power.power_up() and moment(), telecast section at the end (banner, slow motion, flash, _exit_tree resets Engine.time_scale).
- Any harness that feeds touch.move or keys now gets screen-relative input. Convert world vectors with BroadcastCam.world_to_screen.
- Run godot --headless --import once for the new class names.
- Mesh baking for after-images cost 54 ms and was dropped. Ghosts clone the skeleton instead (about 0.4 ms).
Limits: NOT RUN on a device. Cost to watch on Android: 5 ghost draws plus the overlay pass on a 37k-vertex bull. Lower BullPower.GHOSTS first. Slow motion and cuts are first-pass timing. Visual approval pending.

## Bull moves · branch feature/bull-moves (from 6375f7b)
Four behaviours in new bull_moves.gd (BullMoves). Hooks: bull_brain.gd (about 20 lines), arena.gd (about 60 lines, launch section at the end). Existing clips only, no new assets.
- Toss: a charge that connects brakes, tosses the head (head_toss) and launches Veeran 2.0 m high and 170 px along the line. Hook gore flicks him lower (0.9 m). He lands, lies, then uses the existing GetUp.
- Hind kick: a rider within 160 px behind the hips is kicked. kick_hind at 0.8x: tell 0.41 s, hoof out 0.41-0.63 s. Hit box 35-175 px behind the hips, 55 px wide. Sidestep or dodge roll avoids it. 3.5 s cooldown.
- Circle: orbit about 190 px from Veeran for about 250 degrees (3.5 s), then a 0.55 s windup and a charge. Closing in gives a flank catch.
- Intimidate: head_lower_raise, snort, paw_ground over 2.65 s with dust and vapour cues, then windup 0.32-0.5 s.
Fair recovery: after a toss or kick the bull may not start any attack until Veeran has been up for 0.7 s (BullMoves.GRACE, brain.mv.recovery). It keeps 240 px away meanwhile.
Pick rules: stalk to display slot. Circle 8% + 45% x arivu, only after one charge, 14 s cooldown. Intimidate 15% + 35% x iyal, 9 s cooldown. Kick fires from stalk (pivot branch) and from the blind-spot reaction.
Tests: tests/moves.gd, MODE=toss|kick|kick_dodge|circle|intimidate|natural. Run with VV_NO_SAVE=1 godot --headless --path . --fixed-fps 120 -s tests/moves.gd. Run godot --headless --import once so the BullMoves class registers.
Integration dependencies for Astra: (1) arena.gd gore branch, the fall_t branch in _physics_process, two lines in draw_game (air_h, launch_pitch), CUES gate, HINTS and EMPH lines all changed. (2) bull_brain.gd tick hooks plus on_gore now calls BullMoves.begin_toss instead of end_charge. (3) Any new bull state needs an entry in BullMoves.STATES-style handling or the match default sends it to BullMoves.tick. (4) Round3 catch and wrap logic untouched. (5) Death01 is reused for the air phase, with a pitch swing; no dedicated toss clip.
Limits: no device test, no perf test, balance numbers are first guesses. Human feel NOT RUN. Visual approval pending.

## Round 3 · wrap and horn counter
The normal grip now hugs the hump, with elbows around the sides, hands meeting over the crest and hips trailing. Keep the existing lean and taps. Optional power move once per resistance event: maintain a precise lean after two taps and press E or the contextual HORN button during HORN NOW (0.74–0.88 s into the event). A hit restores up to 22 grip points and briefly transfers the forward hand to the near horn. A mistimed attempt costs 12. E still rolls outside a hold.
PASS for normal holds, timed counters on both flanks, simulated touch, early attempts and missed-tap throws. Local build/round3-wrap contains the review capture and logs. Physical Android not run. Visual approval pending.

## Round 3 · shoulder-height guard and catch
Hold Space or the gold mobile grab button during the approach. Steer perpendicular to the charge to choose a flank. Veeran cuts across the line, closes on the shoulder and reaches over the hump. E remains a separate roll. Keep holding between fights, then tap twice and lean as prompted. The camera frames contact and the bull slows under load.
PASS for seeded gate-to-win tests with either flank, late press and simulated touch. No input led to knockdown. Missing taps caused a throw. Eight sampled ready angles kept the lead wrist below shoulder level. Physical mobile not run. Review build/round3-catch/hold.mp4 and ready.jpg. Visual approval pending.

## Round 3 · focus and tail follow-up
Within 186 units Veeran faces the hump and raises one arm, including from the front. Only the grab prompt indicates a valid catch. Elbow and wrist follow a shoulder-relative guard until the jump blends into grip IK. The tail now bends progressively down all six links, with a higher carriage at speed. Foreleg solve unchanged.
PASS on Mac for eight approach angles, arm drop, planted turn, both grip sides, simulated touch and failure. Physical Android not run. See build/round3-focus for the review video and stills. Visual review pending.

## Round 3 follow-up
Forelegs now support weight with a straighter radius and cannon. Hoof rotation follows swing. Six tail links follow speed and turns with delayed sway. Veeran raises one hand within 186 arena units (two heights). Blind side and underbody restrictions remain. The old close zone only governs bull awareness. Long grabs extend to 0.43 s.
PASS on Mac for 48-clip foreleg sampling, side review, tail travel, 186/187 boundary, arm exit, re-entry and catch, pivot, keyboard and simulated touch wins and missed-tap throw. See build/round3-motion. Visual approval pending. No device test.

## Round 3 · gameplay/round3-review
Run godot --path /Volumes/ViKiSSD/VELAPPS/VaadiVaasal-Godot4. Hold C/Ctrl or SNEAK, or use a light stick. Approach the flank or rear. The near arm reaches automatically. Hold Space or GRAB, then lean and tap twice per resistance cue. Resume holding between cues. Arena exports taps_per_move (2) and missed_tap_drain (0.55). Existing lean penalties and six-move win remain.

Stride03 uses a three-link correction to the animated pastern, with world-space alternating support on slow turns. Existing Walk and Crouch_Idle blend in sneak. No new assets. Tests and review stills in local build/round3-review. 3,072 foreleg samples across 48 clips, 0 reversed elbows and maximum target error 0.016 rig units. One scripted 2.3 rad pivot stayed within 1 mm during full stance. No guarantee across every transition. Both flanks won, simulated touch won, no taps threw after two moves. Live Mac dodge passed at 56.6 average FPS in one short run. Physical Android and new APK not tested. Await gameplay review.

## Round 2 motion checkpoint · b80ae0c
Run godot --path /Volumes/ViKiSSD/VELAPPS/VaadiVaasal-Godot4. Local build/review-b80ae0c holds original.mp4 (84005ea), after.mp4, grip.mp4, debug VaadiVaasal.apk, checksums, tests and logs. Run play.gd externally with VV_NO_SAVE=1 and --fixed-fps 30 --quit-after 390. Seed 42 matched all 64 sampled state/position rows. Grip capture starts in catch range. Movie FPS counters include offline encoding.

Arena uses individual clip rates and eased fades, speed-matched carry, bounded display offsets and rider reactions. Measured walk/trot/charge stance speeds 1.39/2.74/7.42 m/s. No brain or rule edits. Check live performance and foot drift during pivots and hold actions next. M3 dodge averaged 23.2 FPS. No Android device. Shared skills index ~/VelzhamToolkit/SKILLS.md. Earlier notes below are historical.

# Vaadivaasal Godot · handover (role: feature completion; Astra owns precision polish)
Run: `godot --path /Volumes/ViKiSSD/VELAPPS/VaadiVaasal-Godot4`. Godot 4.8 Compatibility, landscape 1280x720. Git: main, tags godot-c1. Source of truth named in the brief (master design V1.2, decision register) is NOT on disk. Only README.md and ROADMAP.md of the Phaser project mention Uyir (உடல், இயல்பு, அறிவு, உறவு). Provide the two documents before P3.

## Done and working
P1 arena loop (playable, in editor): Space/touch starts → Vaadivaasal gate slides open, bull emerges (carry clip, half speed) → lane locks → approach → hold → success/miss → 3 holds or 5 passes → result screen (Retry / Home). Home loads res://home.tscn when it exists, otherwise restarts.
Touch: touch_ui.gd (stick, HOLD, DODGE, multi-touch). Shows on touch devices, or with env VV_TOUCH=1 or `-- --touch`.
Android: export_presets.cfg "Android" (arm64, landscape, no gradle, legacy files excluded). `godot --headless --path . --export-debug Android build/VaadiVaasal-debug.apk` PASS, 65 MB, signed with the editor debug keystore.
P2 bull behaviour library (playable): 44 clips on the canonical Stride 03 rig. bull/clips_codex.glb (walk, gallop, jump; same rig, rest diff 0) and bull/clips_trellis.glb (41 clips from the 68-bone library, retargeted by bone name onto the 62-bone master by bull_lib.py; limbs via ctl_ bones, spine/head FK identical). Library clips are 24 fps and baked at 24. bull_ai.gd (BullAI) picks behaviours from Uyir (udal, iyal, arivu, uravu). arena.gd build_bull_tree: one Transition node over all clips plus TimeScale. In play: emerge = trot; lane-lock window = display clip (paw, scrape, ground, root, snort, head toss, horn sweep, stare, restless) then ready stance; charge = charge clip scaled to speed; carry = run at 0.6 (buck for aggressive bulls once per hold); after pass = snort/weight shift/head toss. NOTE: the old rule "never mix 68-bone TRELLIS clips" is overridden here for owner review. Clips not yet wired to triggers: pivot, jink, turn_run, side_step, sudden_brake, walk_back, start/stop_walk, gate_leap, jump, kick_hind, body_shake, hump_hold_brace, react_*.
Earlier: skin shader, corrective shape keys (morph.json), speed-driven locomotion, arm IK (arm_ik.gd), dust and shake.

P3–P6 (functional, first pass): Home is now the main scene. Autoload GameState (game_state.gd) holds coins, xp, level, reputation, day, care/training points, bull roster, market. It saves to user://save.json after every change and loads on start. Screens share ui.gd and screen.gd: home, tholuvam (feed, groom, rest), training (4 drills, gains scale with condition), sandhai (buy/sell, up to 5 bulls, stock rerolls each day and scales with level). Home: switch bull, next day, new game. Arena reads the selected bull: Uyir feeds BullAI (displays, buck chance) and difficulty (charge speed from Body and level, lane tracking from Mind). Arena result records xp, coins, reputation, level-up and saves.
ASSUMPTIONS (design V1.2 and the decision register are missing): Uyir = உடல் Body, இயல்பு Nature, அறிவு Mind, உறவு Bond, 0–100. Economy numbers, drill costs, XP curve (100 xp per level) and the three ring tiers are placeholders. Check them against the design documents.

Veeran states added (Veeran.glb rebuilt by h3_c5.py with UAL clips): dodge = Roll (x3), fall = Death01 (x1.6) triggered when the charging bull hits him, celebrate = Dance on a win result. Jump_Start/Loop/Land and Hit_Chest are in the GLB but not wired (jump to hump, flinch, retreat). Thrown by a bucking bull is NOT bound to gameplay: buck is visual only, because a real throw would change win rates. Decide with the design documents.

## Clip status (per decision: retargeted clips are temporary)
The 41 library clips below are the retargeted set. The brief counts 44: the 3 codex clips (walk, gallop, jump) are native to the Stride 03 rig and are listed separately. Any new clip must be built directly on the Stride 03 rig.
- walk_slow: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- start_walk: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- stop_walk: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- sudden_brake: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- walk_back: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- pivot_left: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- pivot_right: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- jink_left: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- jink_right: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- turn_left_run: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- turn_right_run: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- trot: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- paw_ground: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- scrape_ground: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- head_lower_raise: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- root_ground: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- sniff_ground: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- snort: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- head_toss: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- horn_sweep: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- alert_scan: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- ear_twitch: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- tail_flick: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- restless_step: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- weight_shift: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- body_shake: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- buck: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- kick_hind: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- gate_leap: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- hump_hold_brace: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- react_hump_grab: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- react_approach: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- stand_charge: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- escape_break: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- recover_walk: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- idle_breathe: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- idle_alert: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- look_back_launch: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- body_twist: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- side_step_left: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- side_step_right: temporary – rebuild on Stride 03 (retargeted from the 68-bone library, bull/clips_trellis.glb)
- walk: Stride 03 rig native (bull/clips_codex.glb, rest-pose diff 0). Keep, not a retarget
- gallop: Stride 03 rig native (bull/clips_codex.glb, rest-pose diff 0). Keep, not a retarget
- jump: Stride 03 rig native (bull/clips_codex.glb, rest-pose diff 0). Keep, not a retarget

## Step 3-4 status (readability, core mechanic)
- Root cause of tiny head/ear/tail motion found and fixed: Blender rotation_mode XYZ on 55 bones dropped quaternion keys in the retarget bake (bull_lib.py now forces QUATERNION). Re-baked clips. Head, neck, ear and tail now move.
- `bull_emphasis.gd` (SkeletonModifier3D) scales display-clip rotations (EMPH table in arena.gd). Paw/scrape/root/snort/head-lower add dust or breath cues. Display window lengthened to 2.15 s. Phone-size sheets (1080p scaled to 854x480): /tmp/vv-c6/phone_after2.png. Result: snort vapour and paw/root dust read; head toss and horn sweep are visible but still subtle. Device legibility NOT RUN.
- Jump to hump: 0.22 s arc on grip catch (Jump_Start clip). Grip meter: gold bar above the hold bar, HUD shows GRIP %. Stamina drains with aggression and fast during a buck. Stamina 0 before the hold is complete = thrown (Death01 fall, "Thrown!"). Retreat: after a pass the rider walks back to his side unless steered.
- **OPEN – needs decision:** docs/design does not exist on this machine (checked the repo, REF, Volumes, home). The throw rule, drain rates, Uyir ranges, economy, drill costs, XP curve and ring tiers are still placeholders. Nothing could be reconciled. Provide the files (git add docs/design may be missing from the commit).
- Bot test: thrown fires rarely (1 of 4 runs at iyal 100). Win rate unchanged for the scripted bot.

## Step 5 status (bull manoeuvres wired, Uyir-driven)
BullAI chances (calm / fierce / cunning): jink .26/.39/.62, pivot .28/.65/.61, skid .54/.84/.66, back-up .17/.56/.35, escape .30/.70/.44.
- pivot_left/right: start of lock-on. jink_left/right: mid-charge, bull shifts lane (b.y) at 260 px/s, once per pass. sudden_brake (skid): unheld charge reaches the end. walk_back: after a miss or throw. escape_break: after a clean hold.
- Bot runs log each fired manoeuvre (mv_log). Visual review of each clip in the arena: NOT RUN. Jink lane shift may need Astra timing tuning. All five clips are temporary retargets.

## Step 6 status (bull selection screen)
select.tscn/select.gd: live Stride 03 preview (SubViewport, own World3D, idle loop, auto-rotate, drag to turn), < > browse owned bulls, Uyir card, SELECT and Arena buttons. Home "Switch bull" replaced by "Select bull". Screenshot with one bull checked (/tmp/vv-c6/scr_select.png). Browsing with several bulls and touch drag: NOT RUN. Preview lighting differs from arena.
- Build status: editor runs of all steps PASS (headless bot). Android export re-run below. Nothing is device-verified.

## Item 1 follow-up (manoeuvre visual review)
- Pivot clips were in-place and did not read. Fix: bull body yaw bump (±0.75 rad) during pivot, and a ±0.4 rad heading lean during jink. Both read in the arena at 854x480 (crop sheet checkpoint-c1/manoeuvres-pivot-jink.png).
- Jink lane shift: deceleration lowered 1100 to 620 px/s², so the shift is about 40-55 px over 0.4 s (was 20 px, invisible). Lane clamp 60-430 keeps the bull in the ring. Dodge window is open: rider speed 210 px/s.
- Clip-level sheet (checkpoint-c1/manoeuvre-clips.png): jink, skid and escape read; walk_back is subtle (temporary clip). Skid now spawns a dust burst.
- In-arena capture of skid, back-up and escape: NOT RUN (the capture harness lost the bull off screen at the rail). Reviewed as clips only.

## Item 2 follow-up (head toss, horn sweep)
Gains raised (head toss head x5.5, neck x4.5; horn sweep neck x3.2, chest x2). Body yaw swing added: horn sweep +-0.45 rad at 1 Hz, head toss +-0.32 rad. Vapour puff at the toss peak, hoof dust at the sweep. 854x480 sheet: horn sweep reads like snort and paw; head toss reads as head lift plus body twist (checkpoint-c1/phone-headtoss-hornsweep.png). Device legibility: NOT RUN. Raw clip amplitude is still low, so a rebuilt Stride 03 clip would replace these gains.

## Item 3 (Veeran get-up)
Fall now plays Death01 to its end (1.45 s), then a get-up (0.7 s) built at load by reversing Death01 (`reversed_clip` in arena.gd, resting tail trimmed 0.9 s), then crossfades to idle. No new rig, no new clip file. Frame sheet: checkpoint-c1/veeran-getup.png. Reversed Death01 is a placeholder motion: it rises with a slight backward arm swing. Astra: replace with a hand-keyed get-up.

## Item 4 (selection screen test)
- Test bulls: run with env `VV_TEST_BULLS=1` to add Test Calm (35/15/30/90), Test Fierce (90/95/40/10) and Test Cunning (60/50/95/45). Not written to the save until the next normal save. Remove or keep as a debug aid.
- Browsing 4 bulls with `>`: PASS in editor (screenshots checkpoint-c1/select-4bulls.png). Drag-to-rotate with a synthetic mouse drag: PASS (yaw changes 0.57 rad). Real touch drag: NOT RUN.
- Lighting now matches arena.gd (ambient ffeddb 0.40, sun fff3dd 0.72 at -41/-128, shadows on). Camera is perspective, so the match is approximate.
- All bulls use the same model, so only the Uyir card tells them apart. No per-bull visual variation (no new art). Astra/design: decide on tint or scale by Uyir.
- Item 5: economy, throw and drain values were not touched and stay OPEN.

## Playtest fix 1: HOLD did not grab (root cause and fix)
Space key itself was read correctly (Input.is_key_pressed(KEY_SPACE)). The grab failed because of the rules: it worked only while the bull charged, only inside a 76 px forward window (dx -28..48) and a flank band of 35-88 px, and Veeran inside 35 px was knocked down. Nothing on screen showed the zone, so most presses landed outside it.
Fix: grab zone now follows the bull's frame, from behind the hips to the shoulder (-115..+45 px) and 26-105 px to the side (ZONE_F, ZONE_L in arena.gd). While Veeran stands in it a pulsing "HOLD" prompt shows over him, the touch HOLD button pulses, and the hint line says "Press SPACE / HOLD now". Press starts the jump to the hump. Bot test (scripted): in zone, prompt visible, Space press, caught next frame, hold running. PASS in editor. Not tested on the Mac by hand or on the Pixel.

## Playtest fix 2: one gate, open far side
Second gate removed (structure and door). The Vaadivaasal is the only gate, on the left. The bull always enters from it (no direction flip). The right side is open. One release per round: a clean hold wins; the bull reaching the far side without a hold ends the round as "Bull escaped" (a loss). HUD and result texts changed to match. Scripted test: no hold gives a result with score 0 (PASS). Reward call still passes holds=3 on a win, 1 on a grab, 0 otherwise (economy numbers stay OPEN).
The bull still runs a straight lane in this commit. The hunting AI replaces that next.

## Playtest fix 3: hunting bull (bull_brain.gd)
Lane behaviour is gone. `BullBrain` (new, RefCounted, ticked by arena.gd) drives position, heading and the clip. States: emerge (burst from the gate) > brake (skid) > assess (freeze, look) > stalk (walk/trot, turns toward Veeran) > display (paw, snort, ground, horn sweep, head toss, from BullAI.pick_display) > windup (load, heading locks) > charge > recover (skid, then pivot back toward him) > stalk. Extras: hook (horn sweep lunge when he is close in front), feint (cunning: aborts the windup and returns at an angle), escape (runs for the open side after hunt_limit or max_charges), carry (rider on the hump, weaves and bucks), calm (won).
Uyir: hunt_limit 9..26 s and max_charges 2..6 grow with Nature and stubbornness (low Bond); feints and double displays grow with Mind; buck chance as before. Test run (VV_TEST_BULLS, idle rider, 4x time): Calm escaped at 22 s after 2 charges, Fierce at 30 s after 4, Cunning at 22 s after 2 (more feints, not logged yet).
Rules: leaving through the open side in any state except a won hold is a loss. The bull stays inside the ring (x <= 830) unless escaping. A charge or hook that touches Veeran (30 px, no dodge) knocks him down; he stays down 1.45 s, then the get-up. A hold wins at HOLD_WIN = 1.5 s (OPEN, was 0.65 s x 3). Stamina and throw: unchanged OPEN placeholders.
Scripted playing bot (dodge, walk to flank, Space on the prompt): 2 wins and 1 escape in 3 runs, 12-20 s. Contact sheet checkpoint-c1/hunting-bull-sheet.png: stalk, display, windup, charge, knockdown, pivot and carry read in the arena at 1280x720.
Known gaps: the old mv_* manoeuvre code and BullAI.jink/pivot/skid/backup/escape chances in arena.gd and bull_ai.gd are no longer called (dead code, remove after review). Jink is not in the hunter yet (feint and angle approach replace it). Bull never leaves the gate area on a restart without reload. Player speed and sprint come in the next commit. Balance (charge speed, hunt time, hit radius) is a first guess.

## Playtest fix 4: Veeran movement
Run 210 to 290 px/s (5.8 m/s), sprint 420 px/s (8.4 m/s) on Shift or the new touch SPRINT button, dodge dash moved to E (touch DODGE unchanged). Velocity is smoothed: 0 to run in about 0.25 s, braking 0.18 s, reversing brakes first; knockdown slides to a stop. Facing turns faster (0.28) and he banks into turns. Animation: blend points now sit at the clips' native speeds (walk 1.1, jog 5.25, sprint 6.6 m/s, blend position = real speed), time scale only above 6.6 m/s. Sprint clip added to the locomotion blend. Measured ramp (scripted): 0 to 5.8 m/s in 0.25 s, 8.4 m/s sprint, stop in 0.2 s. Foot sliding NOT re-measured (Astra). The native speeds come from stride estimates, not a fresh slip test. Touch SPRINT: NOT RUN on a device.

## Playtest fix 5: theme audit and central theme
Audit result before the change: NOT central. The palette was defined twice (ui.gd and arena.gd), button styles were set per widget, the arena result panel was hand-built with its own colours, touch_ui.gd and select.gd used colour literals, font sizes were literals, and no font was set anywhere.
Now: `vv_theme.gd` (class VVTheme) holds every UI colour, font size and the style builder, plus the touch overlay colours and the lighting hexes. `VVTheme.build()` makes one Theme (Label, Panel, Button, and an AccentButton variation); GameState applies it to the root window and the arena result overlay applies it to its own root. UI.button/panel/label no longer set overrides. Font: Godot's default UI font. Set `FONT_PATH` in vv_theme.gd to restyle every screen with one font.
Left outside the theme on purpose: arena scene art colours (rails, gate wood, banners) in arena.gd field() are 3D materials, not UI. A later restyle of those needs a palette dict there. Menus checked by screenshot after the change (Home, Sandhai, Training, Tholuvam, result): no visual change.
Save hygiene: test bulls (VV_TEST_BULLS) are now flagged `test` and never written to the save. Env `VV_NO_SAVE=1` blocks all saves (use it for scripted runs). Before this fix, earlier scripted runs on this Mac wrote test bulls and bot progress into `user://save.json` (Godot user data folder). Use Home > New game to reset it if the numbers look wrong.

## Round 2 fix 1: dodge
Causes found (three): (a) the old dodge key Shift became sprint last round, so Viki's Shift press only ran faster (cue line now reads "SHIFT Sprint, E Dodge roll"); (b) the dodge lasted 0.16 s, so the Roll clip, played at 3x, showed only its first third; (c) a quick tap could fall between two 120 Hz physics polls, because the key was read with is_key_pressed.
Fix: E taps are buffered for 0.15 s (also catches a press just before the cooldown ends). Dodge = full 0.42 s Roll at 3.5x, 640 px/s easing out (about 115 px of travel), direction = stick, else a sidestep away from the bull's line, else ahead. Invulnerable from 0.04 to 0.34 s. Cooldown 0.5 s after the roll ends; the touch DODGE button dims while cooling down. Tunables: DODGE_* constants in arena.gd.
Test (scripted): rider stands in a charge. No dodge: knocked down. Dodge pressed at 115 px: not hit. Frame strip checkpoint-c1/dodge-roll.png shows a forward roll off the line. Human feel on keyboard or touch: NOT RUN.
What a player sees: press E, Veeran tumbles sideways out of the bull's path with a dust puff and a small camera kick, then gets up running.

## Round 2 fix 2: more aggressive bulls
Changes in bull_brain.gd: assess 0.4-0.8 s (was 1.0-1.7), stalk speed 95-205 px/s (was 62-150) and turns faster, threat range 250-340 px, displays 1.0 s at most with 2x clip speed, windup 0.48 s down to 0.26 s with aggression (was 0.55), charge speed 310 + 26 per charge + 50 x aggression, charge steers toward Veeran (1.1-3.0 rad/s, softer when within 170 px so it commits, so charges curve), charge range 680 px. After a charge the bull skids 0.5 s, pivots 0.45 s, then chains: probability 0.2 + 0.65 x aggression, up to 2 in a row, into a hook (if he is within 175 px in front) or an immediate second charge (windup 0.22 s, no display). Hook is 0.55 s (was 0.8) with a 0.9-1.8 s cooldown; when the hook is cooling down and he is within 150 px the bull charges instead. Hunt limit 14-38 s, max charges 2-7.
Scripted test, idle rider, 4x time, charges per round before the bull gives up: Calm 5, Fierce 7, Cunning 5 (the gap is small; tune after the design numbers arrive). An earlier version looped 19 hooks; fixed with the cooldown. Human feel: NOT RUN. Fierce is dangerous in the bot run; calm still hunts. Numbers are first guesses, OPEN.

## Round 2 fix 3: rooting is a visible warning
Before a charge the bull now roots with probability 0.5 + 0.4 x Nature + 0.1 x stubbornness (calm about 0.6, fierce about 0.93); otherwise it paws, snorts or sweeps as before. Rooting is held 1.4 s (calm) to 1.15 s (fierce), the bull turns slowly during it (0.8 rad/s), and it is followed by the windup and the charge. Visuals: the root clip's neck, head, chest and front leg rotations are boosted 1.3x to 3.8x (head drops low), and every 0.18 s soil clods fly from the horns' spot (48 dark brown particles, gravity 9), alternating front-hoof dust, dust puffs and a larger burst, plus a small camera shake. The hint line reads "ROOTING! A charge is coming. Get ready to dodge". Frames at 854x480 (checkpoint-c1/rooting-warning.png): head dips and a soil and dust cloud builds in front of the horns. From the high camera the head dip reads as the head sinking toward the chest, so the soil spray carries the message. Human check: NOT RUN.

## Round 2 fix 4: stealth and awareness
Brain: `alert` 0..1 and `known` (last sensed position). Vision: a cone of half angle 0.95 rad (calm) to 1.25 rad (fierce), range 320-430 px (more with Mind); in the cone alert rises 2.2/s inside 200 px, 1.1/s beyond. Hearing: noise radius = rider speed x 0.4 (up to 130 px/s, sneak or a light stick push) or x 0.62 (run 180 px, sprint 260 px); alert rises noise/90 per second (0.5-3.2). Alert decays 0.3/s. At alert 0.5 or more it hunts and aims at Veeran; below that it aims at `known` and goes to a new state `search` (walks to the last known spot, then scans left and right). A bull still hunts to its limit, then escapes. Charges and hooks still use his real position, so a hidden rider fools a bull charging at the old spot.
Grab rule: catchable only inside the flank/rear zone (hips to shoulder, 26-105 px beside) AND at least 1.0 rad (57 deg) off the bull's heading, and not in emerge, brake, calm. If he lingers in that zone without grabbing, the bull reacts after 0.35 s (alert, Nature and Mind high) to 0.9 s (alert), 1.6 s (unaware): it spins on him (new state `counter`, 6 rad/s) and hooks if he is within 150 px.
Player: new sneak key C or Ctrl (115 px/s); on touch a light stick push is quiet. Cue line now lists C Sneak. On screen: a faint ivory cone on the ground shows where the bull looks (turns red as alert rises), "?" over the bull when it is suspicious, red "!" when locked on.
Scripted tests: sneak up behind a searching bull: alert stayed 0.00, in zone at 3.0 s, grab OK. Sprint from 240 px: alert 0.62 on arrival, bull already pivoting. Approach from the front: alert 1.0, hook. Frames: checkpoint-c1/awareness-cone-sneak.png and awareness-cone.png. Human feel: NOT RUN. Touch has no explicit sneak button (stick deflection only).

## Round 2 fix 5: the hold is a fight
Win rule: survive HOLD_EVENTS = 6 bull fight moves (OPEN placeholder), not a timer. The old 1.5 s HOLD_WIN is gone. Result screen "Best hold" now shows moves survived / 6.
Bull on the hump (brain "carry"): runs for the open side and every 0.3-0.7 s (less with aggression) starts a fight move, picked from buck (double weight), hook back, spin, sudden stop. Each has a 0.5 s telegraph (the bull winds up with its own clip: buck, horn_sweep, sudden_brake; heading yaw for the spin) and a 0.55 s active window. During the active window Veeran must lean: push the stick along the throw direction (sideways for buck, hook and spin, forward for the stop) for at least 0.12 s. Success: dust puff, no loss. Failure: grip -0.36 (OPEN) and a camera shake. Base grip loss 0.04/s. Grip 0 = thrown. HUD shows "LEAN LEFT!" (or RIGHT, UP, DOWN) during the telegraph and active window, plus MOVES n/6 and GRIP %; the top meter fills with moves survived.
Bot test (fight.gd, forced grab, VV_NO_SAVE): lean correctly: won in 9.8 s, 6/6 countered, grip 0.61. Never lean: thrown after 3 moves (5.1 s). So a first attempt without leaning always fails, a bot that reads the cue always wins. Tuning (event count, drain, windows) is OPEN until the design docs arrive. Human feel: NOT RUN. Touch uses the stick for the lean; the HOLD button must stay pressed.
Old playing bots (bot6/bot7) do not lean and now lose the hold. Carry speed lowered to 75 px/s (fights 40-55) and the bull turns back toward the arena when x>620, so the bull cannot run out before 6 moves (a first run escaped at 4 moves; three reruns won at 9.8 s). Android debug APK export: PASS (adb install step: no device, NOT RUN).

## Round 2 fix 6: ready-to-grab arm pose, no HOLD text
The floating "HOLD" label is removed. In the catch zone (flank or rear, bull not facing him) Veeran raises the near arm toward the hump (ArmIK, 0.2 s ease in, now per arm weights in arm_ik.gd). On grab the arm hand-over is the existing lunge (0.16 s ramp to both-hand grip, jump to the flank). The touch HOLD button keeps a steady gold ring while in the zone (no pulse, no text). Bottom hint reads "Arm raised: grab now (SPACE / HOLD)". Frames: checkpoint-c1/ready-to-grab.png (ready pose x5, then grab). Visual check: the raised arm reads from the high camera; the second arm also looks raised because of the base idle pose. Pose polish (hand shape, shoulder) goes to Astra. Human check: NOT RUN.

## How to test
Menus: `godot --path .` opens Home. Delete user://save.json (Godot app_userdata, Vaadi folder) for a fresh game. Scripted full loop: scratchpad play3.gd equivalent (REF/.../Godot-Stride03-20261218/play.gd, extend to 50 s). Result: 3 holds, result shown at 17 s, 60–100 FPS on this M3. Touch preview: `VV_TOUCH=1 godot --path .`.
Not verified: any run on a physical Android device or emulator (none attached). Touch events tested by emulation only through screenshots, not real touches.

## Refinement backlog for Astra
| Issue | Where | Severity | Suggested fix |
|---|---|---|---|
| Hands/fingers not oriented on hump, pole hint fixed | arm_ik.gd, hold | visible | add hand rotation solve, pole from body side |
| Walk/Jog blend not phase matched, native speeds estimated | arena.gd loco blend space | visible | measure stride lengths, sync phases |
| Foot slip about 0.4–1.0 m/s at jog | Veeran loco | minor | tune pace, add foot lock |
| Bull emerge uses run clip at 0.6 speed, not a walk | arena.gd carry state | visible | add walk clip from reference footage |
| TwoBoneIK3D had no effect in 4.8 (cause unknown) | arm IK | minor | investigate, then replace arm_ik.gd |
| Veeran has no towel bone | Veeran.glb | minor | rig change needs approval |
| Run-clip shape keys not observed live | morph tracks | minor | verify |
| FPS dips to about 30 on first seconds (shader and particle compile) | startup | minor | pre-warm |
| Roll dodge cut after about 0.16 s | arena.gd dodge state | visible | tune scale or lengthen dash |
| No grip/stamina meter beyond the hold bar, no jump-to-hump | arena.gd | visible | per design |
| Market can list a bull with the same name as an owned bull | game_state.gd | minor | unique names |
| No unlock gating besides ring name and market quality; reputation unused | game_state.gd | visible | define per design |
| Bull selection is a cycle button on Home, no preview of the bull model | home.gd | visible | selection screen with 3D preview |
| Menus tested by screenshots, not by touch | all screens | visible | device test |
| Library clip amplitudes are small (head toss, root, grounding barely read at mobile size) | bull/clips_trellis.glb | visible | amplify or re-key neck/head |
| kick_hind distorts hindquarters and tail | clips_trellis kick_hind | visible | check IK and weights |
| Retargeted limbs differ in rest orientation up to 40 degrees (humerus) | clips_trellis | visible | re-bake limbs on master |
| Library root motion baked in clips, not removed | clips | minor | strip root translation |
| Result "Best hold" shows 0% when forced; HUD counts unchanged | arena.gd | minor | none |

## Known gaps and next steps
P2 bull behaviour library: only idle, ready stance, charge and run clips exist. All others need source motion. Next: wire remaining clips (pivot, jink, sudden turns, escape, victory exit) to AI triggers, then P3.
Pending: P2 clip triggers not yet wired (see P2 note), Veeran jump/throw/fall/celebrate states, grip/stamina meter, physical device test, design alignment.

# Archive (earlier checkpoints)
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

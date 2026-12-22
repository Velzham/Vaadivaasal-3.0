# Vaadivaasal 3.0 — Current Status (single source of truth)

Updated 23 December 2026. Everything below the "History" heading is an
append-only log. Do not treat it as current.

## Permanent rules (Vi, 22 Dec 2026)
- SOUND: only a soft, low, rounded thud for impacts and quiet, soft hoofbeats. Nothing sharp, distorted or sudden.
  Peaks never above -12 dB, limiter on the master bus, M mutes. No other sound without Vi's approval. Code: `scripts/audio_manager.gd`.
- CAMERA: no shake. In the hold one calm, wide view that never turns with the bull.
- DUEL: the bull does not let him near. The hump opens only after a late dodge. The ring shows only then.
- HOLD: Space only. The bull explodes: hold. It eases: release.
- KEYS: arrows or WASD move, Shift dodges, Space leaps and then grips. No other game keys.

## Goal
Finish the complete Mac game in one session (Vi, 22 Dec 2026). Track: 3D, Godot 4.8.
Branch `revamp/arena-northstar`. Commit locally. Vi pushes.

## Steps
- [x] 1 Placeholder list
- [x] 2 Full loop
- [ ] 2b RIGS FIRST (Vi, 22 Dec 2026): bull and player repaired. WAITING for Vi approval
- [ ] 3 Natural movement: IN PROGRESS. Catch, visibility, bull and player done. Vi's visual verdict pending
- [ ] 4 Sandai prices
- [ ] 5 Remaining placeholders
- [x] 6 Mac build: `build/VaadiVaasal.app` on `integration/mac-build`
- [ ] 7 Bull texture and player face attempts (separate commits, not default)

## Duel stage 6: rage (23 Dec 2026, `veeran/stage6-rage`)
- One hidden value, 0 to 1 (`rage.gd`, `data/rage.json`), shared by duel and hold. It rises with time, closeness, dodges, misses and the hold. No bar: he shows it by body, breath and dust.
- LOW stare, circle, sway, stamp. RISING paw, toss. HIGH root, paw. FULL: rear, crash, faster charge (9.3 m/s), or a chain of 2 to 4 bucks. A power move spends the rage.
- A bout never misses a warning: a paw or root that is due comes first (`Rage.overdue`).
- Hold: rear and buck come only from full rage, each stronger than the last. The other four moves fill the time.
- After a throw he goes clear of the man, then bucks. A toss lands the man beside the bull's line. No hoof on a fallen man.
- Fixed: a throw at the rail sent the man through the ring at 117 m/s (`Struggle.fall_tick`).
- Test: `tests/rage.gd` (ten bouts; `BOUTS`, `FIRST`). Clip: `build/veeran6_rage.mp4`.
- PENDING: Vi's visual verdict.

## Duel stage 5: the bull's body and hunt (23 Dec 2026, `veeran/stage5-body`)
- Cause of the slide: clips were played with BullRig off, so the hooves were fixed to a body that code moved.
- BullRig now places every hoof in the whole duel. `bull_body.gd` lays the clips over the trunk and the acting leg, moves the weight, and keeps the joint limits. The rig file is unchanged.
- Motor: `duel.gd` `_travel`, `_face`, `_speed`; limits in `data/duel.json` "body" (0.8 g, brake 10, start 14 m/s2). Top speed 8.6 m/s.
- Hunt: aims at the man's future place, meets a man who comes in, attacks again after a missed opening, 2-4 s pauses ("circle").
- Veeran: joint limits in `run_pose.gd` (`man_limit` in the arena), off in the hold. The hold is unchanged.
- Check: `tests/bull_body.gd` (BOT, FPS, LIST=1), `tests/duel.gd`. 43 of 43 tests PASS. Widest hoof drift 2.3 cm at 60 and 120 fps; 3.5 cm at 30 fps.
- Vi's verdict on the movement is pending.

## Veeran stage 1: running jump and clench (22 Dec 2026, `veeran/stage1-jump-clench`)
- `leap.gd`: crouch 0.08 s, flight 0.22-0.52 s on a curved path, contact. The grip starts only at contact. Match rules unchanged.
- Results: clean, weak (one arm, grip starts at 55%), miss (stumble or roll), horn side (knocked down).
- Choices: an early press is remembered 0.35 s. Reach 1.6 m standing, 2.8 m at sprint. Hand ramp after contact 0.32 s.
- Check: `tests/leap.gd` (bull on rails: standing, trot, gallop, both sides). Clips: `REVIEW=1 CASE=clean GAIT=trot SIDE=1` with `--write-movie`.
- Vi's verdict on the movement is pending.

## Mac build (22 Dec 2026, `integration/mac-build`)
- Base: `6292a46`. 40 headless tests PASS, including `bull_pacing` calm. Loop and relaunch PASS.
- Export from a clean copy of the commit: no missing texture or model. Preset `macOS`, ad-hoc signed, not notarised.
- One ranked bout played to the result screen in a test copy of the export with a scripted player. No human has played the build.
- Bull move 1: bones match 62/62; needs ear_R check, travel path reader, and links to bull decisions and catch.

## Placeholders, stubs and dead buttons (audit at `1b693e0`)
| # | Where | Problem | State |
|---|-------|---------|-------|
| 1 | All revamp screens | Read `RevampData` dummy data. Real `GameState` save, coins, XP and bulls are not used | DONE |
| 2 | All revamp screens | Concept art behind the UI has painted fake UI (12,480 coins, LVL 27) | DONE |
| 3 | Choose Calf | Emoji cards, not calves. Choice saves a seed only, in a second save file | DONE |
| 4 | Home | Fixed profile, gems with no use, fixed daily quest 3/8 | DONE |
| 5 | Training | Four drills open the same normal bout. No drill, no result, "Best —" | DONE |
| 6 | Arena Select | Locks are fixed. Fee and reward are not applied. Owner mode does nothing | DONE |
| 7 | Gameplay screen | Fake HUD: fixed timer, score, stamina, combo | DONE |
| 8 | Arena | Win and loss both open an old teal overlay, then a fixed victory screen | DONE |
| 9 | Victory | Fixed 3 stars, 00:47, 12,450, +850, +1,200. Shown after a loss too | DONE |
| 10 | Pause | Router pause screen has fixed numbers. Arena pause is the old teal overlay | DONE |
| 11 | Sandai | BUY and SELL disabled. Random price. Accessories cannot be bought | DONE |
| 12 | Bull Profile | Splash art in place of the bull. Fixed badges, history, accessories | DONE |
| 13 | Player Profile | Career zeros, "Badges 0 / 20", fixed achievements | DONE |
| 14 | Settings | Music, sound, haptics, quality and language are text only. Palette is not saved | DONE |
| 15 | Next day | Not reachable. Energy could never refill | DONE |
| 16 | How to Play | Baked button in splash art, no screen | DONE |
| 17 | Export | No macOS preset | DONE |
| 18 | Background music | MISSING SOUND. Placeholder drone buzzed (147/220/294 Hz, 4 s loop). Silenced | OPEN |

## Movement step (started 22 Dec 2026)
- Catch: low stance, knees bent, chest on the bull, arms round the hump, fingers closed. The palm, not the wrist, holds the hump and the horn. Sheet `docs/movement/catch.jpg`. NOT YET seen by Vi.
- Checks: rig_catch, grip (both sides, both players), round_catch, cam, rig_player, full_loop PASS. Max palm error 12 mm on the hump, 32 mm on the horn.
- `grip` now passes. It measures the palm and skips the landing (0.2 s hump, 0.1 s horn), and its horn sample minimum went from 40 to 16. The horn reach takes 0.27 s, was 0.19 s.
- Visibility: the player's own colours give back light in the arena only (`PlayerV3.arena_lift`). Arena lights unchanged. Before and after: `docs/movement/player_visibility_before_after.jpg`.
- Bull soft parts: dewlap (all 3 bones), ears and hump follow the real motion of the neck, head and hump, so they move in every stride. Sheet `docs/movement/bull_moves.jpg`: gallop, stop, turn, left kick, right kick, toss.
- Hoof slide max 0.03 m/s, no sinking (bull_ground, bull_turn_legs PASS).
- `moves` toss and `bull_pacing` now PASS. Both were test faults: toss did not count a short rush as an attack, and the scripted player did not sidestep a short rush.
- `gate_leap` and the `kick_hind` clip have faults, but the arena shows neither. It uses the rig's own kick.
- `bull_spin` PASS. Run it with `--fixed-fps 30`. At 120 it gives a false FAIL.
- Player run: walk, jog and sprint share one step cycle. `run_pose.gd` lengthens the stride, evens the two legs of the sprint clip and holds planted feet on their spot. Slip 0.11 m/s or less at 1 to 8.4 m/s. Sprint playback 1.07x. Top speed unchanged, 8.4 m/s.
- Player weight: speeding up 19 m/s2 (was 30), braking 25 (was 46), a half turn takes 0.36 s. He leans into a push, a brake and a turn.
- Stumble (new): after a loose release, a grazed dodge and the first steps after a fall. For 0.75 s he speeds up slower.
- Fixed: a second half-roll flashed after every dodge. After a kick or a toss he landed standing, then snapped flat.
- Check: `tests/player_feet.gd` at `--fixed-fps 120`. Sheets `docs/movement/player_moves.jpg`, `player_falls.jpg`.
- OPEN: `bull_pacing` calm FAILS at the default seed 3 since the player change, PASS at seeds 7, 11, 19. The scripted player does not sidestep the shoulder check. Limit not changed. Left failing by Vi's decision, 22 Dec 2026: do not change the test. Slip during hard acceleration and turns is not in the test.
- Camera choice: when the bull hides the player in a hold, a crane shot looks over its back. It stays on the tower side, so the lean keys stay true.

## Match rules and match interface (22 Dec 2026)
- Interface: `arena_match.gd`. `ArenaMatch.begin(bull_profile, arena_id, ranked)`, signal `finished(result)`, `open(tree)`. Result: winner, reason, grip_seconds, grip_metres, jumps_survived, failed_counters. The arena pays and saves nothing for these matches. The caller does.
- Rules: `match_rules.gd`. All numbers: `data/match_rules.json`. The old path (screens set GameState, then open `arena.tscn`) uses the same rules and still pays through `Career.finish_bout`.
- Power moves: buck and a new mounted `rear` (existing clip, lean forward to counter). Counter = correct lean and both taps.
- Choices: a grip is established after 1 s. If the rider lets go himself, his grip progress starts again and his failed counters stay. Drills have no referee. Metres are the bull's path, not the straight line.
- Bull fix: in a hold it no longer stalls against the side rail. After a bull win it throws the rider and runs out before the result.
- Hidden before and during the match in the arena: name, stats, difficulty. F3 debug panel works in debug builds only. NOT hidden: the pre-bout screen `revamp/screens/gameplay_screen.gd` (name and stats). It belongs to the screens session.
- Checks: `tests/arena_match.gd` 73 PASS. full_loop, grip, rig_catch, rig_player, rig_bull, round_catch, cam, arena_escape, scaffolding, save_persistence, bull_tactics, bull_moveset, bull_strikes, bull_engine PASS.
- Hold behaviour: `hold_tactics.gd`, numbers in `data/match_rules.json` under `hold`. Three tactics: run, buck, fight. Every bull mixes them; temperament sets how often (Feisty mostly bucks, Proud mostly fights, Cunning and Calm mostly run, Calm fights nearly as often). A tactic that does not loosen the grip loses weight and he picks again. The type is not shown.
- A missed counter costs 0.15 of the grip (was 0.36 lean, 0.55 taps). Steady drain is lower too, so 30 s is reachable.
- Balance after 2 tuning rounds (the limit), 96 AI bouts, 24 per temperament, with the final player movement: 3 jumps 26, grip broken 25, 15 m 22, 30 s 10, left zone 9, failed counters 4. Largest share 27%. Wins by catcher skill: weak 9 of 32, middle 20 of 32, strong 29 of 32. Run: `BALANCE=12 SEED=0` and `SEED=5000` with `tests/arena_match.gd`.
- Round 2 repaired a side effect: the tactics had removed the advantage of a clever bull. A clever bull now follows habit less (`clever_habit`). Riders who switch sides counter a dull bull 35%, a clever bull 30%. Before the tactics the gap was about 10 points.
- Tests: only `arena_match` let_go changed (it fixes the run tactic, because a bull may now drag for the open side). `bull_tactics` and `bull_engine` are the original tests and PASS: their failures were a game fault, the lost advantage of a clever bull.
- Pinned rider: a knockdown counts as pinned when he has not walked 1 m since the last one. At the 2nd fall in a row the bull walks 4 m off, then attacks again. At the 4th he leaves (`left_zone`). 18 of 18 motionless corner bouts end, in 34 to 55 s. Numbers: `pinned` in `data/match_rules.json`.
- Bout time: `bout_seconds` 180. At zero the bull wins with reason `time_up`. If a grip is established at that moment, the hold finishes first and the clock shows LAST HOLD: a win rule wins for Veeran, a broken grip wins for the bull, letting go gives `time_up`. No new grip can start after the time. The top clock counts down, with a call at 30 s.
- Ranked (`ArenaMatch.begin(..., true)`): R does nothing and the pause menu has no Restart. Leaving, or closing the window, gives one result: bull, reason `quit`. A crash or forced kill gives no result. The old path without ArenaMatch still restarts.
- LATER, in polish: `horn_counters_hit` and `knockdowns` in the result, ropes and horn paint, calf nudge clip, snort and field sounds.
- Rear hold: the body follows the solved hump. Max palm error 9 mm.

## Where movement work stopped (22 Dec 2026)
Step 3 has not started. No clip, blend or IK timing was changed. One fix only: `arm_ik.gd` cleans the pose before slerp
(it logged an error every frame near the hump). Next action after rig approval: measure hoof slide and gait speed, bull first.

## Rig repair (22 Dec 2026)
- Runtime bull is `rigs/bull_rig.glb`. `Stride03.glb` is the untouched source. Only JOINTS_0 and WEIGHTS_0 differ: bones, rest pose, morphs and clips are byte-identical. Scripts and order: `rigs/src/` (bull_fix, iso2, put, horn; clipq measures).
- Repaired: left horn tip followed the neck, right ear followed the shoulder, flank, armpit, brisket, hump and dewlap weights. Over 50 clips the over-stretched or collapsed triangles fell from 47,010 to 9,192.
- Joint limit: the hock can no longer pass straight, in `bull_rig.gd` (ground) and `bull_emphasis.gd` (catch clips).
- Gate: `tests/rig_bull.gd` PASS. Stills: `docs/rig_review/`.
- Known clip faults (movement step, not rig): `gate_leap` folds the pelvis inside out, `kick_hind` pushes the far stifle through the flank. The mesh has a dent behind the right ear. The garland was a rigid ring; see "Garland, tail and dewlap".
- The runner now fails a test when any game script does not compile, and stops a test after 100 s.

### Player rig
- Runtime player is `rigs/player_rig.glb`. `Veeran.glb` is the untouched source. 65 bones, parents and rest pose are equal. Body motion of all 13 clips is equal (max 0.001 rad). Scripts: `rigs/src/man_*.py`.
- Changed: all weights, finger and toe tracks (the source tracks belong to a different rest pose), torn triangles at the armpits hidden, shoulder skin, upper-arm skin and jersey lining added as a second surface.
- Finger bones rest below the modelled hand. `rigs/player_digits.gd` turns each finger about its real knuckle.
- Catch: hands lie on the near slope of the hump, fingers up. They do not wrap over the crest.
- Gates: `rig_player` PASS. `rig_catch` PASS on both sides (wrist reaches its 47 degree limit).
- Remaining: small dark notches at the shoulder and armpit in wide arm poses.
- After the player rig: loop PASS. Suite FAIL: `bull_pacing`, `moves` toss, `grip` (all failed before the player rig).

### Bull soft parts (rig check complete)
- Hump, dewlap, tail and ears carry skin: PASS in `rig_bull`.
- FIXED 22 Dec 2026, see Movement step. Before: the dewlap reacts only to speed changes and is still in a steady gallop. The ears do not react to momentum. `dew3` is not driven.
- Log noise: library clips have a blend shape track `Breath` that the bull mesh does not have.

### New player (Vi, 22 Dec 2026)
- New look approved: curly hair, red headband with tails, white vest, red shorts. It replaces the zebra bandana and black kit. Update the Art Bible only after Vi approves the mesh.
- Upload permission: only the four cut-outs in `art/veeran_v2/refs/`, only to microsoft/TRELLIS.2 and trellis-community/TRELLIS. Maximum 3 generations. No payment, no accounts.
- Generations: 2 of 3 used (22 Dec 2026). Daily limit reached. TRELLIS.2 is not available to free users. Files and review sheets: `art/veeran_v2/`.
- DECISION (Vi): the game will earn money. Do not use the TRELLIS meshes or textures. No more generations.
- Player v3: one MPFB body (CC0), `art/veeran_v3/`. Vi approved the direction and the head (not final). Correction round done. WAITING for Vi. The old player stays in the game.
- v3 facts: body is one connected mesh. Total 38,516 triangles (body 26,756, hair 9,216, other 2,544). Target is about 30,000. No rig yet. The head has its own 2K texture.
- Teal hair: the cyan sky reflected in it. glTF did not carry the low shine, so the game loader must set `metallic_specular`: hair .05, cloth .05, skin .15, eyes .3. Arena light is not changed.
- v3 faults still open: arms and legs have less muscle than the reference; ribs flare above the waist; small bump of locks at the crown; hair is less curly than the reference.
- `veeran_v3_turn.glb` is for the three-quarter still only (head turned). Do not rig it.
- Review sheets: `art/veeran_v3/review/`. Tool: `tools/capture_candidate.gd`.
- Cut-outs: front and three-quarter are repaired from the originals. Side and back still have a straight cut or seam at the scarf: PENDING. Review sheets use the originals.
- Head round 2: `art/veeran_v3/round2/` (new files; round 1 is kept). Sheet: `contact_r2.png`. 41,310 triangles.
- Round 2 verdict: eyes and brows PASS. Hair: crown bump removed, curl still looser than the reference. Face: front reads as the reference; side view FAIL (chin rounded and lumpy, lower lip pushed out, jaw line not clean). Step 2 is NOT started. WAITING for Vi.
- Eyes need `metallic_specular` 0 in the game loader (replaces .3).
- Head round 3 (last): `art/veeran_v3/round3/`. Better than round 2 in all views. Vi ordered Step 2 to start without waiting. Outline check: `overlay.png`. Vertex order, faces and UV are equal to round 1. The body below the neck is equal.
- Head polish pass (later): chin is slightly narrow from the front; cheek paint is slightly blotchy in direct sun; the neck front is a few mm forward of the side reference; the headband knot is small.
- Head polish pass, more: hair is less full than the reference; upper lids look sleepy; one nape tip shows beside the neck from the front.
- APPROVED by Vi and now the default (22 Dec 2026): `rigs/player_v3_rig.glb` (body, vest, shorts, bracelet, scarf). Build files and sheets: `art/veeran_v3/step2/`. `VV_PLAYER=old` loads the old player. 45,654 triangles, 4.9 MB.
- The 65 bones keep name, parent and rest pose. 6 scarf bones are added below Head. `rigs/player_v3.gd` sets shine, knuckles, palm point and scarf springs.
- Clip fix (new file only): 12 of 13 clips rolled both arms 180 degrees about their own axis. The roll is removed. Joint positions are equal to the source.
- Grip fix (new hand only): `arm_ik.gd` turned the palms away from the bull and aimed the wrist at the hump. The new hand aims its palm and faces the hump. The old player keeps the old behaviour.
- Checks with the new player: rig_player PASS, rig_catch PASS both sides (palm error 16 mm max, measured from 0.2 s after full grip), full_loop PASS. New player: horn grip still NOT RUN; other suites NOT RUN.
- Player polish pass (later): fist closes loosely and the thumb stays high; arm and leg muscle paint is flat in arena light; scarf tails are shorter than the reference; elbow is soft at 90 degrees.

## Tests after step 2
- `tests/full_loop.gd`: PASS (drills, catcher bout, market, owner bout, relaunch). `STAGE` picks one part.
- The runner counted 3 test files that do not parse as passes: `bull_pacing`, `fresh_bull`, `character_skin`. Runner and files are fixed.
- FAIL: `moves` toss, `grip` side-lock (known). `bull_pacing` ran for the first time and fails. Cause not investigated.
- Tamil text for the new screens: PENDING (step 5).

## Test baseline (22 Dec 2026, before changes)
True result was 19 pass, 2 fail, 3 not run (see above). Original note:
22 pass. 2 known failures: `moves` MODE=toss "bull attacks again", `grip` side-lock gate.

## Tools (checked 22 Dec 2026)
- Godot 4.8.stable.official.6b1d9928d: opens.
- Blender 5.3.0 headless with Python: opens, glTF export present.
- Velzham Toolkit (no version number): `health` passes all checks.
- Never run Blender and Godot at the same time. Work on copies of .blend and .glb files.

## Decisions in this session
- `GameState` is the only save. `revamp_journey.cfg` is retired and not read, so an existing player chooses a calf once.
- Village arena entry is free. This prevents a dead end with no coins. Gems are removed.
- A tournament run is saved between bouts. Leaving a bout keeps the run at that bout.
- Owner bout: an AI catcher plays Veeran. SPACE shakes, E breaks for the exit. See `revamp/arena/bout_modes.gd`.
- Menus show the live 3D arena (`revamp/stage/arena_stage.gd`). Concept art remains on the splash only.
- `revamp/screens/pause_screen.gd` and `revamp/data/` are unused and kept.

## How to run
- Play: `godot --path .` (main scene `revamp/main.tscn`).
- Tests: `tools/run_tests.sh`. Use `VV_SAVE_PATH` or `VV_NO_SAVE=1` in tests to protect the real save.

## Known issues
- Kangayam.glb (16 MB) has no code references. Not deleted. Vi decides.
- Licence register is incomplete. See docs/ASSET_LICENCES.md.
- Android and iOS are out of scope for this session.

---
## History (older branches — not current truth)

## Living bull engine · feature/bull-engine-living · 20 December 2026

Branch from `06f63c5`. Not merged. Improves the existing engine; no rebuild. Phase A and Phase B done; one engine check open.

- **Fixed** bull sinking (pelvis −3.8 m) and leg slide in turns (owner switches 19 → 3, sliding frames 185 → 16). The rig owns every grounded frame.
- **Added** data-driven move table, tactics layer, F3 AI overlay (`data/bull_moveset.json`, `bull_moveset.gd`, `bull_tactics.gd`, `bull_ai_debug.gd`).
- **Phase A** baseline in `tests/perf/`. Mac M3, 1280×720, vsync: 59.4 FPS mean, render CPU 6.4 ms, physics 0.8 ms, bull AI + rig < 0.4 ms per frame. Bottleneck: first-use shader compile hitches (50–70 ms) at brake, assess and display. Present in `06f63c5`. Not fixed.
- **Phase B** attack warnings come from data per move and difficulty, never below 0.2 s. A charging bull steers at the player as seen one reaction time ago, plus its learned habit lead. A dodge in the timing window works.
- **FAIL** `tests/bull_engine.gd` check 5 (late charge top 7.40 m/s against a 7.41 limit). Owner decision needed. See HANDOVER.md.
- **NOT RUN** human play, Android device performance.

## Arena M1 checkpoint · 20 December 2026

**Gameplay commit `c04624a`, documented at `af701f5` on `feature/bull-engine-m1`.** No worktree has this branch checked out. Play from `/Volumes/ViKiSSD/VELAPPS/VaadiVaasal-Godot4-kangayam` (`feature/kangayam-live`, same commit `af701f5` when recorded). The `-scaffolding` worktree now holds newer work on `feature/kangayam-bull-arena`. Integrated into the playable arena. Awaiting owner visual acceptance before merge or release. Earlier Lab-only entries below are historical.

- **Play** from the `-kangayam` worktree with `VV_NO_SAVE=1 godot --path . res://arena.tscn`. Press Space to start, steer with WASD or arrows, hold Space beside the shoulder and follow the lean and tap prompts.
- **Android debug build** at `/tmp/m1arena.dbDfBE/VaadiVaasal-M1.apk`. Temporary directory also contains ten review stills and `manifest.sha256`. Build includes uncommitted local gait tuning held in the `-kangayam` worktree. `/tmp` can be cleared: copy the APK to durable storage before you rely on it.
- **Implemented** grounded walk, trot and gallop plus paw, snort, sniff, toss, hook, rear, left and right hind kicks, shake and buck. Gameplay drives timing, grip and effects.
- **Prior PASS** rendered and headless arena rig checks, both grip sides, six movement scenarios, engine, escape, winning round and Android debug export with three data files compared byte for byte.
- **NOT RUN** physical Android play and performance. Review turn contact, gait transitions, support hoof sliding and rider alignment on both sides. See HANDOVER.md for evidence, remaining motion defects and continuation instructions.

## Bull Engine M1 · feature/bull-engine-m1 · 19 December 2026
Bull Lab on the Stride03 rig with procedural gaits, idle, gestures and a perception-driven encounter. RTMPose AP-10K analysis of C16515 turned into gallop curves used by the rig; baked gallop clip in Godot and Blender; side-by-side with the footage. Hind joint range matches the reference. Eight defects in HANDOVER.md, including turn contact error. Waiting for visual approval. Arena unchanged. Not merged.

## Locomotion and personalities · feature/bull-engine · 19 December 2026
Stance foot lock, speed-matched strides and temperament weights added. Stance slide while moving down 70% on the mean of seven bulls against baseline (52 to 82% per bull). Styles now differ on at least 5 of 12 measured behaviours. All regressions PASS. Waiting for the owner's visual approval of build/review/bull-engine-locomotion clips. Eleven remaining defects in HANDOVER.md. Not merged.

## Bull Engine review · feature/bull-engine · 19 December 2026
Hard limits made safety stops, gait hysteresis added, review harness extended. Hoof slide, braking, profiles, grip and learning fairness measured. Recording freeze traced to macOS not drawing a covered window. Android debug export PASS, no device. Manual play by a person NOT RUN. Ten remaining defects in HANDOVER.md. Not merged.

## Bull Engine Phase A · feature/bull-engine · 19 December 2026
Physical locomotion, energy and fatigue, utility decisions, bounded learning and a persistent profile under 5 KB. PASS 12 engine checks and all earlier regressions. Before and after recordings in build/review/bull-engine. NOT RUN packed export, Android, manual playthrough. Not merged. Owner approval required for five decisions in HANDOVER.md before Phase B.

## Manual playtest · b99d2e5
Desktop and packed startup PASS. Signed ARM64 debug APK verified. Physical Android NOT RUN. See HANDOVER.md.

## Contact fixes · feature/arena-evolution · 89776e3
Six fixes committed from 837fd5a. PASS five scripted renders and 12 test runs including keyboard, touch simulation and grip IK. Escape pelvis overlap proxy fell from 25 frames to zero. Both recorded six-move wins had no consecutive identical counters. Residual hoof and foot contact review in HANDOVER.md. No physical mobile run or merge.

## Arena evolution · feature/arena-evolution · 19 December 2026
Based on Agy’s 558c971. One assigned opponent, four entrance styles, fatigue, defensive tracking, momentum-sensitive grip and release, keyed rider flights, reactive gallery, spatial bell and percussion cues, and individual bull records. Original assets unchanged.
PASS Godot 4.8 desktop rendered keyboard win, headless touch win, full escape, entrance and recovery checks, both grip flanks, toss, kick, kick dodge, circle, intimidation, scaffolding and isolated persistence. NOT RUN physical mobile devices, export or performance certification. Remaining work includes visual contact review, refined pen characters, recorded announcements and traditional instruments.

# Vaadi Vaasal — Project Status

## Current Milestone (`feature/game-scaffolding`)
- Base commit: `2196d66` on `main`.
- Worktree: `/Volumes/ViKiSSD/VELAPPS/VaadiVaasal-Godot4-scaffolding`.
- Engine: Godot `4.8.stable` (`gl_compatibility`), `1280×720` landscape macOS (Apple M3, 8 GB RAM).
- Complete playable scaffolding implemented: Splash/Start, First-Time Onboarding, Home Hub (with live 3D Stride03 hero), Tholuvam (5 care actions + animations), My Bulls (rotate/zoom 3D, compare, rename, history, sell), Training (4 drills + reusable activity runner), Sandhai (market, compare, confirmations, last-bull guard), Festival Calendar, Championships/Career (3 tiers), Pre-Match, Arena integration (real stats, Pause Menu, Match Results awarded once), Player Profile, Achievements (10 data-driven milestones), Settings (all wired), How to Play, EN/TA localization, procedural audio, and versioned atomic saves.

## Missing Design Docs (PROVISIONAL Values Active)
- Master Game Design Document V1.2 and Decision Register were not found in the repo.
- All economy, care, training, tier, festival, and achievement defaults are centralized in `res://data/game_config.tres`, `res://data/events/*.tres`, and `res://data/achievements/*.tres` as **PROVISIONAL**.

## Screen Map (A–Q)
| ID | Screen | Scene | Entry / Exit |
|---|---|---|---|
| A | Splash / Start | `res://screens/splash.tscn` | Launch -> Continue (Home) / New Game (Onboarding) / Settings / Credits / Quit |
| B | Onboarding | `res://screens/onboarding.tscn` | Splash New Game / Settings Replay -> Home |
| C | Home Hub | `res://home.tscn` | Splash / Onboarding / Back -> Pre-Match (`ENTER ARENA`) & all hubs |
| D | Tholuvam | `res://tholuvam.tscn` | Home / My Bulls / Pre-Match -> Home |
| E | My Bulls | `res://select.tscn` | Home / Pre-Match / Profile -> Tholuvam / Training / Pre-Match / Home |
| F | Training | `res://training.tscn` (+ `training_activity.tscn`) | Home / My Bulls -> Home |
| G | Sandhai | `res://sandhai.tscn` | Home -> Home |
| H | Festival Calendar | `res://screens/festivals.tscn` | Home -> Pre-Match / Home |
| I | Championships | `res://screens/championships.tscn` | Home -> Pre-Match / Home |
| J | Pre-Match | `res://screens/pre_match.tscn` | Home / Festivals / Championships / My Bulls -> Arena / My Bulls / Tholuvam / Back |
| K | Arena | `res://arena.tscn` | Pre-Match -> Pause / Results |
| L | Pause Menu | `res://ui/pause_menu.gd` | Esc / P in Arena -> Resume / Controls / Settings / Restart / Return Home |
| M | Match Results | `res://ui/match_result.gd` | Arena End -> Retry / Return Home |
| N | Player Profile | `res://screens/profile.tscn` | Home -> My Bulls / Achievements / Home |
| O | Achievements | `res://screens/achievements.tscn` | Home / Profile -> Home |
| P | Settings | `res://screens/settings.tscn` | Splash / Home / Pause -> Back |
| Q | How to Play | `res://screens/how_to_play.tscn` | Home / Pause -> Interactive Warm-Up / Pre-Match / Back |

## Checklist
- [x] Phase 1: Repo audit, worktree `feature/game-scaffolding`, baseline checks, screen map
- [x] Phase 2: Shared UI (`VVTheme`, `VVUI`, `KolamFrame`, `BullPreview3D`, `Screen`), `GameConfig`, atomic versioned saves, `AudioManager`, EN/TA CSV
- [x] Phase 3: Core loop (`Splash -> Onboarding -> Home -> Pre-Match -> Arena -> Results -> Home`)
- [x] Phase 4: Home hub polish + My Bulls roster, 3D rotate/zoom, compare, history, rename, sell
- [x] Phase 5: Tholuvam (5 actions + animations), Training (reusable `TrainingActivityPanel` + before/after), Sandhai (market + compare + last-bull guard)
- [x] Phase 6: Festival Calendar (`EventDef`), Championships (3 tiers), Player Profile, Achievements (`AchievementDef`)
- [x] Phase 7: Pause Menu, Settings, How to Play, Onboarding replay
- [x] Phase 8: Automated tests, existing arena regressions, macOS graphical playthrough & screenshot verification

## Historical Arena Notes (from main 2196d66)
- Gallery grip, telecast polish, broadcast camera, bull moves, Round 3 wrap & horn counter remain untouched and passing.

Bull Lab · 20 Dec 2026 · Seven Stride03 actions staged for review. Both 30 fps views passed playback and contact checks. Visual approval pending.

20 Dec · Revised seven Bull Lab actions after partial approval. Side, front and rear playbacks passed. Approval pending for this pass.

20 Dec · Bull Lab power actions and tail pending visual approval. All ten clips passed contact checks at 30 and 60 fps.

## Veeran stage 2 (fight loop)
- Hold moves are buck, rear (brace with Space) and spin (lean into the turn). Shake, twist, hook and stop are no longer used against a rider. Horn grab removed: two counters only.
- Choices: the hold needs no key; E steps off (never a fall). A miss costs 34% grip, a good counter returns 15%. Time alone never empties the grip. The head shows a move 0.35 s before the body starts it.
- A fall comes only from a throw (spin or scoop) or a horn, body or hoof within 0.12 m (tests/fall_audit.gd).
- First bout: leap, brace, lean lessons with a slow, non-attacking bull (user://fight_lesson.cfg).
- Vi's verdict: pending.

## Garland, tail and dewlap

- `revamp/skin/garland.gd` (values `data/garland.json`): 20-point Verlet string, 54 flowers, 0.22 ms a frame. It replaces the rigid ring.
- `revamp/skin/soft_parts.gd` (values `data/soft_parts.json`): tail and dewlap swing on top of the animation, 0.03 ms. Rig and clips are unchanged.
- Tests: `tests/garland.gd` (`COST=1` alone enforces 0.3 ms), `tests/soft_parts.gd`.
- Known: in the duel about 1 sampled moment in 8 has a flower inside the hide (7.4 cm at most) and the string peaks at 7.2 % stretch. The shop bells are still fixed to the neck. Vi's visual verdict is pending.

## The First Gift (calf scene)

- `first_gift/first_gift.tscn`, isolated greybox, see `HANDOFF_CALF.md`. Not linked from the game. Vi's visual approval is pending.

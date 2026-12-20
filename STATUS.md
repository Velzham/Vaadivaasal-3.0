# Vaadivaasal 3.0 — Current Status (single source of truth)

Updated 21 December 2026. Everything below the "History" heading is an
append-only log from older branches/worktrees — do not treat it as current.

## What this repo is
- `Velzham/Vaadivaasal-3.0`, cloned from `VaadiVaasal_GD2` branch
  `codex/bull-reaction-grass-training` @ `06d0d4f` (now `main` here).
- Local worktree: `/Volumes/ViKiSSD/VELAPPS/VaadiVaasal-3.0` on Katana.
- Godot 4.8, GDScript, `gl_compatibility`, 1280x720, 120 physics ticks/sec.
- Goal: consolidate, do not rewrite. Audit: three parallel systems (arena
  BullAI/Brain/Tactics in px, lab BullMind/Motor in metres, motion lab)
  held together by `arena.gd` (1,869 lines). P1 will split arena, add
  enums/InputMap/units, and merge-or-freeze the lab stack.

## Current branch
- `fix/p0-consolidation` (P0: test exit codes + runner, arena startup race,
  clip/asset guards, export presets incl. licences + iOS, this STATUS top).

## How to run
- Play: open in Godot 4.8, main scene `screens/splash.tscn`.
- Tests: `tools/run_tests.sh` (imports first, sets `VV_NO_SAVE=1`, real exit
  codes; capture harnesses bull_review/visual_playthrough/perf_baseline are
  skipped unless named explicitly; bull_dummy is a helper, not a test).
- Fresh clones must import once (`godot --headless --path . --import`) or
  `class_name` types fail to parse in tests.

## Known issues / decisions needed
- **Kangayam.glb (16 MB) has zero code references**; the game loads
  Stride03.glb (29 MB) and export excludes `Kangayam*`. DECISION NEEDED
  (Vi): is Kangayam the future hero mesh (plan swap + rig/clip verification)
  or dead weight (remove + duplicate textures)? Not deleted in P0.
- Fatigue check 5 (`tests/bull_engine.gd`): historically failing on
  `feature/bull-engine-living` (late charge top 7.40 vs 7.41 limit);
  PASSES on this branch (P0 run 21 Dec 2026: tired top 6.8 m/s, charge
  tops 8.1 -> 7.1 m/s). No tuning changed.
- P0 suite 21 Dec 2026 (`tools/run_tests.sh`, Godot 4.8 headless):
  19 pass, 2 fail, 1 helper + 3 capture harnesses skipped.
  Pre-existing failures on `main` @ 06d0d4f (verified with and without P0
  arena changes): `moves` MODE=toss "bull attacks again"; `grip` both
  flanks (metrics in range; horn_samples/side_lock gate fails — investigate
  in P1, do not loosen silently).
- 50-70 ms first-use shader hitches (prewarm is P1).
- Human play + physical Android/iOS performance NOT RUN.
- Export: Android + iOS presets; licences/ now included; tests/build/tools
  and lab scenes/review excluded. NOTE: `bull_lab/bull_rig.gd`,
  `bull_params.gd` and motion_lab pose/profile scripts ARE used by the game
  (class_name / .tres references) and must stay in export until P1 moves them.
- Licence register incomplete: only Quaternius CC0 on file; TRELLIS clips,
  Veeran, Stride03/Kangayam origin and fonts need records before release.
- Provisional economy/design values; throw/hold rules OPEN (arena.gd).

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

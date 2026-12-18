# Vaadi Vaasal — Project Status

## Verified Baseline
- Branch `feature/game-scaffolding` branched from `main` at `2196d66` (`gameplay/gallery-grip`).
- Worktree: `/Volumes/ViKiSSD/VELAPPS/VaadiVaasal-Godot4-scaffolding`.
- Engine: Godot `4.8.stable` (`gl_compatibility`), target macOS Apple M3 8 GB, `1280×720` landscape.
- Baseline checks PASS: `tests/cam.gd`, `tests/grip.gd` (SIDE=1), `--import`.
- Existing arena (`arena.gd`, `broadcast_cam.gd`, `gallery.gd`, `bull_*`, `arm_ik.gd`, `touch_ui.gd`, `Stride03.glb`, `Veeran.glb`) preserved.

## Missing Design Docs (PROVISIONAL Values Active)
- Master Game Design Document V1.2 and Decision Register were not found in the repository.
- All economy, tier, event, and achievement numbers are kept in `res://data/game_config.tres` and `res://data/events/*.tres` as **PROVISIONAL** values based on existing `game_state.gd`, `training.gd`, `tholuvam.gd`, and `sandhai.gd`.

## Screen Map (A–Q)
| ID | Screen | Scene | Entry / Exit |
|---|---|---|---|
| A | Splash / Start | `res://screens/splash.tscn` | Launch -> Continue (Home) / New Game (Onboarding) / Settings / Credits |
| B | First-Time Onboarding | `res://screens/onboarding.tscn` | Splash New Game / Settings Replay -> Home |
| C | Home Hub | `res://home.tscn` | Splash / Onboarding / Back from all hubs -> Enter Arena (Pre-Match) or sub-hubs |
| D | Tholuvam (Cattle Shed) | `res://tholuvam.tscn` | Home / My Bulls -> Home |
| E | My Bulls (Roster & Detail) | `res://select.tscn` | Home / Pre-Match -> Tholuvam / Training / Home |
| F | Training | `res://training.tscn` (+ `training_activity.tscn`) | Home / My Bulls -> Home |
| G | Sandhai (Market) | `res://sandhai.tscn` | Home -> Home |
| H | Festival Calendar | `res://screens/festivals.tscn` | Home -> Pre-Match / Home |
| I | Championships / Career | `res://screens/championships.tscn` | Home -> Pre-Match / Home |
| J | Pre-Match | `res://screens/pre_match.tscn` | Home / Festivals / Championships -> Arena / My Bulls / Tholuvam / Back |
| K | Arena | `res://arena.tscn` | Pre-Match -> Pause / Results |
| L | Pause Menu | `res://ui/pause_menu.gd` (in Arena) | Esc / P in Arena -> Resume / Controls / Settings / Restart / Home |
| M | Match Results | `res://ui/match_result.gd` (in Arena) | Arena End -> Retry / Home |
| N | Player Profile | `res://screens/profile.tscn` | Home -> My Bulls / Achievements / Home |
| O | Achievements | `res://screens/achievements.tscn` | Home / Profile -> Home |
| P | Settings | `res://screens/settings.tscn` | Splash / Home / Pause -> Back |
| Q | How to Play | `res://screens/how_to_play.tscn` (+ Pause inline) | Home / Pause -> Back |

## Scaffolding Checklist
- [x] Phase 1: Repo audit, worktree `feature/game-scaffolding`, baseline verification, screen map
- [ ] Phase 2: Shared UI framework, `VVTheme` + fonts + localization, `GameConfig` Resource, versioned atomic `GameState` save/load, `AudioManager`, `BullPreview3D`
- [ ] Phase 3: Core loop (Splash -> Onboarding -> Home -> Pre-Match -> Arena -> Results -> Home)
- [ ] Phase 4: Home polish, My Bulls roster, detail, 3D rotate/zoom, compare, rename, sell
- [ ] Phase 5: Tholuvam (5 care actions + animations), Training (4 drills + activity framework + before/after), Sandhai (market + compare + confirmations)
- [ ] Phase 6: Festival Calendar (`EventDef` Resources), Championships/Career (3 tiers), Player Profile, Achievements (`AchievementDef` Resources + live toasts)
- [ ] Phase 7: Pause Menu, Settings (all wired), How to Play, Onboarding polish
- [ ] Phase 8: Full macOS playtest, screenshots in `/Volumes/ViKiSSD/Production/`, automated tests, `STATUS.md` & `HANDOVER.md`

---
## Historical Arena Milestones (from main 2196d66)
- Gallery grip (`gameplay/gallery-grip`), Telecast polish (`feature/gallery-framing`), Broadcast camera & bull power (`feature/broadcast-cam-vfx`), Bull moves (`feature/bull-moves`), Round 3 wrap & horn counter: preserved on `main`.

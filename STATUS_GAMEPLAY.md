# Gameplay branch status (`revamp/gameplay`)

Design law: `docs/GAMEPLAY_SPEC.md`. `STATUS.md` belongs to the arena session.

## Audit at `2b42f60` (22 Dec 2026)
| # | Where | Placeholder, stub or dead end | Slice |
|---|---|---|---|
| 1 | Grazing field | Stat cards and "Choose" buttons. No mature bull, naming or walk home | A |
| 2 | Home | No Tholuvam. Daily quest (daily reward) and training energy are not in this build | A |
| 3 | Care | `perform_care` works but no reachable screen uses it | A |
| 4 | Sandhai | Buys by list index: a double press can buy the next bull. An emptied market refills on relaunch | A |
| 5 | Rewards | Guard is one runtime flag. It is not saved and has no ID | A |
| 6 | Save | Several saves inside one event. A crash between them can split a reward | A |
| 7 | Arena result | No `winner`, `grip_metres`, `jumps_survived`, `failed_counters` | A (adapter) |
| 8 | Gear | Grip Wraps and Signal Towel are bought and give an arena edge | A |
| 9 | Training | Gives XP and levels | C |
| 10 | Pre-bout screen | Shows the opponent's name, temper and stats | C |
| 11 | Old screens (`screens/`, `home.gd`, `tholuvam.gd`, ...) | Unreachable. Kept | - |
| 12 | `pause_screen.gd`, `revamp/data/` | Unused. Kept | - |
| 13 | Music | No track exists. Silent | - |

No visible button on the reachable screens was found without a handler (code reading, not a click test).

## Choices (one line each)
- `choose_calf` stays the router key for the first morning, because `game_state.gd` and the arena already route to it.
- The morning field is a new class on top of `GrazingStage`. No stage, arena or rig file is edited.
- Daily quest removed and gear perks neutral: spec 1 and 3 do not allow daily rewards or a bought edge.
- `Career.player_wears()` answers no, so the arena's own gear bonus is off without an arena edit.
- The gift is given at the touch, not at the name. A relaunch continues at the name or on the walk.
- An older save is copied to `save.json.v<N>` before its first upgrade to schema 3.
- The test runner now runs tests side by side, stops at once on a compile error, and never reads the real save.

## Missing hooks
| Hook | Needed from |
|---|---|
| `won`, `reason` as contract fields `winner`, `reason`, `grip_metres:float`, `jumps_survived:int`, `failed_counters:int` in the dictionary for `Career.finish_bout()` | `arena.gd show_result()` |
| Win rules of spec 4 (15 m, 30 s, 3 jumps, 3 failed counters). The arena still uses 6 resistance moves | arena session |
| Eye opening and breathing camera for the first morning: no clip or method | camera / player |
| Calf nudge: no clip in `bull/clips_trellis.glb` | animation |
| Snort sound: no audio file exists. The bull only plays the `snort` clip | audio |
| Field ambience: no audio file exists | audio |
| Phone haptics: `Input.vibrate_handheld`, not in the Mac build | mobile |

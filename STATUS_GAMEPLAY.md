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
- A script error now fails the gameplay, loop and screen tests. Before, it could end a test early and still show PASS.
- The test runner now runs tests side by side, stops at once on a compile error, and never reads the real save.

## Missing hooks
| Hook | Needed from |
|---|---|
| `R` and pause > Restart replay a ranked bout from the start. A losing player can retry before a result exists. Needed: a `ranked` check on both, or signal `ArenaMatch.abandoned` | `arena.gd _input()`, pause menu |
| **Defect:** a bout can go on without an end. Veeran stood still in the corner (830, 490); the bull stayed near (812, 425) and knocked him down 52 and 56 times in 155 s. Seen in 2 of 12 idle bouts. Needed: a time limit in `match_rules.json`, or the bull leaves after a number of charges | `bull_brain.gd`, `match_rules.gd` |
| `horn_counters_hit:int`, `knockdowns:int` in `ArenaMatch.result`. Without them the Horn Counter badge cannot be won and stars use failed counters | `arena_match.gd` |
| `BullProfile.from_record()` works out its own agility and ignores `agility:int` and `fatigue:int` of the record | `bull_profile.gd` |
| No agility lesson in the arena. Pole Weave runs on the menu stage instead | `bout_modes.gd` |
| Arena event text for Tamil: the HUD is English only | arena session |
| Eye opening and breathing camera for the first morning: no clip or method | camera / player |
| Calf nudge: no clip in `bull/clips_trellis.glb` | animation |
| Snort sound and field ambience: no audio files | audio |
| Phone haptics: `Input.vibrate_handheld`, not in the Mac build | mobile |

Closed by `511293f`: contract fields, win rules of spec 4, bull name in the arena HUD, F3 panel in release builds.

## Slice B choices
- An animal keeps `seed` and `nat` (inborn values) for life. `up` holds the learned share for each stage. Shown values are always worked out from both (`gameplay/animal.gd`).
- Current values of an animal from an older save become its nature, so nothing drops.
- Care points are gone (energy system). Each kind of care works once a day for each animal.
- Growth: milestones plus a season turn (4 game days), then the player decides. A calf learns most, so growing early is a real choice.
- The free grown bull is already well raised. Over 40 careers the two routes end at body 72.0 and 72.1.
- Only Kangayam is offered: it is the only breed with a model. Pulikulam, Bargur and Umblachery are in the config with `asset: false`.
- A saved animal is about 1.4 KB after a whole life, above the 1 KB target, mostly history text.

## Slice C choices
- Matches as Veeran cost nothing to enter. Only tournaments have a fee.
- The opponent is fixed when the ticket opens. The ticket and the shuffled queue are saved, so quitting or relaunching gives the same bull.
- Lessons give no XP and no reputation. The first lesson of a kind each day teaches fully, the second 40%, later ones 10%.
- Stars: the win, no failed counter, a grip of 12 s or more.
- `MatchContract.begin()` opens the arena through `ArenaMatch`. `GameState.on_match_finished()` receives the result. The ledger reference `match:<ticket>` pays it once.
- Drills still use the older arena path, because `ArenaMatch` has no drills.

## Slice D choices
- An owner registers and then does nothing. "Send My Bull" as a live bout is gone. The arena's owner mode is kept and unused.
- A registration freezes six attributes and fatigue, with a seed. The result is worked out after Veeran's next finished bout, with the numbers of `data/match_rules.json`.
- Every simulated result is labelled as simulated on this computer.
- One tournament format: 8 catchers, 3 knockout rounds. A quit keeps the round and the bull.
- Bull badges give coins only. They do not raise Veeran's level or reputation.
- Old ladder badges that were won stay. Those that can no longer be won are not listed as goals.

## Save schema 3 (additions)
- `ledger {seq, refs, recent}`; `profile.gift`; `food`.
- Bull: `uid, seed, nat, up, stage, pot, train, fatigue, rec {open, at{arena: m, w, form}}, lessons, memories, streak, raised`.
- `career`: `run {id, arena, mode, bout, seed, opp}`, `rec`, `queues`, `met`, `fate`, `streak`, `best_streak`, `strong_wins`, `drilled`, `regs[]`, `cup`, `cups_won`, `bull_streak`, `homegrown`.
- Missing keys get defaults, so a save from slice A or B loads.

## Slice E choices
- Two more lessons: Call and Follow (bond, attention) and Guard the Hump (awareness, defence, turning). Pole Weave covers directional movement. All three run on the menu stage through `LessonScreen`.
- Ropes and horn paint are worn one in each slot. They have no effect on any value.
- Hook: ropes and paint show on the menu stage only. For the arena, `arena.gd` must call `Ornaments.dress(bull, record)` after `Wardrobe.dress_bull()`.
- Whistle and childhood bell sounds do not exist. A call uses the menu confirm sound.

## Commits
| Slice | Commit |
|---|---|
| A | `717c162` |
| B | `99d5cfb` |
| C | `21b589d` |
| Merge of `511293f`, adapter | `2929000`, `91b8f6b` |
| D | `f77ca5f` |
| E | the commit that adds this row |

## Tests (22 Dec 2026, after slice E)
PASS: gameplay_a, gameplay_b, gameplay_c, gameplay_d, gameplay_e, revamp_screens, save_persistence, scaffolding_checks, full_loop win, loss, drills, market, relaunch.
One real win (`grip_metres`, 15.0 m) and one real loss (`left_zone`) went through the arena: all six fields arrived and each paid once.
NOT RUN: the arena session's own rig and movement suites on this branch, play by a person, frame rate, a Mac export.
The real save has the same checksum as before slice A.
Tamil texts are written by Claude. A Tamil reader has not checked them.

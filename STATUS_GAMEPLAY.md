# Gameplay branch status (`revamp/gameplay`)

Design law: `docs/GAMEPLAY_SPEC.md`. `STATUS.md` belongs to the arena session.

## The duel (`veeran/stage4-duel`, 23 Dec 2026)
- `duel.gd` owns the bull from the gate to the catch, and again after a throw. Tuning: `data/duel.json`. `bull_brain.gd` keeps gate, exit and calm.
- Acts: watch, show (paw, root, stomp, toss), tell, launch, charge, brake, whip, hook, kick, swing, prowl.
- The hump opens for 1.15 s after a charge dodged less than 0.6 s before it passed, and 0.7 s after a dodged hook. Any other leap fails.
- `bull/duel_clips.res`: pawing, rooting, stomp_right from 2.0 (`tools/bake_duel_clips.gd`). Left out: grounding, the head folds under the chest. Rooting plays only its first part, for the same reason.
- Hold: Space only since this stage. The text below on push and arrow is replaced.
- The older hunt in `bull_brain.gd` runs only in tests (`use_duel=false`) and the sprint and care drills. Remove it after approval.
- Test: `tests/duel.gd` (bots with key events). App: preset "macOS duel test". `-- --keytest` checks every key inside the app.
- A bout that Veeran never catches now ends by the 180 s clock, because the bull no longer leaves by itself.
- Next: Vi judges the feeling.

## The hold (`veeran/stage3-struggle`, 22 Dec 2026)
- `struggle.gd` owns the hold. Rhythm: tell 0.5 s, move 1 s, calm 1 s. Two linked moves only after move 4. Tuning: `data/struggle.json`.
- One rule: push the way the bull goes (`way`, fixed for the whole move). It drives balance. Balance drives his body and the grip. Space saves grip and burns his arms.
- Each move ridden well tires the bull: slower, weaker, heavier breath.
- First 3 holds teach push, grip, both (`fight.gd`). The arrow and SPACE return after two falls under 4 s.
- `hold_pose.gd` plays bull clips in step with the path. `launch_reversal` comes from VaadiVaasal-2.0 `b75bab2` (`tools/bake_launch_reversal.gd`).
- Win limits are unchanged. Hold test app: preset "macOS hold test". R starts again. It ignores the win limits and saves nothing.
- The older hold code in `bull_brain.gd` runs only in brain tests. Remove it after approval.
- Open: `failed_counters` is always 0, so `career.gd` always gives that star.
- Next: Vi judges the feeling.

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

## Ranked bout protection
- Closed by `faa23be`: no restart in a ranked bout, 3 minute limit, pinned rider, `quit`.
- `MatchContract.begin()` is the only start of a ranked bout. It saves `run.live = true` just before the arena opens. `Career.finish_bout()` accepts a result only for a live ticket.
- `Career.recover_bout()` runs at launch. A live ticket without a result becomes one loss with reason `quit`, and the queue moves on. PLAY then opens the report.
- A quit pays no coins and no XP, and it does not bring the results of registered bulls. Otherwise quitting would earn 40 coins each time.
- `tests/gameplay_f.gd` kills the real game process inside a bout and starts it again.

## Commits
| Slice | Commit |
|---|---|
| A | `717c162` |
| B | `99d5cfb` |
| C | `21b589d` |
| Merge of `511293f`, adapter | `2929000`, `91b8f6b` |
| D | `f77ca5f` |
| E | `f99f555` |
| Merge of `faa23be` | `6583cab` |

## Tests (22 Dec 2026, after the merge of `faa23be`)
PASS: gameplay_a to gameplay_f, revamp_screens, save_persistence, scaffolding_checks, full_loop win, loss, drills, market, relaunch.
PASS: arena_match, arena_escape, arena_rig, bull_engine, bull_ground, bull_kick_plan, bull_motion_lab, bull_moveset, bull_pacing bold and calm, bull_personality, bull_reaction, bull_spin, bull_strikes, bull_tactics, bull_turn_legs, cam, character_skin, evolution, fresh_bull, grip and rig_catch on both sides, moves toss, player_feet, rig_bull, rig_player, round_catch.
`arena_escape` changed: it expected the older start path to record a ranked result. It now starts through `ArenaMatch.begin()`. The escape itself never failed.
`bull_pacing` calm at seed 3 is a known failure on the arena branch. On this branch it passed 6 of 6 runs. The cause of the difference is not known, so it is not called fixed.
NOT RUN: play by a person, frame rate, a Mac export.
Tamil texts are written by Claude. A Tamil reader has not checked them.

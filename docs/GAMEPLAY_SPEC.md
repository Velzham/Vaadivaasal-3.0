# Vaadivaasal: Gameplay Spec

Design law for branch `revamp/gameplay`. Read sections 1-4 before starting.
Read other sections only when a slice points to them.
**[D]** marks a default chosen to fill a gap; Vi may change it.

## 1. Goal and slices

A complete, offline, playable Mac build around the existing arena
(Godot 4.8, MacBook M3, 8 GB RAM). Pongal demo: feature freeze 11 Jan 2027,
release 14 Jan 2027.

Build in this order. Each slice must be playable, tested and committed before
the next starts. Do not stop between slices.

| Slice | Deliver | Sections |
|---|---|---|
| A. Thin full loop | Splash > touch an animal > name > lead home > home > one training > arena > result > coins > Sandhai buy/sell > save > relaunch | 5, 6, 12 |
| B. Animals | Nature and nurture, care, growth, full pricing | 7, 8 |
| C. Competition | Hidden opponent queue, post-match report, three arena tiers, qualification, three training activities | 9, 10 |
| D. Career | Bull registration, one tournament format, badges, stars, levels | 11 |
| E. Only if A-D work | Remaining training, full cosmetics, calling and following, decoration | 8, 9 |

Not in this build: online play, backend, accounts, Android, new tools, ads,
premium currency, real-money purchases, energy systems, daily rewards.

## 2. Workspace rules

Work only in the `VaadiVaasal-3.0-gameplay` folder. Commit locally; Vi pushes.

**Do not edit** bull, player/Veeran, animation, rig, mesh, catch/grip, camera
or arena files, or protected assets. Another session owns them. Use public
interfaces, signals and adapters. If a hook is missing, log the exact signal,
method, parameter or field in `STATUS_GAMEPLAY.md`. Never bypass, copy or
replace the arena.

- Do not edit `STATUS.md`. Keep progress in `STATUS_GAMEPLAY.md`: audit, done,
  save schema, test results, missing hooks, commit hashes.
- Avoid editing `project.godot`. If unavoidable, commit it separately.
- No deleting assets or screens, no spending, no new dependencies, no
  unrelated refactoring.
- `docs/ART_BIBLE.md` is law for visuals. Colours through theme tokens only.
- Make reversible choices yourself and log each in one line.
- If a fix fails twice, use the simplest working fallback, log it, move on.
- Do not re-read unchanged files.

**Heavy app lock.** Before any Godot or Blender run, including headless:
`mkdir /tmp/vaadi-heavy.lock`. If it fails, keep coding and retry later; after
20 minutes, ask Vi. Afterwards, including on failure, run
`rmdir /tmp/vaadi-heavy.lock`. Never remove another session's lock.
Batch tests: one headless run per slice where possible.

**Save safety.** Both project folders share Godot's save location. All testing
uses a separate test save. Never read-modify, reset or migrate the real save
during tests.

## 3. Design anchors

1. **The first gift.** The game opens with an emotional bond, not a menu. The
   first animal is the only free one, ever.
2. **The arena defines your worth.** Only arena results create reputation.
   Training builds ability; competition builds reputation. Nothing bought
   gives reputation, eligibility, victory or a competitive edge. No XP grind.
   Veeran and each bull have separate careers.
3. **இயற்கையும் வளர்ப்பும் (nature and nurture).** Every bull has a permanent
   nature and a learned upbringing. Nature is never erased.
4. **Fate and skill.** களம் உன் தேர்வு. காளை உன் விதி. வெற்றி உன் திறமை.
   Before the match, mystery. During it, instinct. After it, knowledge.
5. **Endurance and survival.** One Veeran against one bull. The bull wants
   freedom; Veeran must hold on.

## 4. Match contract

The arena session implements these rules. This branch only consumes results.

**Veeran wins** by any one: valid hump grip for 15 metres; valid hump grip for
30 seconds; 3 qualifying jumps survived with the grip held.

**Bull wins** by any one: leaving the legal zone; breaking an established grip;
3 failed power-move counters by Veeran. Veeran is then down and the bull
escapes.

Bucks and rears are the power moves. Jumps survived and failed counters are
separate counts. Ordinary defensive moves count as neither.

```
in:  bull_profile, arena_id, ranked
out: winner, reason, grip_seconds, grip_metres, jumps_survived,
     failed_counters
```

Use one adapter with these exact names. Until the real interface is merged,
the adapter consumes whatever the arena already returns. Show a missing value
as "not recorded"; never invent it.

## 5. First run

Veeran wakes in a field at morning, first person, nudged by a calf. Two calves
with different personalities are nearby. A mature bull grazes further away; a
directional snort is the only hint. No menu, marker, statistics or instruction
reveals him.

The first animal deliberately touched becomes the gift. The others return to
the herd. This happens once and survives relaunch.

- **Calf:** name > lead home > groom > feed > bond > grow > train > Local
- **Mature bull:** name > lead home > build trust > introductory training > Local

Both routes have equal long-term potential.

[D] Slice A uses a simple working version with existing cameras and
animations. Log these as hooks: eye opening, breathing, calf nudge, phone
haptics. Keep the ambience and snort if suitable audio already exists.

## 6. Home

Keep the existing visual direction. Four main destinations:

1. தொழுவம் (Tholuvam)
2. பயிற்சிக்களம் (Training ground)
3. சந்தை (Sandhai)
4. வாடிவாசல் (Arena)

Career, settings and secondary features must not clutter this screen. Every
visible control works. No fake statistics, dead buttons or false progress.

## 7. Animals

**Identity (permanent):** unique ID, name, breed, nature seed, appearance IDs.

**Attributes:** strength, speed, stamina, agility, intelligence, physical
potential, trainability, temperament, personality, learned abilities, age and
stage, bond, condition, fatigue.

Group them on screen by Uyir: உடல் (body), இயல்பு (temperament), அறிவு
(intelligence), உறவு (bond).

**Nature and nurture.** Store the nature seed and the upbringing separately.
Maximum influence of *new* learning: calf 35%, young bull 20%, mature bull 5%.
Childhood learning lasts for life. Under pressure, nature can resurface.

**Growth:** calf > young bull > mature bull, driven by gameplay milestones and
seasonal transitions, never by real waiting time. Reuse existing stage assets.
Keep childhood memories and distinctive markings where assets allow.

**Breeds:** data-driven. Use breeds with existing assets now; the data must
also support Kangayam, Pulikulam, Bargur and later additions.

**Never:** starvation, death, forced retirement or any loss from absence.

**Tholuvam provides:** collection, active animal, profile and biography,
feeding, grooming, bonding, growth, recovery, training history, registration
status, career and achievements. Slice E adds decoration, calling and
following. Log the nudge, whistle and childhood bell as hooks if unsupported.

[D] Fatigue recovers through care actions and completed matches.

## 8. Sandhai and economy

One earned currency: coins. Prices and rewards live in the config file.

| Category | Contents |
|---|---|
| கால்நடைச் சந்தை | Calves and mature bulls |
| தீவனம் | Food |
| அலங்காரம் | Garlands, bells, accessories |
| கயிறுகள் | Ropes and colours |
| கொம்பு அலங்காரம் | Horn colours and patterns |

**Animals** have the full section 7 data, plus upbringing and any competition
history. Calves are more trainable; mature bulls are more settled.

**Price** is deterministic and explainable: breed, stage, attributes,
temperament, personality, trainability, potential, achievements, and win rate
adjusted for the number of matches. Aggression alone adds no value. One lucky
win must not inflate the price.

**Selling:** show the valuation, then ask for confirmation. Block the sale of
registered animals, duplicate sales, negative balances and buy/sell profit
loops. Always leave the player a playable path. Keep transaction history.
[D] The original gift cannot be sold.

**Food** supports growth, recovery, conditioning, stamina and wellbeing within
natural limits. No instant strength or aggression boosts.

**Cosmetics** persist when equipped and give no competitive advantage.

[D] Slice A needs only animals and one food item. Slice E completes cosmetics.

## 9. Training

Every activity needs clear instructions, real interaction, success and failure,
a measured score, a lasting effect and feedback on what improved. Never a
"raise stat" button.

Effects depend on personality, stage, current ability and remaining potential,
with limits and diminishing returns.

- **Slice A:** one of the three below
- [D] **Slice C:** agility, stamina, and Veeran timing and reaction
- **Slice E:** responsiveness, directional movement, awareness, defensive
  decisions, bond

Veeran improves mainly through the player's own skill. Never lock essential
techniques behind levels.

## 10. Competition as Veeran

**Tiers:** உள்ளூர் (Local) > பாலமேடு (Palamedu) > அலங்காநல்லூர்
(Alanganallur). Local opens after introductory training and maturity. Higher
tiers need valid matches, wins and consistent performance. Show the conditions
clearly and keep them in config. Veeran and each bull qualify separately.

**Opponents:** the player chooses the arena, never the bull. Use a persistent
shuffled queue from a pool of distinct developer-made bulls; avoid immediate
repeats. No skipping, rerolling or preview. Quitting or relaunching must not
change the next bull. Practice does not affect ranking.

**Hidden before and during the match:** name, stats, temperament, difficulty
and record.

**Report after every match, win or lose:**
- Bull: identity, breed, temperament, personality, attributes, defensive
  traits, previous record, difficulty
- Match: result, reason, grip time and distance, jumps, counters
- Progress: coins, career, qualification, achievements

Save match history and recurring opponents. Reveal a rivalry only afterwards.

## 11. Bull careers, tournaments and awards

**Registration.** The owner picks an eligible bull and arena, then presses
பதிவு செய். The receipt shows registration number, bull, breed, owner, arena,
date and status. After that the owner does nothing: no release, spectating,
countdown or intervention.

- Several bulls may register; each in one arena at a time.
- Freeze the bull's profile at registration. Later training cannot change it.
- Resolve with a light, seeded, deterministic simulation. Label it clearly as
  local simulated opposition. Never imply real online players.
- [D] The result arrives after Veeran's next completed match.
- Award rewards once and keep the bull's history.

**Tournament.** One format: several one-to-one matches against unknown bulls,
with entry rules, elimination or advancement, final standings, rewards and
resume after relaunch. Veeran and bull achievements stay separate.

**Awards.** Levels, stars and competitive badges come only from arena results:
first catch, first bull escape win, first undefeated streak, first home-grown
calf in an arena, Local champion, Palamedu qualified and champion, Alanganallur
qualified and champion, wins against stronger opponents. Care and collection
badges are commemorative and add no reputation.

## 12. Data and saves

Save after every meaningful event: onboarding, coins, inventory, animals, care,
growth, training, equipment, registrations and frozen profiles, matches,
transactions, tournament, qualification, achievements, settings.

- Versioned format, safe write (temporary file, then replace), backup recovery,
  migration of compatible older saves.
- Give every gift, reward and transaction a unique ID so a relaunch cannot
  repeat it.
- Keep each bull profile compact, under 1 KB where practical. Refer to assets
  by ID; never store meshes, animations or textures.
- Keep result-deciding code separate from screens, so a server could take over
  later. Do not build any networking now.
- Keep all balance numbers in one config file.

## 13. Acceptance tests

Use only the test save. Never claim an untested feature is verified.

**A**
1. A fresh start works by both the calf and mature bull routes
2. Only one gift is ever given; relaunch skips onboarding
3. All four home destinations open
4. The arena can be entered and exited; win and loss both update progress
5. Buying and selling work; invalid and duplicate transactions are rejected
6. Rewards cannot be collected twice, including after relaunch

**B**
7. Care, growth and personality persist; the nature seed never changes
8. Prices are repeatable; no buy/sell profit loop exists

**C**
9. Opponents stay hidden and cannot be rerolled, including by relaunching
10. Training gains are limited; higher arenas unlock only through results
11. The report shows real data or "not recorded"

**D**
12. Receipts persist; later training does not change a registered profile
13. A tournament completes and resumes; careers stay separate; awards persist

**Every slice**
14. Works offline, with no runtime errors or reachable dead buttons
15. No protected file changed (`git diff`); the real save is untouched

## 14. Final report

Under 150 words: slices completed, tests passed, what is unverified, missing
arena hooks, commit hashes, and how to play. Do not claim quality Vi has not
seen.

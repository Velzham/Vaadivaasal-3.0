# Gate A · 60 fps blocking chart

Presentation frames from connection. Targets in metres above sand and degrees backwards from upright. The unchanged 48 slow ticks consume 24 frames. Contact hold fits inside that interval. Kick uses the same pose sequence over 45 frames.

| Gore | Kick | Pose | Pelvis Y gore / kick | Pitch / roll |
|---|---|---|---|---|
|0–3|0–3|Load chest against horn or hoof, chin folds|0.95 / 0.95|−12 / 0|
|4–9|4–9|Chest opens, wrists and heels trail|1.45 / 1.30|18 / 5|
|24|15|Spread arms, one knee leads|2.35 / 1.60|42 / 13|
|45|23|Float, arch, limbs lag 2–4 frames|2.8 / 1.55|62 / 20|
|64|38|Reach for ground, head lags|1.6 / 0.95|78 / 9|
|75–77|45–47|Back contact, compress|0.19 / 0.19|90 / 0|
|78–81|48–51|Rebound, knees follow|0.28 / 0.25|86 / 0|
|82–90|52–56|Drag and settle into getup start|0.2 / 0.2|90 / 0|
|93|75|Existing GetUp starts|source pose|source pose|

Skid overlaps the measured lie so input unlock stays at frame 135 / 117. No gameplay time-scale changes.

## Gate A measured revision

60 FPS render with 120 Hz physics. Pose angles are the back rotation drive before the blend to the prone GetUp key. Limb samples trail 2–4 frames. Maximum bank is 20°. The pelvis apex precedes the midpoint of the rotational arc because the body opens towards a lower landing.

| Beat | Gore frame · Y · pitch | Kick frame · Y · pitch |
|---|---|---|
|Contact hold|0–3 · 0.97 m · −12°|0–3 · 0.97 m · −12°|
|Release|9 · 1.63 m · 14°|9 · 1.48 m · 22°|
|High point|41 · 2.78 m · ~59°|18.5 · 1.70 m · ~54°|
|Reach|63 · 2.02 m · 75°|39 · 0.96 m · 81°|
|Impact hold|76–78 · ~0.2 m · 90°|45.5–47.5 · ~0.2 m · 90°|
|Rebound|81 · 0.24 m · 90°|48 · 0.22 m · 90°|
|Settle|90 · 0.13 m · 90°|57 · 0.12 m · 90°|

Visual impulse 8 / 4.8 m/s, effective gravity 16 / 12.8 m/s², horizontal drag 1.45/s. Kick uses 60% vertical impulse and keeps its original 3 m gameplay travel. Skid duration 0.25 / 0.18 s, overlapping lie. The baseline clock, collision and input timers remain authoritative.

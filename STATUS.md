## Gallery grip · gameplay/gallery-grip
Built on 811c82a. Veeran now clasps the trailing wrist over the crest. Torso and palms follow the final bull pose. The gallery, broadcast camera, controls and bull moves are unchanged.
PASS on Mac for both flanks, all seven move modes, camera, normal, late and simulated touch wins, and Android debug export. Physical Android NOT RUN. Owner review pending.

## Telecast polish · feature/gallery-framing
PASS Godot import, 7 move modes, camera, Round 3 wins normal/touch/late and scripted M3 play. Gate sign, impact framing, rider clearance, crowd, effects and touch overlay tuned. Visual approval pending. Android NOT RUN.

## Broadcast camera and bull power · feature/broadcast-cam-vfx
TV-style tower camera from the top-left corner with lens zooms and iso impact cuts, screen-relative controls, bigger Vaadivaasal gate with name board, low camera-side rail, and bull power charge, release, after-image and power-up effects. See HANDOVER.md. PASS: tests/cam.gd, tests/moves.gd all modes, Round 3 catch harness (normal, touch, late), 3 idle seeds. NOT RUN: device, performance, human feel. Visual approval pending.

## Bull moves · feature/bull-moves
Toss, hind-leg kick, circle and intimidate added in bull_moves.gd. See HANDOVER.md. PASS: tests/moves.gd all modes, 6 idle-rider seeds, Round 3 grip win (normal, touch, late). Stills in local build only. NOT RUN: device, human feel, perf. Visual approval pending.

## Round 3 · wrap and horn counter
The normal grip now hugs the hump, with elbows around the sides, hands meeting over the crest and hips trailing. Keep the existing lean and taps. Optional power move once per resistance event: maintain a precise lean after two taps and press E or the contextual HORN button during HORN NOW (0.74–0.88 s into the event). A hit restores up to 22 grip points and briefly transfers the forward hand to the near horn. A mistimed attempt costs 12. E still rolls outside a hold.
PASS for normal holds, timed counters on both flanks, simulated touch, early attempts and missed-tap throws. Local build/round3-wrap contains the review capture and logs. Physical Android not run. Visual approval pending.

cd /Volumes/ViKiSSD/VELAPPS/VaadiVaasal-3.0
VV_PLAYER=v3 VV_OUT=/private/tmp/claude-501/s/425021627382/scratchpad/s2/cap2 VV_NO_SAVE=1 timeout 100 godot --path . --fixed-fps 30 -s /private/tmp/claude-501/s/425021627382/scratchpad/s2/clips.gd 2>&1 | grep -E "SCRIPT" | head -3
cd /private/tmp/claude-501/s/425021627382/scratchpad/s2/cap2; for v in front side back q; do magick v_$v.png -gravity center -crop 460x720+0+0 +repage w_$v.png; done
montage u_front.png w_front.png u_side.png w_side.png u_back.png w_back.png u_q.png w_q.png -tile 4x -geometry +4+4 body.png
montage clip_*.png -crop 640x640+320+40 +repage -tile 5x -geometry 420x420+2+2 clips.png 2>/dev/null

R=/Volumes/ViKiSSD/VELAPPS/VaadiVaasal-3.0; V=$PWD; O=$V/cap; mkdir -p $O; N=$V/../new/ref
cd $R; SUN=1 GLB=$V/veeran_v3.glb GLB_TURN=$V/veeran_v3_turn.glb VV_OUT=$O VV_NO_SAVE=1 timeout 90 godot --path . --resolution 1280x960 --fixed-fps 30 -s tools/capture_candidate.gd 2>&1 | grep -E "^done|SCRIPT|capture_candidate"
cd $V
i() { magick $N/$1.png -crop $2 +repage -resize 700x700! $3; }
i front 290x290+360+18 f1.png; i side 290x290+390+25 f2.png; i q 290x290+385+18 f4.png
for v in front side three_quarter; do magick $O/sun_$v.png -gravity center -crop 590x590+0-10 +repage -resize 700x700 g_$v.png; done
montage f1.png g_front.png f2.png g_side.png f4.png g_three_quarter.png -tile 2x -geometry 700x700+4+4 $O/contact_r2.png; cp $O/contact_r2.png ../shots/

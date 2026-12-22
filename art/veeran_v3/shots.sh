R=/Volumes/ViKiSSD/VELAPPS/VaadiVaasal-3.0; V=$PWD; O=$V/cap; mkdir -p $O; N=$V/../new/ref; bg='#8a7f78'
cd $R; GLB=$V/veeran_v3.glb GLB_TURN=$V/veeran_v3_turn.glb VV_OUT=$O VV_NO_SAVE=1 timeout 60 godot --path . --resolution 1280x960 --fixed-fps 30 -s tools/capture_candidate.gd 2>&1 | grep -E "^load|^done|SCRIPT|capture_candidate"
cd $V
for v in front:front side:side back:back q_new:three_quarter; do k=${v%%:*}; n=${v##*:}; h=1536; magick $N/${k%_new}.png -resize x900 -gravity center -crop 560x900+0+0 +repage k_$n.png; magick $O/$n.png -gravity center -crop 448x720+0+0 +repage -resize 560x900 n_$n.png; done
montage k_front.png k_side.png k_back.png k_three_quarter.png n_front.png n_side.png n_back.png n_three_quarter.png -tile 4x -geometry +3+3 -background $bg $O/compare_body.png
i() { magick $1 -background $bg -flatten -crop $2 +repage -resize 700x700! $3; }
i $N/front.png 290x290+360+18 f1.png; i $N/side.png 290x290+390+25 f2.png; i $N/back.png 290x290+365+40 f3.png; i $N/q.png 290x290+385+18 f4.png
for v in face face_side face_back face_three_quarter; do magick $O/$v.png -gravity center -crop 700x700+0+0 +repage g_$v.png; done
montage f1.png f2.png f3.png f4.png g_face.png g_face_side.png g_face_back.png g_face_three_quarter.png -tile 4x -geometry 600x600+3+3 $O/compare_head.png; magick $N/q.png -crop 330x330+330+0 +repage c1.png; magick $N/q_new.png -background $bg -flatten -crop 330x330+330+0 +repage c2.png; montage c1.png c2.png -tile 2x -geometry 700x700+3+3 $O/cutout_three_quarter.png; magick $O/face.png -gravity center -crop 460x460+0-10 +repage -resize 1100x $V/../shots/z.png; cp $O/compare_*.png $V/../shots/

R=/Volumes/ViKiSSD/VELAPPS/VaadiVaasal-3.0
bash all.sh | grep -E "sole|Err|line "; (bash prev.sh --face | grep -iE "error") & /usr/bin/python3 cloth.py; wait; /usr/bin/python3 join.py player_v3_rig.glb | tail -1; cp player_v3_rig.glb $R/rigs/
cd $R; timeout 100 godot --headless --path . --import 2>&1 | grep -E "ERROR"; git checkout -q project.godot

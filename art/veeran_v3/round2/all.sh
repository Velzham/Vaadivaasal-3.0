/usr/bin/python3 fit.py | grep -E "final|height" && /Applications/Blender.app/Contents/MacOS/Blender --background --python-exit-code 3 --python pose.py 2>&1 | grep -E "Error" ; bash go.sh build.py

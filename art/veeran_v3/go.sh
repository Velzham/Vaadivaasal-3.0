/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup --python-exit-code 3 --python "$@" 2>&1 | grep -E "^HZ|OUT|Error|error:|^OUT|line "

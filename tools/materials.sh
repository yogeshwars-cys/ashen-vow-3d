#!/bin/bash
# Rebuilds the baked materials. Usage: tools/materials.sh [names]
cd "$(dirname "$0")/.." && mkdir -p logs/tmp/bake logs/shots /d/dev-cache/tmp/ashenvow
export TEMP=D:/dev-cache/tmp/ashenvow TMP=D:/dev-cache/tmp/ashenvow OPTIX_CACHE_PATH=D:/dev-cache/tmp/ashenvow
B="/c/Program Files/Blender Foundation/Blender 5.2/blender.exe"
run() { "$B" -b --factory-startup --python-exit-code 1 -P tools/bake_materials.py -- "$@" 2>&1 | grep -E "BAKED|Error|error|line [0-9]+" | grep -v HIP; }
if [ $# -gt 0 ]; then for n in "$@"; do run $n & done; wait; else run heath rock leafy fir bark & run litter masonry & run track flags planks hewn ash & wait; fi
python tools/pack_materials.py "$@"

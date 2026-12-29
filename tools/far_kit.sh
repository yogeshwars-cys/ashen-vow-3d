#!/bin/bash
# Takes the pictures that stand in for buildings far away. Run after tools/build_kit.py.
cd "$(dirname "$0")/.." && mkdir -p logs/tmp
G="/d/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe"
imp() { timeout 100 "$G" --headless --path . --import 2>&1 | grep -E "ERROR|SCRIPT" | grep -v "BUG: Unref" | head -5; }
imp
timeout 80 "$G" --path . -s tools/bake_far_kit.gd 2>&1 | grep -E "KIT|SCRIPT|SHADER|rror|at:" | head
python tools/pack_far_kit.py && imp; python tools/fix_imports.py | tail -1; imp

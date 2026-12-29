#!/bin/bash
# Builds the trees and the pictures that stand in for them far away.
cd "$(dirname "$0")/.." && mkdir -p logs/tmp
G="/d/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe"
python tools/build_trees.py && timeout 100 "$G" --headless --path . --import 2>&1 | grep -E "ERROR|SCRIPT"
timeout 60 "$G" --path . -s tools/bake_far_trees.gd 2>&1 | grep -E "TREE|SCRIPT|rror|at:"
python tools/pack_far_trees.py
timeout 100 "$G" --headless --path . --import 2>&1 | grep -E "ERROR|SCRIPT"
python tools/fix_imports.py | tail -1
timeout 100 "$G" --headless --path . --import 2>&1 | grep -E "ERROR|SCRIPT"

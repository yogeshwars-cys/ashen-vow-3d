#!/bin/bash
# Resculpts figures, imports them and renders each one. Usage: tools/figures.sh soldier [driver horse knight]
G="/d/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe"
cd "$(dirname "$0")/.." && mkdir -p logs/shots
python tools/sculpt.py "$@" | sort
"$G" --headless --path . --import 2>&1 | grep -E "ERROR|SCRIPT"
for f in "$@"; do "$G" --path . res://tests/view_figure.tscn -- --fig=$f --out=logs/shots/fig_$f.png 2>&1 | grep -E "ERROR|SCRIPT" & done; wait

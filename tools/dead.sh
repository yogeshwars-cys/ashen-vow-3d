#!/bin/bash
# Resculpts the dead, imports them and photographs each. Usage: tools/dead.sh [wretch naga serpent gutteral dead]
G="${GODOT:-/d/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/.." && mkdir -p logs/shots
(cd tools && python sculpt_dead.py "$@") | tail -3
"$G" --headless --path . --import 2>&1 | grep -E "ERROR|SCRIPT"
for f in "wretch stand" "wretch crawl" "naga coil" "serpent x" "gutteral x"; do set -- $f; "$G" --path . res://tests/view_dead.tscn -- --fig=$1 --pose=$2 --out=logs/shots/dead_$1_$2.jpg 2>&1 | grep -E "ERROR|at:" & done; wait
cd logs/shots && python ../../tools/sheet.py _dead.jpg 1 1900 dead_wretch_stand.jpg dead_wretch_crawl.jpg dead_naga_coil.jpg && python ../../tools/sheet.py _dead2.jpg 1 1900 dead_serpent_x.jpg dead_gutteral_x.jpg

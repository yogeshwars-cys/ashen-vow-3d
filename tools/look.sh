#!/bin/bash
# Photographs places of the open land, two games at a time. Usage: tools/look.sh name "x,up,z>x,up,z;..." ["more spots"]  ->  logs/shots/_name.jpg
cd "$(dirname "$0")/.."; G="${GODOT:-/d/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe}"; n=$1; shift; k=0; rm -f logs/shots/at_outskirts_${n}_*.jpg
for s in "$@"; do k=$((k+1)); "$G" --path . res://tests/view_level.tscn -- --clean --tag=${n}_$k --at="$s" $LOOK 2>&1 | grep -E "ERROR|SCRIPT|at:|spot" | awk '!s[$0]++' | head -8 & done; wait
[ -n "$LOOK" ] || (cd logs/shots && python ../../tools/sheet.py _$n.jpg 2 960 $(ls at_outskirts_${n}_*.jpg))

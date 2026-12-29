#!/bin/bash
# Pictures from inside the four levels after the ride, two at a time. -> logs/shots/_rooms<tag>.jpg   Usage: tools/rooms.sh [tag]
cd "$(dirname "$0")/.." && mkdir -p logs/shots
G="/d/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe"
shot() { timeout 70 "$G" --path . --disable-vsync --resolution 1280x720 res://tests/view_level.tscn -- --where=$1 --at="$2" --clean 2>&1 | grep -E "SCRIPT|SHADER|rror:|at:" | grep -v "in use\|cleanup" | head -5; }
(shot outskirts "-343,0.1,809>-200,30,560;-357,0.1,580>-358,1.6,553"; shot choir "0,0.1,17>0,4,0;5,0.1,6>-3,3,-6") &
(shot nave "0,0.1,-8>0,4,-40;0,0.1,-58>4,4,-80"; shot altar "0,0.1,10>0,3,-4;3,0.1,2>-2,2,-8") & wait
cd logs/shots && python ../../tools/sheet.py _rooms$1.jpg 2 960 at_{outskirts,nave,choir,altar}_{1,2}.jpg

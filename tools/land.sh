#!/bin/bash
# Pictures of the land from above and from inside, no ride. -> logs/shots/_land.jpg
G="/d/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe"
cd "$(dirname "$0")/.." && mkdir -p logs/shots
timeout 110 "$G" --path . --disable-vsync --resolution 1600x900 res://tests/view_land.tscn -- --view=l_reveal:-344,808,3:150,-300,120:55 --view=l_basetone:-318,628,9:-372,560,3:65 --view=l_fristown:-420,40,40:-590,-190,15:60 --view=l_iron:-60,-560,40:200,-740,60:65 2>&1 | grep -E "LAND|ERROR|error|at:" | head -12
cd logs/shots && python ../../tools/sheet.py _land.jpg 2 960 l_reveal.jpg l_basetone.jpg l_fristown.jpg l_iron.jpg

#!/bin/bash
# Pictures of the opening ride. Usage: tools/ride.sh  -> logs/shots/_ride.jpg (the road) and _ride2.jpg (the arrival)
G="/d/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe"
cd "$(dirname "$0")/.." && mkdir -p logs/shots
R() { timeout 160 "$G" --path . --disable-vsync --fixed-fps 24 --resolution 1600x900 res://tests/view_ride.tscn -- "$@" 2>&1 | grep -E "RIDE|ERROR|error|at:" | grep -v "in use\|cleanup\|clear (" | head -6; }
R --at=7,14,24,44,57 & R --at=40 --turn=1.15,0.0 --name=ahead & R --at=64.5,67,72,77,81,86 --name=here & wait
cd logs/shots && python ../../tools/sheet.py _ride.jpg 2 960 ride_07.jpg ride_14.jpg ride_24.jpg ride_44.jpg ride_57.jpg ahead_40.jpg
python ../../tools/sheet.py _ride2.jpg 2 960 here_64.jpg here_67.jpg here_72.jpg here_77.jpg here_81.jpg here_86.jpg

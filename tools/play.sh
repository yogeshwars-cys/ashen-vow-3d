#!/bin/bash
# Plays every chapter headless, all at once, and prints what failed. Usage: tools/play.sh [arrival out1 pillar pillars third swamp west out2 out3 out4 nave choir altar altar_cut]
# out1..out4: the open land in four stretches, Basetone (then its pillars, then the swamp), the Catacombs, Fristown, Ironskeep and the bridge
cd "$(dirname "$0")/.."
mkdir -p logs
G="${GODOT:-/d/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe}"
for c in ${@:-arrival out1 pillar pillars third swamp west out2 out3 out4 nave choir altar altar_cut}; do
	args="--play=${c%_cut}"; [ "$c" = altar_cut ] && args="$args --end=cut"
	case $c in
		out1) args="--play=outskirts --until=basetone" ;;
		pillar) args="--play=outskirts --from=basetone --until=@pillar_1" ;;
		pillars) args="--play=outskirts --from=basetone --flags=pillar_1 --until=@pillar_2" ;;
		third) args="--play=outskirts --from=basetone --flags=pillar_1,pillar_2 --until=swamp" ;;
		swamp) args="--play=outskirts --from=swamp --flags=pillar_0,pillar_1,pillar_2 --until=@ward_basetone" ;;
		west) args="--play=outskirts --from=basetone --flags=pillar_0,pillar_1,pillar_2,pillar_3,serpent_dead --until=catacombs" ;;
		out2) args="--play=outskirts --from=catacombs --flags=ward_basetone --until=fristown" ;;
		out3) args="--play=outskirts --from=fristown --flags=ward_basetone,ward_catacombs --until=ironskeep" ;;
		out4) args="--play=outskirts --from=ironskeep --flags=ward_basetone,ward_catacombs,ward_fristown" ;;
	esac
	(timeout 110 "$G" --headless --fixed-fps 60 --path . res://tests/t_play.tscn -- $args > logs/play_$c.txt 2>&1) &
done
wait
for c in ${@:-arrival out1 pillar pillars third swamp west out2 out3 out4 nave choir altar altar_cut}; do
	echo "== $c"; grep -E 'FAIL|DONE|SCRIPT ERROR|^built|^took|leads|ending' logs/play_$c.txt | awk '!s[$0]++' | head -14
	grep -A4 'SCRIPT ERROR' logs/play_$c.txt | grep 'res://' | awk '!s[$0]++' | head -6
done

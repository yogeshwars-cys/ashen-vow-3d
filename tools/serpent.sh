#!/bin/bash
# The swamp and its serpent: the whole fight headless, and with --shots two windows that photograph it. A skilled and a plain bot at once. -> logs/t_serpent_{good,plain}.txt, logs/shots/_serpent_{p,v}.jpg
cd "$(dirname "$0")/.."; G="${GODOT:-/d/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe}"
for b in good plain; do timeout 100 "$G" --headless --fixed-fps 60 --path . res://tests/t_serpent.tscn -- --bot=$b > logs/t_serpent_$b.txt 2>&1 & done
if [ "$1" = "--shots" ]; then rm -f logs/shots/serpent_*.jpg
	for w in pillars venom; do (timeout 100 "$G" --path . res://tests/t_serpent.tscn -- --shots --part=$w > logs/t_serpent_$w.txt 2>&1) & done; fi
sleep 6; grep -q "Parse Error" logs/t_serpent_good.txt && kill $(jobs -p); wait
for b in good plain; do echo "== $b"; grep -E "PASS|FAIL|DONE|to the end| s: |a blow every|flurries|SCRIPT|ERROR" logs/t_serpent_$b.txt | grep -v "leaked\|Unreferenced\|PagedAlloc\|still in use" | awk '!s[$0]++' | head -40; done; grep -h -A5 "SCRIPT ERROR" logs/t_serpent*.txt | grep "res://" | awk '!s[$0]++' | head
[ "$1" = "--shots" ] && cd logs/shots && for w in p v; do python ../../tools/sheet.py _serpent_$w.jpg 3 640 $(ls serpent_$w*.jpg); done; true

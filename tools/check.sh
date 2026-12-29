#!/usr/bin/env bash
# Loads every script and shader headless and prints only real errors.
cd "$(dirname "$0")/.." && timeout 100 "/d/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path . res://tests/t_compile.tscn 2>&1 | grep -E 'ERROR|error|FAIL|PASS|at: ' | grep -v 'BUG: Unref' | grep -v 'string_name.cpp' | awk '!s[$0]++' | head -${1:-60}

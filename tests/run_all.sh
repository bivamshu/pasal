#!/bin/sh
# Rules and robot shopkeepers, eight at a time. A run that does not finish is reported, never skipped.
cd "$(dirname "$0")/.."; export G=/d/tools/godot-4.8/Godot_v4.8-stable_win64_console.exe
for a in rules:1 rules:2 cafe:11 bhatti:11 bar:11 momo:11 momo:22 tea:11 tea:22 noodles:11 noodles:22 all:11 all:22 greedy:11 sloppy:11; do echo $a; done |
	xargs -P 8 -I{} sh -c 'out=$(timeout 58 $G --headless --path . -s tests/run_tests.gd -- {} 2>&1); code=$?
		echo "$out" | grep -E "FAIL|SCRIPT|at: _|^[a-z]+ +[0-9]+:|checks" | cut -c1-${WIDTH:-160} | sed "s/^/[{}] /" | head -30; [ $code = 0 ] || echo "[{}] DID NOT PASS, exit $code"'

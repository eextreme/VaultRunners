#!/bin/bash
# Two-process co-op test: starts a headless host and a headless joiner on localhost and
# prints their [NETTEST] results. Usage: tools/nettest.sh [path/to/VaultHunter.exe]
cd "/c/Eric/ClaudCoworkPlayground/Crafting Game/VaultHunter"
G="/c/Users/Eric_/Desktop/Godot4.7.exe"
if [ -n "$1" ]; then RUN=("$1" --headless); else RUN=("$G" --headless --path .); fi
OUT=$(mktemp -d)
(timeout 170 "${RUN[@]}" -- --nettest-host > "$OUT/host.log" 2>&1) &
(timeout 170 "${RUN[@]}" -- --nettest-join > "$OUT/join.log" 2>&1) &
wait
grep -h -E "NETTEST|SCRIPT ERROR" "$OUT/host.log" "$OUT/join.log"
grep -q "DONE ALL PASS" "$OUT/host.log" && grep -q "DONE ALL PASS" "$OUT/join.log"

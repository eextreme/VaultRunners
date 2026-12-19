#!/bin/bash
cd "/c/Eric/ClaudCoworkPlayground/Crafting Game/VaultHunter"
timeout 180 "/c/Users/Eric_/Desktop/Godot4.7.exe" --headless --path . --import 2>&1 | grep -A1 -E "SCRIPT ERROR|ERROR:|WARNING: .*\.gd" | grep -v "^--$" | head -${1:-40}

#!/bin/bash
# Export a Windows build for beta testers and zip it with the tester guide.
# Needs Godot 4.7 export templates (Editor > Manage Export Templates). Output: build/VaultHunter-beta.zip
set -e
ROOT="/c/Eric/ClaudCoworkPlayground/Crafting Game"
G="/c/Users/Eric_/Desktop/Godot4.7.exe"
mkdir -p "$ROOT/build/VaultHunter"
cd "$ROOT/VaultHunter"
"$G" --headless --path . --export-release "Windows Desktop" "../build/VaultHunter/VaultHunter.exe" > /dev/null 2>&1
cp "$ROOT/VaultHunter/BETA_TESTING.md" "$ROOT/build/VaultHunter/"
cd "$ROOT/build"
rm -f VaultHunter-beta.zip
powershell.exe -NoProfile -Command "Compress-Archive -Path 'VaultHunter\*' -DestinationPath 'VaultHunter-beta.zip' -Force"
ls -la "$ROOT/build/VaultHunter-beta.zip"

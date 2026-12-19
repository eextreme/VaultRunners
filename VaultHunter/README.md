# Vault Hunter: Ashgrove Vale

A 2D top-down sandbox ARPG for Godot 4.7, built from `crafting_data.json` (791 items, 548 recipes, 40 vaults) and the creature tables in `Info.md`.

All art is **placeholder sprites** in `assets/sprites/`, which can be replaced file by file. See `assets/sprites/README.md` for the conventions and `assets/sprites/CATALOGUE.md` for the full list.

## Run

Open `VaultHunter/project.godot` in Godot 4.7 and press F5, or run:

```
"C:\Users\Eric_\Desktop\Godot4.7.exe" --path "C:\Eric\ClaudCoworkPlayground\Crafting Game\VaultHunter"
```

## Controls

| Input | Action |
|---|---|
| WASD | Move |
| Mouse | Aim |
| Left click | Attack with your weapon (melee arc, arrows, bolts or magic, by weapon type) |
| Right click | Weapon skill: Whirlwind (melee), Volley (bows), Arcane Burst (wands and staves) |
| Space | Dodge roll (brief invulnerability) |
| Shift | Sprint |
| Q | Cast the selected spell |
| Tab / mouse wheel | Change spell |
| E | Interact, gather, or fish (face the water) |
| 1-4 | Quick slots (potions, food, bombs) |
| I | Character sheet and pack |
| C | Crafting |
| J | Journal (vaults, bestiary, quests, help) |
| M | Map |
| Esc | Menu |
| F5 | Save (in the Vale only) |

## What's in it

- **Kindlemark**: a walled town with the Gate Circle and these places:
  - Bryn Tallow's anvil and the Forge Row furnace
  - Orrin Vey's Tempering Hall
  - Marla Coin's market
  - Tamsin Reed's lapidary
  - the Last Lantern Inn (kitchen and bed)
  - the Lodge, with Warden Hesk and the contracts board
  - a house to buy on Hearthstone Lane
  - Sorrel the gate fox, who follows you, fetches loot and grows a tail for each band you clear
- **The Ashgrove Vale**: 17 regions named in the data, each with the gatherables the data lists for it, plus wildlife, water and fishing. There is a day/night cycle.
- **The Coppervein Deeps**: 9 cave depths with the data's ore table, pickaxe grade rules and gem finds.
- **40 Vaults**: procedurally generated dungeons, each with:
  - a Threshold, two wings, a lair and the Heart
  - creatures that use the real weaknesses and resistances from the data
  - a named elite, and a 30% chance that the rare boss is stirring
  - a guardian with telegraphed attack patterns, a phase 2, and a 40% "true form" rematch
- **Crafting**: every recipe in the data:
  - craft, smelt, cook, cut and exalt, each tied to the right station
  - Free Forge: a pattern plus an ingot, with an optional trophy or rare drop for a bonus
  - Tempering Hall: upgrades at the data's odds and costs, gem sockets, salvage
- **Progression**:
  - XP, levels and attribute points
  - Lodge ranks (clear a whole band to rank up), which gate gear grade and the Outer Ring
  - the Lodge Primer quest and contracts
  - hunger and meals
  - a hidden Undergate behind the Deep Keystone

## Layout

- `data/`: game data (re-create it with `python ../tools/build_data.py`)
- `scripts/core/`: `db.gd` (data), `game.gd` (player state and rules), `spawns.gd`, procedural `icons.gd` and `tilegen.gd`
- `scripts/world/`: `overworld.gd`, `mine.gd`, `vault.gd` (built on `world.gd`)
- `scripts/entities/`: player, enemies, projectiles, gathering, stations, effects
- `scripts/ui/`: HUD and windows
- `scripts/gfx/`: sprite loader (`sprites.gd`), sprite catalogue (`sprite_specs.gd`), placeholder art (`painters.gd`), baker (`sprite_baker.gd`)
- `assets/sprites/`: all game art, plus `sprites.json` (frame and anchor manifest)

## Dev checks

```
# headless smoke test of the whole loop (writes user://test_save.json, not your save)
Godot4.7.exe --headless --path VaultHunter -- --autotest
# rewrite assets/sprites/CATALOGUE.md (art briefs) from the sprite specs
Godot4.7.exe --headless --path VaultHunter -- --catalogue
# re-bake missing placeholder sprites (needs a window)
Godot4.7.exe --path VaultHunter -- --bake-sprites
# renders screenshots to %APPDATA%\Godot\app_userdata\Vault Hunter- Ashgrove Vale\shots
Godot4.7.exe --path VaultHunter -- --shots
```

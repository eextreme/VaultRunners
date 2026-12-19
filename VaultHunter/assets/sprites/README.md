# Sprites

Every visual in the game is a PNG in this folder. The current files are **placeholders**, baked from
`scripts/gfx/painters.gd`. To use real art, overwrite a PNG with your own file at the same path.
You don't need to change any code.

`CATALOGUE.md` is the art brief: a style guide (perspective, scale, palette, lighting, how tinting works), then every file with
its frame size, frame count, anchor, what it is, where it appears and what kind of art suits it. It also lists the creatures
and items that share each generic sprite. The briefs live in `scripts/gfx/sprite_briefs.gd`. After editing them, rerun
`Godot4.7.exe --headless --path VaultHunter -- --catalogue` to rewrite the catalogue.

## Rules

- **Strips:** animated sprites are horizontal strips of equal frames, left to right.
- **Anchor:** each frame has an anchor (`ox, oy` in `sprites.json`), the pixel that sits on the
  entity's position. For characters and props this is usually the feet or the base.
- **Facing:** characters, creatures, weapons and projectiles face **right**. The game mirrors them.
- **Tinted sprites:** these are painted light grey and coloured in game with a multiply tint. Keep
  them greyscale if you want the colour coding to remain. Examples:
  - armour and weapons, tinted by grade
  - creatures, tinted per species and by status effects
  - pillars and vault arches, tinted per vault theme
  - spells, tinted by element
- **Changing layout:** if your art uses a different frame size, frame count, anchor or speed, edit
  that key's entry in `sprites.json` (`fw`, `fh`, `frames`, `ox`, `oy`, `fps`). A PNG with no
  manifest entry is read as square frames anchored at the bottom centre.
- **Missing files** draw as a magenta box, so gaps are easy to spot.

## Folders

| Folder | What |
|---|---|
| `characters/` | Player layers (body, plus armour and helm tinted by grade), shield, Sorrel the fox (body and one tail, drawn once per tail) |
| `weapons/` | One held sprite per weapon type, anchored at the grip |
| `npcs/` | Town NPCs, named by slug (`bryn_tallow.png`); `npc.png` is the fallback |
| `enemies/` | Generic bodies (`blob`, `beast`, `humanoid`, `flyer`, `construct`, `wolf`, `boar`, `stag`, `hare`), drawn at radius 16 and scaled per creature; `boss_crown` |
| `enemies/creatures/` | Optional per-creature art, e.g. `the_rootmother.png` (untinted). See the README there. |
| `props/` | Scenery. `name_0`, `name_1` ... are random variants; add more numbered files to get more variety |
| `buildings/` | Town buildings, anchored at the bottom centre of their tile footprint |
| `gather/` | Resource nodes plus `_depleted` states, crates and chests |
| `stations/` | Anvils, furnaces, Gate Circle altar, arches (stone and glow layers), ladder, pit, bed, garden |
| `vfx/` | Projectiles, slash, ring, hit, explosion, telegraphs, void rift, particle spark |
| `items/` | Shared item icons by category (32x32, greyscale, tinted per item) |
| `items/id/` | Optional per-item icons, e.g. `iron_longsword.png` (untinted) |
| `tiles/overworld/` | Terrain, each a 128x32 strip of four 32x32 variants |
| `tiles/mine/`, `tiles/vault/` | Same layout, painted around mid-grey (0.5) and multiplied by the depth or vault theme colour |

## Re-baking placeholders

```
Godot4.7.exe --path VaultHunter -- --bake-sprites          # writes only files that are missing
Godot4.7.exe --path VaultHunter -- --bake-sprites --force  # overwrites everything (careful!)
```

Baking needs a window, not `--headless`. It never overwrites your files unless you pass `--force`.
New sprites are described in `scripts/gfx/sprite_specs.gd` and painted in `scripts/gfx/painters.gd`.

# Vault Hunter: Ashgrove Vale

A 2D top-down sandbox ARPG for Godot 4.7, built from `crafting_data.json` (791 items, 548 recipes, 40 vaults) and the creature tables in `Info.md`.

All art is **placeholder sprites** in `assets/sprites/`, which can be replaced file by file. See `assets/sprites/README.md` for the conventions and `assets/sprites/CATALOGUE.md` for the full list.

## Run

Open `VaultHunter/project.godot` in Godot 4.7 and press F5, or run:

```
"C:\Users\Eric_\Desktop\Godot4.7.exe" --path "C:\Eric\ClaudCoworkPlayground\Crafting Game\VaultHunter"
```

## Co-op (ZeroTier or LAN)

Up to 8 players can play together. One player hosts (title screen or Esc menu, then **Co-op**), and the others join by the host's ZeroTier IP, or find the host with **Search the network**. The game uses UDP port 24565, plus 24566 for search.

- Every player keeps their own hunter, pack and save.
- Creatures are shared. Kills give XP and quest credit to everyone in the same map. Loot and gathering are rolled separately for each player.
- To join a vault someone has opened, use the gate's **⚑ Join** entry. It costs no Keystone.
- Enter opens chat.

To set up beta testers (ZeroTier network, firewall, troubleshooting), see **[BETA_TESTING.md](BETA_TESTING.md)**. To make the zip, run `tools/build_beta.sh` (it needs the Godot 4.7 export templates). Then run `python tools/serve_beta.py` to let testers download it from your PC over ZeroTier.

## Controls

| Input | Action |
|---|---|
| WASD | Move |
| Mouse | Aim |
| Left click | Attack with your weapon (melee arc, arrows, bolts or magic, by weapon type) |
| Right click, Q, E, R, T | Ability slots. Bind any unlocked spell or weapon art to any slot in the Disciplines window (K). Defaults: Weapon Skill, Firebolt, Stone Shard, Water Jet, Gust |
| Space | Dodge roll (brief invulnerability) |
| Shift | Sprint |
| F | Interact, gather, or fish (face the water) |
| 1-4 | Quick slots (potions, food, bombs) |
| I | Character sheet and pack |
| K | Disciplines: skills, ability bindings, infusions |
| C | Crafting |
| J | Journal (vaults, bestiary, quests, help) |
| M | Map |
| Esc | Menu |
| F5 | Save (in the Vale only) |
| Enter | Chat (co-op) |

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
- **Disciplines**: six skills that level (1 to 30) by being used. Each level adds damage and a school bonus, and levels 5, 10, 15, 20 and 25 unlock spells, weapon arts and passives:
  - **Fire**: Firebolt, Fire Wall, Meteor; Kindling, Wildfire (burning foes explode), Phoenix Heart (cheat death)
  - **Earth** (blunt damage): Stone Shard, Earthen Spikes (root), Quake (stun); Bedrock, Aftershock, Stoneskin
  - **Water** (frost damage): Water Jet, Frost Nova, Healing Tide, Maelstrom (pulls foes in); Undertow, Wellspring
  - **Wind** (lightning damage): Gust (interrupts wind-ups), Chain Lightning, Tailwind, Cyclone; Eye of the Storm, Zephyr
  - **Melee**: Whirlwind, Dash Strike, Sundering Blow; Momentum, Bloodthirst, Executioner
  - **Ranged**: Volley, Rain of Arrows, Piercing Shot; Steady Aim, Ricochet, Hunter's Mark
  - Elemental combos: Water Soaks, then Fire makes Steam, Wind Conducts (stun) and Earth Mudlocks (root). Wind spreads burns (Firestorm), and Fire on Sundered foes is Magma.
  - **Infusion**: each Fire, Earth, Water or Wind spell you cast charges your weapon with its element (up to 3, oldest drops, fades after 12 s). With 2 or 3 charged, your next melee swing or ranged shot releases the ability for that set where it strikes:
    - 10 pairs, such as Flare (Fire + Fire), Scald (Fire + Water), Quagmire (Earth + Water) and Thunderhead (Water + Wind)
    - 4 pure triples: Inferno, Tectonic Break, Tidal Wave, Hurricane
    - 4 mixed triples: Meteor Swarm, Plasma Storm, Avalanche, Obsidian Eruption
    - two of one element plus a third releases the mixed pair at 140%, with a bonus from the doubled element
    - one element on its own imbues your weapon hits (and a staff or wand's attacks) with it
  - Weapon arts need the right weapon: melee arts a melee weapon, ranged arts a bow or crossbow. Weapon Skill adapts: Whirlwind, Volley, or Arcane Burst with a staff or wand.
  - The other five spells (Holy Smite, Venom Spray, Void Rift, Shadow Step, Arcane Barrage) are lore spells that still unlock by character level.
- **Progression**:
  - XP, levels and attribute points
  - Lodge ranks (clear a whole band to rank up), which gate gear grade and the Outer Ring
  - the Lodge Primer quest and contracts
  - hunger and meals
  - a hidden Undergate behind the Deep Keystone

## Layout

- `data/`: game data (re-create it with `python ../tools/build_data.py`)
- `scripts/core/`: `db.gd` (data), `game.gd` (player state and rules), `skills.gd` (disciplines, spells, arts, passives, combos, slots), `infusion.gd` (infusion recipes), `spawns.gd`, procedural `icons.gd` and `tilegen.gd`
- `scripts/world/`: `overworld.gd`, `mine.gd`, `vault.gd` (built on `world.gd`)
- `scripts/entities/`: player, enemies, projectiles, gathering, stations, effects
- `scripts/net/`: co-op. `net.gd` (the `Net` autoload: ENet session, instances, creature sync, chat, discovery) and `avatar.gd` (other players)
- `scripts/ui/`: HUD and windows
- `scripts/gfx/`: sprite loader (`sprites.gd`), sprite catalogue (`sprite_specs.gd`), placeholder art (`painters.gd`), baker (`sprite_baker.gd`)
- `assets/sprites/`: all game art, plus `sprites.json` (frame and anchor manifest)

## Dev checks

```
# headless smoke test of the whole loop (writes user://test_save.json, not your save)
Godot4.7.exe --headless --path VaultHunter -- --autotest
# two-process co-op test on localhost (host + joiner): connect, shared creatures, hits, kill credit, party vault, authority hand-over
bash ../tools/nettest.sh
# rewrite assets/sprites/CATALOGUE.md (art briefs) from the sprite specs
Godot4.7.exe --headless --path VaultHunter -- --catalogue
# re-bake missing placeholder sprites (needs a window)
Godot4.7.exe --path VaultHunter -- --bake-sprites
# renders screenshots to %APPDATA%\Godot\app_userdata\Vault Hunter- Ashgrove Vale\shots
Godot4.7.exe --path VaultHunter -- --shots
```

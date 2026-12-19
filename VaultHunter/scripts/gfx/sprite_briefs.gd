extends RefCounted
## Art briefs for every sprite: what it is, where it appears, and what kind of art suits it.
## Used by catalogue.gd to write assets/sprites/CATALOGUE.md.

const STYLE_GUIDE = """## Style guide (applies to everything)

**Setting.** Ashgrove Vale is a cosy-but-dangerous low-fantasy valley. Kindlemark is a walled town of timber and grey
stone built around a ring of ancient arches (the Gate Circle). Beneath it lie forty Vaults, sealed pocket worlds left
by the vanished Lattice-wrights: root cellars, drowned chapels, clockwork foundries, frozen citadels, star observatories.
The tone is warm and storybook in town, eerie and characterful in the Vaults. Think readable silhouettes and charm
over grit.

**Perspective.** Top-down 3/4 (oblique) view. You see the top and the front face of things: buildings show a roof and
a front wall, characters are seen from slightly above, side-on. Never pure overhead, never isometric.

**Scale.** One floor tile is 32x32 px. The player is about 14 px wide and 34 px tall. The camera zooms 1.6x and the
game uses nearest-neighbour filtering, so **pixel art at native resolution** gives the crispest result. Painted art also
works, but it will be scaled by a non-integer factor, so avoid very fine detail.

**Readability.** A 1 px dark outline (near black, or a dark shade of the local colour) keeps sprites readable on grass,
stone and dark vault floors. Light comes from the **top left**: highlight top-left edges and shade bottom-right.

**Shadows.** The game draws a soft oval shadow under creatures, characters and most props. **Don't paint a ground
shadow** into those sprites. Buildings get no automatic shadow, so they may include a small contact shadow at the base.

**Darkness.** Vaults and the Deeps are dark, lit by the player's light, braziers and crystals. Night falls in the Vale.
Avoid very dark palettes, which vanish in the gloom. Make light sources (flames, lit windows, crystals, portal glow)
bright and saturated so they read as emissive.

**Tinted sprites** (marked *tinted*). The game multiplies every pixel by a colour: a grade colour, a creature's
species colour, a vault theme, an element. Paint these in **greyscale, mostly light values** (about 60-95% white), with
darker greys for shading and form. Pure white shows the tint at full strength. Real colours get multiplied too: red
under a blue tint becomes dark purple. Keep any accents that must not change (eyes, teeth) black or white.

**Facing.** Characters, creatures, weapons and projectiles face **right**. The game mirrors them for left.

**Animation.** Strips loop left to right at the listed fps. Small motion (a 1-2 px bob, flickering flames, flapping
wings) is plenty at this scale.

**Format.** PNG with straight (non-premultiplied) alpha. Keep the frame size and anchor of the placeholder, or update
`sprites.json` to match your file.
"""

const SECTIONS = [
	["characters/", "Characters", "The player is built from layers drawn in this order: body, armour (if a chest piece is equipped), helm (if a head piece is equipped), then the held weapon and shield. All three body layers share the same 5-frame layout, and their pixels must line up exactly."],
	["weapons/", "Held weapons", "Drawn in the player's hand and rotated to point at the mouse cursor; during a melee attack they swing through an arc. Paint each weapon pointing **right**, with the grip on the anchor. They are tinted by grade (Iron grey, Silversteel pale blue, Emberglass orange, Dusksteel violet, Starsilver ice white, Voidforged purple, Riftsteel teal, Dawnforged gold, Eclipsium crimson, Wrightsteel ivory). Paint blades and heads light grey; the wood also takes the tint, so keep it a mid grey-brown."],
	["npcs/", "Town NPCs", "Kindlemark's named townsfolk stand at their stations. They are drawn untinted, so paint them in full colour. Give each a strong silhouette prop or colour that hints at their trade. The idle loop is 2 frames: a gentle breathing bob."],
	["enemies/", "Enemies", "All 240 creatures from the data share nine generic bodies. Each is painted at **radius 16** (roughly a 32x32 body inside the 96x96 frame), scaled to the creature's real size (12 to 30 or more), tinted with that creature's own colour, and flushed orange/blue/green by burn, chill and poison. Hits flash it white. Paint in light greys with clear dark eyes. Keep the design generic enough to stand in for every creature listed. To give a specific creature its own art, use `enemies/creatures/` (see the README there)."],
	["props/", "Props & scenery", "Static decoration. Files ending in `_0`, `_1`, ... are random variants: add `_3`, `_4` and so on for more variety, and the game finds them automatically. The game draws a soft shadow under most props."],
	["buildings/", "Buildings", "Kindlemark's buildings, in timber and grey stone. Each sits on a solid footprint of tiles: the sprite's width matches the footprint and its anchor is the bottom centre. Show the roof (most of the height) and a front wall strip with a door in the **centre** of the bottom edge, because the NPC or station stands just in front of it."],
	["gather/", "Gatherables", "Resource nodes the player harvests with E. Each must read instantly as its material from a few tiles away. `_depleted` versions show the spent node (a stump, rubble, cut stalks) until it regrows."],
	["stations/", "Stations", "Interactable objects: crafting stations, travel points and town furniture. They should look usable and inviting. Floating name labels are drawn above them by the game."],
	["vfx/", "Visual effects & projectiles", "Effects are tinted by element or by the attacker's colour, so paint them **white or light grey**. Soft alpha edges are fine. They are drawn on top of the world and scaled to the size of the attack."],
	["items/", "Item icons", "Shared icons, one per item category. The game tints them per item: by grade for gear and ingots, by vault for monster drops, red/blue/green for health/mana/stamina potions, and so on. Paint 32x32 greyscale with a dark outline, a single object, centred, with the light from the top left. For a specific item's own icon (untinted, full colour), use `items/id/<item_id>.png`."],
	["tiles/", "Terrain tiles", "Each file is a 128x32 strip of four 32x32 variants of one terrain. The game picks a variant per cell by position, so all four must tile seamlessly with each other on every side. Keep the texture subtle and low contrast: characters and loot must stay readable on top."],
]

const BRIEFS = {
	"characters/player_body": "The Vault Hunter: a fresh Initiate with no armour. Simple adventurer's tunic, trousers, boots, bare head with hair. Frame 0 is idle. Frames 1-4 are a walk cycle (legs alternating, a 1-2 px bob). Leave the right hand free: the weapon is drawn separately at about (0,-4) relative to the anchor.",
	"characters/player_armor": "Chest-armour overlay drawn over the body when a body piece is equipped, tinted by its grade. Cover only the torso so the head and legs show through. Plate, leather and cloth all share this one layer, so aim for a neutral \"armoured tunic\" read. Match player_body's bob exactly.",
	"characters/player_helm": "Helm overlay drawn when a head piece is equipped, tinted by grade. A simple cap or open helm that leaves the face visible. Match player_body's bob exactly.",
	"characters/shield": "Small round or heater shield, seen face-on, held at the player's side. Tinted by grade.",
	"characters/sorrel_body": "Sorrel, the gate fox who follows the player and fetches loot: a small, bright orange fox with a cream chest and dark paws, facing right, with a happy trot loop. Leave out the tail: it is drawn separately.",
	"characters/sorrel_tail": "One fluffy fox tail with a white tip, pointing left from the anchor (the joint). The game draws one per tail (Sorrel grows a new tail for every band of Vaults cleared, up to nine) and fans them out by rotating this sprite.",
	"weapons/longsword": "Classic straight double-edged sword with a crossguard. The balanced all-rounder.",
	"weapons/greatsword": "Huge two-handed blade, clearly longer and broader than the longsword.",
	"weapons/greataxe": "Big two-handed axe with a broad (single or double) bit on a long haft. Slow and heavy.",
	"weapons/blade": "Elegant single-edged blade (used by the Second-Hand Blade signature weapon): a clockwork or minute-hand feel suits it.",
	"weapons/cutlass": "Curved sailor's sabre with a basket or knuckle guard (Fogreaver Cutlass).",
	"weapons/crescent": "Butcher's crescent: a short, wide curved chopping blade (Butcher's Crescent).",
	"weapons/whip-blade": "Segmented blade that extends like a whip (Showstopper Whip-Blade): showy, circus flair.",
	"weapons/dagger": "Short stabbing knife. Small and quick.",
	"weapons/spear": "Long shaft with a leaf-shaped tip. Reach is its identity, so keep it long.",
	"weapons/trident": "Three-pronged fishing/war trident on a long shaft (Tidecaller Trident).",
	"weapons/warhammer": "Massive two-handed hammer with a heavy block head. The slowest, hardest hitter.",
	"weapons/hammer": "One-handed forge hammer (Slagbreaker Hammer). Smaller head than the warhammer.",
	"weapons/shortbow": "Short recurve bow held vertically, with the string on the left and the limbs curving right. Fires arrows.",
	"weapons/crossbow": "Crossbow seen from above: stock pointing right, bow limbs across the front. Fires heavy bolts.",
	"weapons/wand": "Short wand with a focus gem or orb at the tip. Fires quick magic bolts.",
	"weapons/staff": "Tall wooden staff topped with a large orb or crystal. Fires slow, exploding magic orbs.",
	"weapons/bellstaff": "Pilgrim's staff hung with a small bell at the top (Pilgrim's Bellstaff). Holy flavour.",
	"npcs/bryn_tallow": "Bryn Tallow, the Forge Row blacksmith: sturdy, soot-smudged, leather apron, maybe tongs or a hammer. Stands by the anvil.",
	"npcs/orrin_vey": "Orrin Vey, master of the Tempering Hall's blue anvil: precise and scholarly, in blue work robes, with spectacles or a tempering rod.",
	"npcs/marla_coin": "Marla Coin, market trader: friendly and shrewd, with a merchant's coat, coin purse and headscarf. \"14 Crowns the lot, love.\"",
	"npcs/tamsin_reed": "Tamsin Reed, the lapidary who cuts gems: careful hands, a jeweller's loupe, purple/violet clothes.",
	"npcs/nan_hobble": "Nan Hobble, cook at the Last Lantern Inn: a warm, round innkeeper with an apron and a ladle or a steaming pot.",
	"npcs/warden_hesk_morrow": "Warden Hesk Morrow of the Vault Hunters' Lodge: a weathered veteran in green Lodge colours, with a cloak and a badge of rank. Gives the player quests.",
	"npcs/npc": "Generic townsperson, used as the fallback for any unnamed NPC.",
	"enemies/blob": "Squishy amorphous creature (oozes, jellies, spores, gel, grubs, leeches). The idle loop is a squash-and-stretch wobble.",
	"enemies/flyer": "Winged creature hovering above its shadow (wasps, moths, wisps, imps, bats, glyphs). Body in the middle, two big translucent wings, flapping fast.",
	"enemies/construct": "Animated object or golem (golems, living tomes, mimics, suits of armour, clockwork). Blocky and rigid, with one glowing eye; a slight hop is the only motion.",
	"enemies/beast": "Four-legged animal (hounds, toads, beetles, gnawers, eels, drakes). Body side-on facing right, head at the front, legs trotting.",
	"enemies/humanoid": "Two-legged figure holding a blade or tool (knights, priests, miners, revenants, scribes, cooks). The catch-all body for most named guardians.",
	"enemies/wolf": "Grey Wolf of the Vale: lean, pointed ears, hunts in packs at night.",
	"enemies/boar": "Tusked Boar: stocky with visible tusks; charges.",
	"enemies/stag": "Thicket Stag: graceful deer with antlers. Peaceful; flees.",
	"enemies/hare": "Vale Hare: small, long ears. Peaceful; flees.",
	"enemies/boss_crown": "Small golden crown floating above guardians and rare bosses, marking them as special. Drawn untinted.",
	"props/tree": "Broadleaf oak/ash tree: trunk at the bottom, a big rounded canopy. The forests of Whisperwood Edge, Stagrun Thicket, the Listening Grove and the town.",
	"props/pine": "Conifer: a narrow tiered triangle. Highfold Pass, Stonebrow Hold, Coppervein Mine, Whisperwood Edge.",
	"props/deadtree": "Bare, leafless dead tree. Lantern Bog, Smokewhistle Kilns, Hethelwatch Ruin. Spooky but not horror.",
	"props/bush": "Low leafy shrub, some with red berries. Everywhere in the Vale.",
	"props/rock": "Grey boulder or stone. Quarry, hills, mines, the Pale Footings.",
	"props/flower": "A small cluster of wildflowers, about 16x10 px of colour. Meadows and town greens.",
	"props/reeds": "Cattail reeds with brown seed heads. Riverbanks, Thornmere, Lantern Bog.",
	"props/mushroom": "A cluster of 2-4 mushrooms. *Tinted:* the caps take the colour (red in the Vale, the vault's accent colour underground), so paint the caps light and keep the stems near white.",
	"props/ruin": "Broken stone column or wall stub, overgrown or cracked. Hethelwatch Ruin, Stonebrow Hold, the Pale Footings.",
	"props/pillar": "Carved stone pillar inside Vault rooms. *Tinted* by each vault's wall colour (mossy green, sea-teal, ash-red, frost-blue, bone, brass, starry violet), so keep the carving generic and readable in grey.",
	"props/brazier": "Iron brazier with a burning fire, lighting Vault rooms (the game adds a coloured light). Flame flickers over 4 frames.",
	"props/torch": "Wooden torch on a post, at the Coppervein Deeps entrance. Flickering flame.",
	"props/campfire": "Ring of stones with crossed logs and a flame. Wilderness cooking spots: the player cooks food here.",
	"props/lamp": "Iron street lamp on a post with a warm lit pane. Lines the streets of Kindlemark and glows at night. Two-frame gentle flicker.",
	"props/crystal": "Glowing crystal cluster. The Coppervein Deeps and the Listening Grove. *Tinted* per depth/vault. Paint it bright, with a highlight streak.",
	"props/bones": "A scatter of bones and a small skull on the ground. Vault floors, the Rattlewarren. Flat, low profile.",
	"props/grave": "Weathered headstone. Hethelwatch Ruin.",
	"props/barrel": "Wooden barrel. Forge Row.",
	"props/fence": "Short wooden fence section, 32 px wide. Reserved: not placed yet. Farmsteads would suit it.",
	"props/well": "Town well with a stone ring, dark water and a little roof. Kindlemark.",
	"props/statue": "Stone statue of a robed figure on a plinth. The Pale Footings and Vault Hearts (the guardian's chamber). *Tinted* per vault.",
	"props/lilypad": "Lily pad floating on water, sometimes with a pink flower. Sits on water tiles.",
	"props/stalagmite": "Rock spike rising from the cave floor. The Coppervein Deeps. *Tinted* per depth.",
	"props/stall": "Market stall with a striped awning and goods on the counter. Kindlemark Market Square. Variants 0/1/2 have red, blue and gold awnings.",
	"props/tent": "Canvas traveller's tent. Milestone Waystation.",
	"props/kiln": "Domed brick pottery kiln with a chimney. Smokewhistle Kilns.",
	"props/cart": "Wooden mine/hand cart. Coppervein Mine, Greystone Quarry.",
	"props/sign": "Wooden signpost. Milestone Waystation.",
	"props/gate_arch": "One of the ten stone arches ringing the Gate Circle, each standing for a band of Vaults. Ancient, carved, a little mysterious. Unlit state.",
	"props/gate_arch_glow": "Overlay shown inside the arch once that band's Vaults have been cleared: a glowing portal haze plus a lit keystone gem. *Tinted* by the band's grade colour.",
	"props/trap_down": "Spike plate in a Vault floor, retracted: a metal grate with holes. Flat, seen from above.",
	"props/trap_warn": "Same plate about to fire: the holes glow red as a warning.",
	"props/trap_up": "Same plate with spikes extended. It must clearly read as dangerous.",
	"buildings/lodge": "The Vault Hunters' Lodge (9x5 tiles): the largest, most important building. Green roof, a banner or crest over the door, chimney. North of the Gate Circle.",
	"buildings/smithy": "Bryn Tallow's smithy on Forge Row (6x4): red-brown roof, big chimney, soot.",
	"buildings/tempering_hall": "Orrin Vey's Tempering Hall (7x4): blue slate roof, more refined stonework, a blue-glowing vibe.",
	"buildings/lapidary": "Tamsin Reed's small gem shop (4x3): purple roof, a sparkling sign.",
	"buildings/inn": "The Last Lantern Inn (7x4): warm and welcoming, lantern by the door, chimney, lit windows.",
	"buildings/house": "The player's purchasable house on Hearthstone Lane (5x3): modest timber cottage.",
	"gather/tree": "Choppable tree that gives Timber. Make it look like a healthy, useful tree, distinct from the decorative trees if possible.",
	"gather/tree_depleted": "Fresh-cut stump left after chopping.",
	"gather/pine": "Resin pine that gives Resin (and some Timber). Show visible amber resin drops on the trunk.",
	"gather/pine_depleted": "Stump with a little resin.",
	"gather/boulder": "Quarry boulder that gives Fieldstone: plain grey rock.",
	"gather/boulder_depleted": "Small pile of rubble.",
	"gather/coal": "Coal seam: dark rock with black glittering coal.",
	"gather/coal_depleted": "Spent coal rubble.",
	"gather/copper": "Copper ore rock with orange-green copper flecks.",
	"gather/copper_depleted": "Spent copper rubble.",
	"gather/iron": "Iron ore rock with rusty red-brown flecks.",
	"gather/iron_depleted": "Spent iron rubble.",
	"gather/ore_rock": "Ore vein rock in the Coppervein Deeps (needs a pickaxe). *Tinted* by the cave's rock colour. The ore glints are a separate layer on top.",
	"gather/ore_specks": "Only the shiny ore crystals or flecks, aligned over ore_rock. *Tinted* by the ore: iron, silverine, embercite, duskstone, starsilver, voidstone, riftstone, dawnstone, eclipsite, wrightstone. Paint the flecks white with a sparkle.",
	"gather/ore_rock_depleted": "Mined-out rock rubble. *Tinted* like ore_rock.",
	"gather/clay": "Clay deposit: a mound of wet orange-brown clay.",
	"gather/clay_depleted": "Dug-out hollow.",
	"gather/fiber": "Flax / wild fibre plants: tall pale-green stalks with seed heads. Gives Plant Fiber.",
	"gather/fiber_depleted": "Cut stalks.",
	"gather/herbs": "Wild herb bush with small white/violet flowers. Gives Wild Herbs.",
	"gather/herbs_depleted": "Picked-over sprig.",
	"gather/crate": "Breakable wooden crate in Vaults (smashed by attacks or E). Drops loot.",
	"gather/chest": "Treasure chest, closed: wood with gold trim. Found at wing ends, in lairs, and after the guardian falls.",
	"gather/chest_open": "Same chest, opened and empty.",
	"gather/scavenge": "Pile of rubble/debris worth searching in Vaults. *Tinted* by the vault colour. The game adds a small sparkle on top.",
	"stations/anvil": "Bryn Tallow's iron anvil (the crafting station for weapons, armour and tools), drawn beside the smith.",
	"stations/temper_anvil": "Orrin Vey's famous blue anvil at the Tempering Hall, with a faint magical glow pulsing over 2 frames.",
	"stations/furnace": "Forge Row's public brick furnace with a glowing mouth (smelting). Fire flickers over 4 frames.",
	"stations/home_forge": "The player's own Home Forge in the yard on Hearthstone Lane: grey stone, otherwise like the furnace.",
	"stations/board": "Lodge contracts notice board with pinned papers.",
	"stations/gate_altar": "The centrepiece of the Gate Circle where Keystones are used to open Vaults: a round stone dais with a keystone socket and ten coloured gems (one per grade) slowly orbiting. Ancient magic. Loops over 8 frames.",
	"stations/bed": "Inn bed seen from above, with pillow and blanket. The player rests here.",
	"stations/pit": "Dark hole with a ladder going down: the Coppervein Deeps entrance and the way to the next depth.",
	"stations/ladder": "Ladder leading up and out: the exit at the top of each mine depth.",
	"stations/arch": "Portal arch inside Vaults (the Arrival Arch to leave, the Heart Arch after victory). Stone frame only. *Tinted* per vault.",
	"stations/arch_glow": "The shimmering portal filling the arch, with motes rising over 8 frames. *Tinted* per vault (or gold for the Heart Arch).",
	"stations/garden_growing": "The player's garden bed with small seedlings.",
	"stations/garden_ready": "The same bed, grown and flowering, ready to harvest herbs and fibre.",
	"vfx/spark": "Tiny soft glowing dot used for particles, trails and bursts. White.",
	"vfx/ring": "Thin circle outline (radius 60) that expands and fades: impacts, nova spells, healing.",
	"vfx/slash": "Melee swing trail: a crescent arc spanning 120 degrees, pointing right from the pivot at the centre, radius about 64. White, thick at the middle and tapering at the ends. It is stretched for wider or narrower weapons.",
	"vfx/telegraph_circle": "Danger zone on the ground before a boss attack lands: a filled translucent disc with a solid rim. White (tinted red).",
	"vfx/telegraph_line": "Danger lane before a charge, extending right from the anchor. It is stretched to length. White (tinted red).",
	"vfx/hit": "Quick impact flash where a blow lands: a starburst that grows and fades over 4 frames.",
	"vfx/explosion": "Bomb / fireball / splash explosion: an expanding burst with debris, fading out over 6 frames.",
	"vfx/void_rift": "The Void Rift spell: a swirling vortex on the ground that loops for several seconds. Arcane and unsettling.",
	"vfx/proj_arrow": "Arrow in flight, pointing right. Drawn untinted.",
	"vfx/proj_bolt": "Crossbow bolt: shorter and heavier than the arrow. Drawn untinted.",
	"vfx/proj_bomb": "Thrown bomb or flask, tumbling (the game spins it). Tinted by its element.",
	"vfx/proj_orb": "Magic orb: firebolts, wand shots and enemy projectiles. A bright core with a soft glow. Tinted by element.",
}

const TILE_BRIEFS = {
	"grass": "Main meadow grass, with occasional tiny flowers (yellow/pink) in one variant.",
	"grass2": "Lighter, drier patch of grass mixed into meadows.",
	"forest": "Darker forest-floor grass under the trees.",
	"dirt": "Packed earth: the Rattlewarren, quarry edges.",
	"path": "Worn dirt road connecting the town to every region.",
	"sand": "Sand shoreline around water and the river ford.",
	"water": "Shallow water (blocks walking; fishing spots). Gentle ripple marks.",
	"deep": "Deep water at the centre of lakes and rivers.",
	"cobble": "Kindlemark cobblestone streets and the Gate Circle plaza: small grey cobbles.",
	"walltop": "Top of the town wall seen from above: grey stone blocks.",
	"wallface": "Front face of a wall or cliff (used where the floor is below it). Brick courses, light top edge, darker bottom.",
	"snow": "Snow on Highfold Pass.",
	"rock": "Rocky ground: quarry, hills, mine area.",
	"bog": "Murky marsh ground: Lantern Bog.",
	"farm": "Tilled farm rows: Oldmill Farmsteads.",
	"ash": "Sooty grey earth: Smokewhistle Kilns.",
	"pale": "Pale bleached stone ground: the Pale Footings.",
	"bogwater": "Dark green bog water pools.",
	"cliff": "Impassable cliff/rock at the edge of the map.",
	"wood": "Wooden plank floor (reserved for interiors).",
	"cave": "Cave floor of the Coppervein Deeps. *Tinted* by depth, from earthy brown to deep violet.",
	"vfloor": "Vault flagstone floor. *Tinted* by vault theme. Large flagstones suit the ancient, built feel.",
	"carpet": "Ceremonial runner down the middle of the Heart and lair rooms. *Tinted* (floor colour mixed with the accent).",
}

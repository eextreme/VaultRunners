extends RefCounted
## The catalogue of every sprite the game draws: key, frame size, frame count, anchor, fps.
## The baker renders placeholders from it and writes assets/sprites/sprites.json.

const Painters = preload("res://scripts/gfx/painters.gd")

const ICON_KEYS = ["sword", "dagger", "axe", "hammer", "spear", "bow", "crossbow", "wand", "staff", "shield", "head", "body",
	"legs", "hands", "feet", "ring", "neck", "trinket", "pickaxe", "potion", "bomb", "food", "fish", "ore", "ingot", "gem_rough",
	"gem_cut", "keystone", "shard", "trophy", "star", "pouch", "orb", "claw", "hide", "cloth", "log", "stone", "clay", "sheaf",
	"drop", "leaf", "meat", "crowns"]
const ENEMY_SHAPES = ["blob", "flyer", "construct", "beast", "humanoid", "wolf", "boar", "stag", "hare"]

## tint: true = painted neutral and coloured by the game with modulate.
static func s(key: String, fw: int, fh: int, ox: int, oy: int, frames: int = 1, fps: int = 8, tint: bool = false, params: Dictionary = {}, note: String = "") -> Dictionary:
	return {"key": key, "fw": fw, "fh": fh, "ox": ox, "oy": oy, "frames": frames, "fps": fps, "tint": tint, "params": params, "note": note}

static func all() -> Array:
	var L: Array = []
	# characters
	L.append(s("characters/player_body", 40, 52, 20, 40, 5, 10, false, {}, "frame 0 idle, 1-4 walk cycle; faces right"))
	L.append(s("characters/player_armor", 40, 52, 20, 40, 5, 10, true, {}, "body-armour layer, tinted by armour grade; frames match player_body"))
	L.append(s("characters/player_helm", 40, 52, 20, 40, 5, 10, true, {}, "helm layer, tinted by helm grade; frames match player_body"))
	L.append(s("characters/shield", 16, 16, 8, 8, 1, 8, true, {}, "offhand shield, tinted by grade"))
	L.append(s("characters/sorrel_body", 32, 32, 16, 24, 4, 8, false, {}, "Sorrel the gate fox, faces right"))
	L.append(s("characters/sorrel_tail", 24, 16, 20, 10, 1, 8, false, {}, "one tail; anchor = joint; drawn once per tail"))
	for wt in DB.WEAPONS:
		if wt != "fists":
			L.append(s("weapons/" + wt, 64, 40, 14, 20, 1, 8, true, {}, "held weapon pointing right; anchor = grip; tinted by grade"))
	for n in Painters.NPCS:
		L.append(s("npcs/" + n, 32, 44, 16, 34, 2, 2, false, {}, "town NPC idle"))
	# enemies
	for sh in ENEMY_SHAPES:
		L.append(s("enemies/" + sh, 96, 96, 48, 60, 4, 6, true, {}, "generic body at radius 16, scaled to the creature's size and tinted per creature; faces right"))
	L.append(s("enemies/boss_crown", 32, 20, 16, 18, 1, 8, false, {}, "drawn above guardians and rares"))
	# props
	for v in [["tree", 3, 64, 80, 32, 70], ["pine", 3, 56, 88, 28, 80], ["bush", 3, 32, 24, 16, 18], ["rock", 3, 36, 28, 18, 19],
		["flower", 3, 24, 20, 12, 12], ["reeds", 2, 24, 32, 12, 28], ["mushroom", 2, 24, 20, 12, 14], ["ruin", 3, 24, 56, 12, 50],
		["lilypad", 2, 16, 16, 8, 8], ["stalagmite", 2, 20, 44, 10, 40], ["stall", 3, 68, 48, 34, 42]]:
		for i in v[1]:
			var tint: bool = v[0] in ["mushroom", "stalagmite"]
			L.append(s("props/%s_%d" % [v[0], i], v[2], v[3], v[4], v[5], 1, 8, tint, {"seed": i if v[0] == "stall" else i + 1}, "variant %d" % i))
	L.append(s("props/deadtree", 32, 48, 16, 42))
	L.append(s("props/pillar", 32, 56, 16, 50, 1, 8, true, {}, "tinted by the vault's wall colour"))
	L.append(s("props/brazier", 24, 40, 12, 36, 4, 8))
	L.append(s("props/torch", 16, 40, 8, 36, 4, 8))
	L.append(s("props/campfire", 32, 36, 16, 26, 4, 8))
	L.append(s("props/lamp", 16, 52, 8, 48, 2, 2))
	L.append(s("props/crystal", 28, 36, 12, 30, 4, 4, true, {}, "tinted by depth/vault colour"))
	L.append(s("props/bones", 24, 16, 12, 10))
	L.append(s("props/grave", 20, 32, 10, 28))
	L.append(s("props/barrel", 20, 32, 10, 28))
	L.append(s("props/fence", 36, 20, 18, 16))
	L.append(s("props/well", 44, 62, 22, 44))
	L.append(s("props/statue", 36, 64, 18, 58, 1, 8, true))
	L.append(s("props/tent", 52, 40, 26, 34))
	L.append(s("props/kiln", 40, 48, 20, 42))
	L.append(s("props/cart", 44, 28, 22, 20))
	L.append(s("props/sign", 32, 36, 16, 32))
	L.append(s("props/gate_arch", 40, 64, 20, 60, 1, 8, false, {}, "one of the ten Gate Circle arches"))
	L.append(s("props/gate_arch_glow", 40, 64, 20, 60, 1, 8, true, {}, "overlay when the arch's band is cleared, tinted by grade colour"))
	for t in ["trap_down", "trap_warn", "trap_up"]:
		L.append(s("props/" + t, 32, 32, 16, 16))
	for b in Painters.BUILDINGS:
		var d: Dictionary = Painters.BUILDINGS[b]
		var w: int = d["w"] * 32 + 16
		var h: int = d["h"] * 32 + 34
		L.append(s("buildings/" + b, w, h, w / 2, h - 4, 1, 8, false, {}, "anchor = bottom centre of the %dx%d tile footprint" % [d["w"], d["h"]]))
	# gatherables
	L.append(s("gather/tree", 64, 80, 32, 70, 1, 8, false, {}, "Timber"))
	L.append(s("gather/tree_depleted", 64, 80, 32, 70))
	L.append(s("gather/pine", 56, 88, 28, 80, 1, 8, false, {}, "Resin"))
	L.append(s("gather/pine_depleted", 56, 88, 28, 80))
	for k in [["boulder", "fieldstone"], ["coal", "coal"], ["copper", "copper_ore"], ["iron", "iron_ore"]]:
		L.append(s("gather/" + k[0], 32, 28, 16, 20, 1, 8, false, {"color": DB.item_color(k[1])}))
		L.append(s("gather/%s_depleted" % k[0], 32, 28, 16, 20))
	L.append(s("gather/ore_rock", 32, 28, 16, 20, 1, 8, true, {}, "Deeps ore vein rock, tinted by depth"))
	L.append(s("gather/ore_specks", 32, 28, 16, 20, 1, 8, true, {}, "ore glints, tinted by the ore's colour"))
	L.append(s("gather/ore_rock_depleted", 32, 28, 16, 20, 1, 8, true))
	for k in ["clay", "fiber", "herbs"]:
		var h := 20 if k == "clay" else (32 if k == "fiber" else 24)
		L.append(s("gather/" + k, 28, h, 14, h - 6))
		L.append(s("gather/%s_depleted" % k, 28, h, 14, h - 6))
	L.append(s("gather/crate", 26, 26, 13, 20))
	L.append(s("gather/chest", 32, 30, 16, 24))
	L.append(s("gather/chest_open", 32, 30, 16, 24))
	L.append(s("gather/scavenge", 30, 20, 15, 13, 1, 8, true, {}, "rubble pile, tinted by vault colour"))
	# stations
	L.append(s("stations/anvil", 32, 20, 16, 12))
	L.append(s("stations/temper_anvil", 32, 24, 16, 16, 2, 3))
	L.append(s("stations/furnace", 48, 68, 24, 62, 4, 8))
	L.append(s("stations/home_forge", 48, 68, 24, 62, 4, 8))
	L.append(s("stations/board", 44, 48, 22, 44))
	L.append(s("stations/gate_altar", 84, 84, 42, 42, 8, 4))
	L.append(s("stations/bed", 32, 40, 16, 22))
	L.append(s("stations/pit", 48, 48, 24, 24, 1, 8, false, {}, "Deeps entrance / descend"))
	L.append(s("stations/ladder", 28, 38, 14, 32))
	L.append(s("stations/arch", 52, 80, 26, 76, 1, 8, true, {}, "vault arch stone, tinted per vault"))
	L.append(s("stations/arch_glow", 52, 80, 26, 76, 8, 8, true, {}, "portal glow, tinted per vault"))
	L.append(s("stations/garden_growing", 84, 44, 42, 26))
	L.append(s("stations/garden_ready", 84, 44, 42, 26))
	# vfx
	L.append(s("vfx/spark", 10, 10, 5, 5, 1, 8, true, {}, "particle"))
	L.append(s("vfx/ring", 128, 128, 64, 64, 1, 8, true, {}, "expanding ring, radius 60"))
	L.append(s("vfx/slash", 140, 140, 70, 70, 1, 8, true, {}, "melee swing: 120 degree arc, radius 64, pointing right"))
	L.append(s("vfx/telegraph_circle", 128, 128, 64, 64, 1, 8, true, {}, "ground attack warning, radius 62"))
	L.append(s("vfx/telegraph_line", 64, 32, 0, 16, 1, 8, true, {}, "charge warning, stretched along the path"))
	L.append(s("vfx/hit", 32, 32, 16, 16, 4, 16, true))
	L.append(s("vfx/explosion", 128, 128, 64, 64, 6, 14, true))
	L.append(s("vfx/void_rift", 128, 128, 64, 64, 4, 6, true))
	L.append(s("vfx/proj_arrow", 26, 8, 13, 4, 1, 8, false, {}, "points right"))
	L.append(s("vfx/proj_bolt", 26, 10, 13, 5))
	L.append(s("vfx/proj_bomb", 18, 18, 9, 9, 1, 8, true))
	L.append(s("vfx/proj_orb", 18, 18, 9, 9, 1, 8, true, {}, "spells and enemy shots, tinted by element"))
	return L

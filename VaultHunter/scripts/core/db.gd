extends Node
## Static game data, loaded from data/crafting_data.json and data/creatures.json.

const NUMERALS = ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
const TIER_COLORS = [
	Color(0.80, 0.76, 0.66), # 0 tierless
	Color(0.66, 0.66, 0.68), # Iron
	Color(0.80, 0.88, 0.98), # Silversteel
	Color(1.00, 0.56, 0.22), # Emberglass
	Color(0.62, 0.50, 0.78), # Dusksteel
	Color(0.70, 0.96, 1.00), # Starsilver
	Color(0.62, 0.30, 0.95), # Voidforged
	Color(0.22, 0.90, 0.78), # Riftsteel
	Color(1.00, 0.84, 0.32), # Dawnforged
	Color(0.92, 0.25, 0.35), # Eclipsium
	Color(1.00, 0.98, 0.88), # Wrightsteel
]
const RARITY_COLORS = {
	"common": Color(0.85, 0.85, 0.85), "uncommon": Color(0.45, 0.9, 0.45),
	"rare": Color(0.4, 0.65, 1.0), "elite": Color(0.75, 0.45, 1.0),
	"trophy": Color(1.0, 0.7, 0.2), "legendary": Color(1.0, 0.5, 0.15),
}
const ELEMENT_COLORS = {
	"slash": Color(0.9, 0.9, 0.9), "pierce": Color(0.85, 0.85, 0.7), "blunt": Color(0.8, 0.7, 0.6),
	"fire": Color(1.0, 0.45, 0.15), "frost": Color(0.55, 0.85, 1.0), "lightning": Color(1.0, 0.95, 0.35),
	"holy": Color(1.0, 0.92, 0.6), "void": Color(0.65, 0.3, 1.0), "shadow": Color(0.45, 0.4, 0.6),
	"arcane": Color(0.85, 0.45, 1.0), "poison": Color(0.5, 0.9, 0.3),
	"earth": Color(0.78, 0.6, 0.36), "water": Color(0.3, 0.62, 1.0), "wind": Color(0.7, 1.0, 0.85),
}
# discipline elements map onto the creature data's weaknesses and resistances.
const ELEMENT_ALIAS = {"earth": "blunt", "water": "frost", "wind": "lightning"}
const GEAR_CATS = ["weapon", "armour", "shield", "accessory", "tool"]
const EQUIP_SLOTS = ["weapon", "offhand", "head", "body", "hands", "legs", "feet", "neck", "ring", "trinket"]
const SLOT_W = {"head": 0.15, "body": 0.30, "legs": 0.20, "hands": 0.10, "feet": 0.10, "offhand": 0.25}
const ARMOUR_W = {"heavy": 1.0, "light": 0.7, "cloth": 0.45}

# kind: melee / proj.  arc in degrees.
const WEAPONS = {
	"longsword": {"kind": "melee", "dmg": 1.0, "cd": 0.45, "range": 64, "arc": 110, "phys": "slash", "kb": 120},
	"greatsword": {"kind": "melee", "dmg": 1.65, "cd": 0.80, "range": 80, "arc": 150, "phys": "slash", "kb": 220},
	"greataxe": {"kind": "melee", "dmg": 1.55, "cd": 0.75, "range": 72, "arc": 140, "phys": "slash", "kb": 200},
	"blade": {"kind": "melee", "dmg": 0.9, "cd": 0.36, "range": 60, "arc": 120, "phys": "slash", "kb": 90},
	"cutlass": {"kind": "melee", "dmg": 0.9, "cd": 0.36, "range": 60, "arc": 120, "phys": "slash", "kb": 90},
	"crescent": {"kind": "melee", "dmg": 0.95, "cd": 0.4, "range": 62, "arc": 140, "phys": "slash", "kb": 100},
	"whip-blade": {"kind": "melee", "dmg": 0.85, "cd": 0.45, "range": 110, "arc": 46, "phys": "slash", "kb": 60},
	"dagger": {"kind": "melee", "dmg": 0.62, "cd": 0.24, "range": 48, "arc": 80, "phys": "pierce", "kb": 50, "crit": 12},
	"spear": {"kind": "melee", "dmg": 1.0, "cd": 0.5, "range": 96, "arc": 34, "phys": "pierce", "kb": 140},
	"trident": {"kind": "melee", "dmg": 1.05, "cd": 0.5, "range": 96, "arc": 44, "phys": "pierce", "kb": 140},
	"warhammer": {"kind": "melee", "dmg": 1.75, "cd": 0.9, "range": 66, "arc": 120, "phys": "blunt", "kb": 320},
	"hammer": {"kind": "melee", "dmg": 1.4, "cd": 0.7, "range": 62, "arc": 110, "phys": "blunt", "kb": 260},
	"shortbow": {"kind": "proj", "dmg": 0.8, "cd": 0.42, "speed": 640, "phys": "pierce", "life": 0.9, "pierce": 0, "kb": 60},
	"crossbow": {"kind": "proj", "dmg": 1.5, "cd": 0.9, "speed": 900, "phys": "pierce", "life": 0.8, "pierce": 2, "kb": 160},
	"wand": {"kind": "proj", "dmg": 0.78, "cd": 0.32, "speed": 520, "phys": "arcane", "life": 0.9, "pierce": 0, "kb": 40, "magic": true},
	"staff": {"kind": "proj", "dmg": 1.3, "cd": 0.75, "speed": 400, "phys": "arcane", "life": 1.1, "pierce": 0, "splash": 56, "kb": 120, "magic": true},
	"bellstaff": {"kind": "proj", "dmg": 1.35, "cd": 0.75, "speed": 400, "phys": "holy", "life": 1.1, "pierce": 0, "splash": 60, "kb": 120, "magic": true},
	"fists": {"kind": "melee", "dmg": 0.45, "cd": 0.35, "range": 42, "arc": 70, "phys": "blunt", "kb": 60},
}

const ELEMENT_KEYWORDS = [
	["fire", ["ember", "cinder", "ash", "volcan", "kingsfire", "slag", "molten", "flame", "fire", "furnace", "wyrmheart", "basalt", "drake"]],
	["frost", ["frost", "rime", "ice", "winter", "glacier", "snow"]],
	["lightning", ["storm", "thunder", "steam", "piston", "spark", "lightning", "tempest", "mainspring", "gale"]],
	["holy", ["bell", "hymn", "oath", "dawn", "sun", "saint", "halo", "cantor", "choir", "gilt", "seraph", "crowned"]],
	["void", ["void", "star", "rift", "eclipse", "unbidden", "keystone", "lattice"]],
	["shadow", ["shadow", "night", "moon", "umbra", "dusk", "showstopper", "top-hat"]],
	["arcane", ["ink", "index", "folio", "glyph", "mirror", "second-hand", "unwound", "clock"]],
	["poison", ["thorn", "briar", "spore", "hyphae", "bloom", "venom", "bile", "fang", "jade"]],
]

const VAULT_WATERS = {
	"Drowned Chapel": ["Narthex Steps", "Drowned Nave", "Flooded Sacristy"],
	"Steamveil Baths": ["Tepid Pools", "Great Drain", "Grand Caldarium"],
	"Becalmed Armada": ["Drowned Galley", "Listing Frigate", "Gangplank Maze", "Rationing Holds", "Mutineers' Hulk"],
	"Abyssal Reef": ["Coral Ledge", "Kelp Forest", "Whalefall", "Wreck Graveyard", "Sunken Lighthouse"],
	"Sunken Colossus": ["Ballast Halls"],
	"Drowned Moon": ["Silverstrand", "Silver Shallows", "Wrights' Tide Mill"],
	"Inkwrack Sea": ["Strand of Pulp", "Erasure Reefs", "Strikeout Grotto"],
}

# [keywords, floor, wall, accent]
const VAULT_THEMES = [
	[["root", "larder", "orchard", "glasshouse", "garden", "vivarium", "mycelium", "menagerie"], Color(0.24, 0.30, 0.18), Color(0.16, 0.20, 0.12), Color(0.55, 0.85, 0.35)],
	[["drowned", "baths", "reef", "armada", "sea", "colossus", "moon"], Color(0.16, 0.26, 0.30), Color(0.10, 0.16, 0.20), Color(0.35, 0.8, 0.9)],
	[["cinder", "molten", "ashen", "forge", "worldforge"], Color(0.30, 0.18, 0.14), Color(0.20, 0.10, 0.08), Color(1.0, 0.5, 0.2)],
	[["frost", "wyrmgrave", "skyway", "peak", "hermitage"], Color(0.62, 0.70, 0.78), Color(0.35, 0.42, 0.52), Color(0.7, 0.9, 1.0)],
	[["library", "ink", "mirror", "court"], Color(0.28, 0.22, 0.30), Color(0.18, 0.13, 0.20), Color(0.8, 0.6, 1.0)],
	[["barrow", "necropolis", "bonepetal", "minster", "oathhold"], Color(0.30, 0.29, 0.25), Color(0.18, 0.17, 0.15), Color(0.85, 0.82, 0.6)],
	[["clockwork", "clockless", "lattice", "bazaar", "quarry", "godstone"], Color(0.34, 0.28, 0.20), Color(0.22, 0.17, 0.11), Color(0.95, 0.75, 0.35)],
	[["star", "void", "endless", "unbidden", "maw", "wrightshome", "dawnspire", "sanctum"], Color(0.20, 0.16, 0.30), Color(0.11, 0.08, 0.18), Color(0.85, 0.7, 1.0)],
	[["storm", "spire", "chapel"], Color(0.27, 0.28, 0.33), Color(0.16, 0.17, 0.21), Color(0.75, 0.85, 1.0)],
]

const ORE_BY_DEPTH = {
	1: ["Iron Ore", "Silverine Ore"], 2: ["Silverine Ore", "Embercite Ore"], 3: ["Embercite Ore", "Duskstone Ore"],
	4: ["Duskstone Ore", "Starsilver Ore"], 5: ["Starsilver Ore", "Voidstone Ore"], 6: ["Voidstone Ore", "Riftstone Ore"],
	7: ["Riftstone Ore", "Dawnstone Ore"], 8: ["Dawnstone Ore", "Eclipsite Ore"], 9: ["Eclipsite Ore", "Wrightstone Ore"],
}
const GEM_ATTR = {"Cut Ruby": "str", "Cut Topaz": "dex", "Cut Emerald": "vit", "Cut Sapphire": "int", "Cut Amethyst": "art", "Cut Opal": "luck"}
const ATTR_NAMES = {"str": "Strength", "dex": "Dexterity", "int": "Intellect", "vit": "Vitality", "art": "Artifice", "luck": "Luck"}
const ATTR_DESC = {
	"str": "+4% melee damage", "dex": "+4% ranged damage, +1% attack speed", "int": "+4% magic damage, +5 mana",
	"vit": "+12 max health", "art": "+0.5% upgrade/exalt/cut chance, +0.4% masterwork", "luck": "+2% drop chance, +0.5% crit",
}
const RANK_NAMES = ["Initiate", "Ironmark", "Silvermark", "Embermark", "Duskmark", "Starmark", "Voidmark", "Riftmark", "Dawnmark", "Eclipsemark", "Wrightmark"]

var data: Dictionary = {}
var items: Dictionary = {}
var by_name: Dictionary = {}
var recipes: Dictionary = {}
var recipe_list: Array = []
var recipes_for: Dictionary = {}
var uses: Dictionary = {}
var vaults: Array = []
var vault_by_id: Dictionary = {}
var vault_by_name: Dictionary = {}
var creatures: Dictionary = {}
var gather_table: Dictionary = {}
var fish_table: Dictionary = {}
var values: Dictionary = {}
var buyable: Array = []
var grades: Array = []

func _ready() -> void:
	_load()

func _load() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/crafting_data.json"))
	creatures = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures.json"))
	grades = data["grades"]
	for it in data["items"]:
		it["tier"] = int(it["tier"])
		if it.has("buy_price"):
			it["buy_price"] = int(it["buy_price"])
		items[it["id"]] = it
		by_name[it["name"]] = it["id"]
	for r in data["recipes"]:
		var out_name: String = r["output"]["item"]
		r["out"] = by_name.get(out_name, "")
		r["qty"] = int(r["output"]["qty"])
		var ins: Array = []
		for inp in r["inputs"]:
			ins.append([by_name.get(inp["item"], ""), int(inp["qty"])])
		r["ins"] = ins
		r["tier"] = grade_tier(r.get("grade", ""))
		recipes[r["id"]] = r
		recipe_list.append(r)
		if not recipes_for.has(r["out"]):
			recipes_for[r["out"]] = []
		recipes_for[r["out"]].append(r["id"])
		for inp in ins:
			if not uses.has(inp[0]):
				uses[inp[0]] = []
			uses[inp[0]].append(r["id"])
	for it in data["items"]:
		for s in it["sources"]:
			if s["type"] == "gather":
				for loc in s["locations"]:
					if not gather_table.has(loc):
						gather_table[loc] = []
					gather_table[loc].append(it["id"])
			elif s["type"] == "fish":
				for loc in s["locations"]:
					if not fish_table.has(loc):
						fish_table[loc] = []
					fish_table[loc].append(it["id"])
		if it.has("buy_price"):
			buyable.append(it["id"])
	_build_vaults()
	_build_undergate()
	for id in items:
		value_of(id)

func _build_vaults() -> void:
	for v in data["vaults"]:
		v["band"] = int(v["band"])
		var lv: PackedStringArray = String(v["levels"]).split("-")
		v["lo"] = int(lv[0])
		v["hi"] = int(lv[1])
		v["keystone_id"] = by_name.get(v["keystone"], "")
		var d: Dictionary = v["drops"]
		v["common_id"] = by_name.get(d["common"], "")
		v["uncommon_id"] = by_name.get(d["uncommon"], "")
		v["elite_id"] = by_name.get(d["elite"], "")
		v["trophy_id"] = by_name.get(d["trophy"], "")
		v["shard_id"] = by_name.get(d["shard"], "")
		v["rare_id"] = by_name.get(v["rare"]["drop"], "")
		v["elite_name"] = "Elite"
		if v["elite_id"] != "":
			for s in items[v["elite_id"]]["sources"]:
				if s.has("from"):
					v["elite_name"] = s["from"]
		v["creatures"] = creatures.get(v["name"], [])
		v["waters"] = VAULT_WATERS.get(v["name"], [])
		v["theme"] = _theme_for(v["name"], v["band"])
		vaults.append(v)
		vault_by_id[v["id"]] = v
		vault_by_name[v["name"]] = v

var undergate: Dictionary = {}

func _build_undergate() -> void:
	var cs: Array = []
	for v in vaults:
		if v["band"] >= 9 and v["creatures"].size() >= 4:
			cs.append(v["creatures"][randi() % 3])
	cs.shuffle()
	var picks: Array = cs.slice(0, 4)
	picks.append({"name": "The Undergate Warden", "weak": ["holy", "lightning"], "resist": ["void", "shadow", "slash", "pierce"]})
	picks.append({"name": "The First Wright", "weak": ["holy"], "resist": ["void", "arcane"]})
	var base: Dictionary = vault_by_name["The Worldforge"]
	undergate = {
		"id": "the_undergate", "name": "The Undergate", "band": 10, "levels": "100", "lo": 100, "hi": 100,
		"keystone": "Deep Keystone", "keystone_id": "deep_keystone", "guardian": "The Undergate Warden",
		"guardian_weak_to": ["holy", "lightning"], "drops": base["drops"], "common_id": base["common_id"], "uncommon_id": base["uncommon_id"],
		"elite_id": base["elite_id"], "trophy_id": base["trophy_id"], "shard_id": base["shard_id"], "rare_id": base["rare_id"],
		"rare": {"name": "The First Wright", "drop": base["rare"]["drop"], "lair": "The Bottom Step"}, "elite_name": "The Last Delver",
		"creatures": picks, "waters": [], "theme": {"floor": Color(0.1, 0.08, 0.14), "wall": Color(0.04, 0.03, 0.07), "accent": Color(0.95, 0.85, 1.0)},
		"secret": true,
	}
	vault_by_id["the_undergate"] = undergate

func reroll_undergate() -> void:
	## Each descent draws its spoils from a different Outer Ring vault.
	var pool: Array = []
	for v in vaults:
		if v["band"] >= 9:
			pool.append(v)
	var b: Dictionary = pool[randi() % pool.size()]
	for k in ["common_id", "uncommon_id", "elite_id", "trophy_id", "rare_id"]:
		undergate[k] = b[k]
	undergate["shard_id"] = shard_id(10)

func _theme_for(vname: String, band: int) -> Dictionary:
	var low := vname.to_lower()
	for t in VAULT_THEMES:
		for kw in t[0]:
			if low.find(kw) >= 0:
				return {"floor": t[1], "wall": t[2], "accent": t[3]}
	var h := float(abs(vname.hash()) % 1000) / 1000.0
	return {"floor": Color.from_hsv(h, 0.3, 0.3), "wall": Color.from_hsv(h, 0.35, 0.18), "accent": Color.from_hsv(h, 0.6, 1.0)}

# ---------------------------------------------------------------- helpers
func grade_tier(gname: String) -> int:
	for g in grades:
		if g["name"] == gname:
			return int(g["tier"])
	return 0

func grade_name(t: int) -> String:
	if t >= 1 and t <= grades.size():
		return grades[t - 1]["name"]
	return ""

func ingot_id(t: int) -> String:
	if t >= 1 and t <= grades.size():
		return by_name.get(grades[t - 1]["ingot"], "")
	return ""

func shard_id(band: int) -> String:
	if band < 1 or band > 10:
		return ""
	return by_name.get("Vaultshard " + NUMERALS[band], "")

func item(id: String) -> Dictionary:
	return items.get(id, {})

func iname(id: String) -> String:
	return items[id]["name"] if items.has(id) else id

func id_of(n: String) -> String:
	return by_name.get(n, "")

func is_gear(id: String) -> bool:
	return items.has(id) and items[id]["category"] in GEAR_CATS

func slot_of(id: String) -> String:
	var it: Dictionary = items.get(id, {})
	match it.get("category", ""):
		"weapon": return "weapon"
		"shield": return "offhand"
		"tool": return "tool"
		"armour", "accessory": return it.get("slot", "")
	return ""

func weapon_profile(id: String) -> Dictionary:
	if id == "" or not items.has(id):
		return WEAPONS["fists"]
	return WEAPONS.get(items[id].get("weapon_type", "longsword"), WEAPONS["longsword"])

func element_of(id: String) -> String:
	var it: Dictionary = items.get(id, {})
	if not (it.get("signature", false) or it.get("exalted", false)):
		return ""
	var low: String = String(it["name"]).to_lower()
	for pair in ELEMENT_KEYWORDS:
		for kw in pair[1]:
			if low.find(kw) >= 0:
				return pair[0]
	var v: Dictionary = vault_by_name.get(it.get("vault", ""), {})
	if v.size() > 0 and v["guardian_weak_to"].size() > 0:
		return v["guardian_weak_to"][0]
	return ""

func rarity_of(id: String) -> String:
	return items.get(id, {}).get("rarity", "")

func item_color(id: String, tier: int = -1) -> Color:
	var it: Dictionary = items.get(id, {})
	if it.is_empty():
		return Color.WHITE
	var cat: String = it["category"]
	if tier < 0:
		tier = it["tier"]
	match cat:
		"weapon", "armour", "shield", "accessory", "tool", "ingot", "keystone":
			return TIER_COLORS[clampi(tier, 0, 10)]
		"ore":
			return TIER_COLORS[clampi(tier, 1, 10)] if it["tier"] > 0 else _ore_base_color(it["name"])
		"vaultshard":
			return TIER_COLORS[clampi(tier, 1, 10)].lerp(Color(0.5, 0.8, 1.0), 0.4)
		"vault_material", "guardian_trophy", "rare_drop":
			var v: Dictionary = vault_by_name.get(_vault_of_item(it), {})
			var base: Color = v["theme"]["accent"] if v.size() > 0 else Color.WHITE
			return base.lerp(RARITY_COLORS.get(it.get("rarity", "common"), Color.WHITE), 0.35)
		"consumable", "food", "component":
			var e: Dictionary = it.get("effect", {})
			match e.get("restore", ""):
				"health": return Color(1.0, 0.35, 0.35)
				"mana": return Color(0.4, 0.6, 1.0)
				"stamina": return Color(0.5, 0.95, 0.45)
			if cat == "food":
				return Color(0.95, 0.75, 0.45)
			return _hash_color(it["name"])
		"gem":
			return _gem_color(it["name"])
		"fish":
			return RARITY_COLORS.get(it.get("rarity", "common"), Color.WHITE).lerp(Color(0.6, 0.8, 0.9), 0.5)
		"material":
			return _ore_base_color(it["name"])
	return Color.WHITE

func _vault_of_item(it: Dictionary) -> String:
	if it.has("vault"):
		return it["vault"]
	for s in it.get("sources", []):
		if s.has("vault"):
			return s["vault"]
	return ""

func vault_of_item(id: String) -> String:
	return _vault_of_item(items.get(id, {}))

func _hash_color(s: String) -> Color:
	var h := float(abs(s.hash()) % 1000) / 1000.0
	return Color.from_hsv(h, 0.55, 0.95)

func _gem_color(n: String) -> Color:
	if n.find("Ruby") >= 0: return Color(1.0, 0.25, 0.3)
	if n.find("Topaz") >= 0: return Color(1.0, 0.8, 0.3)
	if n.find("Emerald") >= 0: return Color(0.3, 1.0, 0.5)
	if n.find("Sapphire") >= 0: return Color(0.3, 0.5, 1.0)
	if n.find("Amethyst") >= 0: return Color(0.75, 0.4, 1.0)
	return Color(0.9, 0.95, 1.0)

func _ore_base_color(n: String) -> Color:
	match n:
		"Clay": return Color(0.8, 0.5, 0.35)
		"Coal": return Color(0.35, 0.35, 0.38)
		"Copper Ore": return Color(0.95, 0.55, 0.3)
		"Fieldstone": return Color(0.7, 0.7, 0.68)
		"Game Meat": return Color(0.9, 0.4, 0.4)
		"Iron Ore": return Color(0.75, 0.55, 0.45)
		"Plant Fiber": return Color(0.75, 0.85, 0.45)
		"Raw Hide": return Color(0.75, 0.55, 0.35)
		"Resin": return Color(1.0, 0.7, 0.2)
		"Timber": return Color(0.7, 0.5, 0.3)
		"Wild Herbs": return Color(0.4, 0.9, 0.4)
	return Color(0.8, 0.8, 0.8)

func icon_key(id: String) -> String:
	var it: Dictionary = items.get(id, {})
	if it.is_empty():
		return "material"
	var n: String = it["name"]
	match it["category"]:
		"weapon":
			match it.get("weapon_type", ""):
				"longsword", "blade", "greatsword", "cutlass", "crescent": return "sword"
				"dagger": return "dagger"
				"greataxe": return "axe"
				"warhammer", "hammer": return "hammer"
				"spear", "trident": return "spear"
				"shortbow": return "bow"
				"crossbow": return "crossbow"
				"wand": return "wand"
				"staff", "bellstaff": return "staff"
				"whip-blade": return "sword"
			return "sword"
		"shield": return "shield"
		"armour": return it.get("slot", "body")
		"accessory": return it.get("slot", "ring")
		"tool": return "pickaxe"
		"ingot": return "ingot"
		"ore": return "ore"
		"gem": return "gem_cut" if n.begins_with("Cut") else "gem_rough"
		"fish": return "fish"
		"food": return "food"
		"keystone": return "keystone"
		"vaultshard": return "shard"
		"guardian_trophy": return "trophy"
		"rare_drop": return "star"
		"vault_material":
			match it.get("rarity", "common"):
				"uncommon": return "orb"
				"elite": return "claw"
			return "pouch"
		"consumable":
			if is_throwable(id): return "bomb"
			return "potion"
		"component":
			match n:
				"Tanned Leather": return "hide"
				"Woven Cloth": return "cloth"
				"Blank Keystone", "Deep Keystone": return "keystone"
				"Resonant Catalyst": return "gem_cut"
				"Trail Ration": return "food"
				"Binding Collar": return "neck"
			return "pouch"
		"material":
			match n:
				"Timber": return "log"
				"Fieldstone": return "stone"
				"Clay": return "clay"
				"Coal", "Copper Ore", "Iron Ore": return "ore"
				"Plant Fiber": return "sheaf"
				"Resin": return "drop"
				"Wild Herbs": return "leaf"
				"Game Meat": return "meat"
				"Raw Hide": return "hide"
	return "pouch"

func is_throwable(id: String) -> bool:
	var n: String = iname(id)
	for kw in ["Bomb", "Grenade", "Flask", "Bottled Lightning", "Flare", "Bulb", "Bottled Steam"]:
		if n.find(kw) >= 0 and n != "Venom Flask":
			return true
	return false

func throw_element(id: String) -> String:
	var n: String = iname(id).to_lower()
	if n.find("lightning") >= 0 or n.find("steam") >= 0: return "lightning"
	if n.find("bile") >= 0 or n.find("gas") >= 0: return "poison"
	if n.find("blackwave") >= 0: return "void"
	if n.find("flare") >= 0 or n.find("wisp") >= 0: return "holy"
	if n.find("fog") >= 0: return "frost"
	return "fire"

## Buff granted by an effect-less consumable or food. Returns {} if none.
func buff_of(id: String) -> Dictionary:
	var it: Dictionary = items.get(id, {})
	var n: String = it.get("name", "")
	var t: int = max(1, it.get("tier", 1))
	if it.get("category", "") == "food" and not it.has("effect"):
		return {"key": "well_fed", "name": "Well Fed", "dur": 180.0, "dmg": 0.10 + 0.01 * t, "regen": 0.004}
	if n == "Venom Flask": return {"key": "venom", "name": "Venom Coating", "dur": 90.0, "elem": "poison", "dmg": 0.1}
	if n == "Overclock Oil": return {"key": "overclock", "name": "Overclocked", "dur": 60.0, "aspd": 0.25}
	if n.find("Mist") >= 0 or n.find("Sea-Fog") >= 0 or n.find("Reflection") >= 0: return {"key": "veil", "name": "Veiled", "dur": 45.0, "dodge": 0.25}
	if n.find("Featherfall") >= 0 or n.find("Stirrup") >= 0: return {"key": "swift", "name": "Swift", "dur": 90.0, "speed": 0.25}
	if n.find("Salve") >= 0 or n.find("Embalmer") >= 0: return {"key": "ward", "name": "Warded", "dur": 90.0, "armor": 0.35, "regen": 0.006}
	if n.find("Graft") >= 0: return {"key": "graft", "name": "Grafted", "dur": 60.0, "regen": 0.02}
	if it.get("category", "") == "consumable" and not it.has("effect"):
		return {"key": "tonic", "name": "Invigorated", "dur": 60.0, "dmg": 0.1}
	return {}

func is_usable(id: String) -> bool:
	var it: Dictionary = items.get(id, {})
	if it.is_empty():
		return false
	if it.has("effect"):
		return true
	if it["category"] in ["consumable", "food"]:
		return true
	return false

# ---------------------------------------------------------------- value
func value_of(id: String) -> int:
	if values.has(id):
		return values[id]
	values[id] = 1 # cycle guard
	var it: Dictionary = items.get(id, {})
	if it.is_empty():
		return 1
	var v := 0.0
	var t: int = max(1, it["tier"])
	if it.has("buy_price"):
		v = it["buy_price"]
	elif recipes_for.has(id):
		var r: Dictionary = recipes[recipes_for[id][0]]
		for inp in r["ins"]:
			v += value_of(inp[0]) * inp[1]
		v = v * 1.2 / max(1, r["qty"])
	else:
		var g := pow(1.75, t - 1)
		match it["category"]:
			"ore": v = 6.0 * pow(1.8, t - 1)
			"gem": v = 30.0
			"vaultshard": v = 14.0 * g
			"fish":
				v = {"common": 4, "uncommon": 10, "rare": 30, "legendary": 160}.get(it.get("rarity", "common"), 5)
			"vault_material":
				v = {"common": 4, "uncommon": 9, "elite": 26}.get(it.get("rarity", "common"), 5) * g
			"guardian_trophy": v = 140.0 * g
			"rare_drop": v = 220.0 * g
			_: v = 4.0
	values[id] = max(1, int(round(v)))
	return values[id]

func sell_value(id: String, tier: int = -1) -> int:
	var v := float(value_of(id))
	if tier > 0 and is_gear(id):
		var base_t: int = max(1, items[id]["tier"])
		v *= pow(1.9, tier - base_t)
	return max(1, int(v * float(data["meta"]["sell_rate"])))

# ---------------------------------------------------------------- gear stats
func gear_stats(id: String, tier: int, mw: bool, x: Dictionary = {}) -> Dictionary:
	var it: Dictionary = items.get(id, {})
	var s := {}
	if it.is_empty():
		return s
	var eff: int = tier + (1 if mw else 0)
	var g := pow(1.6, eff - 1)
	var sig := 1.0
	if it.get("exalted", false):
		sig = 1.45
	elif it.get("signature", false):
		sig = 1.2
	match it["category"]:
		"weapon":
			var p: Dictionary = weapon_profile(id)
			s["dmg"] = 10.0 * p["dmg"] * g * sig
			s["elem"] = element_of(id)
		"armour":
			var sw: float = SLOT_W.get(it.get("slot", "body"), 0.15)
			var at: String = it.get("armour_type", "light")
			s["armor"] = sw * ARMOUR_W.get(at, 0.7) * 25.0 * g * sig
			match at:
				"heavy":
					s["hp"] = 60.0 * sw * g * sig
					s["speed"] = -0.015
				"light":
					s["crit"] = 1.5 * sig
					s["speed"] = 0.02
				"cloth":
					s["magic"] = 0.05 * sig
					s["mana"] = 40.0 * sw * eff * sig
		"shield":
			s["armor"] = 0.25 * 25.0 * g * sig
			s["block"] = 0.12
		"accessory":
			match it.get("slot", "ring"):
				"ring":
					s["dmgp"] = (0.04 + 0.01 * eff) * sig
					s["crit"] = 2.0 * sig
				"neck":
					s["hpp"] = (0.05 + 0.015 * eff) * sig
					s["mana"] = 10.0 * eff * sig
				_:
					s["luck"] = eff * sig
					s["dmgp"] = 0.03 * sig
					s["hpp"] = 0.03 * sig
					s["regen"] = 0.002 * sig
		"tool":
			s["mine"] = eff
	if x.has("b"):
		for k in ["dmg", "armor", "hp", "mana", "hpp", "dmgp", "magic"]:
			if s.has(k):
				s[k] *= 1.0 + float(x["b"])
	if x.get("e", "") != "" and s.has("dmg"):
		s["elem"] = x["e"]
	return s

func gear_display_name(id: String, tier: int, mw: bool, x: Dictionary = {}) -> String:
	var it: Dictionary = items.get(id, {})
	if it.is_empty():
		return id
	var n: String = it["name"]
	var base_t: int = it["tier"]
	if tier != base_t and tier > 0:
		var bg := grade_name(base_t)
		if bg != "" and n.begins_with(bg + " "):
			n = grade_name(tier) + n.substr(bg.length())
		else:
			n = n + " (" + grade_name(tier) + ")"
	if x.has("t"):
		n = String(x["t"]) + " " + n
	if mw:
		n = "Masterwork " + n
	return n

func sources_text(id: String) -> String:
	var it: Dictionary = items.get(id, {})
	var parts: Array = []
	for s in it.get("sources", []):
		match s["type"]:
			"gather": parts.append("Gather: " + ", ".join(s["locations"]))
			"buy": parts.append("Market: %d Crowns" % int(s["price"]))
			"craft": parts.append("Craft")
			"smelt": parts.append("Smelt (furnace)")
			"cook": parts.append("Cook (kitchen/campfire)")
			"fish": parts.append("Fish: " + ", ".join(s["locations"]))
			"mine":
				if s.get("depths") != null:
					var ds: Array = []
					for d in s["depths"]:
						ds.append(str(int(d)))
					parts.append("Mine: Coppervein Deeps depth " + "/".join(ds))
				else:
					parts.append("Mine: " + s.get("note", "deep in the Coppervein Deeps"))
			"drop": parts.append("Drop: %s (%s)" % [s.get("vault", "?"), s.get("from", "?")])
			"exalt": parts.append("Exalt at the Tempering Hall")
			"cut": parts.append("Cut at the Lapidary")
	if it.get("category", "") == "ore" and it["tier"] >= 7:
		parts.append("Depth %d+" % (it["tier"] - 1))
	return "\n".join(parts)

func describe(id: String, tier: int = -1, mw: bool = false, x: Dictionary = {}) -> String:
	var it: Dictionary = items.get(id, {})
	if it.is_empty():
		return id
	if tier < 0:
		tier = it["tier"]
	var lines: Array = []
	lines.append(gear_display_name(id, tier, mw, x) if is_gear(id) else it["name"])
	var sub: String = it["category"].capitalize()
	if it.has("weapon_type"): sub = String(it["weapon_type"]).capitalize()
	if it.has("armour_type"): sub = String(it["armour_type"]).capitalize() + " " + String(it.get("slot", "")).capitalize()
	if it["category"] == "accessory": sub = String(it.get("slot", "")).capitalize()
	if tier > 0: sub += " · " + grade_name(tier)
	if it.has("rarity"): sub += " · " + String(it["rarity"]).capitalize()
	if it.get("exalted", false): sub += " · Exalted"
	elif it.get("signature", false): sub += " · Signature"
	lines.append(sub)
	if is_gear(id):
		var s := gear_stats(id, tier, mw, x)
		if x.has("src"):
			lines.append("Free-forged with %s (+%d%%)" % [x["src"], int(float(x.get("b", 0)) * 100)])
		if s.has("dmg"):
			var p := weapon_profile(id)
			lines.append("Damage %d (%s%s) · %.2fs" % [int(s["dmg"]), p["phys"], (" + " + s["elem"]) if s["elem"] != "" else "", p["cd"]])
			lines.append("Chain: " + load("res://scripts/core/chains.gd").describe(id))
		if s.has("armor"): lines.append("Armour %d" % int(s["armor"]))
		if s.has("hp"): lines.append("+%d Health" % int(s["hp"]))
		if s.has("hpp"): lines.append("+%d%% Health" % int(s["hpp"] * 100))
		if s.has("mana"): lines.append("+%d Mana" % int(s["mana"]))
		if s.has("magic"): lines.append("+%d%% Magic damage" % int(s["magic"] * 100))
		if s.has("dmgp"): lines.append("+%d%% Damage" % int(s["dmgp"] * 100))
		if s.has("crit"): lines.append("+%.1f%% Crit" % s["crit"])
		if s.has("speed"): lines.append("%+d%% Move speed" % int(s["speed"] * 100))
		if s.has("luck"): lines.append("+%d Luck" % int(s["luck"]))
		if s.has("block"): lines.append("%d%% Block" % int(s["block"] * 100))
		if s.has("mine"): lines.append("Breaks rock up to %s" % grade_name(min(10, int(s["mine"]) + 1)))
	if it.has("effect"):
		lines.append("Restores %d %s" % [int(it["effect"]["amount"]), it["effect"]["restore"]])
	var b := buff_of(id)
	if b.size() > 0 and not it.has("effect"):
		lines.append("Grants %s for %ds" % [b["name"], int(b["dur"])])
	if is_throwable(id):
		lines.append("Throw at the cursor: %s burst" % throw_element(id))
	if it.has("use"):
		lines.append(String(it["use"]).capitalize())
	if it["category"] == "food":
		lines.append("Eases Hunger")
	lines.append("Value: %d Crowns" % value_of(id))
	var st := sources_text(id)
	if st != "":
		lines.append(st)
	return "\n".join(lines)

func vault_unlock_band_req(band: int) -> int:
	## minimum rank to open a band of vaults (bands 7-10 need Voidmark).
	return 6 if band >= 7 else 0

extends RefCounted
## Builds enemy configurations from vault and creature data.

const ARCH_KW = [
	["ranged", ["archer", "wisp", "imp", "glyph", "scribe", "lancer", "moth", "sprat", "eye", "fisher", "kite", "sniper", "spitter", "glasswing", "bat"]],
	["caster", ["cantor", "priest", "index", "tome", "curator", "embalmer", "astronomer", "revenant", "reciter", "manuscript", "attendant", "hierophant", "physician", "shepherd", "choir", "candle"]],
	["tank", ["golem", "knight", "brute", "hauberk", "guardian", "matron", "miner", "shambler", "drake", "striker", "walker", "colossus", "hermit", "squire", "barnacle", "grub"]],
	["charger", ["hound", "boar", "toad", "beetle", "weevil", "serpent", "eel", "strider", "drowner", "ram", "crawler", "stag"]],
	["fast", ["gnawer", "mite", "wasp", "rat", "leech", "mouser", "inkling", "spark", "climber", "thrall", "spawn", "tender"]],
]
const SHAPE_KW = [
	["blob", ["ooze", "jelly", "slime", "leech", "dough", "gel", "grub", "spawn", "amalgam", "gutworm", "clot", "bloom", "spore"]],
	["flyer", ["wasp", "moth", "wisp", "glasswing", "imp", "bat", "glyph", "kite", "gull", "star", "seraph", "swallow"]],
	["construct", ["golem", "attendant", "tome", "mimic", "hauberk", "construct", "striker", "guardian", "brute", "regulator", "gauge", "bell", "index", "manuscript", "colossus", "anvil", "squire", "statue", "vane", "keystone"]],
	["beast", ["hound", "toad", "beetle", "mite", "gnawer", "mouser", "eel", "serpent", "drake", "wyrm", "weevil", "crawler", "crayfish", "strider", "kraken", "worm", "rat", "wolf", "boar", "stag", "hare", "fox", "matron", "snapper", "hermit", "shell"]],
]
const ARCH_STATS = {
	"fast": [0.7, 0.7, 125.0], "melee": [1.0, 1.0, 90.0], "ranged": [0.75, 0.8, 78.0], "caster": [0.8, 1.0, 66.0],
	"tank": [1.8, 1.35, 58.0], "charger": [1.1, 1.2, 86.0], "passive": [0.6, 0.0, 110.0],
}
const BOSS_PATTERNS = ["burst", "aimed", "charge", "slam", "rain", "summon"]

static func escale(l: int) -> float:
	return pow(1.052, l - 1)

static func _kw(n: String, table: Array, dflt: String) -> String:
	var low := n.to_lower().replace("mother", "mthr")
	for pair in table:
		for kw in pair[1]:
			if low.find(kw) >= 0:
				return pair[0]
	return dflt

static func _color(n: String, accent: Color) -> Color:
	var h := float(abs(n.hash()) % 1000) / 1000.0
	return Color.from_hsv(h, 0.45, 0.8).lerp(accent, 0.35)

static func base_cfg(n: String, level: int, weak: Array, resist: Array, accent: Color, arch_override: String = "") -> Dictionary:
	var arch := arch_override if arch_override != "" else _kw(n, ARCH_KW, "melee")
	var shape := _kw(n, SHAPE_KW, "humanoid")
	var s: Array = ARCH_STATS.get(arch, ARCH_STATS["melee"])
	var e := escale(level)
	return {
		"name": n, "level": level, "hp": 36.0 * e * s[0], "dmg": 7.0 * e * s[1], "speed": s[2],
		"radius": 15.0 if arch == "tank" else 12.0, "weak": weak, "resist": resist, "arch": arch, "shape": shape,
		"color": _color(n, accent), "xp": int(8 + level * 2.2), "drops": [], "crowns": [0, 0], "patterns": [],
	}

static func _potion(band: int, kind: String) -> String:
	var best := ""
	for id in DB.items:
		var it: Dictionary = DB.items[id]
		if it["category"] == "consumable" and it.get("effect", {}).get("restore", "") == kind and it["tier"] <= band:
			if best == "" or DB.items[best]["tier"] < it["tier"]:
				best = id
	return best

static func vault_creature(v: Dictionary, idx: int, level: int, elite: bool = false) -> Dictionary:
	var cs: Array = v["creatures"]
	var c: Dictionary = cs[clampi(idx, 0, cs.size() - 1)] if cs.size() > 0 else {"name": "Vault Creature", "weak": [], "resist": []}
	var cfg := base_cfg(c["name"], level, c["weak"], c["resist"], v["theme"]["accent"])
	var b: int = v["band"]
	cfg["vault"] = v["id"]
	cfg["drops"] = [[v["common_id"], 0.55, 1, 2], [v["uncommon_id"], 0.16, 1, 1], [v["shard_id"], 0.12, 1, 1], [_potion(b, "health"), 0.04, 1, 1]]
	cfg["crowns"] = [int(2 * pow(b, 1.3)), int(6 * pow(b, 1.3))]
	if elite:
		cfg["elite"] = true
		cfg["name"] = "Elite " + c["name"]
		cfg["hp"] *= 3.5
		cfg["dmg"] *= 1.5
		cfg["radius"] *= 1.35
		cfg["xp"] *= 3
		cfg["drops"] = [[v["common_id"], 1.0, 1, 3], [v["uncommon_id"], 0.5, 1, 2], [v["elite_id"], 0.25, 1, 1], [v["shard_id"], 0.4, 1, 1]]
		cfg["crowns"] = [cfg["crowns"][0] * 3, cfg["crowns"][1] * 3]
	return cfg

static func named_elite(v: Dictionary, level: int) -> Dictionary:
	var cfg := vault_creature(v, 3, level)
	cfg["name"] = v["elite_name"]
	cfg["named"] = true
	cfg["elite"] = true
	cfg["hp"] *= 6.0
	cfg["dmg"] *= 1.7
	cfg["radius"] = 20.0
	cfg["xp"] *= 6
	cfg["drops"] = [[v["elite_id"], 1.0, 2, 3], [v["uncommon_id"], 1.0, 1, 2], [v["shard_id"], 1.0, 1, 2]]
	cfg["crowns"] = [int(20 * pow(v["band"], 1.4)), int(40 * pow(v["band"], 1.4))]
	cfg["patterns"] = ["slam"] if cfg["arch"] in ["tank", "melee", "charger", "fast"] else ["aimed"]
	return cfg

static func _pick_patterns(n: String, count: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = n.hash()
	var pool := BOSS_PATTERNS.duplicate()
	var out: Array = []
	for i in count:
		var k := r.randi() % pool.size()
		out.append(pool[k])
		pool.remove_at(k)
	return out

static func guardian(v: Dictionary, level: int) -> Dictionary:
	var cs: Array = v["creatures"]
	var entry: Dictionary = {}
	for c in cs:
		if c["name"] == v["guardian"]:
			entry = c
	if entry.is_empty() and cs.size() > 4:
		entry = cs[4]
	var weak: Array = v["guardian_weak_to"]
	var resist: Array = entry.get("resist", [])
	var cfg := base_cfg(v["guardian"], level, weak, resist, v["theme"]["accent"], "boss")
	cfg["shape"] = _kw(entry.get("name", v["guardian"]), SHAPE_KW, "humanoid")
	cfg["arch"] = "boss"
	cfg["boss"] = true
	cfg["vault"] = v["id"]
	cfg["hp"] = 36.0 * escale(level) * 22.0
	cfg["dmg"] = 7.0 * escale(level) * 1.9
	cfg["speed"] = 72.0
	cfg["radius"] = 30.0
	cfg["xp"] = int(8 + level * 2.2) * 25
	cfg["patterns"] = _pick_patterns(v["guardian"], 3)
	cfg["phase2"] = "spiral"
	cfg["minion"] = vault_creature(v, 0, max(1, level - 3))
	var b: int = v["band"]
	cfg["drops"] = [[v["trophy_id"], 1.0, 1, 1], [v["shard_id"], 1.0, 3, 5], [v["uncommon_id"], 1.0, 2, 4], [v["common_id"], 1.0, 3, 5], [v["elite_id"], 0.5, 1, 1], [_potion(b, "health"), 1.0, 1, 2]]
	cfg["crowns"] = [int(80 * pow(b, 1.6)), int(140 * pow(b, 1.6))]
	cfg["true_form"] = Game.guardian_beaten.has(v["id"]) and randf() < 0.4
	return cfg

static func rare(v: Dictionary, level: int) -> Dictionary:
	var cs: Array = v["creatures"]
	var resist: Array = cs[5]["resist"] if cs.size() > 5 else []
	var weak: Array = cs[5]["weak"] if cs.size() > 5 else []
	var cfg := base_cfg(v["rare"]["name"], level, weak, resist, v["theme"]["accent"])
	if cs.size() > 5:
		cfg["shape"] = _kw(cs[5]["name"], SHAPE_KW, "humanoid")
	cfg["arch"] = "boss"
	cfg["rare"] = true
	cfg["boss"] = true
	cfg["vault"] = v["id"]
	cfg["hp"] = 36.0 * escale(level) * 12.0
	cfg["dmg"] = 7.0 * escale(level) * 1.8
	cfg["speed"] = 80.0
	cfg["radius"] = 22.0
	cfg["xp"] = int(8 + level * 2.2) * 12
	cfg["patterns"] = _pick_patterns(v["rare"]["name"], 2)
	cfg["minion"] = vault_creature(v, 1, max(1, level - 3))
	cfg["drops"] = [[v["rare_id"], 1.0, 1, 1], [v["shard_id"], 1.0, 2, 3], [v["uncommon_id"], 1.0, 1, 2]]
	cfg["crowns"] = [int(60 * pow(v["band"], 1.5)), int(100 * pow(v["band"], 1.5))]
	return cfg

static func wildlife(kind: String, level: int) -> Dictionary:
	var cfg: Dictionary
	match kind:
		"hare":
			cfg = base_cfg("Vale Hare", level, [], [], Color(0.75, 0.65, 0.5), "passive")
			cfg["hp"] *= 0.5
			cfg["radius"] = 8.0
			cfg["shape"] = "hare"
			cfg["drops"] = [["game_meat", 1.0, 1, 1]]
		"stag":
			cfg = base_cfg("Thicket Stag", level, [], [], Color(0.6, 0.42, 0.28), "passive")
			cfg["hp"] *= 1.2
			cfg["radius"] = 13.0
			cfg["shape"] = "stag"
			cfg["drops"] = [["game_meat", 1.0, 1, 2], ["raw_hide", 0.85, 1, 2]]
		"boar":
			cfg = base_cfg("Tusked Boar", level, [], [], Color(0.45, 0.35, 0.3), "charger")
			cfg["shape"] = "boar"
			cfg["drops"] = [["game_meat", 1.0, 1, 2], ["raw_hide", 0.5, 1, 1]]
		"wolf":
			cfg = base_cfg("Grey Wolf", level, ["fire"], [], Color(0.55, 0.55, 0.6), "fast")
			cfg["shape"] = "wolf"
			cfg["drops"] = [["raw_hide", 0.45, 1, 1]]
		"wisp":
			cfg = base_cfg("Bog Lantern-Wisp", level, ["frost"], ["fire"], Color(0.6, 1.0, 0.6), "ranged")
			cfg["shape"] = "flyer"
			cfg["drops"] = [["resin", 0.4, 1, 1], ["wild_herbs", 0.4, 1, 2]]
		_:
			cfg = base_cfg("Vale Footpad", level, [], [], Color(0.5, 0.45, 0.4), "melee")
			cfg["shape"] = "humanoid"
			cfg["drops"] = [["trail_ration", 0.25, 1, 1], ["iron_ore", 0.25, 1, 2], ["minor_healing_draught", 0.1, 1, 1]]
	cfg["crowns"] = [0, 3 + level] if kind in ["wolf", "footpad", "wisp", "boar"] else [0, 0]
	cfg["xp"] = int(cfg["xp"] * (0.4 if kind in ["hare", "stag"] else 1.0))
	return cfg

static func cave(depth: int) -> Dictionary:
	var names := ["Tunnel Gnawer", "Deep Crawler", "Rock Grub", "Glow Bat", "Vein Golem"]
	var n: String = names[randi() % names.size()]
	var level := clampi(4 + (depth - 1) * 10 + randi() % 5, 1, 100)
	var cfg := base_cfg(n, level, ["blunt"] if n.find("Golem") >= 0 else ["fire"], ["pierce"] if n.find("Golem") >= 0 else [], Color(0.6, 0.55, 0.5))
	var band := clampi(depth, 1, 10)
	cfg["drops"] = [["coal", 0.35, 1, 2], [DB.shard_id(band), 0.06, 1, 1], ["rough_ruby", 0.02, 1, 1], ["rough_topaz", 0.02, 1, 1], ["rough_opal", 0.015, 1, 1]]
	cfg["crowns"] = [1, 4 * depth]
	return cfg

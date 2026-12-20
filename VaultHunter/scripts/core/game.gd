extends Node
## Player state, inventory, crafting rules, progression and saving.

signal inv_changed
signal stats_changed
signal message(text: String, color: Color)
signal quest_changed
signal level_up(lv: int)
signal skills_changed

const Skills = preload("res://scripts/core/skills.gd")
const Infusion = preload("res://scripts/core/infusion.gd")
const Tutorial = preload("res://scripts/core/tutorial.gd")

var save_path := "user://vault_hunter_save.json"
const QUEST_STEPS = [
	"Speak with Warden Hesk Morrow at the Lodge",
	"Gather or buy 2 Fieldstone, 1 Copper Ore and 1 Resin",
	"Craft a Blank Keystone (press C)",
	"Gather 2 Timber and craft the Rootcellar Warrens Keystone",
	"Open the Rootcellar Warrens gate at the Gate Circle",
	"Fight through the wings and defeat The Rootmother",
	"Return to Warden Hesk Morrow",
	"Lodge Primer complete. Clear every band 1 Vault to earn Ironmark",
]
const QUEST_REWARD = [0, 20, 30, 40, 50, 120, 250, 0]
const FORGE_COST = [0, 1500, 6000, 20000]
const FORGE_MAX_SMELT = [4, 6, 8, 10]
const HOUSE_COST = 400

var player: Node = null
var main: Node = null
var world: Node = null

var crowns := 0
var level := 1
var xp := 0
var attr_points := 0
var attrs := {"str": 0, "dex": 0, "int": 0, "vit": 0, "art": 0, "luck": 0}
var hp := 100.0
var mana := 50.0
var stamina := 100.0
var hunger := 100.0
var stacks: Dictionary = {}
var gear: Array = []
var equipped: Dictionary = {}
var next_uid := 1
var quick := ["", "", "", ""]
var cleared: Dictionary = {}
var guardian_beaten: Dictionary = {}
var house := false
var forge_tier := 0
var garden := false
var garden_ready_day := 0
var quest_stage := 0
var contracts: Array = []
var kills: Dictionary = {}
var exalt_fails: Dictionary = {}
var binds: Dictionary = Skills.DEFAULT_BINDS.duplicate()
var infusion: Array = []
var infusion_t := 0.0
var infusions_found: Dictionary = {}
var skills: Dictionary = {}
var last_trained := ""
var last_trained_t := 0.0
var buffs: Dictionary = {}
var day := 1
var time_of_day := 0.3
var play_time := 0.0
var seen_creatures: Dictionary = {}
var fox_bound := false
var in_game := false
var tut = Tutorial.new()
var tracked := "main"     # quest tracker entry the guide arrow follows: main, task, vault or contract
var tracker_mode := 0     # 0 full, 1 compact, 2 hidden

var near: Dictionary = {}
var st: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_setup_input()
	new_game()

func _setup_input() -> void:
	var keys := {
		"up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
		"dodge": [KEY_SPACE], "sprint": [KEY_SHIFT], "interact": [KEY_F],
		"ab_q": [KEY_Q], "ab_e": [KEY_E], "ab_r": [KEY_R], "ab_t": [KEY_T],
		"inventory": [KEY_I], "craft": [KEY_C], "map": [KEY_M], "journal": [KEY_J], "pause": [KEY_ESCAPE],
		"skills": [KEY_K], "follow": [KEY_G], "tracker": [KEY_L],
		"quick1": [KEY_1], "quick2": [KEY_2], "quick3": [KEY_3], "quick4": [KEY_4], "quicksave": [KEY_F5], "fullmap": [],
	}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in keys[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)
	for pair in [["attack", MOUSE_BUTTON_LEFT], ["ab_rmb", MOUSE_BUTTON_RIGHT]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
		var mb := InputEventMouseButton.new()
		mb.button_index = pair[1]
		InputMap.action_add_event(pair[0], mb)

func new_game() -> void:
	crowns = 30
	level = 1
	xp = 0
	attr_points = 0
	attrs = {"str": 0, "dex": 0, "int": 0, "vit": 0, "art": 0, "luck": 0}
	stacks = {}
	gear = []
	equipped = {}
	for s in DB.EQUIP_SLOTS:
		equipped[s] = 0
	next_uid = 1
	cleared = {}
	guardian_beaten = {}
	house = false
	forge_tier = 0
	garden = false
	quest_stage = 0
	contracts = []
	kills = {}
	exalt_fails = {}
	buffs = {}
	day = 1
	time_of_day = 0.3
	play_time = 0.0
	seen_creatures = {}
	fox_bound = false
	tut.reset()
	tracked = "main"
	reset_skills()
	binds = Skills.DEFAULT_BINDS.duplicate()
	infusion = []
	infusions_found = {}
	var sword := add_gear("iron_longsword", -1, false, false)
	equipped["weapon"] = sword["uid"]
	add("minor_healing_draught", 3, false)
	add("trail_ration", 2, false)
	quick = ["minor_healing_draught", "minor_mana_tonic", "trail_ration", ""]
	recalc()
	hp = st["max_hp"]
	mana = st["max_mana"]
	stamina = st["max_sta"]
	hunger = 100.0
	gen_contracts()

# ------------------------------------------------------------------ messages
func msg(text: String, color: Color = Color(0.92, 0.92, 0.86)) -> void:
	message.emit(text, color)

# ------------------------------------------------------------------ inventory
func count(id: String) -> int:
	if DB.is_gear(id):
		var n := 0
		for g in gear:
			if g["id"] == id and not is_equipped(g["uid"]):
				n += 1
		return n
	return stacks.get(id, 0)

func add(id: String, n: int = 1, announce: bool = true, how: String = "") -> void:
	if id == "" or n <= 0 or not DB.items.has(id):
		return
	if DB.is_gear(id):
		for i in n:
			add_gear(id, -1, false, announce)
		return
	stacks[id] = stacks.get(id, 0) + n
	if announce and how != "":
		msg("[%s: %dx %s]" % [how, n, DB.iname(id)], Color(0.75, 0.95, 0.7))
	inv_changed.emit()
	event("have", id)

func take(id: String, n: int = 1) -> bool:
	if count(id) < n:
		return false
	if DB.is_gear(id):
		for i in n:
			var best := {}
			for g in gear:
				if g["id"] == id and not is_equipped(g["uid"]):
					if best.is_empty() or g["tier"] < best["tier"]:
						best = g
			gear.erase(best)
	else:
		stacks[id] -= n
		if stacks[id] <= 0:
			stacks.erase(id)
	inv_changed.emit()
	return true

func add_gear(id: String, tier: int = -1, mw: bool = false, announce: bool = true) -> Dictionary:
	var it := DB.item(id)
	if tier < 0:
		tier = max(1, it.get("tier", 1))
	var inst := {"uid": next_uid, "id": id, "tier": tier, "mw": mw, "fails": 0}
	next_uid += 1
	gear.append(inst)
	if announce:
		msg("[🎒 NEW GEAR: %s]" % DB.gear_display_name(id, tier, mw), DB.TIER_COLORS[clampi(tier, 0, 10)])
	inv_changed.emit()
	return inst

func gear_inst(uid: int) -> Dictionary:
	for g in gear:
		if g["uid"] == uid:
			return g
	return {}

func is_equipped(uid: int) -> bool:
	for s in equipped:
		if equipped[s] == uid:
			return true
	return false

func equipped_inst(slot: String) -> Dictionary:
	var uid: int = equipped.get(slot, 0)
	if uid == 0:
		return {}
	return gear_inst(uid)

func max_equip_tier() -> int:
	return min(10, rank() + 2)

func equip(uid: int) -> bool:
	var g := gear_inst(uid)
	if g.is_empty():
		return false
	var slot := DB.slot_of(g["id"])
	if slot == "tool" or slot == "":
		msg("Tools work from your pack; no need to equip.")
		return false
	if g["tier"] > max_equip_tier():
		msg("[⚖ GRADE CHECK: %s gear needs the rank %s]" % [DB.grade_name(g["tier"]), DB.RANK_NAMES[clampi(g["tier"] - 2, 0, 10)]], Color(1, 0.5, 0.4))
		return false
	equipped[slot] = uid
	recalc()
	inv_changed.emit()
	return true

func unequip(slot: String) -> void:
	equipped[slot] = 0
	recalc()
	inv_changed.emit()

func remove_gear(uid: int) -> void:
	for s in equipped:
		if equipped[s] == uid:
			equipped[s] = 0
	var g := gear_inst(uid)
	if not g.is_empty():
		gear.erase(g)
	recalc()
	inv_changed.emit()

func best_pick() -> int:
	var best := 0
	for g in gear:
		if DB.item(g["id"]).get("category", "") == "tool":
			best = max(best, g["tier"] + (1 if g["mw"] else 0))
	return best

# ------------------------------------------------------------------ stats
func recalc() -> void:
	var sum := {"armor": 0.0, "hp": 0.0, "hpp": 0.0, "mana": 0.0, "magic": 0.0, "dmgp": 0.0, "crit": 0.0, "speed": 0.0, "luck": 0.0, "block": 0.0, "regen": 0.0}
	var cloth := 0
	for slot in DB.EQUIP_SLOTS:
		var g := equipped_inst(slot)
		if g.is_empty():
			continue
		var s := DB.gear_stats(g["id"], g["tier"], g["mw"], g.get("x", {}))
		for k in s:
			if sum.has(k):
				sum[k] += s[k]
		if DB.item(g["id"]).get("armour_type", "") == "cloth":
			cloth += 1
	var bsum := {"dmg": 0.0, "aspd": 0.0, "speed": 0.0, "armor": 0.0, "regen": 0.0, "dodge": 0.0, "dr": 0.0}
	var buff_elem := ""
	for k in buffs:
		var b: Dictionary = buffs[k]
		for key in bsum:
			if b.has(key):
				bsum[key] += b[key]
		if b.has("elem"):
			buff_elem = b["elem"]
	var r := rank()
	var s2 := {}
	s2["max_hp"] = (100.0 + 10.0 * (level - 1) + 12.0 * attrs["vit"] + sum["hp"]) * (1.0 + sum["hpp"] + 0.03 * r + 0.01 * (skill_lv("earth") - 1))
	s2["max_mana"] = (50.0 + 5.0 * (level - 1) + 5.0 * attrs["int"] + sum["mana"]) * (1.0 + 0.015 * (skill_lv("water") - 1))
	s2["mana_regen"] = 1.0 + 0.02 * (skill_lv("water") - 1)
	s2["max_sta"] = 100.0 + 2.0 * (level - 1)
	s2["armor"] = sum["armor"] * (1.0 + bsum["armor"])
	var w := equipped_inst("weapon")
	var wid: String = w.get("id", "")
	var prof := DB.weapon_profile(wid)
	var ws := DB.gear_stats(wid, w.get("tier", 1), w.get("mw", false), w.get("x", {})) if wid != "" else {"dmg": 4.5, "elem": ""}
	s2["weapon_id"] = wid
	s2["weapon_tier"] = w.get("tier", 1)
	s2["prof"] = prof
	s2["wdmg"] = ws.get("dmg", 4.5)
	var el: String = ws.get("elem", "")
	if el == "" and buff_elem != "":
		el = buff_elem
	s2["elem"] = el
	var all: float = 1.0 + 0.01 * (level - 1) + sum["dmgp"] + 0.03 * r + bsum["dmg"]
	s2["melee"] = all * (1.0 + 0.04 * attrs["str"])
	s2["ranged"] = all * (1.0 + 0.04 * attrs["dex"])
	s2["magic"] = all * (1.0 + 0.04 * attrs["int"] + sum["magic"])
	var is_bow: bool = prof["kind"] == "proj" and not prof.get("magic", false)
	s2["crit"] = 5.0 + 0.5 * attrs["luck"] + sum["crit"] + prof.get("crit", 0) + (0.3 * (skill_lv("ranged") - 1) if is_bow else 0.0)
	s2["aspd"] = 1.0 + 0.01 * attrs["dex"] + bsum["aspd"] + (0.005 * (skill_lv("melee") - 1) if prof["kind"] == "melee" else 0.0)
	s2["speed"] = max(0.6, 1.0 + sum["speed"] + bsum["speed"] + 0.005 * (skill_lv("wind") - 1))
	s2["dr"] = minf(0.75, bsum["dr"] + (0.1 if has_perk("bedrock") else 0.0))
	s2["luck"] = attrs["luck"] + sum["luck"]
	s2["regen"] = 0.002 + sum["regen"] + bsum["regen"]
	s2["block"] = sum["block"]
	s2["dodge"] = bsum["dodge"]
	s2["art"] = attrs["art"]
	s2["pick"] = best_pick()
	s2["cloth"] = cloth
	# magic power: how strong spells are, from the weapon grade.
	var mtier: int = w.get("tier", 1) + (1 if w.get("mw", false) else 0)
	s2["spell_power"] = 10.0 * pow(1.6, mtier - 1) * (1.0 if prof.get("magic", false) else 0.75)
	st = s2
	hp = min(hp, st["max_hp"])
	mana = min(mana, st["max_mana"])
	stamina = min(stamina, st["max_sta"])
	stats_changed.emit()

func xp_next() -> int:
	return int(40.0 * pow(level, 1.5) + 60.0)

func gain_xp(n: int) -> void:
	if level >= 100:
		return
	xp += n
	while xp >= xp_next() and level < 100:
		xp -= xp_next()
		level += 1
		attr_points += 2
		recalc()
		hp = st["max_hp"]
		mana = st["max_mana"]
		msg("[⭐ LEVEL UP: you are now level %d. +2 attribute points (press I)]" % level, Color(1, 0.9, 0.4))
		level_up.emit(level)
	stats_changed.emit()

# ------------------------------------------------------------------ disciplines (use-based skills)
func reset_skills() -> void:
	skills = {}
	for s in Skills.ORDER:
		skills[s] = {"lv": 1, "xp": 0}

func skill_lv(s: String) -> int:
	return int(skills.get(s, {}).get("lv", 1))

func skill_xp(s: String) -> int:
	return int(skills.get(s, {}).get("xp", 0))

func has_perk(id: String) -> bool:
	var p := Skills.perk(id)
	return p.size() > 0 and skill_lv(p["school"]) >= p["lvl"]

func knows(entry: Dictionary) -> bool:
	## a spell, art or perk from Skills: is it unlocked?
	if entry.get("school", "") == "":
		return level >= int(entry.get("lvl", 1))
	return skill_lv(entry["school"]) >= int(entry.get("lvl", 1))

func bind(slot: String, id: String) -> void:
	## put an ability in a slot; if it was already in another slot, the two swap.
	if not binds.has(slot):
		return
	for k in binds:
		if k != slot and binds[k] == id:
			binds[k] = binds[slot]
	binds[slot] = id
	event("bind", id)
	stats_changed.emit()

func infuse(elem: String) -> void:
	## an elemental spell charges the weapon (up to 3; the oldest drops).
	if not elem in Skills.ELEMENTS:
		return
	infusion.append(elem)
	while infusion.size() > Infusion.MAX:
		infusion.pop_front()
	infusion_t = Infusion.LIFE
	stats_changed.emit()

func infusion_ready() -> Dictionary:
	return Infusion.resolve(infusion)

func take_infusion() -> Dictionary:
	## consume the charged elements for a release. Returns the recipe, or {}.
	var r := Infusion.resolve(infusion)
	if r.is_empty():
		return {}
	var em := 0.0
	for e in infusion:
		em += school_mult(e)
		train(e, 4.0)
	r["emult"] = em / infusion.size()
	event("infuse", r["key"])
	r["elems"] = infusion.duplicate()
	infusion = []
	infusion_t = 0.0
	if not infusions_found.has(r["key"]):
		infusions_found[r["key"]] = true
		msg("[✦ NEW INFUSION: %s (%s)]" % [r["name"], " + ".join(r["elems"].map(func(x): return String(x).capitalize()))], Color(1, 0.9, 0.55))
	stats_changed.emit()
	return r

func school_mult(s: String) -> float:
	if not skills.has(s):
		return 1.0
	return 1.0 + 0.02 * (skill_lv(s) - 1)

func train(s: String, amount: float) -> void:
	## use-based XP: called whenever a discipline lands a hit, kills or casts.
	if not skills.has(s) or amount <= 0:
		return
	var sk: Dictionary = skills[s]
	if sk["lv"] >= Skills.MAX_LV:
		return
	sk["xp"] += maxi(1, int(round(amount)))
	last_trained = s
	last_trained_t = 3.0
	var leveled := false
	while sk["lv"] < Skills.MAX_LV and sk["xp"] >= Skills.xp_next(sk["lv"]):
		sk["xp"] -= Skills.xp_next(sk["lv"])
		sk["lv"] += 1
		leveled = true
		var sc: Dictionary = Skills.SCHOOLS[s]
		var col: Color = sc["color"]
		msg("[%s %s %d%s]" % [sc["icon"], sc["name"].to_upper(), sk["lv"], ": MASTERED" if sk["lv"] >= Skills.MAX_LV else ""], col.lightened(0.2))
		for u in Skills.unlocks_at(s, sk["lv"]):
			var how: String = {"spell": "new spell, bind it in K", "art": "new weapon art, bind it in K", "passive": "passive"}[u["kind"]]
			msg("   ✦ Unlocked %s (%s): %s" % [u["name"], how, u["desc"]], col.lightened(0.4))
		if player and player.has_method("fx_skill_up"):
			player.fx_skill_up(s, sk["lv"])
	if sk["lv"] >= Skills.MAX_LV:
		sk["xp"] = 0
	if leveled:
		recalc()
	skills_changed.emit()

func spend_attr(a: String) -> void:
	if attr_points <= 0:
		return
	attr_points -= 1
	attrs[a] += 1
	recalc()

func add_buff(b: Dictionary) -> void:
	var nb := b.duplicate()
	nb["t"] = b["dur"]
	buffs[b["key"]] = nb
	recalc()

func _process(delta: float) -> void:
	if not in_game:
		return
	play_time += delta
	var changed := false
	for k in buffs.keys():
		buffs[k]["t"] -= delta
		if buffs[k]["t"] <= 0:
			msg("%s wears off." % buffs[k]["name"], Color(0.7, 0.7, 0.7))
			buffs.erase(k)
			changed = true
	if changed:
		recalc()
	for k in buffs:
		if buffs[k].has("hps") and st.size() > 0:
			hp = minf(st["max_hp"], hp + float(buffs[k]["hps"]) * delta)
	last_trained_t = maxf(0.0, last_trained_t - delta)
	if infusion.size() > 0:
		infusion_t -= delta
		if infusion_t <= 0:
			infusion = []
			msg("Your infusion fades.", Color(0.7, 0.7, 0.7))
			stats_changed.emit()
	hunger = max(0.0, hunger - delta / 9.0)

# ------------------------------------------------------------------ rank
func band_cleared(b: int) -> bool:
	for v in DB.vaults:
		if v["band"] == b and cleared.get(v["id"], 0) <= 0:
			return false
	return true

func rank() -> int:
	var r := 0
	for b in range(1, 11):
		if band_cleared(b):
			r = b
		else:
			break
	return r

func rank_name() -> String:
	return DB.RANK_NAMES[rank()]

func vault_open_ok(v: Dictionary) -> bool:
	return rank() >= DB.vault_unlock_band_req(v["band"])

func tails() -> int:
	var t := 1
	for b in range(1, 11):
		var any := false
		for v in DB.vaults:
			if v["band"] == b and cleared.get(v["id"], 0) > 0:
				any = true
		if any:
			t += 1
	return min(t, 9)

func on_guardian_defeated(v: Dictionary) -> void:
	var before := rank()
	cleared[v["id"]] = cleared.get(v["id"], 0) + 1
	guardian_beaten[v["id"]] = true
	event("guardian", v["id"])
	var after := rank()
	if after > before:
		var reward := 150 * after * after
		crowns += reward
		msg("[🏅 RANK UP: you are now %s! +%d Crowns, +3%% health and damage]" % [DB.RANK_NAMES[after], reward], Color(1, 0.85, 0.3))
		if after == 6:
			msg("The twelve black arches of the Outer Ring wake.", Color(0.8, 0.6, 1))
	recalc()

# ------------------------------------------------------------------ crafting
func smelt_cap() -> int:
	var cap := 0
	if near.has("furnace"):
		cap = 4
	if near.has("home_forge"):
		cap = max(cap, FORGE_MAX_SMELT[forge_tier])
	return cap

func station_check(r: Dictionary) -> String:
	## returns "" if the recipe can be made here, else the reason.
	var out: Dictionary = DB.item(r["out"])
	match r["method"]:
		"smelt":
			var t: int = r["tier"]
			if smelt_cap() >= t:
				return ""
			if t <= 4:
				return "Needs the Forge Row furnace"
			return "Needs a Home Forge that melts %s (tier %d)" % [DB.grade_name(t), [0, 1, 1, 2, 2, 3, 3][clampi(t - 4, 0, 6)]]
		"cook":
			return "" if (near.has("kitchen") or near.has("campfire")) else "Needs a kitchen or campfire"
		"cut":
			return "" if near.has("lapidary") else "Needs the Lapidary in Kindlemark"
		"exalt":
			return "" if near.has("temper") else "Needs the Tempering Hall"
		_:
			if out.get("category", "") in ["weapon", "armour", "shield", "accessory", "tool", "ingot"]:
				return "" if (near.has("anvil") or near.has("home_forge")) else "Needs an anvil (Forge Row)"
	return ""

func can_afford(r: Dictionary, n: int = 1) -> bool:
	for inp in r["ins"]:
		if count(inp[0]) < inp[1] * n:
			return false
	return true

func max_craftable(r: Dictionary) -> int:
	var m := 999
	for inp in r["ins"]:
		m = min(m, int(count(inp[0]) / inp[1]))
	return m

func craft_chance(r: Dictionary) -> float:
	match r["method"]:
		"exalt": return clampf(0.5 + attrs["art"] * 0.005 + exalt_fails.get(r["id"], 0) * 0.05, 0.0, 1.0)
		"cut": return clampf(0.6 + attrs["art"] * 0.03, 0.0, 0.98)
	return 1.0

func craft(rid: String) -> bool:
	var r: Dictionary = DB.recipes[rid]
	if not can_afford(r):
		msg("[NOT ENOUGH MATERIALS for %s]" % DB.iname(r["out"]), Color(1, 0.5, 0.4))
		return false
	var reason := station_check(r)
	if reason != "":
		msg(reason, Color(1, 0.5, 0.4))
		return false
	var chance := craft_chance(r)
	if chance < 1.0 and randf() > chance:
		if r["method"] == "exalt":
			var ing := DB.ingot_id(r["tier"])
			take(ing, 2)
			exalt_fails[rid] = exalt_fails.get(rid, 0) + 1
			msg("[⚒ EXALT FAILED: the %s rejects the trophy. 2 ingots lost, +5%% next try]" % DB.iname(r["ins"][0][0]), Color(1, 0.55, 0.4))
		else:
			take(r["ins"][0][0], 1)
			msg("[💎 SHATTERED: the %s cracks under the wheel]" % DB.iname(r["ins"][0][0]), Color(1, 0.55, 0.4))
		return false
	var carried_mw := false
	for inp in r["ins"]:
		if DB.is_gear(inp[0]):
			for g in gear:
				if g["id"] == inp[0] and not is_equipped(g["uid"]):
					carried_mw = carried_mw or g["mw"]
					break
		take(inp[0], inp[1])
	var out: String = r["out"]
	if DB.is_gear(out):
		var t: int = max(r["tier"], DB.item(out).get("tier", 1))
		var mw := carried_mw
		if r["method"] == "craft" and randf() < 0.06 + attrs["art"] * 0.004:
			mw = true
		var inst := add_gear(out, t, mw, false)
		if mw and not carried_mw:
			msg("[✨ MASTERWORK: %s]" % DB.gear_display_name(out, t, true), Color(1, 0.85, 0.3))
		else:
			msg("[⚒ CRAFTED: 1x %s]" % DB.gear_display_name(out, inst["tier"], inst["mw"]), Color(0.75, 0.95, 0.7))
		if r["method"] == "exalt":
			exalt_fails.erase(rid)
	else:
		add(out, r["qty"], false)
		var verb: String = {"smelt": "🔥 SMELTED", "cook": "🍲 COOKED", "cut": "💎 CUT"}.get(r["method"], "⚒ CRAFTED")
		msg("[%s: %dx %s]" % [verb, r["qty"], DB.iname(out)], Color(0.75, 0.95, 0.7))
	event("craft", out)
	event("craft_method", r["method"])
	return true

# ------------------------------------------------------------------ free forge
func forge_need(template: String) -> int:
	var it := DB.item(template)
	if it.get("category", "") in ["weapon", "shield"] or it.get("slot", "") in ["body", "legs"]:
		return 3
	return 2

func forge_templates() -> Array:
	var out: Array = []
	for id in DB.items:
		var it: Dictionary = DB.items[id]
		if it["category"] in ["weapon", "armour", "shield", "accessory"] and it["tier"] == 1 and not it.get("signature", false) and not it.has("vault"):
			out.append(id)
	out.sort_custom(func(a, b): return DB.iname(a) < DB.iname(b))
	return out

func forge_bonus_of(bonus: String) -> Dictionary:
	if bonus == "":
		return {}
	var it := DB.item(bonus)
	var vname := DB.vault_of_item(bonus)
	var words: PackedStringArray = String(it["name"]).split(" ")
	var title := words[0]
	if not title.ends_with("'s"):
		title = title + "-touched"
	var x := {"src": it["name"], "t": title}
	var band: int = DB.vault_by_name.get(vname, {}).get("band", 1)
	if it["category"] == "guardian_trophy":
		x["b"] = 0.18 + 0.01 * band
	else:
		x["b"] = 0.1 + 0.01 * band
		var v: Dictionary = DB.vault_by_name.get(vname, {})
		var low: String = String(it["name"]).to_lower()
		var el := ""
		for pair in DB.ELEMENT_KEYWORDS:
			for kw in pair[1]:
				if el == "" and low.find(kw) >= 0:
					el = pair[0]
		if el == "" and v.size() > 0 and v["guardian_weak_to"].size() > 0:
			el = v["guardian_weak_to"][-1]
		if el in ["slash", "pierce", "blunt"]:
			el = "arcane"
		x["e"] = el
	return x

func free_forge(template: String, ingot: String, bonus: String) -> Dictionary:
	var need := forge_need(template)
	if count(ingot) < need or (bonus != "" and count(bonus) < 1):
		msg("[NOT ENOUGH MATERIALS for the free forge]", Color(1, 0.5, 0.4))
		return {}
	if not (near.has("anvil") or near.has("home_forge")):
		msg("The free forge needs an anvil.", Color(1, 0.5, 0.4))
		return {}
	var tier: int = DB.item(ingot).get("tier", 1)
	take(ingot, need)
	var x := forge_bonus_of(bonus)
	if bonus != "":
		take(bonus, 1)
	var mw: bool = randf() < 0.06 + attrs["art"] * 0.004
	var inst := add_gear(template, tier, mw, false)
	if x.size() > 0:
		inst["x"] = x
	msg("[🔨 FREE FORGED: %s]" % DB.gear_display_name(template, tier, mw, x), DB.TIER_COLORS[tier])
	inv_changed.emit()
	return inst

# ------------------------------------------------------------------ tempering
func upgrade_info(g: Dictionary, catalyst: bool) -> Dictionary:
	var nt: int = g["tier"] + 1
	if nt > 10:
		return {}
	var base: float = float(DB.grades[nt - 1]["upgrade_base_chance"]) / 100.0
	var ch: float = base + attrs["art"] * 0.005 + g["fails"] * 0.05 + (0.15 if catalyst else 0.0)
	return {"tier": nt, "ingot": DB.ingot_id(nt), "ingots": 2, "shard": DB.shard_id(nt - 1), "shards": 2, "crowns": 25 * nt * nt, "chance": clampf(ch, 0.0, 1.0)}

func can_upgrade(g: Dictionary, catalyst: bool) -> bool:
	var u := upgrade_info(g, catalyst)
	if u.is_empty():
		return false
	if count(u["ingot"]) < 2 or count(u["shard"]) < 2 or crowns < u["crowns"]:
		return false
	if catalyst and count("resonant_catalyst") < 1:
		return false
	return true

func upgrade(uid: int, catalyst: bool) -> int:
	var g := gear_inst(uid)
	if g.is_empty() or not can_upgrade(g, catalyst):
		return -1
	var u := upgrade_info(g, catalyst)
	event("upgrade", g["id"])
	take(u["ingot"], 2)
	take(u["shard"], 2)
	crowns -= u["crowns"]
	if catalyst:
		take("resonant_catalyst", 1)
	if randf() <= u["chance"]:
		var old := DB.gear_display_name(g["id"], g["tier"], g["mw"], g.get("x", {}))
		g["tier"] = u["tier"]
		g["fails"] = 0
		msg("[⚒ UPGRADED: %s is now %s]" % [old, DB.gear_display_name(g["id"], g["tier"], g["mw"], g.get("x", {}))], DB.TIER_COLORS[g["tier"]])
		recalc()
		inv_changed.emit()
		return 1
	g["fails"] += 1
	msg("[⚒ UPGRADE FAILED: the piece is unharmed. +5%% on the next try]", Color(1, 0.6, 0.4))
	inv_changed.emit()
	return 0

func salvage(uid: int) -> void:
	var g := gear_inst(uid)
	if g.is_empty():
		return
	var ing := DB.ingot_id(g["tier"])
	var n := 2 if DB.item(g["id"]).get("category", "") == "weapon" or DB.item(g["id"]).get("slot", "") == "body" else 1
	remove_gear(uid)
	add(ing, n, true, "🔨 SALVAGED")

func socket(gem_id: String) -> void:
	var a: String = DB.GEM_ATTR.get(DB.iname(gem_id), "")
	if a == "" or not take(gem_id, 1):
		return
	attrs[a] += 1
	recalc()
	msg("[💎 SOCKETED: %s, +1 %s]" % [DB.iname(gem_id), DB.ATTR_NAMES[a]], Color(0.7, 0.9, 1))

# ------------------------------------------------------------------ using items
func use_item(id: String) -> bool:
	if count(id) <= 0 or not DB.is_usable(id):
		return false
	var it := DB.item(id)
	if DB.is_throwable(id):
		if player and player.has_method("throw_bomb"):
			take(id, 1)
			player.throw_bomb(id)
			return true
		return false
	recalc()
	var e: Dictionary = it.get("effect", {})
	if e.size() > 0:
		var amt := float(e["amount"])
		match e["restore"]:
			"health": hp = min(st["max_hp"], hp + amt)
			"mana": mana = min(st["max_mana"], mana + amt)
			"stamina": stamina = min(st["max_sta"], stamina + amt)
	else:
		var b := DB.buff_of(id)
		if b.size() > 0:
			add_buff(b)
	if it["category"] == "food" or id == "trail_ration":
		hunger = min(100.0, hunger + (35.0 if e.size() > 0 else 55.0))
	take(id, 1)
	var verb := "🍲 ATE" if it["category"] == "food" else "🧪 USED"
	msg("[%s: %s]" % [verb, it["name"]], Color(0.8, 0.9, 1))
	if player and player.has_method("fx_heal"):
		player.fx_heal(DB.item_color(id))
	stats_changed.emit()
	return true

# ------------------------------------------------------------------ quests & contracts
func quest_text() -> String:
	return QUEST_STEPS[clampi(quest_stage, 0, QUEST_STEPS.size() - 1)]

func advance_quest() -> void:
	quest_stage += 1
	var rw: int = QUEST_REWARD[clampi(quest_stage, 0, QUEST_REWARD.size() - 1)]
	if rw > 0:
		crowns += rw
		msg("[📜 LODGE PRIMER: step done, +%d Crowns]" % rw, Color(1, 0.85, 0.4))
	quest_changed.emit()
	check_quest()

func check_quest() -> void:
	match quest_stage:
		1:
			if (count("fieldstone") >= 2 and count("copper_ore") >= 1 and count("resin") >= 1) or count("blank_keystone") > 0:
				advance_quest()
		2:
			if count("blank_keystone") > 0 or count("rootcellar_warrens_keystone") > 0:
				advance_quest()
		3:
			if count("rootcellar_warrens_keystone") > 0:
				advance_quest()

func event(kind: String, data = null) -> void:
	tut.on_event(kind, data)
	if kind == "have" or kind == "craft":
		check_quest()
	if kind == "open_vault" and quest_stage == 4 and data == "rootcellar_warrens":
		advance_quest()
	if kind == "guardian" and quest_stage == 5 and data == "rootcellar_warrens":
		advance_quest()
	if kind == "kill":
		kills[data] = kills.get(data, 0) + 1
		for c in contracts:
			if c["type"] == "slay" and c["accepted"] and c["target"] == data:
				c["have"] = min(c["need"], c["have"] + 1)
		quest_changed.emit()

func talk_hesk() -> String:
	if quest_stage == 0:
		advance_quest()
		return "Initiate! The Vaults open to Keystones you forge yourself. Fetch 2 Fieldstone (Greystone Quarry), 1 Copper Ore (Coppervein Mine) and 1 Resin (Whisperwood Edge), or buy them at Marla Coin's market. Then craft a Blank Keystone.\n\nThe Lodge also keeps a list of Initiate's Tasks, small jobs around town that pay. They're in your Journal (J), and the gold arrow points the way."
	if quest_stage == 6:
		advance_quest()
		return "You brought the Rootmother's heart home. The Lodge marks you a true hunter. Clear every band 1 Vault and you'll earn Ironmark."
	return "Warden Hesk: \"%s.\"" % quest_text()

func gen_contracts() -> void:
	contracts = []
	var r := rank()
	var pool: Array = []
	for v in DB.vaults:
		if v["band"] <= r + 1:
			pool.append(v)
	for i in 3:
		if randf() < 0.5 and pool.size() > 0:
			var v: Dictionary = pool[randi() % pool.size()]
			var cs: Array = v["creatures"]
			if cs.size() >= 3:
				var c: Dictionary = cs[randi() % 3]
				var need := 6 + randi() % 8
				contracts.append({"type": "slay", "target": c["name"], "where": v["name"], "need": need, "have": 0, "accepted": false,
					"reward": int(need * 6 * pow(1.7, v["band"] - 1)), "xp": int(need * 10 * pow(1.5, v["band"] - 1))})
				continue
		var mats: Array = ["timber", "fieldstone", "clay", "coal", "plant_fiber", "resin", "wild_herbs", "game_meat", "raw_hide", "copper_ore", "iron_ore", "tanned_leather", "woven_cloth", "iron_ingot"]
		for v in pool:
			mats.append(v["common_id"])
		var m: String = mats[randi() % mats.size()]
		var n := 4 + randi() % 8
		contracts.append({"type": "deliver", "target": m, "where": "", "need": n, "have": 0, "accepted": true,
			"reward": int(DB.value_of(m) * n * 1.6) + 10, "xp": int(DB.value_of(m) * n * 1.2) + 10})

func contract_done(c: Dictionary) -> bool:
	if c["type"] == "deliver":
		return count(c["target"]) >= c["need"]
	return c["have"] >= c["need"]

func turn_in(i: int) -> void:
	var c: Dictionary = contracts[i]
	if not contract_done(c):
		return
	if c["type"] == "deliver":
		take(c["target"], c["need"])
	crowns += c["reward"]
	gain_xp(c["xp"])
	msg("[📋 CONTRACT COMPLETE: +%d Crowns, +%d XP]" % [c["reward"], c["xp"]], Color(1, 0.85, 0.4))
	contracts.remove_at(i)
	if contracts.size() == 0:
		gen_contracts()
	quest_changed.emit()

# ------------------------------------------------------------------ save / load
func has_save() -> bool:
	return FileAccess.file_exists(save_path)

func save_game() -> void:
	var d := {
		"crowns": crowns, "level": level, "xp": xp, "attr_points": attr_points, "attrs": attrs,
		"hp": hp, "mana": mana, "stamina": stamina, "hunger": hunger, "stacks": stacks, "gear": gear,
		"equipped": equipped, "next_uid": next_uid, "quick": quick, "cleared": cleared, "guardian_beaten": guardian_beaten,
		"house": house, "forge_tier": forge_tier, "garden": garden, "garden_ready_day": garden_ready_day,
		"quest_stage": quest_stage, "contracts": contracts, "kills": kills, "exalt_fails": exalt_fails,
		"binds": binds, "infusions_found": infusions_found, "skills": skills, "day": day, "time_of_day": time_of_day, "play_time": play_time,
		"seen": seen_creatures, "fox": fox_bound, "tut": tut.to_save(), "tracked": tracked, "tracker_mode": tracker_mode,
	}
	if player:
		d["pos"] = [player.position.x, player.position.y]
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
		f.close()
		msg("[💾 GAME SAVED]", Color(0.6, 0.8, 1))

func load_game() -> Dictionary:
	if not has_save():
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	crowns = int(d.get("crowns", 0))
	level = int(d.get("level", 1))
	xp = int(d.get("xp", 0))
	attr_points = int(d.get("attr_points", 0))
	for k in attrs:
		attrs[k] = int(d.get("attrs", {}).get(k, 0))
	stacks = {}
	for k in d.get("stacks", {}):
		stacks[k] = int(d["stacks"][k])
	gear = []
	for g in d.get("gear", []):
		var ng := {"uid": int(g["uid"]), "id": g["id"], "tier": int(g["tier"]), "mw": bool(g["mw"]), "fails": int(g.get("fails", 0))}
		if g.has("x"):
			ng["x"] = g["x"]
		gear.append(ng)
	equipped = {}
	for s in DB.EQUIP_SLOTS:
		equipped[s] = int(d.get("equipped", {}).get(s, 0))
	next_uid = int(d.get("next_uid", 1))
	quick = d.get("quick", ["", "", "", ""])
	cleared = {}
	for k in d.get("cleared", {}):
		cleared[k] = int(d["cleared"][k])
	guardian_beaten = d.get("guardian_beaten", {})
	house = bool(d.get("house", false))
	forge_tier = int(d.get("forge_tier", 0))
	garden = bool(d.get("garden", false))
	garden_ready_day = int(d.get("garden_ready_day", 0))
	quest_stage = int(d.get("quest_stage", 0))
	contracts = d.get("contracts", [])
	for c in contracts:
		c["need"] = int(c["need"])
		c["have"] = int(c["have"])
		c["reward"] = int(c["reward"])
		c["xp"] = int(c["xp"])
	kills = d.get("kills", {})
	exalt_fails = d.get("exalt_fails", {})
	binds = Skills.DEFAULT_BINDS.duplicate()
	for k in d.get("binds", {}):
		if binds.has(k):
			binds[k] = String(d["binds"][k])
	infusions_found = d.get("infusions_found", {})
	infusion = []
	reset_skills()
	for k in d.get("skills", {}):
		if skills.has(k):
			skills[k] = {"lv": clampi(int(d["skills"][k].get("lv", 1)), 1, Skills.MAX_LV), "xp": int(d["skills"][k].get("xp", 0))}
	day = int(d.get("day", 1))
	time_of_day = float(d.get("time_of_day", 0.3))
	play_time = float(d.get("play_time", 0.0))
	seen_creatures = d.get("seen", {})
	fox_bound = bool(d.get("fox", false))
	tut.from_save(d.get("tut"), quest_stage > 0 or level > 1)
	tracked = String(d.get("tracked", "main"))
	tracker_mode = clampi(int(d.get("tracker_mode", 0)), 0, 2)
	if fox_bound:
		tut.tasks["sorrel"] = true
	buffs = {}
	recalc()
	hp = clampf(float(d.get("hp", st["max_hp"])), 1.0, st["max_hp"])
	mana = float(d.get("mana", st["max_mana"]))
	stamina = float(d.get("stamina", st["max_sta"]))
	hunger = float(d.get("hunger", 100.0))
	inv_changed.emit()
	quest_changed.emit()
	return d

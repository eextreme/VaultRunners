extends RefCounted
## Builds the quest tracker's entries from game state: First Steps, the Lodge Primer (with a checklist for each
## step), the current vault, the tracked Initiate's Task and accepted contracts.
## Each entry: {"id", "icon", "title", "text", "subs": [[label, have, need]], "hint", "guide": {"pos", "label"} or {}}
## "guide" is a point in the current map for the HUD arrow.

const PRIMER_MATS = [["fieldstone", 2], ["copper_ore", 1], ["resin", 1]]

static func entries() -> Array:
	var out: Array = []
	var tu = Game.tut
	var main := _primer()
	if main.size() > 0:
		out.append(main)
	var vault := _vault()
	if vault.size() > 0:
		out.append(vault)
	var t: Dictionary = tu.tracked_task()
	if t.size() > 0:
		out.append({"id": "task", "icon": "📌", "title": "Task: " + t["name"], "text": t["text"], "subs": [],
			"hint": "%d Crowns, %d XP · %d tasks left" % [t["crowns"], t["xp"], tu.tasks_left()], "guide": _station_guide(t.get("station", ""))})
	for c in Game.contracts:
		if not c["accepted"]:
			continue
		var done := Game.contract_done(c)
		if c["type"] == "slay":
			out.append({"id": "contract", "icon": "📋", "title": "Contract: slay %s" % c["target"], "text": "In the %s" % c["where"],
				"subs": [[c["target"], int(c["have"]), int(c["need"])]], "hint": "Done: turn in at the Lodge board" if done else "",
				"guide": _station_guide("board") if done else {}})
		else:
			out.append({"id": "contract", "icon": "📋", "title": "Contract: deliver %s" % DB.iname(c["target"]), "text": "",
				"subs": [[DB.iname(c["target"]), mini(Game.count(c["target"]), int(c["need"])), int(c["need"])]],
				"hint": "Done: turn in at the Lodge board" if done else _where(c["target"]), "guide": _station_guide("board") if done else {}})
	return out

static func guide_for(tracked: String, list: Array) -> Dictionary:
	## the arrow follows the tracked entry; if that has nowhere to point, the first entry that does.
	for e in list:
		if e["id"] == tracked and e["guide"].size() > 0:
			return e["guide"]
	for e in list:
		if e["guide"].size() > 0:
			return e["guide"]
	return {}

# ------------------------------------------------------------------ Lodge Primer
static func _primer() -> Dictionary:
	var s: int = Game.quest_stage
	if s >= Game.QUEST_STEPS.size() - 1:
		return {}
	var e := {"id": "main", "icon": "📜", "title": "Lodge Primer %d / %d" % [s + 1, Game.QUEST_STEPS.size() - 1], "text": Game.QUEST_STEPS[s],
		"subs": [], "hint": "", "guide": {}}
	match s:
		0:
			e["text"] = "Speak with Warden Hesk Morrow at the Lodge"
			e["hint"] = "North of the Gate Circle. Press F next to Hesk."
			e["guide"] = _station_guide("lodge")
		1:
			e["text"] = "Get the materials for a Blank Keystone"
			var missing := 0
			for m in PRIMER_MATS:
				e["subs"].append([DB.iname(m[0]), mini(Game.count(m[0]), m[1]), m[1]])
				missing += maxi(0, m[1] - Game.count(m[0])) * int(DB.items[m[0]].get("buy_price", 0))
			e["hint"] = "Marla Coin's market sells the lot for %d Crowns, or gather them: Fieldstone at Greystone Quarry, Copper Ore at Coppervein Mine, Resin at Whisperwood Edge." % missing
			e["guide"] = _station_guide("market", "Market (buy materials)") if Game.crowns >= missing else _material_guide()
		2:
			e["text"] = "Craft a Blank Keystone"
			e["subs"].append(["Blank Keystone", Game.count("blank_keystone"), 1])
			e["hint"] = "Press C anywhere, find the Blank Keystone and craft it. No station needed."
		3:
			e["text"] = "Craft the Rootcellar Warrens Keystone"
			e["subs"].append(["Blank Keystone", mini(Game.count("blank_keystone"), 1), 1])
			e["subs"].append(["Timber", mini(Game.count("timber"), 2), 2])
			e["subs"].append(["Rootcellar Warrens Keystone", Game.count("rootcellar_warrens_keystone"), 1])
			if Game.count("timber") < 2:
				e["hint"] = "Chop trees for Timber (Whisperwood Edge, Stagrun Thicket...) or buy it at the market. Then press C to attune the Keystone."
				e["guide"] = _gather_guide("timber")
			else:
				e["hint"] = "Press C and craft the Rootcellar Warrens Keystone. It is the Blank Keystone attuned with the Vault's own material."
		4:
			e["text"] = "Open the Rootcellar Warrens gate"
			e["subs"].append(["Rootcellar Warrens Keystone", mini(Game.count("rootcellar_warrens_keystone"), 1), 1])
			e["hint"] = "Press F at the Gate Circle and choose the Rootcellar Warrens. The Keystone is spent."
			e["guide"] = _station_guide("gate")
		5:
			e["text"] = "Defeat The Rootmother in the Heart of the Rootcellar Warrens"
			var w = Game.world
			if w and w.kind == "vault" and w.v.get("id", "") == "rootcellar_warrens":
				e["hint"] = "Fight through either wing. The Heart is at the far end of the Vault. She is weak to Fire."
				e["guide"] = _heart_guide()
			else:
				e["hint"] = "Craft another Rootcellar Warrens Keystone (1 Blank Keystone + 2 Timber) and open the gate again."
				e["guide"] = _station_guide("gate") if Game.count("rootcellar_warrens_keystone") > 0 else {}
		6:
			e["text"] = "Return to Warden Hesk Morrow"
			e["hint"] = "Show Hesk the Rootmother's trophy at the Lodge."
			e["guide"] = _station_guide("lodge")
	return e

static func _vault() -> Dictionary:
	var w = Game.world
	if w == null or w.kind != "vault":
		return {}
	var gname: String = w.v.get("guardian", "the guardian")
	if w.guardian_dead:
		return {"id": "vault", "icon": "🗝", "title": w.world_name, "text": "%s is slain. Leave through the Heart Arch." % gname,
			"subs": [], "hint": "", "guide": _station_guide("heart_arch", "Heart Arch")}
	var weak: Array = w.v.get("guardian_weak_to", [])
	return {"id": "vault", "icon": "🗝", "title": w.world_name, "text": "Reach the Heart and defeat %s" % gname, "subs": [],
		"hint": ("Weak to " + ", ".join(weak)) if weak.size() > 0 else "", "guide": {}}

# ------------------------------------------------------------------ guide points
static func _station_guide(t: String, label: String = "") -> Dictionary:
	var w = Game.world
	if t == "" or w == null:
		return {}
	for s in w.stations:
		if is_instance_valid(s) and s.type == t:
			return {"pos": s.position, "label": label if label != "" else String(GUIDE_NAMES.get(t, t.capitalize()))}
	return {}

const GUIDE_NAMES = {"lodge": "Warden Hesk", "gate": "Gate Circle", "board": "Contracts board", "market": "Market", "kitchen": "Inn kitchen",
	"furnace": "Furnace", "sorrel": "Sorrel", "deeps": "Coppervein Mine", "bed": "Inn bed", "temper": "Tempering Hall"}

static func _heart_guide() -> Dictionary:
	var w = Game.world
	if w.guardian and is_instance_valid(w.guardian) and not w.guardian.dead:
		return {"pos": w.guardian.position, "label": "The Heart"}
	for r in w.rooms:
		if r["type"] == "heart":
			return {"pos": w.center_of(r["c"]), "label": "The Heart"}
	return {}

static func _material_guide() -> Dictionary:
	for m in PRIMER_MATS:
		if Game.count(m[0]) < m[1]:
			return _gather_guide(m[0])
	return {}

static func _gather_guide(id: String) -> Dictionary:
	## the nearest Vale region where the item can be gathered (overworld only).
	var w = Game.world
	if w == null or w.kind != "overworld" or Game.player == null:
		return {}
	var best := {}
	var bd := INF
	for src in DB.item(id).get("sources", []):
		if src.get("type", "") != "gather":
			continue
		for loc in src.get("locations", []):
			if not w.REGIONS.has(loc):
				continue
			var p: Vector2 = w.REGIONS[loc]["c"] * float(w.TILE)
			var d: float = p.distance_to(Game.player.position)
			if d < bd:
				bd = d
				best = {"pos": p, "label": "%s (%s)" % [loc, DB.iname(id)]}
	return best

static func _where(id: String) -> String:
	for src in DB.item(id).get("sources", []):
		if src.get("type", "") == "gather":
			var locs: Array = src.get("locations", [])
			if locs.size() > 0:
				return "Gathered at " + ", ".join(locs.slice(0, 3))
		if src.get("type", "") == "buy":
			return "Sold at the market"
	return ""

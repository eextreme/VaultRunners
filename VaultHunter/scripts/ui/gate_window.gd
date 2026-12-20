extends "res://scripts/ui/win.gd"
## The Gate Circle (open a Vault) and the Vault Hunter's Journal (read-only, with bestiary and help).

const HELP = """[Controls]
WASD move · Mouse aim · Left click attack
Ability slots: Right click, Q, E, R, T (bind any spell or weapon art to any slot in Disciplines, K)
Space dodge roll · Shift sprint · F interact, gather, fish (face water) · 1-4 quick items
I character & pack · K disciplines · C crafting · J journal · M map · Esc menu · F5 save

[Disciplines]
Six skills grow by being used: Fire, Earth, Water, Wind, Melee and Ranged (press K).
Every level adds a little damage and a school bonus. Milestone levels (5, 10, 15, 20, 25) unlock spells, weapon arts and passives.
You start with one spell from each element: Firebolt, Stone Shard, Water Jet and Gust, bound to Q, E, R and T.

[Infusion]
Each Fire, Earth, Water or Wind spell you cast charges your weapon with its element (up to 3; they fade after 12 seconds).
With 2 or 3 charged, your next melee swing or ranged shot releases the matching ability where it strikes (Fire + Water = Scald, Earth x3 = Tectonic Break...).
Attack after two casts for a quick pair, or cast three in a row for a stronger triple. One element on its own imbues your weapon hits.
Every set is listed under Infusions in the Disciplines window (K).
Elements combine: Water Soaks, then Fire makes Steam, Wind Conducts (stun), Earth Mudlocks (root). Wind spreads burns. Fire on Sundered foes is Magma.

[The loop]
1. Gather or buy 2 Fieldstone, 1 Copper Ore, 1 Resin; craft a Blank Keystone.
2. Attune it with the Vault's own material (Rootcellar Warrens: 2 Timber).
3. Open the gate at the Gate Circle in Kindlemark. The Keystone is spent.
4. Fight through the wings to the Heart. Beat the guardian for its trophy.
5. Leave through the Heart Arch. Sell, craft, upgrade, go again.

[Co-op]
When a party member opens a Vault, everyone else is invited: press G to follow them in, or pick ⚑ Join at the Gate Circle. Following costs no Keystone.
Choosing a Vault your party is already inside also offers to join them for free.
Mine depths are shared too: go down the same shaft and you land in the same cave.

[Tips]
Guardians and creatures have weaknesses: hit them with the right element (spells, signature gear, bombs) for +50%.
Smelt ore at the Forge Row furnace (2 ore + 1 Coal). The Deeps below Coppervein Mine hold better ore. A pickaxe breaks rock one grade above its own.
Clear every Vault of a band to rise in rank: higher ranks let you wear higher grades, and Voidmark wakes the Outer Ring.
Watch your Hunger: cook real meals at a kitchen or campfire. Well-fed hunters hit harder.
Sorrel the gate fox will follow you and fetch loot if you pet her."""

var readonly := false
var tabs: TabContainer
var list: ItemList
var detail: VBoxContainer
var best_list: ItemList
var best_detail: Label
var sel := ""

func build() -> void:
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(tabs)
	var row := K.hbox(10)
	row.name = "Vaults"
	tabs.add_child(row)
	list = K.item_list()
	list.custom_minimum_size.x = 380
	list.size_flags_horizontal = Control.SIZE_FILL
	list.item_selected.connect(_on_sel)
	row.add_child(list)
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail = K.vbox(6)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(detail)
	row.add_child(sc)
	var brow := K.hbox(10)
	brow.name = "Bestiary"
	tabs.add_child(brow)
	best_list = K.item_list()
	best_list.custom_minimum_size.x = 380
	best_list.size_flags_horizontal = Control.SIZE_FILL
	best_list.item_selected.connect(_on_best)
	brow.add_child(best_list)
	best_detail = K.label("Creatures you have slain appear here with their weaknesses.", 14, K.TEXT, true)
	K.expand(best_detail)
	brow.add_child(best_detail)
	var hs := ScrollContainer.new()
	hs.name = "Help"
	var hl := K.label(HELP, 14, K.TEXT, true)
	hl.custom_minimum_size.x = 900
	hs.add_child(hl)
	tabs.add_child(hs)
	var qs := ScrollContainer.new()
	qs.name = "Quests"
	qs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var q := K.vbox(6)
	q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qs.add_child(q)
	tabs.add_child(qs)
	if not Net.peers_changed.is_connected(_on_net_changed):
		Net.peers_changed.connect(_on_net_changed)

func open(arg = null) -> void:
	readonly = arg == "journal" or arg == "quests"
	tabs.set_tab_hidden(1, not readonly)
	tabs.set_tab_hidden(2, not readonly)
	tabs.set_tab_hidden(3, not readonly)
	tabs.current_tab = 3 if arg == "quests" or (readonly and not Game.tut.steps_done()) else 0
	if not readonly and Net.online:
		# co-op: if the party is inside a vault, start on it
		var pv := Net.party_vaults()
		if pv.size() > 0 and not String(sel).begins_with("party:"):
			sel = "party:" + String(pv[0]["inst"])
	super.open(arg)

func _on_net_changed() -> void:
	## the party roster or its vaults changed: keep the gate list current while it is open.
	if visible and not readonly:
		if String(sel).begins_with("party:") and not Net.instances.has(String(sel).substr(6)):
			sel = ""
		refresh()

func refresh() -> void:
	title_lbl.text = ("Vault Hunter's Journal" if readonly else "The Gate Circle") + " · Rank: %s · %d / 40 Vaults cleared" % [Game.rank_name(), _cleared_count()]
	list.clear()
	var sel_i := -1
	if Net.online and not readonly:
		# co-op: vaults your party already opened. Joining costs no Keystone.
		for pv in Net.party_vaults():
			var m: Dictionary = pv["meta"]
			var kid: String = DB.vault_by_id.get(m.get("vid", ""), {}).get("keystone_id", "deep_keystone")
			var pi := K.add_item(list, "⚑ Join %s · %s (%d inside)" % [m.get("owner", "party"), m.get("name", "Vault"), pv["count"]], kid, int(m.get("band", 1)), "party:" + pv["inst"])
			list.set_item_custom_fg_color(pi, Color(0.55, 0.85, 1.0))
			if sel == "party:" + pv["inst"]:
				sel_i = pi
	for v in DB.vaults:
		var has_key := Game.count(v["keystone_id"]) > 0
		var done: int = Game.cleared.get(v["id"], 0)
		var txt := "B%d · %s" % [v["band"], v["name"]]
		if done > 0:
			txt += "  ✔%d" % done
		if has_key:
			txt += "  🗝"
		var i := K.add_item(list, txt, v["keystone_id"], v["band"], v["id"])
		if not Game.vault_open_ok(v):
			list.set_item_custom_fg_color(i, Color(0.5, 0.45, 0.55))
		elif has_key:
			list.set_item_custom_fg_color(i, K.GOOD)
		if v["id"] == sel:
			sel_i = i
	if Game.count("deep_keystone") > 0 or Game.cleared.has("the_undergate") or Game.rank() >= 9:
		var u: Dictionary = DB.undergate
		var ut: String = "?? · The Undergate" + ("  ✔%d" % Game.cleared["the_undergate"] if Game.cleared.has("the_undergate") else "") + ("  🗝" if Game.count("deep_keystone") > 0 else "")
		var ui := K.add_item(list, ut, "deep_keystone", 10, "the_undergate")
		list.set_item_custom_fg_color(ui, Color(0.85, 0.7, 1.0))
		if sel == "the_undergate":
			sel_i = ui
	if sel_i >= 0:
		list.select(sel_i)
	_detail()
	best_list.clear()
	var names := Game.seen_creatures.keys()
	names.sort()
	for n in names:
		best_list.add_item(n)
	_fill_quests()

func _cleared_count() -> int:
	var c := 0
	for v in DB.vaults:
		if Game.cleared.get(v["id"], 0) > 0:
			c += 1
	return c

func _on_sel(i: int) -> void:
	sel = list.get_item_metadata(i)
	_detail()

func _on_best(i: int) -> void:
	var n := best_list.get_item_text(i)
	var d: Dictionary = Game.seen_creatures.get(n, {})
	var vn := ""
	if DB.vault_by_id.has(d.get("vault", "")):
		vn = DB.vault_by_id[d["vault"]]["name"]
	best_detail.text = "%s\n%s\n\nWeak to: %s\nResists: %s\nSlain: %d" % [n, ("Found in " + vn) if vn != "" else "Found in the Vale", ", ".join(d.get("weak", [])) if d.get("weak", []).size() > 0 else "-", ", ".join(d.get("resist", [])) if d.get("resist", []).size() > 0 else "-", Game.kills.get(n, 0)]

func _detail() -> void:
	K.clear(detail)
	if sel.begins_with("party:"):
		var inst := sel.substr(6)
		var d: Dictionary = Net.instances.get(inst, {})
		if d.is_empty():
			detail.add_child(K.label("That party has left the vault.", 14, K.DIM, true))
			return
		var m: Dictionary = d["meta"]
		var who: Array = []
		for id in d["members"]:
			who.append(Net.peer_name(int(id)))
		detail.add_child(K.label(String(m.get("name", "Vault")), 20, Color(0.55, 0.85, 1.0)))
		detail.add_child(K.label("Your party is inside: " + ", ".join(who), 14, K.TEXT, true))
		detail.add_child(K.label("Step through after them. Their Keystone holds the arch open, so this costs you nothing. Creatures already slain stay slain; the guardian's trophy goes to everyone who is there when it falls.", 13, K.DIM, true))
		if not readonly:
			detail.add_child(K.button("Join them", _join_party.bind(inst), 220))
		return
	if sel == "":
		detail.add_child(K.label("Choose a Vault. Each opens only to its own Keystone, which you forge yourself: 1 Blank Keystone plus the Vault's own material.\n\nBands 7-10 are the Outer Ring: their black arches wake at Voidmark rank.", 14, K.DIM, true))
		return
	var v: Dictionary = DB.vault_by_id[sel]
	detail.add_child(K.label(v["name"], 20, v["theme"]["accent"]))
	if Net.online and not readonly:
		for pv in Net.party_vaults():
			if pv["meta"].get("vid", "") == v["id"]:
				var jb := K.button("⚑ Join %s inside (free)" % pv["meta"].get("owner", "your party"), _join_party.bind(String(pv["inst"])), 320)
				detail.add_child(jb)
				detail.add_child(K.label("Your party is already in this Vault. Join them instead of opening a new run: it costs no Keystone.", 13, Color(0.55, 0.85, 1.0), true))
				break
	detail.add_child(K.label("Band %d · Levels %s · Cleared %d times" % [v["band"], v["levels"], Game.cleared.get(v["id"], 0)], 13, K.DIM))
	detail.add_child(K.label("Guardian: %s (weak to %s)" % [v["guardian"], ", ".join(v["guardian_weak_to"]) if v["guardian_weak_to"].size() > 0 else "nothing known"], 14, K.TEXT, true))
	detail.add_child(K.label("Rare: %s, in the %s" % [v["rare"]["name"], v["rare"]["lair"]], 13, K.DIM, true))
	detail.add_child(K.sep())
	detail.add_child(K.label("Keystone: " + v["keystone"], 14, K.GOLD))
	var rid: String = DB.recipes_for.get(v["keystone_id"], [""])[0]
	if rid != "":
		var r: Dictionary = DB.recipes[rid]
		for inp in r["ins"]:
			detail.add_child(K.cost_row(inp[0], inp[1], Game.count(inp[0])))
		if not readonly:
			var h := K.hbox(6)
			var cb := K.button("Craft Keystone", _craft_key.bind(rid), 160)
			cb.disabled = not Game.can_afford(r)
			h.add_child(cb)
			detail.add_child(h)
	detail.add_child(K.sep())
	detail.add_child(K.label("Drops", 14, K.GOLD))
	for k in ["common_id", "uncommon_id", "elite_id", "trophy_id", "shard_id", "rare_id"]:
		var id: String = v[k]
		if id == "":
			continue
		var h := K.hbox(6)
		h.add_child(K.icon(id, -1, 22))
		var lab: String = {"common_id": "common", "uncommon_id": "uncommon", "elite_id": "elite (" + v["elite_name"] + ")", "trophy_id": "guardian trophy", "shard_id": "shard", "rare_id": "rare"}[k]
		h.add_child(K.label("%s  (%s)  · have %d" % [DB.iname(id), lab, Game.count(id)], 13))
		detail.add_child(h)
	var pats: Array = []
	for r in DB.recipe_list:
		if r.get("vault", "") == v["name"] and r["out"] != v["keystone_id"]:
			pats.append(DB.iname(r["out"]))
	if pats.size() > 0:
		detail.add_child(K.label("Patterns: " + ", ".join(pats), 13, K.DIM, true))
	var cs: Array = []
	for c in v["creatures"]:
		cs.append(c["name"])
	detail.add_child(K.label("Creatures: " + ", ".join(cs), 13, K.DIM, true))
	if not readonly:
		detail.add_child(K.sep())
		var ok := Game.vault_open_ok(v)
		var has_key := Game.count(v["keystone_id"]) > 0
		if not ok:
			detail.add_child(K.label("The black arch stays dark. It wakes at Voidmark rank.", 14, K.BAD, true))
		elif not has_key:
			detail.add_child(K.label("The arch stays dark. You need its Keystone.", 14, K.BAD, true))
		var b := K.button("Open the %s gate" % v["name"], _open_gate.bind(v["id"]), 260)
		b.disabled = not (ok and has_key)
		detail.add_child(b)

func _craft_key(rid: String) -> void:
	Game.craft(rid)
	refresh()

func _join_party(inst: String) -> void:
	visible = false
	main.join_party_vault(inst)

func _open_gate(vid: String) -> void:
	var v: Dictionary = DB.vault_by_id[vid]
	if not Game.take(v["keystone_id"], 1):
		return
	visible = false
	main.enter_vault(v)

func _fill_quests() -> void:
	var q: VBoxContainer = tabs.get_child(3).get_child(0)
	K.clear(q)
	var tu = Game.tut
	if not tu.steps_done():
		var hh := K.hbox(10)
		hh.add_child(K.label("First Steps", 17, K.GOLD))
		hh.add_child(K.button("Skip First Steps", _skip_steps, 180))
		q.add_child(hh)
		for i in tu.STEPS.size():
			var s: Dictionary = tu.STEPS[i]
			var done: bool = tu.step > i
			var cur: bool = tu.step == i
			q.add_child(K.label(("✔ " if done else ("➤ " if cur else "· ")) + s["title"] + (": " + s["text"] if cur else ""), 14, K.GOOD if done else (K.GOLD if cur else K.DIM), true))
		q.add_child(K.sep())
	q.add_child(_track_head("Lodge Primer", "main"))
	for i in Game.QUEST_STEPS.size() - 1:
		var done := Game.quest_stage > i
		var cur := Game.quest_stage == i
		q.add_child(K.label(("✔ " if done else ("➤ " if cur else "· ")) + Game.QUEST_STEPS[i], 14, K.GOOD if done else (K.GOLD if cur else K.DIM)))
	q.add_child(K.sep())
	q.add_child(_track_head("Initiate's Tasks  (%d / %d done)" % [tu.tasks.size(), tu.TASKS.size()], "task" if tu.tasks_left() > 0 else ""))
	if not tu.steps_done():
		q.add_child(K.label("These open once First Steps is done, but anything you do early still counts.", 13, K.DIM, true))
	var tracked: Dictionary = tu.tracked_task()
	for t in tu.TASKS:
		var done: bool = tu.tasks.has(t["id"])
		var cur: bool = tracked.get("id", "") == t["id"]
		var txt := "%s%s: %s  (%d Crowns, %d XP)" % ["✔ " if done else ("➤ " if cur else "· "), t["name"], t["text"], t["crowns"], t["xp"]]
		q.add_child(K.label(txt, 14, K.GOOD if done else (K.GOLD if cur else K.TEXT), true))
	q.add_child(K.sep())
	q.add_child(_track_head("Contracts (manage at the Lodge board)", "contract"))
	for c in Game.contracts:
		q.add_child(K.label(main.contract_text(c), 14, K.GOOD if Game.contract_done(c) else K.TEXT, true))

func _skip_steps() -> void:
	Game.tut.skip_steps()
	refresh()

func _track_head(title: String, id: String) -> HBoxContainer:
	## a section heading with a Track button: the tracked quest gets the guide arrow and a ★ in the HUD tracker.
	var h := K.hbox(10)
	h.add_child(K.label(title, 17, K.GOLD))
	if id != "":
		var on: bool = Game.tracked == id
		var b := K.button("★ Tracked" if on else "Track", _track.bind(id), 120)
		b.disabled = on
		h.add_child(b)
	return h

func _track(id: String) -> void:
	Game.tracked = id
	Game.quest_changed.emit()
	refresh()

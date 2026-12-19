extends "res://scripts/ui/win.gd"
## Recipe browser for every recipe in crafting_data.json: craft, smelt, cook, cut, exalt.

const METHODS = ["craft", "smelt", "cook", "cut", "exalt", "forge"]
const METHOD_NAMES = {"craft": "⚒ Craft", "smelt": "🔥 Smelt", "cook": "🍲 Cook", "cut": "💎 Cut", "exalt": "✨ Exalt", "forge": "🔨 Free Forge"}
const CATS = [["All", []], ["Weapons", ["weapon"]], ["Armour & Shields", ["armour", "shield"]], ["Accessories", ["accessory"]],
	["Keystones", ["keystone"]], ["Consumables", ["consumable"]], ["Components", ["component", "ingot"]], ["Tools", ["tool"]], ["Food", ["food"]]]

var method := "craft"
var tabs: HBoxContainer
var tab_btns := {}
var search: LineEdit
var grade_opt: OptionButton
var cat_opt: OptionButton
var only_can: CheckBox
var only_vault: OptionButton
var list: ItemList
var detail: VBoxContainer
var selected := ""
var source_lbl: Label

func build() -> void:
	tabs = K.hbox(6)
	for m in METHODS:
		var b := K.button(METHOD_NAMES[m], _set_method.bind(m), 110)
		b.toggle_mode = true
		tab_btns[m] = b
		tabs.add_child(b)
	body.add_child(tabs)
	var filt := K.hbox(6)
	search = LineEdit.new()
	search.placeholder_text = "Search recipes..."
	search.custom_minimum_size.x = 200
	search.text_changed.connect(func(_t): _fill())
	filt.add_child(search)
	cat_opt = OptionButton.new()
	for c in CATS:
		cat_opt.add_item(c[0])
	cat_opt.item_selected.connect(func(_i): _fill())
	cat_opt.focus_mode = Control.FOCUS_NONE
	filt.add_child(cat_opt)
	grade_opt = OptionButton.new()
	grade_opt.add_item("All grades")
	for g in DB.grades:
		grade_opt.add_item(g["name"])
	grade_opt.item_selected.connect(func(_i): _fill())
	grade_opt.focus_mode = Control.FOCUS_NONE
	filt.add_child(grade_opt)
	only_vault = OptionButton.new()
	only_vault.add_item("Any vault")
	only_vault.add_item("Common patterns")
	for v in DB.vaults:
		only_vault.add_item(v["name"])
	only_vault.item_selected.connect(func(_i): _fill())
	only_vault.focus_mode = Control.FOCUS_NONE
	filt.add_child(only_vault)
	only_can = CheckBox.new()
	only_can.text = "Can make"
	only_can.focus_mode = Control.FOCUS_NONE
	only_can.toggled.connect(func(_b): _fill())
	filt.add_child(only_can)
	body.add_child(filt)
	var split := K.hbox(10)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list = K.item_list()
	list.custom_minimum_size.x = 380
	list.size_flags_horizontal = Control.SIZE_FILL
	list.item_selected.connect(_on_select)
	split.add_child(list)
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail = K.vbox(6)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(detail)
	split.add_child(sc)
	body.add_child(split)

func open(arg = null) -> void:
	if arg is String and arg in METHODS:
		method = arg
	super.open(arg)

func refresh() -> void:
	for m in tab_btns:
		tab_btns[m].button_pressed = m == method
	var here := []
	for s in Game.near:
		here.append(s)
	title_lbl.text = "Crafting · %s" % ("near: " + ", ".join(here) if here.size() > 0 else "no station nearby")
	_fill()
	_show_detail()

func _set_method(m: String) -> void:
	method = m
	selected = ""
	refresh()

func _matches(r: Dictionary) -> bool:
	if r["method"] != method:
		return false
	var out: Dictionary = DB.item(r["out"])
	if out.is_empty():
		return false
	var q := search.text.strip_edges().to_lower()
	if q != "" and String(out["name"]).to_lower().find(q) < 0:
		var hit := false
		for inp in r["ins"]:
			if DB.iname(inp[0]).to_lower().find(q) >= 0:
				hit = true
		if not hit:
			return false
	var cats: Array = CATS[cat_opt.selected][1]
	if cats.size() > 0 and not (out["category"] in cats):
		return false
	if grade_opt.selected > 0 and r["tier"] != grade_opt.selected:
		return false
	if only_vault.selected == 1 and r.has("vault"):
		return false
	if only_vault.selected > 1 and r.get("vault", "") != DB.vaults[only_vault.selected - 2]["name"]:
		return false
	if only_can.button_pressed and not Game.can_afford(r):
		return false
	return true

var forge_ingot := ""
var forge_bonus := ""

func _fill() -> void:
	list.clear()
	var sel_idx := -1
	if method == "forge":
		var q := search.text.strip_edges().to_lower()
		for id in Game.forge_templates():
			var nm: String = DB.iname(id).trim_prefix("Iron ")
			if q != "" and nm.to_lower().find(q) < 0:
				continue
			var i := K.add_item(list, nm, id, 1, "forge:" + id)
			if "forge:" + id == selected:
				sel_idx = i
		if sel_idx >= 0:
			list.select(sel_idx)
		return
	for r in DB.recipe_list:
		if not _matches(r):
			continue
		var can := Game.can_afford(r)
		var out_id: String = r["out"]
		var txt: String = DB.iname(out_id)
		if r["qty"] > 1:
			txt += " x%d" % r["qty"]
		if can:
			txt = "✔ " + txt
		var i := K.add_item(list, txt, out_id, r["tier"] if DB.is_gear(out_id) else -1, r["id"])
		if not can:
			list.set_item_custom_fg_color(i, Color(0.65, 0.62, 0.58))
		if r["id"] == selected:
			sel_idx = i
	if sel_idx >= 0:
		list.select(sel_idx)

func _on_select(i: int) -> void:
	selected = list.get_item_metadata(i)
	_show_detail()

func _show_detail() -> void:
	K.clear(detail)
	if method == "forge":
		_forge_detail()
		return
	if selected == "" or not DB.recipes.has(selected):
		detail.add_child(K.label("Pick a recipe. Every pattern from the Field Guide is here.\n\nCraft components anywhere. Weapons, armour, tools and ingots need an anvil. Smelting needs the Forge Row furnace (grade 4) or a Home Forge. Cook at a kitchen or campfire. Cut gems at the Lapidary. Exalt at the Tempering Hall.", 14, K.DIM, true))
		return
	var r: Dictionary = DB.recipes[selected]
	var out: String = r["out"]
	var head := K.hbox(10)
	head.add_child(K.icon(out, r["tier"] if DB.is_gear(out) else -1, 48))
	var hv := K.vbox(2)
	hv.add_child(K.label(DB.iname(out) + (" x%d" % r["qty"] if r["qty"] > 1 else ""), 19, DB.item_color(out, r["tier"]).lightened(0.2)))
	var sub := "%s · %s" % [METHOD_NAMES[r["method"]], DB.grade_name(r["tier"]) if r["tier"] > 0 else "no grade"]
	if r.has("vault"):
		sub += " · Pattern of " + r["vault"]
	hv.add_child(K.label(sub, 13, K.DIM))
	hv.add_child(K.label("You have: %d" % Game.count(out), 13, K.DIM))
	head.add_child(hv)
	detail.add_child(head)
	var desc := DB.describe(out, r["tier"] if DB.is_gear(out) else -1)
	var lines := desc.split("\n")
	var short := "\n".join(lines.slice(1, min(lines.size(), 7)))
	detail.add_child(K.label(short, 13, K.TEXT, true))
	detail.add_child(K.sep())
	detail.add_child(K.label("Ingredients (click one to see where to find it):", 14, K.GOLD))
	for inp in r["ins"]:
		var have := Game.count(inp[0])
		var row := K.hbox(6)
		row.add_child(K.icon(inp[0], -1, 24))
		var b := K.button("%s   %d / %d" % [DB.iname(inp[0]), have, inp[1]], _show_source.bind(inp[0]))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_color_override("font_color", K.GOOD if have >= inp[1] else K.BAD)
		K.expand(b)
		row.add_child(b)
		detail.add_child(row)
	source_lbl = K.label("", 13, Color(0.75, 0.85, 1.0), true)
	detail.add_child(source_lbl)
	detail.add_child(K.sep())
	var reason := Game.station_check(r)
	if reason == "":
		detail.add_child(K.label("✔ You can work this here.", 14, K.GOOD))
	else:
		detail.add_child(K.label("✖ " + reason, 14, K.BAD))
	var ch := Game.craft_chance(r)
	if ch < 1.0:
		var extra := ""
		if r["method"] == "exalt":
			extra = " (base 50%, +Artifice/2, +5% per failure). A failure costs the 2 ingots only."
		else:
			extra = " (Artifice raises the odds). A failure shatters the rough gem."
		detail.add_child(K.label("Success chance: %d%%%s" % [int(ch * 100), extra], 13, K.GOLD, true))
	var btns := K.hbox(6)
	var can := Game.can_afford(r) and reason == ""
	var b1 := K.button("Make 1", _do_craft.bind(1), 110)
	b1.disabled = not can
	btns.add_child(b1)
	if r["method"] != "exalt" and not DB.is_gear(out):
		var b5 := K.button("Make 5", _do_craft.bind(5), 100)
		b5.disabled = not (can and Game.max_craftable(r) >= 5)
		btns.add_child(b5)
		var bm := K.button("Make all (%d)" % Game.max_craftable(r), _do_craft.bind(999), 140)
		bm.disabled = not can
		btns.add_child(bm)
	detail.add_child(btns)
	var used: Array = DB.uses.get(out, [])
	if used.size() > 0:
		var names: Array = []
		for u in used.slice(0, 8):
			names.append(DB.iname(DB.recipes[u]["out"]))
		detail.add_child(K.label("Used in: " + ", ".join(names) + (" ..." if used.size() > 8 else ""), 12, K.DIM, true))

func _forge_detail() -> void:
	detail.add_child(K.label("Free Forge: name a piece and give the materials. The ingot sets the grade. A guardian trophy adds a strong bonus; a rare drop adds a bonus and a property all its own. Smithing gives a small masterwork chance.", 13, K.DIM, true))
	if not selected.begins_with("forge:"):
		detail.add_child(K.label("Pick a pattern on the left.", 14, K.TEXT))
		return
	var tid: String = selected.trim_prefix("forge:")
	var need := Game.forge_need(tid)
	detail.add_child(K.label(DB.iname(tid).trim_prefix("Iron "), 19, K.GOLD))
	detail.add_child(K.label("Metal (%d ingots):" % need, 14, K.GOLD))
	var ingots := K.hbox(4)
	var any_ingot := false
	for t in range(1, 11):
		var ing := DB.ingot_id(t)
		if Game.count(ing) <= 0:
			continue
		any_ingot = true
		var b := K.button("%s (%d)" % [DB.grade_name(t), Game.count(ing)], _pick_ingot.bind(ing))
		b.add_theme_color_override("font_color", DB.TIER_COLORS[t] if ing != forge_ingot else K.GOLD)
		b.disabled = Game.count(ing) < need
		if ing == forge_ingot:
			b.text = "➤ " + b.text
		ingots.add_child(b)
	if not any_ingot:
		ingots.add_child(K.label("You carry no ingots. Smelt ore at a furnace.", 13, K.BAD))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.y = 46
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.add_child(ingots)
	detail.add_child(sc)
	detail.add_child(K.label("Bonus material (optional):", 14, K.GOLD))
	var bon := K.vbox(3)
	var nb := K.button(("➤ " if forge_bonus == "" else "") + "None", _pick_bonus.bind(""))
	bon.add_child(nb)
	for id in Game.stacks:
		var cat: String = DB.item(id).get("category", "")
		if cat == "guardian_trophy" or cat == "rare_drop":
			var x := Game.forge_bonus_of(id)
			var lbl := "%s%s x%d  (+%d%%%s)" % ["➤ " if id == forge_bonus else "", DB.iname(id), Game.count(id), int(x["b"] * 100), (", " + x["e"]) if x.get("e", "") != "" else ""]
			var b := K.button(lbl, _pick_bonus.bind(id))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			bon.add_child(b)
	detail.add_child(bon)
	detail.add_child(K.sep())
	if forge_ingot != "" and Game.count(forge_ingot) >= need:
		var t: int = DB.item(forge_ingot)["tier"]
		var x := Game.forge_bonus_of(forge_bonus)
		detail.add_child(K.label("Result preview:", 14, K.GOLD))
		detail.add_child(K.label("\n".join(DB.describe(tid, t, false, x).split("\n").slice(0, 8)), 13, K.TEXT, true))
	var ok := forge_ingot != "" and Game.count(forge_ingot) >= need and (Game.near.has("anvil") or Game.near.has("home_forge"))
	if not (Game.near.has("anvil") or Game.near.has("home_forge")):
		detail.add_child(K.label("✖ Needs an anvil (Forge Row) or your Home Forge", 14, K.BAD))
	var fb := K.button("Forge it", _do_forge.bind(tid), 160)
	fb.disabled = not ok
	detail.add_child(fb)

func _pick_ingot(id: String) -> void:
	forge_ingot = id
	_show_detail()

func _pick_bonus(id: String) -> void:
	forge_bonus = id
	_show_detail()

func _do_forge(tid: String) -> void:
	Game.free_forge(tid, forge_ingot, forge_bonus)
	if Game.count(forge_bonus) <= 0:
		forge_bonus = ""
	refresh()

func _show_source(id: String) -> void:
	var s := DB.sources_text(id)
	source_lbl.text = DB.iname(id) + ": " + (s if s != "" else "unknown")

func _do_craft(n: int) -> void:
	var r: Dictionary = DB.recipes[selected]
	var count := mini(n, Game.max_craftable(r))
	for i in count:
		if not Game.craft(selected):
			break
	refresh()

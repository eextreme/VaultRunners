extends "res://scripts/ui/win.gd"
## Character sheet, equipment, attributes, gear and pack.

const CATS = [["All", []], ["Materials", ["material", "ore", "ingot", "component", "gem"]], ["Vault drops", ["vault_material", "guardian_trophy", "rare_drop", "vaultshard"]],
	["Consumables", ["consumable", "food"]], ["Keystones", ["keystone"]], ["Fish", ["fish"]]]

var slots_box: GridContainer
var stats_box: VBoxContainer
var attr_box: VBoxContainer
var tabs: TabContainer
var gear_list: ItemList
var item_list: ItemList
var cat_opt: OptionButton
var search: LineEdit
var detail: VBoxContainer
var sel_kind := ""
var sel_val: Variant = null

func build() -> void:
	var row := K.hbox(12)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	var left := K.vbox(6)
	left.custom_minimum_size.x = 330
	row.add_child(left)
	left.add_child(K.label("Equipment (click to unequip)", 14, K.GOLD))
	slots_box = GridContainer.new()
	slots_box.columns = 2
	slots_box.add_theme_constant_override("h_separation", 4)
	slots_box.add_theme_constant_override("v_separation", 4)
	left.add_child(slots_box)
	left.add_child(K.sep())
	stats_box = K.vbox(2)
	left.add_child(stats_box)
	left.add_child(K.sep())
	attr_box = K.vbox(2)
	left.add_child(attr_box)
	var mid := K.vbox(6)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(mid)
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_child(tabs)
	var gv := K.vbox(4)
	gv.name = "Gear"
	gear_list = K.item_list()
	gear_list.item_selected.connect(func(i): _select("gear", gear_list.get_item_metadata(i)))
	gv.add_child(gear_list)
	tabs.add_child(gv)
	var iv := K.vbox(4)
	iv.name = "Pack"
	var f := K.hbox(6)
	cat_opt = OptionButton.new()
	cat_opt.focus_mode = Control.FOCUS_NONE
	for c in CATS:
		cat_opt.add_item(c[0])
	cat_opt.item_selected.connect(func(_i): _fill_items())
	f.add_child(cat_opt)
	search = LineEdit.new()
	search.placeholder_text = "Search..."
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.text_changed.connect(func(_t): _fill_items())
	f.add_child(search)
	iv.add_child(f)
	item_list = K.item_list()
	item_list.item_selected.connect(func(i): _select("item", item_list.get_item_metadata(i)))
	iv.add_child(item_list)
	tabs.add_child(iv)
	var right := ScrollContainer.new()
	right.custom_minimum_size.x = 330
	right.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail = K.vbox(6)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(detail)
	row.add_child(right)

func refresh() -> void:
	title_lbl.text = "Vault Hunter · Level %d %s · %d Crowns" % [Game.level, Game.rank_name(), Game.crowns]
	_fill_slots()
	_fill_stats()
	_fill_gear()
	_fill_items()
	_show_detail()

func _fill_slots() -> void:
	K.clear(slots_box)
	for s in DB.EQUIP_SLOTS:
		var g := Game.equipped_inst(s)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(160, 40)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 12)
		if g.is_empty():
			b.text = s.capitalize() + ": —"
			b.add_theme_color_override("font_color", K.DIM)
		else:
			b.text = DB.gear_display_name(g["id"], g["tier"], g["mw"], g.get("x", {}))
			b.icon = K.Icons.item_tex(g["id"])
			b.add_theme_color_override("icon_normal_color", K.Icons.item_mod(g["id"], g["tier"]))
			b.add_theme_color_override("icon_hover_color", K.Icons.item_mod(g["id"], g["tier"]))
			b.expand_icon = false
			b.tooltip_text = DB.describe(g["id"], g["tier"], g["mw"], g.get("x", {}))
			b.pressed.connect(_unequip.bind(s))
		slots_box.add_child(b)

func _fill_stats() -> void:
	K.clear(stats_box)
	var st: Dictionary = Game.st
	var prof: Dictionary = st["prof"]
	stats_box.add_child(K.label("Health %d / %d   Mana %d / %d   Stamina %d" % [Game.hp, st["max_hp"], Game.mana, st["max_mana"], st["max_sta"]], 13))
	stats_box.add_child(K.label("Weapon damage %d (%s%s)   Armour %d" % [st["wdmg"] * (st["magic"] if prof.get("magic", false) else (st["ranged"] if prof["kind"] == "proj" else st["melee"])), prof["phys"], (" + " + st["elem"]) if st["elem"] != "" else "", st["armor"]], 13))
	stats_box.add_child(K.label("Crit %.1f%%   Speed %d%%   Luck %d   Pickaxe: %s" % [st["crit"], st["speed"] * 100, st["luck"], DB.grade_name(st["pick"]) if st["pick"] > 0 else "none"], 13))
	stats_box.add_child(K.label("XP %d / %d   Hunger %d%%   Max gear grade: %s" % [Game.xp, Game.xp_next(), Game.hunger, DB.grade_name(Game.max_equip_tier())], 13, K.DIM))
	K.clear(attr_box)
	attr_box.add_child(K.label("Attributes  (%d points to spend)" % Game.attr_points, 14, K.GOLD if Game.attr_points > 0 else K.TEXT))
	for a in ["str", "dex", "int", "vit", "art", "luck"]:
		var h := K.hbox(6)
		var l := K.label("%s %d" % [DB.ATTR_NAMES[a], Game.attrs[a]], 13)
		l.custom_minimum_size.x = 100
		h.add_child(l)
		h.add_child(K.expand(K.label(DB.ATTR_DESC[a], 11, K.DIM)))
		var b := K.button("+", _spend.bind(a))
		b.disabled = Game.attr_points <= 0
		h.add_child(b)
		attr_box.add_child(h)

func _fill_gear() -> void:
	gear_list.clear()
	var arr := Game.gear.duplicate()
	arr.sort_custom(func(a, b): return DB.slot_of(a["id"]) + str(10 - a["tier"]) < DB.slot_of(b["id"]) + str(10 - b["tier"]))
	for g in arr:
		var txt := DB.gear_display_name(g["id"], g["tier"], g["mw"], g.get("x", {}))
		if Game.is_equipped(g["uid"]):
			txt = "[E] " + txt
		var i := K.add_item(gear_list, txt, g["id"], g["tier"], g["uid"])
		gear_list.set_item_tooltip(i, DB.describe(g["id"], g["tier"], g["mw"], g.get("x", {})))
		if g["tier"] > Game.max_equip_tier():
			gear_list.set_item_custom_fg_color(i, K.BAD)

func _fill_items() -> void:
	item_list.clear()
	var cats: Array = CATS[cat_opt.selected][1]
	var q := search.text.strip_edges().to_lower()
	var ids := Game.stacks.keys()
	ids.sort_custom(func(a, b): return DB.iname(a) < DB.iname(b))
	for id in ids:
		var it := DB.item(id)
		if cats.size() > 0 and not (it["category"] in cats):
			continue
		if q != "" and String(it["name"]).to_lower().find(q) < 0:
			continue
		K.add_item(item_list, "%s  x%d" % [it["name"], Game.stacks[id]], id)

func _select(kind: String, val) -> void:
	sel_kind = kind
	sel_val = val
	_show_detail()

func _show_detail() -> void:
	K.clear(detail)
	if sel_kind == "gear":
		var g := Game.gear_inst(sel_val)
		if g.is_empty():
			sel_kind = ""
			return
		detail.add_child(K.icon(g["id"], g["tier"], 48))
		detail.add_child(K.label(DB.describe(g["id"], g["tier"], g["mw"], g.get("x", {})), 13, K.TEXT, true))
		var slot := DB.slot_of(g["id"])
		var cur := Game.equipped_inst(slot)
		if not cur.is_empty() and cur["uid"] != g["uid"]:
			detail.add_child(K.sep())
			detail.add_child(K.label("Currently equipped:\n" + "\n".join(DB.describe(cur["id"], cur["tier"], cur["mw"], cur.get("x", {})).split("\n").slice(0, 5)), 12, K.DIM, true))
		var h := K.hbox(6)
		if slot != "tool":
			if Game.is_equipped(g["uid"]):
				h.add_child(K.button("Unequip", _unequip.bind(slot)))
			else:
				h.add_child(K.button("Equip", _equip.bind(g["uid"])))
		detail.add_child(h)
		if g["fails"] > 0:
			detail.add_child(K.label("Failed upgrades: %d (+%d%% next try)" % [g["fails"], g["fails"] * 5], 12, K.GOLD))
	elif sel_kind == "item":
		var id: String = sel_val
		if Game.count(id) <= 0:
			sel_kind = ""
			return
		detail.add_child(K.icon(id, -1, 48))
		detail.add_child(K.label(DB.describe(id), 13, K.TEXT, true))
		detail.add_child(K.label("You have %d" % Game.count(id), 13, K.DIM))
		if DB.is_usable(id):
			detail.add_child(K.button("Use (%s)" % ("throw" if DB.is_throwable(id) else "eat" if DB.item(id)["category"] == "food" else "drink"), func(): _use(id)))
			var h := K.hbox(4)
			h.add_child(K.label("Quick slot:", 13))
			for i in 4:
				var b := K.button(str(i + 1), _set_quick.bind(i, id))
				if Game.quick[i] == id:
					b.add_theme_color_override("font_color", K.GOLD)
				h.add_child(b)
			detail.add_child(h)
		var used: Array = DB.uses.get(id, [])
		if used.size() > 0:
			var names: Array = []
			for u in used.slice(0, 10):
				names.append(DB.iname(DB.recipes[u]["out"]))
			detail.add_child(K.label("Used in: " + ", ".join(names) + (" ... (%d recipes)" % used.size() if used.size() > 10 else ""), 12, K.DIM, true))
	else:
		detail.add_child(K.label("Select gear or an item to see details.\n\nTip: Gems you find while mining can be cut at the Lapidary and socketed at the Tempering Hall for a permanent attribute point.", 13, K.DIM, true))

func _use(id: String) -> void:
	if DB.is_throwable(id):
		Game.msg("Assign throwables to a quick slot (1-4) and use them in the field.", K.DIM)
		return
	Game.use_item(id)
	refresh()

func _unequip(slot: String) -> void:
	Game.unequip(slot)
	refresh()

func _equip(uid: int) -> void:
	Game.equip(uid)
	refresh()

func _spend(a: String) -> void:
	Game.spend_attr(a)
	refresh()

func _set_quick(i: int, id: String) -> void:
	Game.quick[i] = id
	Game.stats_changed.emit()
	refresh()

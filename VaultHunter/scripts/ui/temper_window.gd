extends "res://scripts/ui/win.gd"
## Orrin Vey's Tempering Hall: upgrade grade by grade, exalt signatures, socket gems, salvage.

var mode := "upgrade"
var btns := {}
var list: ItemList
var detail: VBoxContainer
var sel: Variant = null
var catalyst: CheckBox

func build() -> void:
	var tabs := K.hbox(6)
	for m in [["upgrade", "⚒ Upgrade"], ["exalt", "✨ Exalt"], ["socket", "💎 Socket gems"], ["salvage", "🔨 Salvage"]]:
		var b := K.button(m[1], _mode.bind(m[0]), 140)
		b.toggle_mode = true
		btns[m[0]] = b
		tabs.add_child(b)
	body.add_child(tabs)
	var row := K.hbox(10)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	list = K.item_list()
	list.item_selected.connect(_on_sel)
	row.add_child(list)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.x = 400
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail = K.vbox(6)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(detail)
	row.add_child(sc)
	catalyst = CheckBox.new()
	catalyst.text = "Use a Resonant Catalyst (+15%)"
	catalyst.focus_mode = Control.FOCUS_NONE

func _mode(m: String) -> void:
	mode = m
	sel = null
	refresh()

func refresh() -> void:
	title_lbl.text = "Tempering Hall · Orrin Vey · %d Crowns · Artifice %d" % [Game.crowns, Game.attrs["art"]]
	for m in btns:
		btns[m].button_pressed = m == mode
	list.clear()
	match mode:
		"upgrade", "salvage":
			for g in Game.gear:
				if mode == "salvage" and Game.is_equipped(g["uid"]):
					continue
				var txt := DB.gear_display_name(g["id"], g["tier"], g["mw"], g.get("x", {}))
				if Game.is_equipped(g["uid"]):
					txt = "[E] " + txt
				if mode == "upgrade" and g["tier"] >= 10:
					txt += "  (max)"
				K.add_item(list, txt, g["id"], g["tier"], g["uid"])
		"exalt":
			for r in DB.recipe_list:
				if r["method"] == "exalt":
					var txt: String = DB.iname(r["out"]) + "  ←  " + DB.iname(r["ins"][0][0])
					var i := K.add_item(list, ("✔ " if Game.can_afford(r) else "") + txt, r["out"], r["tier"], r["id"])
					if not Game.can_afford(r):
						list.set_item_custom_fg_color(i, Color(0.65, 0.62, 0.58))
		"socket":
			for gname in DB.GEM_ATTR:
				var id := DB.id_of(gname)
				K.add_item(list, "%s x%d  →  +1 %s" % [gname, Game.count(id), DB.ATTR_NAMES[DB.GEM_ATTR[gname]]], id)
	_detail()

func _detail() -> void:
	K.clear(detail)
	match mode:
		"upgrade":
			if sel == null:
				detail.add_child(K.label("Each upgrade raises a piece one grade and costs 2 ingots of the new grade, 2 Vaultshards of the band below and 25 × grade × grade Crowns.\n\nA failed upgrade never harms the piece, and every failure adds +5% to the next try. Artifice adds half its value as a percentage. A Resonant Catalyst adds 15%.", 14, K.DIM, true))
				return
			var g := Game.gear_inst(sel)
			if g.is_empty():
				return
			detail.add_child(K.icon(g["id"], g["tier"], 48))
			detail.add_child(K.label(DB.gear_display_name(g["id"], g["tier"], g["mw"], g.get("x", {})), 17, DB.item_color(g["id"], g["tier"])))
			var u := Game.upgrade_info(g, catalyst.button_pressed)
			if u.is_empty():
				detail.add_child(K.label("This piece is Wrightsteel. There is no grade above it.", 14, K.GOLD, true))
				return
			var now := DB.gear_stats(g["id"], g["tier"], g["mw"])
			var nxt := DB.gear_stats(g["id"], u["tier"], g["mw"])
			var cmp := ""
			for k in ["dmg", "armor", "hp", "mana"]:
				if now.has(k):
					cmp += "%s %d → %d   " % [k.capitalize(), now[k], nxt[k]]
			detail.add_child(K.label("→ %s   %s" % [DB.grade_name(u["tier"]), cmp], 14, K.GOOD, true))
			detail.add_child(K.cost_row(u["ingot"], 2, Game.count(u["ingot"])))
			detail.add_child(K.cost_row(u["shard"], 2, Game.count(u["shard"])))
			var cr := K.hbox(6)
			cr.add_child(K.icon("", -1, 22))
			cr.add_child(K.label("Crowns  %d / %d" % [Game.crowns, u["crowns"]], 14, K.GOOD if Game.crowns >= u["crowns"] else K.BAD))
			detail.add_child(cr)
			if catalyst.get_parent():
				catalyst.get_parent().remove_child(catalyst)
			catalyst.text = "Use a Resonant Catalyst (+15%%, have %d)" % Game.count("resonant_catalyst")
			catalyst.disabled = Game.count("resonant_catalyst") <= 0
			if catalyst.disabled:
				catalyst.button_pressed = false
			if not catalyst.toggled.is_connected(_on_cat):
				catalyst.toggled.connect(_on_cat)
			detail.add_child(catalyst)
			detail.add_child(K.label("Success chance: %d%%" % int(u["chance"] * 100), 16, K.GOLD))
			var b := K.button("Upgrade", _upgrade.bind(g["uid"]), 160)
			b.disabled = not Game.can_upgrade(g, catalyst.button_pressed)
			detail.add_child(b)
		"exalt":
			if sel == null:
				detail.add_child(K.label("A Vault's signature weapon can be exalted with its guardian's trophy. Base 50%, plus Artifice/2, plus 5% for every failure. A failure costs only the 2 ingots.", 14, K.DIM, true))
				return
			var r: Dictionary = DB.recipes[sel]
			detail.add_child(K.icon(r["out"], r["tier"], 48))
			detail.add_child(K.label(DB.describe(r["out"], r["tier"]), 13, K.TEXT, true))
			for inp in r["ins"]:
				detail.add_child(K.cost_row(inp[0], inp[1], Game.count(inp[0])))
			detail.add_child(K.label("Success chance: %d%%" % int(Game.craft_chance(r) * 100), 16, K.GOLD))
			var b := K.button("Exalt", _exalt.bind(sel), 160)
			b.disabled = not Game.can_afford(r)
			detail.add_child(b)
		"socket":
			detail.add_child(K.label("Socket a cut gem for a permanent attribute point. Rough gems turn up while mining the Coppervein Deeps; Tamsin Reed's Lapidary cuts them.", 14, K.DIM, true))
			if sel != null and Game.count(sel) > 0:
				detail.add_child(K.button("Socket %s" % DB.iname(sel), _socket.bind(sel), 200))
		"salvage":
			if sel == null:
				detail.add_child(K.label("Salvage breaks a piece back into metal: ingots of its current grade.", 14, K.DIM, true))
				return
			var g := Game.gear_inst(sel)
			if g.is_empty():
				return
			detail.add_child(K.label(DB.describe(g["id"], g["tier"], g["mw"], g.get("x", {})), 13, K.TEXT, true))
			detail.add_child(K.button("Salvage into %s" % DB.iname(DB.ingot_id(g["tier"])), _salvage.bind(g["uid"]), 220))

func _on_cat(_b: bool) -> void:
	_detail()

func _upgrade(uid: int) -> void:
	Game.upgrade(uid, catalyst.button_pressed)
	refresh()

func _exalt(rid: String) -> void:
	var r: Dictionary = DB.recipes[rid]
	if Game.station_check(r) != "":
		Game.msg(Game.station_check(r), K.BAD)
		return
	Game.craft(rid)
	refresh()

func _socket(id: String) -> void:
	Game.socket(id)
	refresh()

func _salvage(uid: int) -> void:
	Game.salvage(uid)
	sel = null
	refresh()

func _on_sel(i: int) -> void:
	sel = list.get_item_metadata(i)
	_detail()

extends "res://scripts/ui/win.gd"
## Disciplines (K): the six use-based skills, their unlocks, and the elemental combos.

const Skills = preload("res://scripts/core/skills.gd")
const Infusion = preload("res://scripts/core/infusion.gd")
const PAGES = ["lore", "infusions", "combos"]

var side: VBoxContainer
var detail: VBoxContainer
var sel := "fire"

func build() -> void:
	var row := K.hbox(14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	side = K.vbox(6)
	side.custom_minimum_size.x = 270
	row.add_child(side)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(sc)
	detail = K.vbox(8)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(detail)

func open(arg = null) -> void:
	if arg is String and (Skills.SCHOOLS.has(arg) or arg in PAGES):
		sel = arg
	super.open(arg)

func _bar(k: float, c: Color, w: int = 0) -> ProgressBar:
	var b := ProgressBar.new()
	b.min_value = 0.0
	b.max_value = 1.0
	b.value = clampf(k, 0.0, 1.0)
	b.show_percentage = false
	b.custom_minimum_size = Vector2(w, 8)
	b.add_theme_stylebox_override("fill", K.sb(c, Color(0, 0, 0, 0), 0, 3, 0))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

func _progress(s: String) -> float:
	var lv := Game.skill_lv(s)
	return 1.0 if lv >= Skills.MAX_LV else float(Game.skill_xp(s)) / Skills.xp_next(lv)

func refresh() -> void:
	title_lbl.text = "Disciplines · they grow by being used · bind abilities to RMB, Q, E, R, T"
	K.clear(side)
	for s in Skills.ORDER:
		var info: Dictionary = Skills.SCHOOLS[s]
		var b := K.button("%s  %s   Lv %d" % [info["icon"], info["name"], Game.skill_lv(s)], _pick.bind(s), 260)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if s == sel:
			b.add_theme_color_override("font_color", K.GOLD)
		side.add_child(b)
		side.add_child(_bar(_progress(s), info["color"], 260))
	side.add_child(K.sep())
	for pg in [["lore", "📜  Lore & weapon skill"], ["infusions", "✦  Infusions (%d / %d found)" % [Game.infusions_found.size(), Infusion.all_sets().size()]], ["combos", "☯  Elemental combos"]]:
		var cb := K.button(pg[1], _pick.bind(pg[0]), 260)
		cb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if sel == pg[0]:
			cb.add_theme_color_override("font_color", K.GOLD)
		side.add_child(cb)
	side.add_child(K.label("Elements train by casting their spells and by infusions. Melee and Ranged train with every weapon hit. Kills give extra.", 12, K.DIM, true))
	_fill_detail()

func _pick(s: String) -> void:
	sel = s
	refresh()

func _fill_detail() -> void:
	K.clear(detail)
	if sel == "lore":
		detail.add_child(K.label("Lore & weapon skill", 20, K.GOLD))
		detail.add_child(K.label("Lore spells unlock with your character level and train no discipline. Weapon Skill follows whatever you hold.", 14, K.TEXT, true))
		detail.add_child(K.sep())
		for a in Skills.ARTS:
			if a["school"] == "":
				var d: Dictionary = a.duplicate()
				d["kind"] = "art"
				detail.add_child(_unlock_row(d, Color(0.85, 0.75, 1.0)))
		for sp in Skills.SPELLS:
			if sp["school"] == "":
				var d2: Dictionary = sp.duplicate()
				d2["kind"] = "spell"
				detail.add_child(_unlock_row(d2, DB.ELEMENT_COLORS.get(sp["elem"], Color.WHITE), "Character level"))
		return
	if sel == "infusions":
		_fill_infusions()
		return
	if sel == "combos":
		detail.add_child(K.label("Elemental combos", 20, K.GOLD))
		detail.add_child(K.label("Statuses from one element set up another. Earth deals blunt damage, Water frost, and Wind lightning, so foes' weaknesses still apply.", 14, K.TEXT, true))
		detail.add_child(K.sep())
		for c in Skills.COMBOS:
			detail.add_child(K.label(c[0], 16, Color(1, 0.92, 0.6)))
			detail.add_child(K.label("%s %s" % [c[1], c[2]], 14, K.TEXT, true))
		detail.add_child(K.sep())
		detail.add_child(K.label("Statuses", 16, K.GOLD))
		for line in [
			"Burning (Fire): damage over time.",
			"Soaked (Water): slowed 30% for 4 seconds; the key to every combo.",
			"Sundered (Earth): takes 20% more from weapons for 4 seconds.",
			"Rooted: cannot move, but can still attack.",
			"Stunned: cannot act. Bosses shake it off quickly.",
			"Marked (Hunter's Mark): takes 20% more from everything.",
		]:
			detail.add_child(K.label(line, 14, K.TEXT, true))
		return
	var info: Dictionary = Skills.SCHOOLS[sel]
	var col: Color = info["color"]
	var lv := Game.skill_lv(sel)
	detail.add_child(K.label("%s  %s  ·  Level %d / %d" % [info["icon"], info["name"], lv, Skills.MAX_LV], 22, col))
	if lv >= Skills.MAX_LV:
		detail.add_child(K.label("Mastered.", 14, K.GOLD))
	else:
		detail.add_child(K.label("%d / %d XP to level %d" % [Game.skill_xp(sel), Skills.xp_next(lv), lv + 1], 13, K.DIM))
	detail.add_child(_bar(_progress(sel), col))
	detail.add_child(K.label(info["desc"], 14, K.TEXT, true))
	detail.add_child(K.label("Every level: %s. Now: +%d%% damage." % [info["per"], int(round((Game.school_mult(sel) - 1.0) * 100))], 13, K.GOOD, true))
	detail.add_child(K.sep())
	for u in Skills.unlocks(sel):
		detail.add_child(_unlock_row(u, col))

func _fill_infusions() -> void:
	detail.add_child(K.label("Infusions", 20, K.GOLD))
	detail.add_child(K.label("Each Fire, Earth, Water or Wind spell you cast charges your weapon with its element (up to 3; the oldest drops; they fade after %d seconds). With two or three charged, your next melee swing or ranged shot releases the matching ability where it strikes. Order does not matter. Attack after two casts for a quick pair, or cast three in a row first for a stronger triple. A single element imbues your weapon hits with it." % int(Infusion.LIFE), 14, K.TEXT, true))
	detail.add_child(K.label("Two of one element plus a third releases the mixed pair at 140%, with a bonus from the doubled element.", 13, K.DIM, true))
	detail.add_child(K.sep())
	for combo_set in Infusion.all_sets():
		var r := Infusion.resolve(combo_set)
		var found: bool = Game.infusions_found.has(r["key"])
		var h := K.hbox(10)
		var orbs := K.hbox(3)
		orbs.custom_minimum_size.x = 64
		for e in combo_set:
			var dot := ColorRect.new()
			dot.color = DB.ELEMENT_COLORS[e]
			dot.custom_minimum_size = Vector2(16, 16)
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dot.tooltip_text = String(e).capitalize()
			orbs.add_child(dot)
		h.add_child(orbs)
		var v := K.vbox(1)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var names := " + ".join(combo_set.map(func(x): return String(x).capitalize()))
		v.add_child(K.label("%s   ·   %s%s" % [r["name"], names, "   ✓" if found else ""], 15, Color(1, 0.92, 0.6) if found else K.TEXT))
		v.add_child(K.label(r["desc"], 12, K.DIM, true))
		h.add_child(v)
		detail.add_child(h)

func _unlock_row(u: Dictionary, col: Color, lvl_word: String = "Lv") -> Control:
	var ok := Game.knows(u)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", K.sb(Color(0.13, 0.12, 0.13) if ok else Color(0.08, 0.075, 0.08), col.darkened(0.3) if ok else Color(0.25, 0.23, 0.2), 1, 4, 8))
	var v := K.vbox(3)
	panel.add_child(v)
	var h := K.hbox(8)
	v.add_child(h)
	var kind: String = {"spell": "Spell", "art": "Weapon art", "passive": "Passive"}[u["kind"]]
	h.add_child(K.label("%s %d" % [lvl_word, u["lvl"]], 14, K.GOLD if ok else K.DIM))
	h.add_child(K.expand(K.label("%s   ·   %s" % [u["name"], kind], 15, col.lightened(0.2) if ok else K.DIM)))
	if ok and u["kind"] in ["spell", "art"]:
		for sl in Skills.SLOTS:
			var on: bool = Game.binds.get(sl[0], "") == u["id"]
			var b := K.button(sl[1], _bind.bind(sl[0], u["id"]))
			b.custom_minimum_size.x = 44
			b.tooltip_text = "Bind %s to %s" % [u["name"], sl[1]]
			if on:
				b.add_theme_stylebox_override("normal", K.sb(Color(0.38, 0.3, 0.2), K.GOLD, 1, 4, 6))
				b.add_theme_color_override("font_color", K.GOLD)
			h.add_child(b)
	elif not ok:
		h.add_child(K.label("Locked", 13, K.DIM))
	var cost := ""
	if u["kind"] == "spell":
		cost = "   (%d mana, %.1fs cooldown)" % [u["cost"], u["cd"]]
	elif u["kind"] == "art":
		cost = "   (%d stamina, %.1fs cooldown)" % [u["sta"], u["cd"]]
	v.add_child(K.label(u["desc"] + cost, 13, K.TEXT if ok else K.DIM, true))
	return panel

func _bind(slot: String, id: String) -> void:
	Game.bind(slot, id)
	refresh()

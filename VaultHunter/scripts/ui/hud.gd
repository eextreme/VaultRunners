extends Control
## Heads-up display: bars, quick slots, ability slots, infusion, minimap, quest tracker, log, prompts, boss bar.

const K = preload("res://scripts/ui/kit.gd")
const Icons = preload("res://scripts/core/icons.gd")
const Skills = preload("res://scripts/core/skills.gd")
const QuestLog = preload("res://scripts/core/quest_log.gd")

var log_box: VBoxContainer
var tracker_entries: Array = []
var tracker_t := 0.0
var lines: Array = []
var boss = null
var banner_t := 0.0
var banner_title := ""
var banner_sub := ""
var font: Font
var chat_edit: LineEdit

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = ThemeDB.fallback_font
	log_box = K.vbox(2)
	log_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(log_box)
	Game.message.connect(_on_msg)
	Net.chat.connect(_on_chat)
	chat_edit = LineEdit.new()
	chat_edit.placeholder_text = "Say something to your party (Enter to send, Esc to cancel)"
	chat_edit.custom_minimum_size = Vector2(520, 30)
	chat_edit.max_length = 200
	chat_edit.visible = false
	chat_edit.text_submitted.connect(_on_chat_submit)
	chat_edit.gui_input.connect(_on_chat_key)
	add_child(chat_edit)
	Game.quest_changed.connect(_update_quest)
	Game.inv_changed.connect(_update_quest)

func _on_msg(text: String, color: Color) -> void:
	var l := K.label(text, 13, color, true)
	l.custom_minimum_size.x = 520
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	log_box.add_child(l)
	lines.append([l, 9.0])
	while lines.size() > 8:
		var old = lines.pop_front()
		old[0].queue_free()

func _on_chat(from: String, text: String, color: Color) -> void:
	_on_msg(("💬 %s: %s" % [from, text]) if from != "" else ("· " + text), color)

func chat_open() -> bool:
	return chat_edit.visible

func open_chat() -> void:
	chat_edit.text = ""
	chat_edit.visible = true
	chat_edit.grab_focus.call_deferred()

func close_chat() -> void:
	chat_edit.release_focus()
	chat_edit.visible = false

func _on_chat_submit(t: String) -> void:
	Net.say(t)
	close_chat()

func _on_chat_key(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		close_chat()
		chat_edit.accept_event()

func _update_quest() -> void:
	tracker_t = 0.0  # rebuild on the next frame

func show_banner(t: String, sub: String) -> void:
	banner_title = t
	banner_sub = sub
	banner_t = 3.5

func _process(delta: float) -> void:
	var vs := get_viewport_rect().size
	for e in lines.duplicate():
		e[1] -= delta
		if e[1] < 1.0:
			e[0].modulate.a = max(0.0, e[1])
		if e[1] <= 0:
			lines.erase(e)
			e[0].queue_free()
	log_box.position = Vector2(vs.x - 540, vs.y - 96 - log_box.size.y)
	chat_edit.position = Vector2(vs.x - 540, vs.y - 88)
	if chat_edit.visible and not Game.in_game:
		close_chat()
	tracker_t -= delta
	if tracker_t <= 0.0 and Game.in_game and Game.player:
		tracker_t = 0.25
		tracker_entries = QuestLog.entries()
	banner_t = max(0.0, banner_t - delta)
	queue_redraw()

func _text(p: Vector2, s: String, sz: int, c: Color, center: bool = false) -> void:
	var x := p.x
	if center:
		x -= font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x / 2
	draw_string_outline(font, Vector2(x, p.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, Color(0, 0, 0, 0.85))
	draw_string(font, Vector2(x, p.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)

func _bar(r: Rect2, k: float, c: Color, label: String = "") -> void:
	draw_rect(r.grow(2), Color(0, 0, 0, 0.7))
	draw_rect(r, Color(0.12, 0.1, 0.1))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0, 1), r.size.y)), c)
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0, 1), r.size.y * 0.35)), Color(1, 1, 1, 0.15))
	if label != "":
		_text(Vector2(r.position.x + 6, r.position.y + r.size.y - 3), label, 12, Color.WHITE)

func _place_name(inst: String) -> String:
	if inst == "ow":
		return "the Vale"
	var m: Dictionary = Net.instances.get(inst, {}).get("meta", {})
	match m.get("kind", ""):
		"mine":
			return "Deeps %d" % int(m.get("depth", 1))
		"vault":
			return String(m.get("name", "a Vault"))
	return "..."

func _draw_party(p: Vector2) -> void:
	_text(p, "Co-op · %d hunter%s · Enter to chat" % [Net.peers.size(), "" if Net.peers.size() == 1 else "s"], 13, Color(0.6, 0.85, 1.0))
	var y := p.y + 18
	for id in Net.peers:
		if id == Net.my_id():
			continue
		var av = Net.avatars.get(id)
		var where := "..."
		var hk := 1.0
		var lv := 0
		var down := false
		if av != null and is_instance_valid(av):
			where = _place_name(av.inst)
			hk = av.hp_k
			lv = av.level
			down = av.dead
			if av.inst == Net.my_inst:
				where = "here"
		var t := "%s%s · %s%s" % [Net.peer_name(id), (" Lv%d" % lv) if lv > 0 else "", where, "  (down)" if down else ""]
		draw_rect(Rect2(p.x, y - 9, 60, 5), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(p.x, y - 9, 60 * clampf(hk, 0, 1), 5), Color(0.3, 0.85, 0.4))
		_text(Vector2(p.x + 66, y - 3), t, 12, Color(0.85, 0.92, 1.0))
		y += 16


func _draw_tutorial(vs: Vector2) -> void:
	var tu = Game.tut
	tu.flash_t = maxf(0.0, tu.flash_t - get_process_delta_time())
	var s: Dictionary = tu.current()
	if s.is_empty():
		return
	var w := 560.0
	var y0 := 92.0 if boss == null else 100.0
	var r := Rect2(vs.x / 2 - w / 2, y0, w, 74)
	var pulse: float = tu.flash_t / 1.2
	draw_rect(r, Color(0.06, 0.05, 0.05, 0.82))
	draw_rect(r, Color(K.GOLD, 0.55 + 0.45 * pulse), false, 2.0 + 2.0 * pulse)
	_text(r.position + Vector2(12, 20), "🎓 FIRST STEPS  %d / %d  ·  %s" % [tu.step + 1, tu.STEPS.size(), s["title"]], 14, K.GOLD)
	_text(r.position + Vector2(w - 12 - font.get_string_size("Skip in Journal (J)", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x, 18), "Skip in Journal (J)", 11, K.DIM)
	var line: String = s["text"]
	# wrap the lesson onto two lines when it is long
	var lines2: Array = [line]
	if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x > w - 24:
		var words := line.split(" ")
		var a := ""
		var i := 0
		while i < words.size() and font.get_string_size(a + words[i] + " ", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x < w - 24:
			a += words[i] + " "
			i += 1
		lines2 = [a.strip_edges(), " ".join(words.slice(i))]
	for j in lines2.size():
		_text(r.position + Vector2(12, 40 + j * 18), lines2[j], 15, Color(1, 0.97, 0.88))
	var pk: float = tu.progress_k()
	var pr := Rect2(r.position.x + 12, r.end.y - 9, w - 24, 4)
	draw_rect(pr, Color(0, 0, 0, 0.6))
	draw_rect(Rect2(pr.position, Vector2(pr.size.x * pk, pr.size.y)), K.GOLD)
	var pt: String = tu.progress_text()
	if pt != "":
		_text(Vector2(r.end.x - 12 - font.get_string_size(pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, r.end.y - 14), pt, 12, K.DIM)

func _wrap(t: String, sz: int, w: float) -> Array:
	var out: Array = []
	var line := ""
	for word in t.split(" "):
		var tryl := word if line == "" else line + " " + word
		if line != "" and font.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > w:
			out.append(line)
			line = word
		else:
			line = tryl
	if line != "":
		out.append(line)
	return out

func _draw_tracker(vs: Vector2) -> void:
	var mode: int = Game.tracker_mode
	var x := vs.x - 320.0
	var y := 250.0
	var w := 300.0
	if mode == 2:
		_text(Vector2(vs.x - 220, y), "L: show quest tracker", 12, K.DIM)
		return
	var list: Array = tracker_entries
	if list.is_empty():
		return
	# measure, then draw a backing panel and the entries
	var rows: Array = []  # [text, size, color, indent]
	for e in list:
		var tracked: bool = e["id"] == Game.tracked
		var head: String = "%s %s%s" % [e["icon"], e["title"], "  ★" if tracked else ""]
		rows.append([head, 14, K.GOLD if tracked else Color(0.95, 0.85, 0.6), 0.0, e])
		if String(e["text"]) != "":
			for l in _wrap(e["text"], 13, w - 22):
				rows.append([l, 13, Color(1, 0.97, 0.9), 10.0, null])
		for sb in e["subs"]:
			var ok: bool = int(sb[1]) >= int(sb[2])
			rows.append(["%s %s  %d / %d" % ["☑" if ok else "☐", sb[0], sb[1], sb[2]], 13, K.GOOD if ok else Color(0.85, 0.85, 0.8), 14.0, null])
		if mode == 0 and String(e["hint"]) != "":
			for l in _wrap(e["hint"], 12, w - 22):
				rows.append([l, 12, K.DIM, 10.0, null])
		rows.append(["", 6, Color.WHITE, 0.0, null])
	var h := 8.0
	for r in rows:
		h += float(r[1]) + 4.0
	h = minf(h + 12.0, vs.y - y - 200.0)
	draw_rect(Rect2(x - 8, y - 6, w + 12, h), Color(0.05, 0.04, 0.04, 0.55))
	var yy := y + 10
	for r in rows:
		if yy > y + h - 26:
			_text(Vector2(x, yy), "…", 13, K.DIM)
			break
		if r[4] != null and r[4]["id"] == Game.tracked:
			draw_rect(Rect2(x - 8, yy - 14, 3, 17), K.GOLD)
		_text(Vector2(x + r[3], yy), r[0], r[1], r[2])
		yy += float(r[1]) + 4.0
	_text(Vector2(x, yy + 4), "L: %s · track in Journal (J)" % ("compact" if mode == 0 else "hide"), 11, Color(K.DIM, 0.8))

func _draw_guide() -> void:
	var w = Game.world
	if w == null or Game.player.dead:
		return
	var g: Dictionary = QuestLog.guide_for(Game.tracked, tracker_entries)
	if g.is_empty():
		return
	var gpos: Vector2 = g["pos"]
	var dist: float = Game.player.position.distance_to(gpos)
	if dist < 70.0:
		return
	var pp: Vector2 = Game.player.get_global_transform_with_canvas().origin
	var tp: Vector2 = w.ent.get_global_transform_with_canvas() * gpos
	var vs := get_viewport_rect().size
	var col := Color(1, 0.85, 0.35, 0.9)
	var bob := sin(Time.get_ticks_msec() / 180.0) * 4.0
	var label: String = g["label"]
	if Rect2(Vector2(40, 40), vs - Vector2(80, 80)).has_point(tp):
		# on screen: a bobbing marker over the place itself
		var m := tp + Vector2(0, -58 + bob)
		draw_colored_polygon(PackedVector2Array([m + Vector2(-9, -12), m + Vector2(9, -12), m]), col)
		draw_polyline(PackedVector2Array([m + Vector2(-9, -12), m + Vector2(9, -12), m, m + Vector2(-9, -12)]), Color(0, 0, 0, 0.8), 2.0)
		_text(m + Vector2(0, -18), label, 12, col, true)
		return
	# off screen: an arrow circling the hunter
	var d := (tp - pp).normalized()
	var c := pp + d * (74.0 + bob)
	var n := Vector2(-d.y, d.x)
	var tri := PackedVector2Array([c + d * 14, c - d * 6 + n * 9, c - d * 6 - n * 9])
	draw_colored_polygon(tri, col)
	tri.append(tri[0])
	draw_polyline(tri, Color(0, 0, 0, 0.8), 2.0)
	_text(c + d * 30 + Vector2(0, 4), "%s %dm" % [label, int(dist / 32.0)], 12, col, true)

func _draw() -> void:
	if not Game.in_game or Game.player == null:
		return
	var vs := get_viewport_rect().size
	var st: Dictionary = Game.st
	# ---- bars
	var bx := 20.0
	var by := vs.y - 118
	_bar(Rect2(bx, by, 320, 20), Game.hp / st["max_hp"], Color(0.8, 0.18, 0.2), "Health %d / %d" % [Game.hp, st["max_hp"]])
	_bar(Rect2(bx, by + 26, 320, 15), Game.mana / st["max_mana"], Color(0.25, 0.42, 0.9), "Mana %d / %d" % [Game.mana, st["max_mana"]])
	_bar(Rect2(bx, by + 47, 320, 13), Game.stamina / st["max_sta"], Color(0.35, 0.75, 0.3), "Stamina %d" % Game.stamina)
	var hc := Color(0.85, 0.6, 0.25) if Game.hunger > 25 else Color(1, 0.3, 0.2)
	_bar(Rect2(bx, by + 66, 320, 9), Game.hunger / 100.0, hc)
	_text(Vector2(bx + 326, by + 75), "Hunger" if Game.hunger > 0 else "STARVING", 11, hc)
	_text(Vector2(bx, by - 10), "Lv %d %s" % [Game.level, Game.rank_name()], 15, K.GOLD)
	if Game.attr_points > 0:
		_text(Vector2(bx + 150, by - 10), "+%d points (I)" % Game.attr_points, 13, Color(0.6, 1, 0.6))
	# xp
	draw_rect(Rect2(0, vs.y - 6, vs.x, 6), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(0, vs.y - 6, vs.x * float(Game.xp) / Game.xp_next(), 6), Color(0.85, 0.7, 0.25))
	# ---- quick slots + ability slots
	var qx := vs.x / 2 - 290
	var qy := vs.y - 76
	for i in 4:
		var r := Rect2(qx + i * 60, qy, 52, 52)
		draw_rect(r, Color(0.08, 0.07, 0.08, 0.85))
		draw_rect(r, Color(0.5, 0.42, 0.3), false, 2)
		var id: String = Game.quick[i]
		if id != "":
			var n := Game.count(id)
			draw_texture_rect(Icons.item_tex(id), r.grow(-8), false, Color(Icons.item_mod(id), 1.0 if n > 0 else 0.3))
			_text(r.position + Vector2(r.size.x - 18, r.size.y - 4), str(n), 12, Color.WHITE)
		_text(r.position + Vector2(4, 14), str(i + 1), 12, K.GOLD)
	var ax := qx + 262
	for j in Skills.SLOTS.size():
		var sl: Array = Skills.SLOTS[j]
		var ab: Dictionary = Game.player.slot_ability(sl[0])
		var r2 := Rect2(ax + j * 62, qy, 54, 54)
		draw_rect(r2, Color(0.08, 0.07, 0.08, 0.85))
		if ab.size() > 0:
			var col: Color = DB.ELEMENT_COLORS.get(ab.get("elem", ""), Skills.color(ab.get("school", "")))
			if ab["kind"] == "art":
				col = Skills.color(ab.get("school", "")) if ab.get("school", "") != "" else Color(0.85, 0.75, 1.0)
			var usable: bool = Game.knows(ab) or ab["id"] == "arcaneburst"
			if ab["kind"] == "art" and ab.get("school", "") in ["melee", "ranged"] and Game.player.art_kind() != ab["school"]:
				usable = false
			draw_rect(r2, col if usable else Color(0.3, 0.28, 0.26), false, 2)
			var cc := r2.get_center() + Vector2(0, -2)
			if ab["kind"] == "spell":
				draw_circle(cc, 15, Color(col, 0.3))
				draw_circle(cc, 8, col if usable else Color(0.4, 0.4, 0.4))
			else:
				draw_colored_polygon(PackedVector2Array([cc + Vector2(0, -14), cc + Vector2(12, 0), cc + Vector2(0, 14), cc + Vector2(-12, 0)]), Color(col, 0.35))
				draw_line(cc + Vector2(-8, 8), cc + Vector2(8, -8), col if usable else Color(0.4, 0.4, 0.4), 3)
			var cd: float = Game.player.cd_of(ab["id"])
			var full: float = ab.get("cd", 1.0)
			if cd > 0:
				draw_rect(Rect2(r2.position, Vector2(r2.size.x, r2.size.y * clampf(cd / full, 0, 1))), Color(0, 0, 0, 0.6))
				_text(r2.get_center() + Vector2(0, 6), "%.1f" % cd, 13, Color.WHITE, true)
			var cost := 0.0
			var short := false
			if ab["kind"] == "spell":
				cost = Game.player.spell_cost(ab)
				short = Game.mana < cost
			elif ab.has("mana"):
				cost = ab["mana"]
				short = Game.mana < cost
			else:
				cost = ab.get("sta", 0.0)
				short = Game.stamina < cost
			if short or not usable:
				draw_rect(r2, Color(0.15, 0.15, 0.4, 0.4))
			_text(r2.position + Vector2(r2.size.x - 4 - font.get_string_size(str(int(cost)), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x, r2.size.y - 3), str(int(cost)), 11, Color(0.6, 0.75, 1.0) if (ab["kind"] == "spell" or ab.has("mana")) else Color(0.6, 0.95, 0.6))
			var nm: String = ab["name"]
			if font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x > 60:
				nm = nm.split(" ")[0]
			_text(Vector2(r2.get_center().x, r2.end.y + 12), nm, 10, col.lightened(0.3), true)
		else:
			draw_rect(r2, Color(0.3, 0.28, 0.26), false, 1)
		_text(r2.position + Vector2(4, 14), sl[1], 12, K.GOLD)
	_text(Vector2(ax + 5 * 62 + 6, qy + 20), "K: disciplines", 12, K.DIM)
	_text(Vector2(ax + 5 * 62 + 6, qy + 38), "F: interact", 12, K.DIM)
	# ---- infusion
	var inf: Array = Game.infusion
	var iy := qy - 30
	var ix := ax + 8
	for k in 3:
		var op := Vector2(ix + k * 22, iy)
		draw_circle(op, 8, Color(0, 0, 0, 0.6))
		if k < inf.size():
			var ec: Color = DB.ELEMENT_COLORS[inf[k]]
			draw_circle(op, 7, ec)
			draw_circle(op + Vector2(-2, -2), 2.5, ec.lightened(0.5))
		else:
			draw_arc(op, 7, 0, TAU, 14, Color(0.5, 0.45, 0.4, 0.6), 1.5)
	if inf.size() > 0:
		var rec: Dictionary = Game.infusion_ready()
		var it := ""
		if rec.size() > 0:
			it = "Next attack: %s" % rec["name"]
		else:
			it = "Imbued: %s" % String(inf.back()).capitalize()
		_text(Vector2(ix + 72, iy + 5), it + "  (%ds)" % ceili(Game.infusion_t), 13, Color(1, 0.92, 0.6) if rec.size() > 0 else K.DIM)
	# attack chain: pips for each step while a chain is live
	var pl = Game.player
	if pl.chain_t > 0.0 and pl.last_chain.size() > 0:
		var lc: Dictionary = pl.last_chain
		var ca := clampf(pl.chain_t / 0.35, 0.0, 1.0)
		var cxp := qx
		var cyp := qy - 16
		for k in int(lc["size"]):
			var done: bool = k < pl.chain_step or (lc["fin"] and k <= int(lc["step"]))
			var cpt := Vector2(cxp + 6 + k * 16, cyp)
			var pc := Color(1, 0.85, 0.4, ca) if done else Color(0.5, 0.45, 0.4, 0.7 * ca)
			if k == int(lc["size"]) - 1:
				draw_colored_polygon(PackedVector2Array([cpt + Vector2(0, -6), cpt + Vector2(6, 0), cpt + Vector2(0, 6), cpt + Vector2(-6, 0)]), pc)
			else:
				draw_circle(cpt, 5, pc)
		var nxt: Array = load("res://scripts/core/chains.gd").chain_of(Game.st["weapon_id"])
		var ct := "%s" % lc["name"] if lc["fin"] else "%s › %s" % [lc["name"], nxt[clampi(pl.chain_step, 0, nxt.size() - 1)]["name"]]
		_text(Vector2(cxp + 6 + int(lc["size"]) * 16, cyp + 5), ct, 13, Color(1, 0.9, 0.65, ca) if lc["fin"] else Color(0.9, 0.88, 0.8, ca))
	if Game.player.momentum > 0:
		_text(Vector2(bx + 200, by - 10), "Momentum +%d%%" % (Game.player.momentum * 3), 13, Skills.color("melee"))
	# discipline training bar (shows for a few seconds after a discipline gains XP)
	if Game.last_trained != "" and Game.last_trained_t > 0:
		var ls := Game.last_trained
		var lc := Skills.color(ls)
		var a := clampf(Game.last_trained_t, 0.0, 1.0)
		var lv := Game.skill_lv(ls)
		var tr := Rect2(vs.x / 2 - 300, qy - 34, 260, 9)
		draw_rect(tr.grow(2), Color(0, 0, 0, 0.6 * a))
		var kx := 1.0 if lv >= Skills.MAX_LV else float(Game.skill_xp(ls)) / Skills.xp_next(lv)
		draw_rect(Rect2(tr.position, Vector2(tr.size.x * kx, tr.size.y)), Color(lc, a))
		var lt := "%s %d" % [Skills.school_name(ls), lv] + ("  (mastered)" if lv >= Skills.MAX_LV else "  %d / %d" % [Game.skill_xp(ls), Skills.xp_next(lv)])
		_text(Vector2(vs.x / 2 - 170, qy - 38), lt, 12, Color(lc.lightened(0.3), a), true)
	# ---- prompt
	var pt: String = Game.player.prompt_text()
	if pt != "":
		_text(Vector2(vs.x / 2, vs.y - 160), pt, 17, Color(1, 0.95, 0.75), true)
	# ---- top-left info
	var w = Game.world
	var loc: String = w.location_at(Game.player.position) if w else ""
	_text(Vector2(20, 32), loc, 20, Color(1, 0.95, 0.8))
	var tod := ""
	if w and w.kind == "overworld":
		var hrs := int(Game.time_of_day * 24.0)
		tod = "  ·  Day %d, %02d:%02d" % [Game.day, hrs, int(fmod(Game.time_of_day * 24.0 * 60.0, 60.0))]
	_text(Vector2(20, 56), "%d Crowns%s" % [Game.crowns, tod], 15, K.GOLD)
	var yb := 80.0
	for k in Game.buffs:
		var b: Dictionary = Game.buffs[k]
		_text(Vector2(20, yb), "✦ %s %ds" % [b["name"], b["t"]], 13, Color(0.7, 0.9, 1))
		yb += 18
	# ---- minimap
	if w and w.minimap:
		var mr := Rect2(vs.x - 220, 20, 200, 200)
		draw_rect(mr.grow(3), Color(0, 0, 0, 0.7))
		var span := 64.0
		var pc: Vector2 = Game.player.position / 32.0
		var src := Rect2(pc - Vector2(span, span) / 2, Vector2(span, span))
		draw_texture_rect_region(w.minimap, mr, src)
		draw_rect(mr, Color(0.55, 0.45, 0.3), false, 2)
		var k := mr.size.x / span
		for e in w.enemies:
			if is_instance_valid(e) and not e.dead:
				var ep: Vector2 = (e.position / 32.0 - src.position) * k + mr.position
				if mr.has_point(ep):
					draw_circle(ep, 3.0 if e.boss else 2.0, Color(1, 0.3, 0.3) if not e.passive else Color(0.9, 0.85, 0.6))
		for st2 in w.stations:
			if is_instance_valid(st2):
				var sp: Vector2 = (st2.position / 32.0 - src.position) * k + mr.position
				if mr.has_point(sp):
					draw_circle(sp, 3.0, Color(0.5, 0.8, 1.0))
		for av in Net.targets_in(w):
			var ap: Vector2 = (av.position / 32.0 - src.position) * k + mr.position
			if mr.has_point(ap):
				draw_circle(ap, 3.5, Color(0, 0, 0))
				draw_circle(ap, 2.5, Color(0.45, 0.85, 1.0))
		draw_circle(mr.get_center(), 4, Color(0, 0, 0))
		draw_circle(mr.get_center(), 3, Color(1, 0.9, 0.3))
		_text(Vector2(mr.position.x, mr.end.y + 16), "M: map  J: journal  C: craft  I: pack", 11, K.DIM)
	# ---- co-op invite
	if Net.invite_valid():
		var iv: Dictionary = Net.invite
		var invy := 92.0 + (84.0 if not Game.tut.steps_done() else 0.0)
		var it := "⚑ %s opened the %s  ·  press G to follow (%ds)" % [iv["from"], iv["name"], ceili(iv["t"])]
		var iw := font.get_string_size(it, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 28
		var ir := Rect2(vs.x / 2 - iw / 2, invy, iw, 28)
		draw_rect(ir, Color(0.04, 0.08, 0.12, 0.85))
		draw_rect(ir, Color(0.55, 0.85, 1.0, 0.8), false, 2)
		_text(Vector2(vs.x / 2, invy + 19), it, 15, Color(0.7, 0.92, 1.0), true)
	# ---- tutorial, quest tracker, guide arrow
	_draw_tutorial(vs)
	_draw_tracker(vs)
	_draw_guide()
	# ---- party
	if Net.online:
		_draw_party(Vector2(20, maxf(yb + 10, 130)))
	# ---- boss bar
	if boss != null and is_instance_valid(boss) and not boss.dead:
		var br := Rect2(vs.x / 2 - 320, 34, 640, 18)
		_bar(br, boss.hp / boss.max_hp, Color(0.75, 0.15, 0.2))
		_text(Vector2(vs.x / 2, 28), boss.ename + ("  ·  Phase II" if boss.phase == 2 else ""), 17, Color(1, 0.85, 0.5), true)
		var wk: Array = boss.weak
		_text(Vector2(vs.x / 2, 70), "Weak to: " + (", ".join(wk) if wk.size() > 0 else "-"), 12, K.DIM, true)
	# ---- banner
	if banner_t > 0:
		var a := clampf(min(banner_t, 3.5 - banner_t) * 2.0, 0.0, 1.0)
		var bc := Color(1, 0.92, 0.7, a)
		var y := vs.y * 0.26
		draw_string_outline(font, Vector2(vs.x / 2 - font.get_string_size(banner_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x / 2, y), banner_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, 6, Color(0, 0, 0, a * 0.85))
		draw_string(font, Vector2(vs.x / 2 - font.get_string_size(banner_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x / 2, y), banner_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, bc)
		draw_string_outline(font, Vector2(vs.x / 2 - font.get_string_size(banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x / 2, y + 30), banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 4, Color(0, 0, 0, a * 0.85))
		draw_string(font, Vector2(vs.x / 2 - font.get_string_size(banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x / 2, y + 30), banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.85, 0.85, 0.8, a))

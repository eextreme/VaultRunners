extends Control
## Heads-up display: bars, quick slots, spell, minimap, quest tracker, log, prompts, boss bar.

const K = preload("res://scripts/ui/kit.gd")
const Icons = preload("res://scripts/core/icons.gd")

var log_box: VBoxContainer
var quest_lbl: Label
var lines: Array = []
var boss = null
var banner_t := 0.0
var banner_title := ""
var banner_sub := ""
var font: Font

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = ThemeDB.fallback_font
	log_box = K.vbox(2)
	log_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(log_box)
	quest_lbl = K.label("", 13, K.TEXT, true)
	quest_lbl.custom_minimum_size.x = 260
	add_child(quest_lbl)
	Game.message.connect(_on_msg)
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

func _update_quest() -> void:
	var t := "📜 " + Game.quest_text()
	for c in Game.contracts:
		if c["accepted"]:
			t += "\n📋 " + Game.main.contract_text(c) if Game.main else ""
	quest_lbl.text = t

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
	quest_lbl.position = Vector2(vs.x - 280, 250)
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
	# ---- quick slots + spell
	var qx := vs.x / 2 - 170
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
	var s: Dictionary = Game.player.current_spell()
	var sr := Rect2(qx + 250, qy - 4, 60, 60)
	draw_rect(sr, Color(0.08, 0.07, 0.08, 0.85))
	if s.size() > 0:
		var col: Color = DB.ELEMENT_COLORS[s["elem"]]
		draw_rect(sr, col, false, 2)
		draw_circle(sr.get_center(), 18, Color(col, 0.35))
		draw_circle(sr.get_center(), 10, col)
		var cd: float = Game.player.spell_cds.get(s["id"], 0.0)
		if cd > 0:
			draw_rect(Rect2(sr.position, Vector2(sr.size.x, sr.size.y * clampf(cd / s["cd"], 0, 1))), Color(0, 0, 0, 0.6))
		_text(sr.position + Vector2(4, 14), "Q", 12, K.GOLD)
		_text(Vector2(sr.get_center().x, sr.end.y + 14), "%s (%d)" % [s["name"], Game.player.spell_cost(s)], 12, col.lightened(0.3), true)
		if Game.mana < Game.player.spell_cost(s):
			draw_rect(sr, Color(0.2, 0.2, 0.6, 0.35))
	var prof: Dictionary = st["prof"]
	var sk := "Arcane Burst (15 mana)" if prof.get("magic", false) else ("Volley (30 stamina)" if prof["kind"] == "proj" else "Whirlwind (30 stamina)")
	_text(Vector2(qx + 330, qy + 20), "RMB: " + sk, 12, K.DIM)
	_text(Vector2(qx + 330, qy + 38), "Tab: next spell", 12, K.DIM)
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
		draw_circle(mr.get_center(), 4, Color(0, 0, 0))
		draw_circle(mr.get_center(), 3, Color(1, 0.9, 0.3))
		_text(Vector2(mr.position.x, mr.end.y + 16), "M: map  J: journal  C: craft  I: pack", 11, K.DIM)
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

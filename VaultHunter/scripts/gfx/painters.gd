extends RefCounted
## Placeholder art. Every sprite in assets/sprites/ is baked from these functions by
## scripts/gfx/sprite_baker.gd. The game itself only draws the PNG files, so any of them
## can be replaced by real art without touching code.
##
## paint(ci, key, f, nf, p): ci = CanvasItem to draw on (origin = sprite anchor),
## f = frame index, nf = frame count, p = params from the spec.

## Tintable sprites are painted in this light neutral and coloured at runtime with modulate.
const N := Color(0.88, 0.88, 0.88)

const BUILDINGS = {
	"lodge": {"w": 9, "h": 5, "roof": Color(0.3, 0.42, 0.3), "wall": Color(0.72, 0.66, 0.55), "chimney": true},
	"smithy": {"w": 6, "h": 4, "roof": Color(0.45, 0.25, 0.2), "wall": Color(0.62, 0.55, 0.48), "chimney": true},
	"tempering_hall": {"w": 7, "h": 4, "roof": Color(0.25, 0.32, 0.55), "wall": Color(0.7, 0.7, 0.75)},
	"lapidary": {"w": 4, "h": 3, "roof": Color(0.5, 0.3, 0.55), "wall": Color(0.75, 0.7, 0.72)},
	"inn": {"w": 7, "h": 4, "roof": Color(0.55, 0.32, 0.18), "wall": Color(0.75, 0.62, 0.45), "chimney": true},
	"house": {"w": 5, "h": 3, "roof": Color(0.5, 0.4, 0.3), "wall": Color(0.8, 0.75, 0.62)},
}
const NPCS = {
	"bryn_tallow": Color(0.55, 0.35, 0.25), "orrin_vey": Color(0.25, 0.35, 0.6), "marla_coin": Color(0.75, 0.55, 0.3),
	"tamsin_reed": Color(0.55, 0.4, 0.7), "nan_hobble": Color(0.7, 0.4, 0.4), "warden_hesk_morrow": Color(0.3, 0.45, 0.3), "npc": Color(0.6, 0.6, 0.6),
}
const STALLS = [Color(0.8, 0.3, 0.3), Color(0.3, 0.5, 0.8), Color(0.85, 0.7, 0.25)]

static func _r(s: int, i: int) -> float:
	return float(abs((s + i * 7919) * 2654435761) % 1000) / 1000.0

static func _wave(f: int, nf: int, cycles: float = 1.0) -> float:
	return sin(float(f) / maxi(1, nf) * TAU * cycles)

static func paint(ci: CanvasItem, key: String, f: int, nf: int, p: Dictionary) -> void:
	var parts := key.split("/")
	var group: String = parts[0]
	var name: String = parts[parts.size() - 1]
	match group:
		"characters": _character(ci, name, f, nf, p)
		"weapons": _weapon(ci, name)
		"npcs": _npc(ci, NPCS.get(name, NPCS["npc"]), f, nf)
		"enemies": _enemy(ci, name, f, nf)
		"props": _prop(ci, name, f, nf, p)
		"buildings": _building(ci, BUILDINGS.get(name, BUILDINGS["house"]))
		"gather": _gather(ci, name, p)
		"stations": _station(ci, name, f, nf)
		"vfx": _vfx(ci, name, f, nf)
		_:
			ci.draw_rect(Rect2(-8, -16, 16, 16), Color(1, 0, 1))

# ------------------------------------------------------------------ characters
static func _character(ci: CanvasItem, name: String, f: int, nf: int, p: Dictionary) -> void:
	var walking := f > 0
	var w := float(f - 1) / 4.0 * TAU
	var bob := sin(w) * 1.5 if walking else 0.0
	var lg := sin(w) * 4.0 if walking else 0.0
	match name:
		"player_body":
			ci.draw_line(Vector2(-3, 4), Vector2(-3 - lg * 0.5, 11), Color(0.25, 0.2, 0.18), 4)
			ci.draw_line(Vector2(3, 4), Vector2(3 + lg * 0.5, 11), Color(0.25, 0.2, 0.18), 4)
			ci.draw_rect(Rect2(-7, -9 + bob, 14, 14), Color(0.5, 0.38, 0.28))
			ci.draw_circle(Vector2(0, -14 + bob), 6.5, Color(0.95, 0.8, 0.65))
			ci.draw_rect(Rect2(-6.5, -21 + bob, 13, 5), Color(0.35, 0.22, 0.12))
			ci.draw_circle(Vector2(2.5, -14 + bob), 1.1, Color.BLACK)
		"player_armor":
			ci.draw_rect(Rect2(-7, -9 + bob, 14, 14), N)
			ci.draw_rect(Rect2(-7, 1 + bob, 14, 3), N.darkened(0.35))
			ci.draw_line(Vector2(0, -8 + bob), Vector2(0, 0 + bob), N.darkened(0.2), 1)
		"player_helm":
			ci.draw_arc(Vector2(0, -14 + bob), 6.5, PI, TAU, 10, N, 4)
			ci.draw_rect(Rect2(-1, -24 + bob, 2, 4), N.darkened(0.2))
		"shield":
			ci.draw_circle(Vector2.ZERO, 6, N.darkened(0.2))
			ci.draw_circle(Vector2.ZERO, 3, N)
		"sorrel_body":
			var b := absf(_wave(f, nf)) * 2.0
			ci.draw_circle(Vector2(0, -3 - b), 7, Color(0.95, 0.5, 0.2))
			var h := Vector2(6, -9 - b)
			ci.draw_circle(h, 5, Color(0.95, 0.5, 0.2))
			ci.draw_colored_polygon(PackedVector2Array([h + Vector2(-3, -3), h + Vector2(-3, -10), h + Vector2(1, -4)]), Color(0.9, 0.45, 0.2))
			ci.draw_colored_polygon(PackedVector2Array([h + Vector2(1, -4), h + Vector2(4, -10), h + Vector2(4, -2)]), Color(0.9, 0.45, 0.2))
			ci.draw_circle(h + Vector2(2, 0), 1.1, Color.BLACK)
			ci.draw_circle(h + Vector2(5, 1), 1.2, Color(0.15, 0.1, 0.1))
			ci.draw_line(Vector2(-4, 2), Vector2(-4, 6), Color(0.6, 0.3, 0.12), 2)
			ci.draw_line(Vector2(4, 2), Vector2(4, 6), Color(0.6, 0.3, 0.12), 2)
		"sorrel_tail":
			# origin = where the tail joins the body; tail points left
			ci.draw_line(Vector2.ZERO, Vector2(-14, -4), Color(0.95, 0.5, 0.2), 4)
			ci.draw_circle(Vector2(-14, -4), 2.6, Color(1, 0.95, 0.9))
		_:
			ci.draw_rect(Rect2(-8, -16, 16, 16), Color(1, 0, 1))

static func _weapon(ci: CanvasItem, wt: String) -> void:
	## Pointing right, origin = the grip.
	var dir := Vector2.RIGHT
	var n := Vector2.DOWN
	var wood := Color(0.5, 0.35, 0.22)
	match wt:
		"shortbow":
			ci.draw_arc(Vector2.ZERO, 12, -1.2, 1.2, 10, Color(0.6, 0.42, 0.25), 2.5)
			ci.draw_line(Vector2(cos(-1.2), sin(-1.2)) * 12, Vector2(cos(1.2), sin(1.2)) * 12, Color(1, 1, 1, 0.8), 1)
		"crossbow":
			ci.draw_line(-dir * 4, dir * 14, wood, 4)
			ci.draw_line(dir * 10 + n * 10, dir * 10 - n * 10, N, 3)
		"wand":
			ci.draw_line(Vector2.ZERO, dir * 16, wood, 2.5)
			ci.draw_circle(dir * 17, 3.5, N)
		"staff", "bellstaff":
			ci.draw_line(-dir * 10, dir * 22, wood, 3)
			ci.draw_circle(dir * 23, 5, N)
			if wt == "bellstaff":
				ci.draw_arc(dir * 23, 7, 0, TAU, 12, N.darkened(0.2), 1.5)
		"spear", "trident":
			ci.draw_line(-dir * 10, dir * 30, wood, 2.5)
			ci.draw_colored_polygon(PackedVector2Array([dir * 38, dir * 28 + n * 4, dir * 28 - n * 4]), N)
			if wt == "trident":
				ci.draw_line(dir * 28 + n * 6, dir * 35 + n * 6, N, 2)
				ci.draw_line(dir * 28 - n * 6, dir * 35 - n * 6, N, 2)
		"warhammer", "hammer":
			ci.draw_line(Vector2.ZERO, dir * 22, wood, 3)
			ci.draw_colored_polygon(PackedVector2Array([dir * 18 + n * 8, dir * 26 + n * 8, dir * 26 - n * 8, dir * 18 - n * 8]), N)
		"greataxe":
			ci.draw_line(Vector2.ZERO, dir * 26, wood, 3)
			ci.draw_colored_polygon(PackedVector2Array([dir * 18, dir * 28 - n * 10, dir * 20 - n * 12]), N)
			ci.draw_colored_polygon(PackedVector2Array([dir * 18, dir * 28 + n * 10, dir * 20 + n * 12]), N.darkened(0.15))
		"dagger":
			ci.draw_line(Vector2.ZERO, dir * 13, N, 3)
			ci.draw_line(dir * 1 + n * 3, dir * 1 - n * 3, wood, 2)
		"whip-blade":
			for i in 5:
				ci.draw_line(dir * (6 + i * 6) + n * (sin(i) * 2), dir * (11 + i * 6) + n * (sin(i + 1) * 2), N, 3)
			ci.draw_line(dir * 2 + n * 5, dir * 2 - n * 5, wood, 2.5)
		_:
			var l := 30.0 if wt == "greatsword" else 24.0
			ci.draw_line(Vector2.ZERO, dir * l, N, 3.5 if wt != "greatsword" else 4.5)
			ci.draw_line(dir * 2 + n * 5, dir * 2 - n * 5, wood, 2.5)
			if wt == "crescent" or wt == "cutlass":
				ci.draw_arc(dir * (l - 6) + n * 6, 7, -1.6, 0.2, 6, N, 2.5)

static func _npc(ci: CanvasItem, c: Color, f: int, nf: int) -> void:
	var bob := _wave(f, nf) * 1.0
	ci.draw_rect(Rect2(-7, -10 + bob, 14, 16), c)
	ci.draw_rect(Rect2(-7, 2 + bob, 14, 4), c.darkened(0.3))
	ci.draw_circle(Vector2(0, -16 + bob), 7, Color(0.95, 0.8, 0.65))
	ci.draw_rect(Rect2(-7, -24 + bob, 14, 5), c.darkened(0.45))
	ci.draw_circle(Vector2(-2.5, -16 + bob), 1.1, Color.BLACK)
	ci.draw_circle(Vector2(2.5, -16 + bob), 1.1, Color.BLACK)
	ci.draw_line(Vector2(-3, 6), Vector2(-3, 10), Color(0.25, 0.2, 0.18), 3)
	ci.draw_line(Vector2(3, 6), Vector2(3, 10), Color(0.25, 0.2, 0.18), 3)

# ------------------------------------------------------------------ enemies (canonical radius 16)
static func _enemy(ci: CanvasItem, shape: String, f: int, nf: int) -> void:
	var r := 16.0
	var c := N
	var dark := c.darkened(0.35)
	var bob := _wave(f, nf) * 1.5
	match shape:
		"boss_crown":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-12, 0), Vector2(-12, -10), Vector2(-6, -5), Vector2(0, -14), Vector2(6, -5), Vector2(12, -10), Vector2(12, 0)]), Color(1, 0.8, 0.25))
			ci.draw_circle(Vector2(0, -4), 2, Color(0.9, 0.2, 0.3))
		"blob":
			var sq := 1.0 + _wave(f, nf) * 0.08
			ci.draw_set_transform(Vector2.ZERO, 0, Vector2(sq, 1.0 / sq))
			ci.draw_circle(Vector2.ZERO, r, c)
			ci.draw_circle(Vector2(-r * 0.3, -r * 0.35), r * 0.35, c.lightened(0.3))
			ci.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			ci.draw_circle(Vector2(r * 0.25, -r * 0.1), r * 0.16, Color.BLACK)
			ci.draw_circle(Vector2(-r * 0.1, -r * 0.1), r * 0.14, Color.BLACK)
		"flyer":
			var w := _wave(f, nf, 2.0) * 0.6
			var yy := -r * 0.6 + bob * 2
			ci.draw_colored_polygon(PackedVector2Array([Vector2(0, yy), Vector2(-r * 1.6, yy - r * (0.6 + w)), Vector2(-r * 1.2, yy + r * 0.3)]), Color(c.lightened(0.4), 0.75))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(0, yy), Vector2(r * 1.6, yy - r * (0.6 + w)), Vector2(r * 1.2, yy + r * 0.3)]), Color(c.lightened(0.4), 0.75))
			ci.draw_circle(Vector2(0, yy), r * 0.6, c)
			ci.draw_circle(Vector2(r * 0.25, yy - r * 0.1), r * 0.15, Color(1, 1, 0.7))
		"construct":
			var rr := Rect2(-r * 0.85, -r * 1.1 + bob, r * 1.7, r * 1.8)
			ci.draw_rect(rr, dark)
			ci.draw_rect(rr.grow(-2), c)
			ci.draw_rect(Rect2(-r * 0.6, -r * 0.8 + bob, r * 1.2, r * 0.35), dark)
			ci.draw_circle(Vector2(r * 0.25, -r * 0.63 + bob), r * 0.13, Color.WHITE)
		"beast", "wolf", "boar", "stag", "hare":
			var legs := _wave(f, nf) * r * 0.25
			for lx in [-0.5, 0.5]:
				ci.draw_line(Vector2(r * lx, 0), Vector2(r * lx + legs * (1 if lx > 0 else -1), r * 0.7), dark, 3.0)
			ci.draw_set_transform(Vector2(0, -r * 0.2 + bob * 0.5), 0, Vector2(1.3, 0.85))
			ci.draw_circle(Vector2.ZERO, r * 0.8, c)
			ci.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			var head := Vector2(r * 0.95, -r * 0.45 + bob * 0.5)
			ci.draw_circle(head, r * 0.45, c.lightened(0.1))
			ci.draw_circle(head + Vector2(r * 0.18, -r * 0.08), r * 0.1, Color.BLACK)
			match shape:
				"stag":
					ci.draw_line(head + Vector2(0, -r * 0.3), head + Vector2(-r * 0.3, -r * 1.1), Color(0.95, 0.92, 0.85), 2.0)
					ci.draw_line(head + Vector2(0, -r * 0.3), head + Vector2(r * 0.3, -r * 1.0), Color(0.95, 0.92, 0.85), 2.0)
				"boar":
					ci.draw_line(head + Vector2(r * 0.3, r * 0.1), head + Vector2(r * 0.6, -r * 0.15), Color(1, 1, 0.95), 2.0)
				"hare":
					ci.draw_line(head, head + Vector2(-r * 0.1, -r * 1.0), c.lightened(0.2), 3.0)
				"wolf":
					ci.draw_colored_polygon(PackedVector2Array([head + Vector2(-r * 0.2, -r * 0.3), head + Vector2(-r * 0.05, -r * 0.8), head + Vector2(r * 0.1, -r * 0.3)]), dark)
		_:
			var legs := _wave(f, nf) * r * 0.3
			ci.draw_line(Vector2(-r * 0.3, r * 0.2), Vector2(-r * 0.3 - legs * 0.4, r * 0.8), dark, 4.0)
			ci.draw_line(Vector2(r * 0.3, r * 0.2), Vector2(r * 0.3 + legs * 0.4, r * 0.8), dark, 4.0)
			ci.draw_rect(Rect2(-r * 0.55, -r * 0.6 + bob, r * 1.1, r * 0.95), c)
			ci.draw_circle(Vector2(0, -r * 0.95 + bob), r * 0.45, c.lightened(0.25))
			ci.draw_circle(Vector2(r * 0.18, -r * 1.0 + bob), r * 0.09, Color.BLACK)
			var hand := Vector2(r * 0.7, -r * 0.1 + bob)
			ci.draw_line(hand, hand + Vector2(r * 0.8, 0), Color(0.95, 0.95, 1.0), 2.0)

# ------------------------------------------------------------------ props
static func _prop(ci: CanvasItem, name: String, f: int, nf: int, p: Dictionary) -> void:
	var s0: int = p.get("seed", 1)
	var fl := _wave(f, nf) * 2.0
	var base_name := name
	if name.length() > 2 and name[name.length() - 2] == "_" and name[name.length() - 1].is_valid_int():
		base_name = name.substr(0, name.length() - 2)
	match base_name:
		"tree":
			var s := 1.0 + _r(s0, 1) * 0.4
			var g := Color(0.22, 0.45 + _r(s0, 2) * 0.15, 0.2)
			ci.draw_rect(Rect2(-4 * s, -10 * s, 8 * s, 16 * s), Color(0.4, 0.28, 0.18))
			ci.draw_circle(Vector2(0, -24 * s), 18 * s, g.darkened(0.25))
			ci.draw_circle(Vector2(-7 * s, -28 * s), 12 * s, g)
			ci.draw_circle(Vector2(7 * s, -22 * s), 12 * s, g.darkened(0.1))
			ci.draw_circle(Vector2(-3 * s, -33 * s), 8 * s, g.lightened(0.15))
		"pine":
			var s := 1.0 + _r(s0, 1) * 0.4
			var g := Color(0.16, 0.36 + _r(s0, 2) * 0.1, 0.24)
			ci.draw_rect(Rect2(-3 * s, -6 * s, 6 * s, 12 * s), Color(0.35, 0.24, 0.16))
			for i in 3:
				var y := -8 * s - i * 12 * s
				var w := (18 - i * 4) * s
				ci.draw_colored_polygon(PackedVector2Array([Vector2(-w, y), Vector2(w, y), Vector2(0, y - 20 * s)]), g.lightened(i * 0.08))
		"deadtree":
			ci.draw_line(Vector2(0, 4), Vector2(0, -30), Color(0.35, 0.3, 0.27), 5)
			ci.draw_line(Vector2(0, -18), Vector2(-12, -30), Color(0.35, 0.3, 0.27), 3)
			ci.draw_line(Vector2(0, -24), Vector2(10, -36), Color(0.35, 0.3, 0.27), 3)
		"bush":
			var g := Color(0.25, 0.5 + _r(s0, 4) * 0.1, 0.22)
			ci.draw_circle(Vector2(-5, -4), 8, g.darkened(0.15))
			ci.draw_circle(Vector2(5, -5), 8, g)
			ci.draw_circle(Vector2(0, -9), 7, g.lightened(0.1))
			if _r(s0, 3) > 0.4:
				ci.draw_circle(Vector2(3, -8), 2, Color(0.9, 0.2, 0.3))
				ci.draw_circle(Vector2(-4, -3), 2, Color(0.9, 0.2, 0.3))
		"rock":
			var s := 0.8 + _r(s0, 1) * 0.5
			var c := Color(0.5, 0.5, 0.52)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-12, 2) * s, Vector2(-8, -9) * s, Vector2(3, -13) * s, Vector2(12, -5) * s, Vector2(11, 4) * s, Vector2(-4, 6) * s]), c)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-8, -9) * s, Vector2(3, -13) * s, Vector2(4, -6) * s, Vector2(-5, -3) * s]), c.lightened(0.2))
		"flower":
			var cols := [Color(1, 0.85, 0.3), Color(0.95, 0.5, 0.7), Color(0.6, 0.6, 1.0), Color(1, 1, 1)]
			for i in 4:
				var q := Vector2(_r(s0, i) * 16 - 8, _r(s0, i + 5) * 10 - 5)
				ci.draw_line(q, q + Vector2(0, 5), Color(0.3, 0.6, 0.25), 1)
				ci.draw_circle(q, 2.2, cols[int(_r(s0, i + 9) * 4) % 4])
		"reeds":
			for i in 6:
				var x := _r(s0, i) * 16 - 8
				var h := 10 + _r(s0, i + 3) * 10
				ci.draw_line(Vector2(x, 0), Vector2(x + 2, -h), Color(0.5, 0.6, 0.3), 2)
				ci.draw_rect(Rect2(x + 1, -h - 4, 3, 6), Color(0.45, 0.3, 0.2))
		"mushroom":
			for i in 3:
				var q := Vector2(_r(s0, i) * 14 - 7, _r(s0, i + 4) * 8 - 4)
				ci.draw_rect(Rect2(q.x - 1.5, q.y - 4, 3, 5), Color(0.95, 0.93, 0.88))
				ci.draw_circle(q + Vector2(0, -5), 4, N)
		"ruin":
			var c := Color(0.6, 0.58, 0.55)
			var h := 20 + _r(s0, 1) * 26
			ci.draw_rect(Rect2(-9, -h, 18, h + 4), c.darkened(0.2))
			ci.draw_rect(Rect2(-9, -h, 18, 5), c.lightened(0.1))
			ci.draw_line(Vector2(-9, -h * 0.5), Vector2(0, -h * 0.4), c.darkened(0.4), 1)
		"pillar":
			ci.draw_rect(Rect2(-11, -40, 22, 44), N.darkened(0.2))
			ci.draw_rect(Rect2(-8, -40, 6, 44), N)
			ci.draw_rect(Rect2(-13, -46, 26, 8), N.lightened(0.15))
			ci.draw_rect(Rect2(-13, 0, 26, 5), N.darkened(0.35))
		"brazier", "torch", "campfire":
			if base_name == "brazier":
				ci.draw_rect(Rect2(-7, -14, 14, 16), Color(0.25, 0.22, 0.2))
				ci.draw_rect(Rect2(-9, -16, 18, 4), Color(0.4, 0.35, 0.3))
			elif base_name == "torch":
				ci.draw_rect(Rect2(-2, -16, 4, 18), Color(0.4, 0.28, 0.16))
			else:
				for i in 6:
					var a := TAU * i / 6
					ci.draw_circle(Vector2(cos(a) * 12, sin(a) * 7 + 2), 4, Color(0.5, 0.5, 0.52))
				ci.draw_line(Vector2(-9, 2), Vector2(9, -2), Color(0.4, 0.28, 0.16), 4)
				ci.draw_line(Vector2(-9, -2), Vector2(9, 2), Color(0.4, 0.28, 0.16), 4)
			var by := -18.0 if base_name != "campfire" else -1.0
			var fc := Color(1.0, 0.6, 0.2)
			ci.draw_circle(Vector2(0, by - 4 + fl * 0.3), 6, Color(fc, 0.9))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-5, by), Vector2(5, by), Vector2(fl, by - 15)]), fc.lightened(0.3))
			ci.draw_circle(Vector2(0, by - 3), 3, Color(1, 1, 0.8))
		"lamp":
			ci.draw_rect(Rect2(-2, -34, 4, 36), Color(0.2, 0.2, 0.22))
			ci.draw_rect(Rect2(-6, -44, 12, 11), Color(0.25, 0.22, 0.2))
			ci.draw_rect(Rect2(-4, -42, 8, 7), Color(1, 0.85, 0.5, 0.8 + fl * 0.05))
		"crystal":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-6, 2), Vector2(-3, -20), Vector2(2, -26), Vector2(6, -14), Vector2(5, 2)]), N)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(4, 2), Vector2(9, -10), Vector2(12, 2)]), N.darkened(0.2))
			ci.draw_line(Vector2(-2, -18), Vector2(0, -4), Color(1, 1, 1, 0.6 + fl * 0.15), 1.5)
		"bones":
			var c := Color(0.85, 0.82, 0.72)
			ci.draw_line(Vector2(-8, 0), Vector2(6, -4), c, 3)
			ci.draw_circle(Vector2(-9, 0), 2.5, c)
			ci.draw_circle(Vector2(7, -4), 2.5, c)
			ci.draw_circle(Vector2(4, 4), 4, c)
			ci.draw_circle(Vector2(3, 3), 1, Color.BLACK)
		"grave":
			ci.draw_rect(Rect2(-7, -18, 14, 20), Color(0.5, 0.5, 0.52))
			ci.draw_circle(Vector2(0, -18), 7, Color(0.5, 0.5, 0.52))
			ci.draw_line(Vector2(0, -20), Vector2(0, -8), Color(0.3, 0.3, 0.32), 2)
			ci.draw_line(Vector2(-4, -15), Vector2(4, -15), Color(0.3, 0.3, 0.32), 2)
		"barrel":
			ci.draw_rect(Rect2(-8, -18, 16, 20), Color(0.5, 0.33, 0.2))
			ci.draw_line(Vector2(-8, -13), Vector2(8, -13), Color(0.3, 0.3, 0.3), 2)
			ci.draw_line(Vector2(-8, -3), Vector2(8, -3), Color(0.3, 0.3, 0.3), 2)
			ci.draw_circle(Vector2(0, -18), 8, Color(0.6, 0.42, 0.26))
		"fence":
			var c := Color(0.5, 0.36, 0.22)
			ci.draw_line(Vector2(-16, -8), Vector2(16, -8), c, 3)
			ci.draw_line(Vector2(-16, -2), Vector2(16, -2), c, 3)
			for i in 3:
				ci.draw_rect(Rect2(-16 + i * 16 - 2, -14, 4, 16), c.darkened(0.2))
		"well":
			ci.draw_circle(Vector2.ZERO, 16, Color(0.45, 0.45, 0.48))
			ci.draw_circle(Vector2.ZERO, 11, Color(0.12, 0.2, 0.3))
			ci.draw_line(Vector2(-14, 0), Vector2(-14, -30), Color(0.4, 0.28, 0.16), 3)
			ci.draw_line(Vector2(14, 0), Vector2(14, -30), Color(0.4, 0.28, 0.16), 3)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-20, -28), Vector2(20, -28), Vector2(0, -42)]), Color(0.55, 0.25, 0.2))
		"statue":
			ci.draw_rect(Rect2(-14, -8, 28, 12), N.darkened(0.25))
			ci.draw_rect(Rect2(-7, -38, 14, 30), N)
			ci.draw_circle(Vector2(0, -44), 8, N.lightened(0.1))
			ci.draw_line(Vector2(7, -30), Vector2(16, -52), N.darkened(0.1), 3)
		"lilypad":
			ci.draw_circle(Vector2.ZERO, 7, Color(0.3, 0.6, 0.3))
			ci.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(7, -2), Vector2(7, 2)]), Color(0.2, 0.35, 0.5))
			if _r(s0, 2) > 0.5:
				ci.draw_circle(Vector2(-2, -1), 2.5, Color(1, 0.8, 0.9))
		"stalagmite":
			var h := 24 + _r(s0, 1) * 14
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-9, 3), Vector2(9, 3), Vector2(1, -h)]), N)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-9, 3), Vector2(-2, 3), Vector2(1, -h)]), N.lightened(0.12))
		"stall":
			var c: Color = STALLS[clampi(s0, 0, 2)]
			ci.draw_rect(Rect2(-30, -10, 60, 14), Color(0.45, 0.32, 0.2))
			ci.draw_rect(Rect2(-32, -40, 64, 16), c)
			for i in 4:
				ci.draw_rect(Rect2(-32 + i * 16, -40, 8, 16), Color(0.95, 0.92, 0.85))
			ci.draw_line(Vector2(-30, -24), Vector2(-30, 4), Color(0.4, 0.28, 0.16), 3)
			ci.draw_line(Vector2(30, -24), Vector2(30, 4), Color(0.4, 0.28, 0.16), 3)
			for i in 5:
				ci.draw_circle(Vector2(-22 + i * 11, -12), 4, Color.from_hsv(_r(s0 + 3, i), 0.6, 0.9))
		"tent":
			var c := Color(0.7, 0.6, 0.45)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-24, 4), Vector2(24, 4), Vector2(0, -30)]), c)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-6, 4), Vector2(6, 4), Vector2(0, -12)]), c.darkened(0.5))
		"kiln":
			ci.draw_circle(Vector2(0, -12), 18, Color(0.6, 0.35, 0.25))
			ci.draw_rect(Rect2(-18, -12, 36, 16), Color(0.6, 0.35, 0.25))
			ci.draw_rect(Rect2(-6, -6, 12, 10), Color(0.2, 0.1, 0.05))
			ci.draw_rect(Rect2(-4, -40, 8, 14), Color(0.45, 0.28, 0.2))
		"cart":
			ci.draw_rect(Rect2(-20, -18, 40, 16), Color(0.5, 0.36, 0.22))
			ci.draw_circle(Vector2(-12, 0), 7, Color(0.35, 0.25, 0.15))
			ci.draw_circle(Vector2(12, 0), 7, Color(0.35, 0.25, 0.15))
		"sign":
			ci.draw_line(Vector2(0, 2), Vector2(0, -20), Color(0.4, 0.28, 0.16), 3)
			ci.draw_rect(Rect2(-14, -30, 28, 12), Color(0.55, 0.4, 0.25))
		"gate_arch":
			var c := Color(0.6, 0.6, 0.65)
			ci.draw_rect(Rect2(-18, -44, 8, 46), c.darkened(0.2))
			ci.draw_rect(Rect2(10, -44, 8, 46), c.darkened(0.2))
			ci.draw_arc(Vector2(0, -44), 14, PI, TAU, 12, c, 8)
			ci.draw_circle(Vector2(0, -56), 3, c.darkened(0.4))
		"gate_arch_glow":
			ci.draw_rect(Rect2(-10, -44, 20, 46), Color(N, 0.35))
			ci.draw_arc(Vector2(0, -44), 10, PI, TAU, 12, Color(N, 0.35), 8)
			ci.draw_circle(Vector2(0, -56), 3, Color.WHITE)
		"trap_down", "trap_warn", "trap_up":
			ci.draw_rect(Rect2(-14, -14, 28, 28), Color(0.2, 0.2, 0.22))
			ci.draw_rect(Rect2(-14, -14, 28, 28), Color(0.35, 0.35, 0.38), false, 2)
			for i in 9:
				var q := Vector2(-9 + (i % 3) * 9, -9 + (i / 3) * 9)
				if base_name == "trap_up":
					ci.draw_colored_polygon(PackedVector2Array([q + Vector2(-3, 3), q + Vector2(3, 3), q + Vector2(0, -6)]), Color(0.75, 0.75, 0.8))
				else:
					ci.draw_circle(q, 2, Color(0.05, 0.05, 0.05) if base_name == "trap_down" else Color(0.8, 0.3, 0.2))
		_:
			ci.draw_rect(Rect2(-8, -16, 16, 16), Color(1, 0, 1))

static func _building(ci: CanvasItem, d: Dictionary) -> void:
	var w: float = d["w"] * 32.0
	var h: float = d["h"] * 32.0
	var roof: Color = d["roof"]
	var wall: Color = d["wall"]
	var x0 := -w / 2
	var y0 := -h
	var face_h: float = minf(40.0, h * 0.4)
	ci.draw_rect(Rect2(x0, -face_h, w, face_h), wall)
	for i in int(w / 24):
		ci.draw_line(Vector2(x0 + i * 24, -face_h), Vector2(x0 + i * 24, 0), wall.darkened(0.15), 1)
	ci.draw_rect(Rect2(x0 - 4, y0, w + 8, h - face_h + 4), roof)
	for i in int((h - face_h) / 10):
		ci.draw_line(Vector2(x0 - 4, y0 + i * 10 + 8), Vector2(x0 + w + 4, y0 + i * 10 + 8), roof.darkened(0.18), 2)
	ci.draw_line(Vector2(x0 - 4, y0 + (h - face_h) * 0.5), Vector2(x0 + w + 4, y0 + (h - face_h) * 0.5), roof.lightened(0.2), 3)
	ci.draw_rect(Rect2(x0 - 4, -face_h, w + 8, 4), roof.darkened(0.35))
	ci.draw_rect(Rect2(-9, -26, 18, 26), Color(0.35, 0.22, 0.14))
	ci.draw_circle(Vector2(5, -13), 1.5, Color(0.9, 0.8, 0.4))
	if w >= 120:
		ci.draw_rect(Rect2(x0 + 14, -28, 16, 12), Color(1.0, 0.85, 0.5, 0.9))
		ci.draw_rect(Rect2(x0 + w - 30, -28, 16, 12), Color(1.0, 0.85, 0.5, 0.9))
	if d.get("chimney", false):
		ci.draw_rect(Rect2(x0 + w - 30, y0 - 14, 12, 22), Color(0.45, 0.4, 0.38))

# ------------------------------------------------------------------ gatherables
static func _gather(ci: CanvasItem, name: String, p: Dictionary) -> void:
	var ic: Color = p.get("color", N)
	var depleted := name.ends_with("_depleted")
	var k := name.trim_suffix("_depleted")
	match k:
		"tree", "pine":
			if depleted:
				ci.draw_rect(Rect2(-6, -6, 12, 10), Color(0.45, 0.32, 0.2))
				ci.draw_circle(Vector2(0, -6), 6, Color(0.6, 0.45, 0.3))
				return
			var s := 1.15
			if k == "tree":
				var g := Color(0.24, 0.55, 0.2)
				ci.draw_rect(Rect2(-4 * s, -10 * s, 8 * s, 16 * s), Color(0.42, 0.28, 0.16))
				ci.draw_circle(Vector2(0, -26 * s), 18 * s, g.darkened(0.25))
				ci.draw_circle(Vector2(-7 * s, -30 * s), 12 * s, g)
				ci.draw_circle(Vector2(7 * s, -24 * s), 12 * s, g.darkened(0.1))
				ci.draw_circle(Vector2(-3 * s, -35 * s), 7 * s, g.lightened(0.15))
			else:
				var g := Color(0.16, 0.38, 0.26)
				ci.draw_rect(Rect2(-3 * s, -6 * s, 6 * s, 12 * s), Color(0.35, 0.24, 0.16))
				for i in 3:
					var y := -8 * s - i * 12 * s
					var w := (18 - i * 4) * s
					ci.draw_colored_polygon(PackedVector2Array([Vector2(-w, y), Vector2(w, y), Vector2(0, y - 20 * s)]), g.lightened(i * 0.08))
				ci.draw_circle(Vector2(2, -4), 3, Color(1, 0.7, 0.2))
				ci.draw_circle(Vector2(-3, -16), 2, Color(1, 0.7, 0.2))
		"boulder", "coal", "copper", "iron", "ore_rock", "ore_specks":
			var base := Color(0.5, 0.5, 0.52)
			if k == "coal":
				base = Color(0.28, 0.28, 0.3)
			elif k == "ore_rock":
				base = N
			if depleted:
				ci.draw_colored_polygon(PackedVector2Array([Vector2(-10, 4), Vector2(-6, -2), Vector2(6, -3), Vector2(10, 4)]), base.darkened(0.2))
				return
			if k != "ore_specks":
				ci.draw_colored_polygon(PackedVector2Array([Vector2(-14, 4), Vector2(-10, -12), Vector2(2, -17), Vector2(13, -8), Vector2(14, 4), Vector2(0, 8)]), base)
				ci.draw_colored_polygon(PackedVector2Array([Vector2(-10, -12), Vector2(2, -17), Vector2(4, -8), Vector2(-6, -5)]), base.lightened(0.2))
			if k in ["coal", "copper", "iron", "ore_specks"]:
				var sc := N if k == "ore_specks" else ic.lightened(0.2)
				for i in 5:
					var q := Vector2(_r(7, i) * 20 - 10, _r(7, i + 3) * 14 - 12)
					ci.draw_circle(q, 2.2, sc)
					ci.draw_circle(q + Vector2(-0.5, -0.5), 1.0, Color(1, 1, 1, 0.7))
		"clay":
			if depleted:
				ci.draw_circle(Vector2.ZERO, 8, Color(0.45, 0.32, 0.22))
				return
			ci.draw_circle(Vector2(0, 2), 12, Color(0.55, 0.35, 0.22))
			ci.draw_circle(Vector2(-3, -2), 8, Color(0.8, 0.5, 0.35))
			ci.draw_circle(Vector2(5, 0), 6, Color(0.75, 0.46, 0.32))
		"fiber":
			if depleted:
				for i in 3:
					ci.draw_line(Vector2(i * 5 - 5, 0), Vector2(i * 5 - 5, -4), Color(0.5, 0.55, 0.3), 2)
				return
			for i in 7:
				var x := _r(3, i) * 18 - 9
				var h := 14 + _r(3, i + 2) * 10
				ci.draw_line(Vector2(x, 2), Vector2(x + 3, -h), Color(0.65, 0.75, 0.35), 2)
				ci.draw_circle(Vector2(x + 3, -h), 2, Color(0.85, 0.8, 0.45))
		"herbs":
			if depleted:
				ci.draw_circle(Vector2.ZERO, 5, Color(0.3, 0.45, 0.25))
				return
			ci.draw_circle(Vector2(-4, -3), 7, Color(0.3, 0.65, 0.3))
			ci.draw_circle(Vector2(5, -4), 6, Color(0.35, 0.75, 0.35))
			ci.draw_circle(Vector2(0, -8), 5, Color(0.4, 0.8, 0.4))
			for i in 3:
				ci.draw_circle(Vector2(_r(5, i) * 14 - 7, _r(5, i + 4) * 8 - 10), 2, Color(0.95, 0.9, 1.0) if i % 2 == 0 else Color(0.8, 0.5, 1.0))
		"crate":
			ci.draw_rect(Rect2(-11, -18, 22, 22), Color(0.55, 0.38, 0.22))
			ci.draw_rect(Rect2(-11, -18, 22, 22), Color(0.35, 0.23, 0.13), false, 2)
			ci.draw_line(Vector2(-11, -18), Vector2(11, 4), Color(0.35, 0.23, 0.13), 2)
		"chest", "chest_open":
			var gold := Color(1, 0.8, 0.3)
			ci.draw_rect(Rect2(-14, -14, 28, 18), Color(0.5, 0.3, 0.18))
			if k == "chest_open":
				ci.draw_rect(Rect2(-14, -24, 28, 8), Color(0.42, 0.25, 0.15))
			else:
				ci.draw_rect(Rect2(-15, -20, 30, 9), Color(0.6, 0.36, 0.2))
				ci.draw_rect(Rect2(-3, -14, 6, 7), gold)
			ci.draw_rect(Rect2(-14, -14, 28, 18), gold.darkened(0.3), false, 2)
		"scavenge":
			for i in 5:
				var q := Vector2(_r(11, i) * 22 - 11, _r(11, i + 6) * 10 - 6)
				ci.draw_circle(q, 4 + _r(11, i + 2) * 3, N.lightened(_r(11, i) * 0.2))
		_:
			ci.draw_rect(Rect2(-8, -16, 16, 16), Color(1, 0, 1))

# ------------------------------------------------------------------ stations
static func _station(ci: CanvasItem, name: String, f: int, nf: int) -> void:
	var fl := _wave(f, nf) * 2.0
	match name:
		"anvil", "temper_anvil":
			var top := Color(0.4, 0.4, 0.45) if name == "anvil" else Color(0.45, 0.65, 1.0)
			var body := Color(0.25, 0.25, 0.28) if name == "anvil" else Color(0.25, 0.4, 0.7)
			ci.draw_rect(Rect2(-10, -8, 20, 8), body)
			ci.draw_rect(Rect2(-6, 0, 12, 8), body.darkened(0.2))
			ci.draw_rect(Rect2(-14, -10, 28, 4), top)
			if name == "temper_anvil":
				ci.draw_circle(Vector2(1, -14), 3 + fl * 0.3, Color(0.6, 0.8, 1.0, 0.7))
		"furnace", "home_forge":
			var brick := Color(0.55, 0.3, 0.22) if name == "furnace" else Color(0.45, 0.42, 0.45)
			ci.draw_rect(Rect2(-22, -40, 44, 46), brick)
			for i in 5:
				ci.draw_line(Vector2(-22, -40 + i * 9), Vector2(22, -40 + i * 9), brick.darkened(0.3), 1)
			ci.draw_rect(Rect2(-12, -18, 24, 18), Color(0.15, 0.05, 0.02))
			ci.draw_rect(Rect2(-10, -14 + fl * 0.3, 20, 14 - fl * 0.3), Color(1, 0.5 + fl * 0.05, 0.15, 0.9))
			ci.draw_rect(Rect2(-6, -60, 12, 22), brick.darkened(0.2))
		"board":
			ci.draw_line(Vector2(-14, 4), Vector2(-14, -30), Color(0.4, 0.28, 0.16), 3)
			ci.draw_line(Vector2(14, 4), Vector2(14, -30), Color(0.4, 0.28, 0.16), 3)
			ci.draw_rect(Rect2(-20, -40, 40, 26), Color(0.55, 0.4, 0.25))
			for i in 3:
				ci.draw_rect(Rect2(-16 + i * 12, -36 + (i % 2) * 3, 9, 12), Color(0.95, 0.92, 0.82))
		"gate_altar":
			var t := float(f) / maxi(1, nf)
			ci.draw_circle(Vector2.ZERO, 40, Color(0.4, 0.4, 0.45))
			ci.draw_circle(Vector2.ZERO, 34, Color(0.5, 0.5, 0.56))
			ci.draw_arc(Vector2.ZERO, 26, 0, TAU, 40, Color(0.5, 0.75, 1.0, 0.6 + 0.3 * sin(t * TAU)), 3)
			for i in 10:
				var a := TAU * i / 10 + t * TAU / 10.0
				ci.draw_circle(Vector2(cos(a), sin(a)) * 26, 3, Color.from_hsv(i / 10.0, 0.5, 1.0))
			ci.draw_rect(Rect2(-8, -8, 16, 16), Color(0.3, 0.3, 0.35))
			ci.draw_rect(Rect2(-5, -5, 10, 10), Color(0.6, 0.85, 1.0, 0.5 + 0.4 * sin(t * TAU)))
		"bed":
			ci.draw_rect(Rect2(-14, -20, 28, 36), Color(0.45, 0.3, 0.2))
			ci.draw_rect(Rect2(-12, -18, 24, 10), Color(0.95, 0.95, 0.9))
			ci.draw_rect(Rect2(-12, -6, 24, 20), Color(0.6, 0.25, 0.25))
		"pit":
			ci.draw_circle(Vector2.ZERO, 22, Color(0.08, 0.06, 0.05))
			ci.draw_circle(Vector2.ZERO, 16, Color(0.02, 0.02, 0.02))
			for i in 4:
				ci.draw_line(Vector2(-10, -12 + i * 7), Vector2(10, -12 + i * 7), Color(0.5, 0.35, 0.2), 2)
			ci.draw_line(Vector2(-10, -16), Vector2(-10, 14), Color(0.45, 0.3, 0.18), 3)
			ci.draw_line(Vector2(10, -16), Vector2(10, 14), Color(0.45, 0.3, 0.18), 3)
		"ladder":
			ci.draw_rect(Rect2(-12, -30, 24, 34), Color(0.3, 0.25, 0.2))
			for i in 5:
				ci.draw_line(Vector2(-10, -26 + i * 6), Vector2(10, -26 + i * 6), Color(0.6, 0.45, 0.25), 2)
		"arch":
			ci.draw_rect(Rect2(-24, -56, 10, 60), N.darkened(0.15))
			ci.draw_rect(Rect2(14, -56, 10, 60), N.darkened(0.15))
			ci.draw_arc(Vector2(0, -56), 19, PI, TAU, 16, N, 10)
		"arch_glow":
			var t := float(f) / maxi(1, nf)
			ci.draw_rect(Rect2(-14, -56, 28, 60), Color(N, 0.25 + 0.15 * sin(t * TAU)))
			ci.draw_arc(Vector2(0, -56), 14, PI, TAU, 16, Color(N, 0.3), 10)
			for i in 4:
				var y := fmod(t * 60.0 + i * 15.0, 60.0)
				ci.draw_circle(Vector2(sin(t * TAU + i) * 8, -y), 2, Color(1, 1, 1, 0.8))
		"garden_growing", "garden_ready":
			ci.draw_rect(Rect2(-40, -24, 80, 40), Color(0.35, 0.24, 0.15))
			var ready := name == "garden_ready"
			for i in 8:
				var q := Vector2(-32 + (i % 4) * 21, -14 + (i / 4) * 18)
				ci.draw_circle(q, 5 if ready else 3, Color(0.35, 0.75, 0.35))
				if ready:
					ci.draw_circle(q + Vector2(0, -3), 2, Color(0.9, 0.85, 1.0))
		_:
			ci.draw_rect(Rect2(-8, -16, 16, 16), Color(1, 0, 1))

# ------------------------------------------------------------------ vfx (white, tinted at runtime)
static func _vfx(ci: CanvasItem, name: String, f: int, nf: int) -> void:
	var t := float(f) / maxi(1, nf)
	match name:
		"spark":
			ci.draw_circle(Vector2.ZERO, 4, Color(1, 1, 1, 0.45))
			ci.draw_circle(Vector2.ZERO, 2.5, Color(1, 1, 1, 1))
		"ring":
			ci.draw_arc(Vector2.ZERO, 60, 0, TAU, 48, Color.WHITE, 4.0)
		"slash":
			# origin = swing pivot; a 120 degree arc of radius 64 pointing right
			ci.draw_arc(Vector2.ZERO, 54, -1.05, 1.05, 20, Color(1, 1, 1, 0.75), 16)
			ci.draw_arc(Vector2.ZERO, 64, -1.05, 1.05, 20, Color(1, 1, 1, 0.9), 2.5)
		"telegraph_circle":
			ci.draw_circle(Vector2.ZERO, 62, Color(1, 1, 1, 0.5))
			ci.draw_arc(Vector2.ZERO, 62, 0, TAU, 48, Color.WHITE, 3.0)
		"telegraph_line":
			ci.draw_rect(Rect2(0, -15, 64, 30), Color(1, 1, 1, 0.5))
			ci.draw_rect(Rect2(0, -15, 64, 30), Color(1, 1, 1, 0.9), false, 2)
		"hit":
			var s := 4.0 + t * 12.0
			for i in 6:
				var a := TAU * i / 6.0 + 0.3
				ci.draw_line(Vector2(cos(a), sin(a)) * s * 0.4, Vector2(cos(a), sin(a)) * s, Color(1, 1, 1, 1.0 - t), 2.5)
			ci.draw_circle(Vector2.ZERO, 5 * (1.0 - t), Color(1, 1, 1, 1.0 - t))
		"explosion":
			ci.draw_circle(Vector2.ZERO, 10 + 50 * t, Color(1, 1, 1, 0.5 * (1.0 - t)))
			ci.draw_circle(Vector2.ZERO, 6 + 30 * t, Color(1, 1, 1, 0.8 * (1.0 - t)))
			for i in 10:
				var a := TAU * i / 10.0
				ci.draw_circle(Vector2(cos(a), sin(a)) * (8 + 52 * t), 4 * (1.0 - t), Color.WHITE)
		"void_rift":
			ci.draw_circle(Vector2.ZERO, 62, Color(1, 1, 1, 0.25))
			ci.draw_arc(Vector2.ZERO, 62, 0, TAU, 48, Color(1, 1, 1, 0.9), 2)
			for i in 6:
				var a := t * TAU / 3.0 + i * TAU / 6.0
				ci.draw_circle(Vector2(cos(a), sin(a)) * 38, 4, Color.WHITE)
				ci.draw_arc(Vector2.ZERO, 20 + i * 6, a, a + 1.2, 8, Color(1, 1, 1, 0.5), 2)
		"proj_arrow":
			ci.draw_line(Vector2(-12, 0), Vector2(6, 0), Color(0.75, 0.6, 0.4), 2.0)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(10, 0), Vector2(4, -3), Vector2(4, 3)]), Color(0.85, 0.85, 0.9))
			ci.draw_line(Vector2(-12, 0), Vector2(-8, -3), Color.WHITE, 1.5)
			ci.draw_line(Vector2(-12, 0), Vector2(-8, 3), Color.WHITE, 1.5)
		"proj_bolt":
			ci.draw_line(Vector2(-10, 0), Vector2(8, 0), Color(0.5, 0.4, 0.3), 3.0)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(12, 0), Vector2(5, -4), Vector2(5, 4)]), Color(0.85, 0.85, 0.9))
		"proj_bomb":
			ci.draw_circle(Vector2.ZERO, 6, N.darkened(0.3))
			ci.draw_circle(Vector2(-2, -2), 2, Color.WHITE)
			ci.draw_line(Vector2(3, -4), Vector2(6, -8), Color(0.4, 0.3, 0.2), 1.5)
		"proj_orb":
			ci.draw_circle(Vector2.ZERO, 8, Color(1, 1, 1, 0.35))
			ci.draw_circle(Vector2.ZERO, 6, Color(0.92, 0.92, 0.92))
			ci.draw_circle(Vector2.ZERO, 2.7, Color.WHITE)
		_:
			ci.draw_rect(Rect2(-8, -8, 16, 16), Color(1, 0, 1))

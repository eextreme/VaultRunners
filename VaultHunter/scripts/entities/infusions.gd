extends RefCounted
## What each infusion does when a melee strike or a ranged shot releases it.
## p is where it lands (in front of a swing, or where a shot struck); dir is the attack direction.

const AOE = preload("res://scripts/entities/aoe.gd")
const Infusion = preload("res://scripts/core/infusion.gd")

static func color_of(key: String) -> Color:
	var parts := key.split("+")
	var c := Color(0, 0, 0)
	for e in parts:
		c += DB.ELEMENT_COLORS.get(e, Color.WHITE)
	return (c / max(1, parts.size())).lightened(0.1)

static func release(pl, r: Dictionary, p: Vector2, dir: Vector2) -> void:
	var w = pl.world
	if w == null:
		return
	if w.blocked_px(p, true):
		p = pl.position + dir * 18.0
	var col := color_of(r["key"])
	w.fx_text(p + Vector2(0, -46), r["name"].to_upper() + "!", col.lightened(0.35), 18)
	w.fx_ring(p, 30, col, 0.35)
	pl.shake(4.0)
	var base: String = r.get("base", r["key"])
	match base:
		"fire+fire":
			_blast(pl, r, p, 85.0, 2.0, "fire", {"kb": 220}, 0.05)
		"earth+earth":
			_line(pl, r, p, dir, 6, 34.0, 30.0, 1.6, "earth", {"stun": 0.8, "kb": 160}, "spikes")
		"water+water":
			_zone(pl, r, p, 85.0, 2.2, 0.35, "water", {"kb": 0, "soak": 4.0}, "whirl", {"pull": 190.0})
		"wind+wind":
			w.spawn_projectile({"pos": p, "vel": dir * 700.0, "team": "player", "packet": _pk(pl, r, 1.5, "wind", {"kb": 450, "interrupt": true}),
				"pierce": 99, "life": 0.6, "style": "magic", "color": DB.ELEMENT_COLORS["wind"], "radius": 15.0})
		"fire+water":
			_zone(pl, r, p, 90.0, 3.0, 0.4, "fire", {"kb": 0, "chill": 2.0}, "cloud", {})
		"earth+fire":
			_blast(pl, r, p, 85.0, 2.2, "fire", {"sunder": 4.0, "kb": 220}, 0.05,
				{"radius": 65.0, "dot_life": 3.0, "look": "flames", "color": DB.ELEMENT_COLORS["fire"], "packet": _pk(pl, r, 0.25, "fire", {"kb": 0, "xpk": 0.3})})
		"fire+wind":
			for i in 8:
				var a := dir.angle() + TAU * i / 8.0
				var v := Vector2(cos(a), sin(a))
				w.spawn_projectile({"pos": p + v * 10, "vel": v * 380.0, "team": "player", "packet": _pk(pl, r, 0.8, "fire", {"kb": 120}),
					"life": 0.8, "style": "fire", "color": DB.ELEMENT_COLORS["fire"], "radius": 7.0, "splash": 36.0})
		"earth+water":
			_zone(pl, r, p, 100.0, 3.5, 0.5, "earth", {"kb": 0, "root": 1.0, "soak": 4.0}, "mud", {})
		"earth+wind":
			_cone(pl, r, p - dir * 20.0, dir, 170.0, 0.6, 1.4, "earth", {"stun": 0.5, "kb": 380})
		"water+wind":
			_zone(pl, r, p, 130.0, 3.0, 0.35, "wind", {"kb": 60}, "cloud", {"strikes": 2, "color": Color(0.45, 0.5, 0.7)})
		"fire+fire+fire":
			_blast(pl, r, p, 150.0, 3.8, "fire", {"kb": 320}, 0.35,
				{"radius": 120.0, "dot_life": 4.0, "look": "flames", "color": DB.ELEMENT_COLORS["fire"], "packet": _pk(pl, r, 0.3, "fire", {"kb": 0, "xpk": 0.25})})
			pl.shake(10.0)
		"earth+earth+earth":
			_blast(pl, r, p, 150.0, 2.8, "earth", {"stun": 2.0, "sunder": 5.0, "kb": 200}, 0.25)
			for ring in [70.0, 130.0]:
				for i in 10:
					var a2: float = TAU * i / 10.0 + ring
					var sp = _aoe(pl, p + Vector2(cos(a2), sin(a2)) * ring, 26.0, DB.ELEMENT_COLORS["earth"])
					sp.delay = 0.25
					sp.look = "spikes"
					sp.harmless = true
			pl.shake(10.0)
		"water+water+water":
			var wave = _aoe(pl, p, 75.0, DB.ELEMENT_COLORS["water"])
			wave.dot = true
			wave.dot_life = 1.5
			wave.vel = dir * 280.0
			wave.once = true
			wave.carry = true
			wave.tick_rate = 0.05
			wave.look = "wave"
			wave.packet = _pk(pl, r, 2.5, "water", {"kb": 200, "soak": 4.0})
		"wind+wind+wind":
			_zone(pl, r, p, 135.0, 4.0, 0.3, "wind", {"kb": 0, "interrupt": true, "xpk": 0.25}, "whirl", {"pull": 230.0})
		"earth+fire+wind":
			for i in 5:
				var off := Vector2.ZERO if i == 0 else Vector2(randf_range(-110, 110), randf_range(-110, 110))
				_blast(pl, r, p + off, 60.0, 2.0, "fire", {"kb": 200}, 0.35 + i * 0.18)
		"fire+water+wind":
			_plasma(pl, r, p)
		"earth+water+wind":
			_line(pl, r, p, dir, 6, 44.0, 38.0, 2.6, "earth", {"root": 1.5, "soak": 4.0, "kb": 120}, "spikes", Color(0.7, 0.85, 1.0))
		"earth+fire+water":
			_blast(pl, r, p, 110.0, 3.0, "earth", {"stun": 1.2, "ignite": true, "kb": 260}, 0.2)
			Game.add_buff({"key": "obsidian", "name": "Obsidian Skin", "dur": 6.0, "dr": 0.3})
			pl.world.fx_ring(pl.position, 34, Color(0.25, 0.2, 0.3), 0.6)

# ------------------------------------------------------------------ building blocks
static func _pk(pl, r: Dictionary, mult: float, phys: String, extra: Dictionary) -> Dictionary:
	## a weapon-scaled packet that deals the infusion's element.
	var pk: Dictionary = pl._packet(mult * r["power"] * r.get("emult", 1.0))
	pk["phys"] = phys
	pk["elem"] = ""
	pk["pure"] = true
	match r.get("rider", ""):
		"fire":
			pk["ignite"] = true
		"earth":
			pk["sunder"] = 4.0
		"water":
			pk["soak"] = 4.0
		"wind":
			pk["interrupt"] = true
			pk["kb"] = pk.get("kb", 100) + 200
	for k in extra:
		if k == "kb" and r.get("rider", "") == "wind":
			pk["kb"] = extra["kb"] + 200
		else:
			pk[k] = extra[k]
	return pk

static func _aoe(pl, p: Vector2, radius: float, col: Color):
	var a = AOE.new()
	a.world = pl.world
	a.team = "player"
	a.position = p
	a.radius = radius
	a.color = col
	pl.world.fxl.add_child(a)
	return a

static func _blast(pl, r: Dictionary, p: Vector2, radius: float, mult: float, phys: String, extra: Dictionary, delay: float, ground: Dictionary = {}) -> void:
	var a = _aoe(pl, p, radius, DB.ELEMENT_COLORS.get(phys, Color.WHITE))
	a.delay = delay
	a.packet = _pk(pl, r, mult, phys, extra)
	a.ground = ground

static func _zone(pl, r: Dictionary, p: Vector2, radius: float, life: float, mult: float, phys: String, extra: Dictionary, look: String, opts: Dictionary) -> void:
	var a = _aoe(pl, p, radius, opts.get("color", DB.ELEMENT_COLORS.get(phys, Color.WHITE)))
	a.dot = true
	a.dot_life = life
	a.look = look
	var ex := extra.duplicate()
	ex["xpk"] = ex.get("xpk", 0.3)
	a.packet = _pk(pl, r, mult, phys, ex)
	a.pull = opts.get("pull", 0.0)
	a.strikes = opts.get("strikes", 0)
	if a.strikes > 0:
		a.tick_rate = 0.35

static func _line(pl, r: Dictionary, p: Vector2, dir: Vector2, n: int, step: float, radius: float, mult: float, phys: String, extra: Dictionary, look: String, col: Color = Color(0, 0, 0, 0)) -> void:
	var c: Color = col if col.a > 0 else DB.ELEMENT_COLORS.get(phys, Color.WHITE)
	for i in n:
		var q: Vector2 = p + dir * (i * step)
		if pl.world.blocked_px(q, true):
			break
		var a = _aoe(pl, q, radius, c)
		a.delay = 0.08 + i * 0.05
		a.look = look
		a.packet = _pk(pl, r, mult, phys, extra)

static func _cone(pl, r: Dictionary, p: Vector2, dir: Vector2, rng: float, half: float, mult: float, phys: String, extra: Dictionary) -> void:
	var col: Color = DB.ELEMENT_COLORS.get(phys, Color.WHITE)
	pl.world.fx_slash(p, dir.angle(), half * 2.0, rng, col)
	pl.world.fx_burst(p + dir * rng * 0.5, col, 18, 280, 0.4)
	for e in pl.world.enemies_near(p, rng):
		var d: Vector2 = e.position - p
		if abs(wrapf(d.angle() - dir.angle(), -PI, PI)) < half + 0.15 and pl.world.line_clear(p, e.position):
			e.take_hit(_pk(pl, r, mult, phys, extra), d.normalized())

static func _plasma(pl, r: Dictionary, p: Vector2) -> void:
	var w = pl.world
	var from := p
	var hitset := {}
	var pts := PackedVector2Array([p])
	for jump in 8:
		var best = null
		var bd := 220.0
		for e in w.enemies:
			if is_instance_valid(e) and not e.dead and not hitset.has(e):
				var d: float = e.position.distance_to(from)
				if d < bd and w.line_clear(from, e.position):
					bd = d
					best = e
		if best == null:
			break
		hitset[best] = true
		pts.append(best.position)
		best.take_hit(_pk(pl, r, 1.2, "wind", {"ignite": true, "chained": true, "kb": 60}), Vector2.ZERO)
		from = best.position
	if pts.size() == 1:
		pts.append(p + Vector2(0, -60))
	w.fx_beam(pts, Color(1, 0.6, 0.9))
	w.fx_burst(p, Color(1, 0.6, 0.9), 16, 200, 0.4)

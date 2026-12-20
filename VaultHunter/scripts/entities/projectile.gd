extends Node2D
## Arrows, bolts, spells, enemy orbs and thrown bombs.

const AOE = preload("res://scripts/entities/aoe.gd")

var world
var vel := Vector2.ZERO
var life := 1.0
var t := 0.0
var radius := 5.0
var team := "player"
var packet: Dictionary = {}
var dmg := 0.0
var level := 1
var pierce := 0
var splash := 0.0
var color := Color.WHITE
var style := "arrow"
var hit: Dictionary = {}
var target := Vector2.ZERO
var start := Vector2.ZERO
var trail: Array = []
var on_impact: Callable  # called once with (position, direction) where an infused shot lands

func configure(c: Dictionary) -> void:
	position = c["pos"]
	start = position
	vel = c.get("vel", Vector2.ZERO)
	life = c.get("life", 1.0)
	radius = c.get("radius", 5.0)
	team = c.get("team", "player")
	packet = c.get("packet", {})
	dmg = c.get("dmg", 0.0)
	level = c.get("level", 1)
	pierce = c.get("pierce", 0)
	splash = c.get("splash", 0.0)
	color = c.get("color", Color.WHITE)
	style = c.get("style", "arrow")
	target = c.get("target", Vector2.ZERO)
	on_impact = c.get("on_impact", Callable())
	rotation = vel.angle()
	if c.has("ignore") and is_instance_valid(c["ignore"]):
		hit[c["ignore"]] = true

func _process(delta: float) -> void:
	t += delta
	if style == "bomb":
		var k := clampf(t / life, 0.0, 1.0)
		position = start.lerp(target, k)
		rotation += delta * 10.0
		queue_redraw()
		if k >= 1.0:
			_explode()
			queue_free()
		return
	position += vel * delta
	if style in ["orb", "magic", "fire"]:
		trail.append(position)
		if trail.size() > 6:
			trail.pop_front()
	if world.blocked_px(position, true):
		_impact()
		return
	if team == "player":
		for e in world.enemies:
			if not is_instance_valid(e) or e.dead or hit.has(e):
				continue
			if e.position.distance_to(position) < radius + e.radius:
				hit[e] = true
				e.take_hit(packet, vel.normalized())
				if on_impact.is_valid():
					_impact()
					return
				_ricochet(e)
				if splash > 0:
					_impact()
					return
				if pierce <= 0:
					queue_free()
					return
				pierce -= 1
	elif team == "enemy":
		var pl = Game.player
		if pl and not pl.dead and pl.position.distance_to(position) < radius + pl.radius:
			pl.take_hit(dmg, level)
			world.fx_burst(position, color, 6, 100, 0.25)
			queue_free()
			return
	if t >= life:
		_impact()
	else:
		queue_redraw()

func _ricochet(from) -> void:
	## Ranged passive: arrows and bolts jump to a second foe.
	if packet.get("school", "") != "ranged" or packet.get("bounced", false) or style not in ["arrow", "bolt"]:
		return
	if not Game.has_perk("ricochet"):
		return
	var best = null
	var bd := 220.0
	for o in world.enemies:
		if is_instance_valid(o) and not o.dead and o != from and not hit.has(o):
			var d: float = o.position.distance_to(from.position)
			if d < bd and world.line_clear(from.position, o.position):
				bd = d
				best = o
	if best == null:
		return
	var p2 := packet.duplicate()
	p2["amt"] = packet.get("amt", 1.0) * 0.6
	p2["bounced"] = true
	var dir: Vector2 = (best.position - from.position).normalized()
	world.spawn_projectile.call_deferred({"pos": from.position + dir * (from.radius + 4), "vel": dir * maxf(vel.length(), 500.0), "team": "player",
		"packet": p2, "life": 0.6, "style": style, "color": color, "radius": radius, "ignore": from})

func _impact() -> void:
	if on_impact.is_valid():
		var cb := on_impact
		on_impact = Callable()
		var d := vel.normalized() if vel != Vector2.ZERO else Vector2.RIGHT
		var at := position
		for i in 4:
			if not world.blocked_px(at, true):
				break
			at -= d * 8.0
		cb.call(at, d)
	if splash > 0:
		_explode()
	else:
		world.fx_burst(position, color, 4, 80, 0.2)
	queue_free()

func _explode() -> void:
	var r := splash if splash > 0 else 64.0
	for e in world.enemies.duplicate():
		if is_instance_valid(e) and not e.dead and not hit.has(e) and e.position.distance_to(position) < r + e.radius:
			var p := packet.duplicate()
			p["amt"] = packet.get("amt", 1.0) * 0.8
			e.take_hit(p, (e.position - position).normalized())
	world.fx_ring(position, r, color, 0.35)
	world.fx_anim(position, "vfx/explosion", color, r / 60.0)
	world.fx_burst(position, color, 10, 220, 0.4)
	if Game.player:
		Game.player.shake(3.0)

func _draw() -> void:
	match style:
		"arrow":
			Sprites.draw(self, "vfx/proj_arrow")
		"bolt":
			Sprites.draw(self, "vfx/proj_bolt")
		"bomb":
			Sprites.draw(self, "vfx/proj_bomb", Vector2.ZERO, 0, Vector2.ONE, color)
		"rock":
			var rc := color.darkened(0.25)
			draw_colored_polygon(PackedVector2Array([Vector2(-radius, -radius * 0.4), Vector2(-radius * 0.3, -radius), Vector2(radius * 0.8, -radius * 0.6),
				Vector2(radius, radius * 0.3), Vector2(radius * 0.2, radius), Vector2(-radius * 0.8, radius * 0.6)]), rc)
			draw_circle(Vector2(-radius * 0.2, -radius * 0.3), radius * 0.35, color.lightened(0.2))
		_:
			for i in trail.size():
				var p: Vector2 = ((trail[i] as Vector2) - position).rotated(-rotation)
				Sprites.draw(self, "vfx/spark", p, 0, Vector2.ONE * radius / 4.0 * (0.4 + 0.6 * i / maxi(1, trail.size())), Color(color, 0.35))
			Sprites.draw(self, "vfx/proj_orb", Vector2.ZERO, 0, Vector2.ONE * radius / 6.0, color)

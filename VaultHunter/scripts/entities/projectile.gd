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
	rotation = vel.angle()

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
				if splash > 0:
					_impact()
					return
				if pierce <= 0:
					queue_free()
					return
				pierce -= 1
	else:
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

func _impact() -> void:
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
		_:
			for i in trail.size():
				var p: Vector2 = ((trail[i] as Vector2) - position).rotated(-rotation)
				Sprites.draw(self, "vfx/spark", p, 0, Vector2.ONE * radius / 4.0 * (0.4 + 0.6 * i / maxi(1, trail.size())), Color(color, 0.35))
			Sprites.draw(self, "vfx/proj_orb", Vector2.ZERO, 0, Vector2.ONE * radius / 6.0, color)

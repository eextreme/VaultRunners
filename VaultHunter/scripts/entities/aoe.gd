extends Node2D
## Telegraphed ground attack: a circle (or line) fills up, then hits whoever stands in it.

var world
var radius := 60.0
var delay := 0.8
var t := 0.0
var dmg := 10.0
var level := 1
var team := "enemy"
var color := Color(1, 0.2, 0.15)
var packet: Dictionary = {}
var line_to := Vector2.ZERO
var is_line := false
var width := 40.0
var dot := false
var dot_t := 0.0
var dot_life := 0.0
var tick := 0.0

func _ready() -> void:
	z_index = -5

func _process(delta: float) -> void:
	t += delta
	if dot:
		tick -= delta
		if tick <= 0:
			tick = 0.4
			for e in world.enemies_near(position, radius):
				e.take_hit(packet, Vector2.ZERO)
		if t >= dot_life:
			queue_free()
		queue_redraw()
		return
	if t >= delay:
		_fire()
		queue_free()
		return
	queue_redraw()

func _hits(p: Vector2, r: float) -> bool:
	if is_line:
		var q := Geometry2D.get_closest_point_to_segment(p - position, Vector2.ZERO, line_to)
		return q.distance_to(p - position) <= width * 0.5 + r
	return p.distance_to(position) <= radius + r

func _fire() -> void:
	if team == "enemy":
		var pl = Game.player
		if pl and not pl.dead and _hits(pl.position, pl.radius):
			pl.take_hit(dmg, level)
		world.fx_ring(position, radius, color, 0.3)
		world.fx_burst(position, color, 14, 160)
	else:
		for e in world.enemies.duplicate():
			if is_instance_valid(e) and not e.dead and _hits(e.position, e.radius):
				e.take_hit(packet, (e.position - position).normalized())
		world.fx_ring(position, radius, color, 0.3)
		world.fx_anim(position, "vfx/explosion", color, radius / 60.0)
		world.fx_burst(position, color, 10, 200)

func _draw() -> void:
	var k := clampf(t / delay, 0.0, 1.0)
	if dot:
		Sprites.draw(self, "vfx/void_rift", Vector2.ZERO, Sprites.anim_frame("vfx/void_rift", t), Vector2.ONE * radius / 62.0, Color(color, 0.85))
		return
	if is_line:
		var len := line_to.length()
		Sprites.draw(self, "vfx/telegraph_line", Vector2.ZERO, 0, Vector2(len / 64.0, width / 30.0), Color(color, 0.35), line_to.angle())
		Sprites.draw(self, "vfx/telegraph_line", Vector2.ZERO, 0, Vector2(len / 64.0 * k, width / 30.0), Color(color, 0.5), line_to.angle())
		return
	Sprites.draw(self, "vfx/telegraph_circle", Vector2.ZERO, 0, Vector2.ONE * radius / 62.0, Color(color, 0.35))
	Sprites.draw(self, "vfx/telegraph_circle", Vector2.ZERO, 0, Vector2.ONE * radius / 62.0 * k, Color(color, 0.55))

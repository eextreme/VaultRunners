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
var tick_rate := 0.4
var pull := 0.0          # px/s that a player dot drags foes toward its centre
var vel := Vector2.ZERO  # a dot that drifts (Cyclone)
var look := "rift"       # rift / flames / whirl / arrows / spikes
var ground: Dictionary = {} # a dot left behind when a player blast lands (Meteor)
var strikes := 0         # a dot that strikes this many random foes per tick (Thunderhead)
var once := false        # a dot that hits each foe only once (Tidal Wave)
var carry := false       # a drifting dot that carries foes along with it
var harmless := false    # visual only
var hit_set: Dictionary = {}

func _ready() -> void:
	z_index = -5

func _process(delta: float) -> void:
	t += delta
	if dot:
		if vel != Vector2.ZERO:
			var np := position + vel * delta
			if world.blocked_px(np, true):
				vel = Vector2.ZERO
			else:
				position = np
		if carry and vel != Vector2.ZERO:
			for e in world.enemies.duplicate():
				if is_instance_valid(e) and not e.dead and not e.boss and e.root <= 0 and _hits(e.position, e.radius):
					e.position = world.move_circle(e.position, vel * delta, e.radius)
		if pull > 0:
			for e in world.enemies.duplicate():
				if is_instance_valid(e) and not e.dead and not e.boss and _hits(e.position, e.radius):
					var to: Vector2 = position - e.position
					if to.length() > 8 and e.root <= 0:
						e.position = world.move_circle(e.position, to.normalized() * minf(pull * delta, to.length()), e.radius)
		tick -= delta
		if tick <= 0:
			tick = tick_rate
			var inside: Array = []
			for e in world.enemies.duplicate():
				if is_instance_valid(e) and not e.dead and _hits(e.position, e.radius) and not hit_set.has(e):
					inside.append(e)
			if strikes > 0:
				inside.shuffle()
				inside = inside.slice(0, strikes)
				for e in inside:
					world.fx_beam(PackedVector2Array([position + Vector2(randf_range(-30, 30), -radius * 0.7), e.position]), Color(1, 0.95, 0.5))
			for e in inside:
				if once:
					hit_set[e] = true
				e.take_hit(packet, vel.normalized() if vel != Vector2.ZERO else Vector2.ZERO)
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
		if not harmless:
			for e in world.enemies.duplicate():
				if is_instance_valid(e) and not e.dead and _hits(e.position, e.radius):
					e.take_hit(packet, (e.position - position).normalized())
		world.fx_ring(position, radius, color, 0.3)
		world.fx_anim(position, "vfx/explosion", color, radius / 60.0)
		world.fx_burst(position, color, 10, 200)
		if ground.size() > 0:
			var g = get_script().new()
			g.world = world
			g.team = "player"
			g.position = position
			g.dot = true
			for k in ground:
				g.set(k, ground[k])
			world.fxl.add_child(g)

func _draw() -> void:
	var k := clampf(t / delay, 0.0, 1.0)
	if dot:
		var fade := clampf((dot_life - t) * 2.0, 0.0, 1.0)
		match look:
			"flames":
				var pts: Array = []
				if is_line:
					var n := maxi(3, int(line_to.length() / 18.0))
					for i in n + 1:
						pts.append(line_to * (float(i) / n))
				else:
					for i in 9:
						pts.append(Vector2(cos(i * 2.4), sin(i * 2.4)) * radius * (0.25 + 0.7 * fmod(i * 0.37, 1.0)))
				for i in pts.size():
					var fl := 0.6 + 0.4 * sin(t * 13.0 + i * 1.7)
					var p0: Vector2 = pts[i]
					draw_circle(p0, 11.0 * fl, Color(1, 0.35, 0.1, 0.45 * fade))
					draw_circle(p0 + Vector2(0, -4 * fl), 6.0 * fl, Color(1, 0.8, 0.3, 0.7 * fade))
			"whirl":
				draw_circle(Vector2.ZERO, radius, Color(color, 0.12 * fade))
				for j in 4:
					var a0 := -t * 6.0 + TAU * j / 4.0
					draw_arc(Vector2.ZERO, radius * (0.35 + 0.15 * j), a0, a0 + 2.2, 14, Color(color.lightened(0.3), 0.6 * fade), 3.0)
			"cloud":
				for i in 7:
					var cp := Vector2(cos(i * 2.2 + t * 0.6), sin(i * 2.2 + t * 0.6) * 0.6) * radius * (0.2 + 0.1 * (i % 4))
					draw_circle(cp, radius * (0.28 + 0.05 * (i % 3)), Color(color, 0.22 * fade))
				draw_circle(Vector2.ZERO, radius, Color(color, 0.08 * fade))
			"mud":
				draw_circle(Vector2.ZERO, radius, Color(0.35, 0.25, 0.15, 0.55 * fade))
				draw_arc(Vector2.ZERO, radius, 0, TAU, 32, Color(0.5, 0.38, 0.22, 0.8 * fade), 3.0)
				for i in 6:
					var ph := fmod(t * 0.9 + i * 0.29, 1.0)
					var bp := Vector2(cos(i * 2.6), sin(i * 2.6)) * radius * fmod(i * 0.43, 0.8)
					draw_arc(bp, 3.0 + 5.0 * ph, 0, TAU, 10, Color(0.6, 0.48, 0.3, (1.0 - ph) * fade), 1.5)
			"wave":
				var wd := vel.normalized() if vel != Vector2.ZERO else Vector2.RIGHT
				var side := wd.orthogonal()
				for i in 9:
					var k2 := (i - 4) / 4.0
					var wp := side * k2 * radius + wd * (1.0 - k2 * k2) * 16.0
					draw_circle(wp, 16.0, Color(color, 0.55 * fade))
					draw_circle(wp + wd * 6, 8.0, Color(0.85, 0.95, 1.0, 0.7 * fade))
			"arrows":
				Sprites.draw(self, "vfx/telegraph_circle", Vector2.ZERO, 0, Vector2.ONE * radius / 62.0, Color(color, 0.25 * fade))
				for i in 8:
					var ph := fmod(t * 3.0 + i * 0.37, 1.0)
					var ap := Vector2(cos(i * 2.1), sin(i * 2.1)) * radius * fmod(i * 0.61, 1.0)
					draw_line(ap + Vector2(-6, -30) * (1.0 - ph), ap + Vector2(-6, -30) * (1.0 - ph) + Vector2(3, 12), Color(0.95, 0.9, 0.75, fade), 2.0)
			_:
				Sprites.draw(self, "vfx/void_rift", Vector2.ZERO, Sprites.anim_frame("vfx/void_rift", t), Vector2.ONE * radius / 62.0, Color(color, 0.85))
		return
	if look == "spikes" and t > delay * 0.6:
		for i in 5:
			var a := TAU * i / 5.0
			var b := Vector2(cos(a), sin(a)) * radius * 0.5
			draw_colored_polygon(PackedVector2Array([b + Vector2(-5, 4), b + Vector2(5, 4), b + Vector2(0, -16)]), color)
	if is_line:
		var len := line_to.length()
		Sprites.draw(self, "vfx/telegraph_line", Vector2.ZERO, 0, Vector2(len / 64.0, width / 30.0), Color(color, 0.35), line_to.angle())
		Sprites.draw(self, "vfx/telegraph_line", Vector2.ZERO, 0, Vector2(len / 64.0 * k, width / 30.0), Color(color, 0.5), line_to.angle())
		return
	Sprites.draw(self, "vfx/telegraph_circle", Vector2.ZERO, 0, Vector2.ONE * radius / 62.0, Color(color, 0.35))
	Sprites.draw(self, "vfx/telegraph_circle", Vector2.ZERO, 0, Vector2.ONE * radius / 62.0 * k, Color(color, 0.55))

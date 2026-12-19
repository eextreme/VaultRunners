extends Node2D
## Lightweight visual effects: floating text, particle bursts, rings, slashes, beams.

var mode := "text"
var t := 0.0
var life := 0.8
var color := Color.WHITE
var text := ""
var size := 16
var radius := 30.0
var angle := 0.0
var arc := 1.5
var parts: Array = []
var pts: PackedVector2Array
var vel := Vector2.ZERO

func setup_text(p: Vector2, s: String, c: Color, sz: int = 16) -> void:
	mode = "text"
	position = p
	text = s
	color = c
	size = sz
	life = 0.9
	vel = Vector2(randf_range(-20, 20), -60)
	z_index = 50

func setup_burst(p: Vector2, c: Color, n: int = 10, spd: float = 140.0, l: float = 0.45) -> void:
	mode = "burst"
	position = p
	color = c
	life = l
	for i in n:
		var a := randf() * TAU
		parts.append([Vector2.ZERO, Vector2(cos(a), sin(a)) * randf_range(spd * 0.3, spd), randf_range(1.5, 3.5)])
	z_index = 40

func setup_ring(p: Vector2, r: float, c: Color, l: float = 0.35) -> void:
	mode = "ring"
	position = p
	radius = r
	color = c
	life = l
	z_index = 39

func setup_slash(p: Vector2, ang: float, a: float, r: float, c: Color) -> void:
	mode = "slash"
	position = p
	angle = ang
	arc = a
	radius = r
	color = c
	life = 0.16
	z_index = 41

var anim_key := ""
var anim_scale := 1.0

func setup_anim(p: Vector2, key: String, c: Color, sc: float = 1.0) -> void:
	## Plays a vfx sprite strip once (hit sparks, explosions...).
	mode = "anim"
	position = p
	anim_key = key
	color = c
	anim_scale = sc
	var m: Dictionary = Sprites.meta(key)
	life = float(m["frames"]) / float(m["fps"])
	z_index = 42

func setup_beam(points: PackedVector2Array, c: Color) -> void:
	mode = "beam"
	pts = points
	color = c
	life = 0.25
	z_index = 41

func _process(delta: float) -> void:
	t += delta
	if t >= life:
		queue_free()
		return
	if mode == "text":
		position += vel * delta
		vel.y += 60 * delta
	elif mode == "burst":
		for p in parts:
			p[0] += p[1] * delta
			p[1] *= 0.9
	queue_redraw()

func _draw() -> void:
	var k := t / life
	match mode:
		"text":
			var f := ThemeDB.fallback_font
			var a: float = 1.0 - maxf(0.0, k - 0.6) / 0.4
			var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			draw_string_outline(f, Vector2(-w / 2, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, a))
			draw_string(f, Vector2(-w / 2, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(color, a))
		"burst":
			for p in parts:
				Sprites.draw(self, "vfx/spark", p[0], 0, Vector2.ONE * p[2] / 2.5 * (1.0 - k), Color(color, 1.0 - k))
		"ring":
			Sprites.draw(self, "vfx/ring", Vector2.ZERO, 0, Vector2.ONE * radius * (0.3 + 0.7 * k) / 60.0, Color(color, 1.0 - k))
		"slash":
			var c := Color(color, 0.9 * (1.0 - k))
			if arc >= TAU - 0.01:
				Sprites.draw(self, "vfx/ring", Vector2.ZERO, 0, Vector2.ONE * radius / 60.0, c)
				Sprites.draw(self, "vfx/ring", Vector2.ZERO, 0, Vector2.ONE * radius * 0.8 / 60.0, c)
			else:
				var sy := clampf(arc / 2.1, 0.3, 1.25)
				Sprites.draw(self, "vfx/slash", Vector2.ZERO, 0, Vector2(radius / 64.0, radius / 64.0 * sy), c, angle)
		"anim":
			var fr := int(t / life * Sprites.frames(anim_key))
			Sprites.draw(self, anim_key, Vector2.ZERO, fr, Vector2.ONE * anim_scale, color)
		"beam":
			if pts.size() > 1:
				draw_polyline(pts, Color(color, 1.0 - k), 3.0)
				draw_polyline(pts, Color(1, 1, 1, 1.0 - k), 1.0)

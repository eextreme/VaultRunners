extends RefCounted
## Procedurally rasterised 32x32 greyscale item icons (tinted with modulate).

static var cache: Dictionary = {}

class P:
	var img: Image
	func _init(i: Image) -> void:
		img = i
	func put(x: int, y: int, v: float) -> void:
		if x < 0 or y < 0 or x >= 32 or y >= 32:
			return
		img.set_pixel(x, y, Color(v, v, v, 1.0))
	func rect(x0: int, y0: int, x1: int, y1: int, v: float) -> void:
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				put(x, y, v)
	func circle(cx: float, cy: float, r: float, v: float) -> void:
		for y in range(int(cy - r - 1), int(cy + r + 2)):
			for x in range(int(cx - r - 1), int(cx + r + 2)):
				if Vector2(x + 0.5 - cx, y + 0.5 - cy).length() <= r:
					put(x, y, v)
	func ring(cx: float, cy: float, r: float, w: float, v: float) -> void:
		for y in range(int(cy - r - w - 1), int(cy + r + w + 2)):
			for x in range(int(cx - r - w - 1), int(cx + r + w + 2)):
				var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length()
				if abs(d - r) <= w * 0.5:
					put(x, y, v)
	func line(x0: float, y0: float, x1: float, y1: float, w: float, v: float) -> void:
		var a := Vector2(x0, y0)
		var b := Vector2(x1, y1)
		for y in range(int(min(y0, y1) - w - 1), int(max(y0, y1) + w + 2)):
			for x in range(int(min(x0, x1) - w - 1), int(max(x0, x1) + w + 2)):
				var p := Vector2(x + 0.5, y + 0.5)
				var q := Geometry2D.get_closest_point_to_segment(p, a, b)
				if p.distance_to(q) <= w * 0.5:
					put(x, y, v)
	func poly(pts: Array, v: float) -> void:
		var pa := PackedVector2Array()
		for p in pts:
			pa.append(Vector2(p[0], p[1]))
		var mn := Vector2(99, 99)
		var mx := Vector2(-99, -99)
		for p in pa:
			mn = Vector2(min(mn.x, p.x), min(mn.y, p.y))
			mx = Vector2(max(mx.x, p.x), max(mx.y, p.y))
		for y in range(int(mn.y), int(mx.y) + 1):
			for x in range(int(mn.x), int(mx.x) + 1):
				if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), pa):
					put(x, y, v)
	func arc(cx: float, cy: float, r: float, a0: float, a1: float, w: float, v: float) -> void:
		var steps := 14
		for i in steps:
			var t0 := deg_to_rad(lerpf(a0, a1, float(i) / steps))
			var t1 := deg_to_rad(lerpf(a0, a1, float(i + 1) / steps))
			line(cx + cos(t0) * r, cy + sin(t0) * r, cx + cos(t1) * r, cy + sin(t1) * r, w, v)
	func star(cx: float, cy: float, r1: float, r2: float, n: int, v: float) -> void:
		var pts: Array = []
		for i in n * 2:
			var a := -PI / 2 + PI * i / n
			var r := r1 if i % 2 == 0 else r2
			pts.append([cx + cos(a) * r, cy + sin(a) * r])
		poly(pts, v)

## Icon for an icon key (items/<key>.png if present, else rasterised placeholder).
static func get_tex(key: String) -> Texture2D:
	if cache.has(key):
		return cache[key]
	var t: Texture2D = Sprites.get_tex("items/" + key)
	if t == null:
		t = ImageTexture.create_from_image(raster(key))
	cache[key] = t
	return t

## Placeholder icon art (used by the sprite baker and as a fallback).
static func raster(key: String) -> Image:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var p := P.new(img)
	_draw_key(p, key)
	_finish(img)
	return img

## Icon for a specific item: items/id/<item_id>.png overrides the shared category icon.
static func item_tex(id: String) -> Texture2D:
	if id == "":
		return get_tex("crowns")
	var o: Texture2D = Sprites.get_tex("items/id/" + id)
	if o != null:
		return o
	return get_tex(DB.icon_key(id))

## Shared icons are greyscale and tinted per item; per-item override art is drawn as-is.
static func item_mod(id: String, tier: int = -1) -> Color:
	if id == "":
		return Color(1.0, 0.84, 0.45)
	if Sprites.has("items/id/" + id):
		return Color.WHITE
	return DB.item_color(id, tier)

static func _finish(img: Image) -> void:
	# shade top-to-bottom and add a dark outline
	var src: Image = img.duplicate()
	for y in 32:
		for x in 32:
			var c := src.get_pixel(x, y)
			if c.a > 0.5:
				var s := 1.08 - 0.28 * (float(y) / 31.0)
				img.set_pixel(x, y, Color(c.r * s, c.g * s, c.b * s, 1.0))
			else:
				var edge := false
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = x + o.x
					var ny: int = y + o.y
					if nx >= 0 and ny >= 0 and nx < 32 and ny < 32 and src.get_pixel(nx, ny).a > 0.5:
						edge = true
				if edge:
					img.set_pixel(x, y, Color(0.08, 0.07, 0.07, 1.0))

static func _draw_key(p: P, key: String) -> void:
	match key:
		"sword":
			p.line(8, 24, 26, 6, 3.4, 0.92); p.line(9, 23, 26, 6, 1.0, 1.0)
			p.line(5, 18, 14, 27, 2.4, 0.6); p.line(4, 28, 8, 24, 2.4, 0.45); p.circle(3.5, 28.5, 1.6, 0.7)
		"dagger":
			p.line(12, 20, 25, 7, 3.2, 0.92); p.line(13, 19, 25, 7, 1.0, 1.0)
			p.line(8, 16, 16, 24, 2.2, 0.6); p.line(7, 25, 11, 21, 2.4, 0.45)
		"axe":
			p.line(7, 28, 22, 8, 2.4, 0.5); p.poly([[16, 3], [28, 9], [25, 20], [18, 12]], 0.9); p.line(17, 4, 27, 10, 1.0, 1.0)
		"hammer":
			p.line(8, 28, 20, 12, 2.4, 0.5); p.poly([[13, 9], [21, 2], [29, 10], [21, 17]], 0.88); p.line(14, 9, 21, 3, 1.0, 1.0)
		"spear":
			p.line(4, 29, 22, 11, 2.2, 0.55); p.poly([[19, 9], [29, 2], [23, 14]], 1.0); p.line(17, 13, 21, 17, 1.6, 0.7)
		"bow":
			p.arc(4, 16, 15, -68, 68, 2.6, 0.72); p.line(9.5, 2.2, 9.5, 29.8, 1.0, 1.0)
		"crossbow":
			p.line(6, 27, 23, 10, 3.2, 0.5); p.arc(26, 26, 16, -160, -110, 2.6, 0.85); p.line(11, 21, 24, 8, 1.0, 1.0)
		"wand":
			p.line(7, 27, 20, 13, 2.2, 0.6); p.star(23, 9, 6.5, 2.6, 5, 1.0)
		"staff":
			p.line(6, 30, 21, 10, 2.4, 0.5); p.circle(23, 8, 5.0, 0.95); p.circle(21.5, 6.5, 1.6, 1.0)
		"shield":
			p.poly([[5, 5], [27, 5], [27, 16], [16, 29], [5, 16]], 0.78); p.line(16, 8, 16, 23, 2.0, 1.0); p.line(9, 12, 23, 12, 2.0, 1.0)
		"head":
			p.circle(16, 15, 10, 0.82); p.rect(6, 15, 26, 22, 0.82); p.rect(9, 15, 23, 17, 0.3); p.line(16, 5, 16, 14, 1.4, 1.0)
		"body":
			p.poly([[8, 6], [13, 6], [16, 9], [19, 6], [24, 6], [29, 12], [24, 15], [24, 27], [8, 27], [8, 15], [3, 12]], 0.8)
			p.line(16, 11, 16, 26, 1.0, 0.6); p.line(9, 20, 23, 20, 1.0, 0.6)
		"legs":
			p.poly([[8, 4], [24, 4], [25, 29], [18, 29], [16, 14], [14, 29], [7, 29]], 0.8); p.rect(8, 4, 24, 7, 0.6)
		"hands":
			p.rect(9, 13, 21, 27, 0.8); p.rect(9, 6, 11, 13, 0.8); p.rect(13, 4, 15, 13, 0.8); p.rect(17, 5, 19, 13, 0.8)
			p.line(21, 18, 26, 12, 3.0, 0.8); p.rect(9, 24, 21, 27, 0.55)
		"feet":
			p.poly([[9, 3], [18, 3], [18, 19], [28, 21], [28, 28], [9, 28]], 0.8); p.rect(9, 3, 18, 6, 0.6); p.rect(9, 26, 28, 28, 0.45)
		"ring":
			p.ring(16, 19, 8, 3.4, 0.85); p.circle(16, 9.5, 4.0, 1.0)
		"neck":
			p.arc(16, 6, 11, 20, 160, 1.5, 0.7); p.circle(16, 22, 6, 0.9); p.circle(16, 22, 2.5, 1.0)
		"trinket":
			p.star(16, 16, 13, 5.5, 5, 0.9); p.circle(16, 16, 3, 1.0)
		"pickaxe":
			p.line(7, 29, 21, 11, 2.4, 0.5); p.arc(17, 19, 14, -150, -20, 3.2, 0.88)
		"potion":
			p.rect(13, 3, 19, 10, 0.75); p.rect(12, 3, 20, 4, 0.5); p.circle(16, 20, 9.5, 0.92); p.circle(12.5, 17, 2.0, 1.0)
		"bomb":
			p.circle(15, 19, 9.5, 0.7); p.line(20, 11, 24, 5, 1.6, 0.5); p.circle(25, 4, 2.2, 1.0); p.circle(11.5, 15.5, 2.2, 1.0)
		"food":
			p.circle(19, 13, 8.5, 0.85); p.line(5, 27, 14, 18, 3.2, 1.0); p.circle(4, 25.5, 2.2, 1.0); p.circle(6.5, 28.5, 2.2, 1.0)
		"fish":
			p.poly([[3, 16], [9, 9], [18, 8], [24, 13], [24, 19], [18, 24], [9, 23]], 0.85); p.poly([[23, 16], [30, 9], [30, 23]], 0.7)
			p.circle(8, 14, 1.5, 0.2); p.line(14, 11, 14, 21, 1.0, 1.0)
		"ore":
			p.poly([[4, 21], [9, 9], [18, 5], [27, 10], [29, 22], [19, 28], [8, 27]], 0.62)
			p.circle(12, 14, 2.6, 1.0); p.circle(20, 19, 2.2, 1.0); p.circle(15, 23, 1.6, 0.95); p.circle(22, 11, 1.6, 0.95)
		"ingot":
			p.poly([[4, 19], [9, 11], [27, 11], [29, 19]], 1.0); p.rect(4, 19, 28, 25, 0.7)
		"gem_rough":
			p.poly([[7, 22], [10, 9], [18, 4], [26, 11], [25, 24], [15, 29]], 0.85); p.line(10, 9, 18, 17, 1.0, 1.0); p.line(18, 17, 26, 11, 1.0, 1.0)
		"gem_cut":
			p.poly([[16, 3], [28, 12], [16, 29], [4, 12]], 0.88); p.poly([[10, 12], [16, 6], [22, 12], [16, 15]], 1.0); p.line(4, 12, 28, 12, 1.0, 0.6)
		"keystone":
			p.poly([[8, 3], [24, 3], [28, 16], [24, 29], [8, 29], [4, 16]], 0.66); p.circle(16, 16, 5.0, 1.0); p.circle(16, 16, 2.0, 0.6)
			p.line(10, 8, 22, 8, 1.0, 0.95); p.line(10, 24, 22, 24, 1.0, 0.95)
		"shard":
			p.poly([[14, 2], [21, 9], [19, 26], [13, 30], [10, 10]], 0.95); p.poly([[22, 16], [27, 19], [25, 28], [21, 27]], 0.75); p.line(14, 4, 15, 27, 1.0, 1.0)
		"trophy":
			p.poly([[6, 5], [26, 5], [24, 14], [16, 19], [8, 14]], 0.9); p.rect(14, 18, 18, 24, 0.7); p.rect(9, 24, 23, 28, 0.8)
			p.ring(5, 9, 3.5, 1.6, 0.8); p.ring(27, 9, 3.5, 1.6, 0.8)
		"star":
			p.star(16, 16, 14, 6, 5, 1.0); p.star(16, 16, 7, 3, 5, 0.75)
		"pouch":
			p.circle(16, 20, 9.5, 0.75); p.poly([[11, 5], [21, 5], [19, 12], [13, 12]], 0.8); p.line(11, 12, 21, 12, 1.6, 0.45)
		"orb":
			p.circle(16, 16, 11, 0.8); p.circle(12, 12, 4, 1.0); p.ring(16, 16, 11, 1.4, 0.55)
		"claw":
			p.arc(26, 26, 18, 180, 240, 3.0, 0.95); p.arc(30, 22, 18, 185, 240, 2.6, 0.85); p.arc(22, 30, 18, 180, 235, 2.6, 0.85)
		"hide":
			p.poly([[6, 5], [12, 8], [20, 8], [26, 5], [24, 14], [28, 25], [20, 23], [16, 28], [12, 23], [4, 25], [8, 14]], 0.78)
		"cloth":
			p.poly([[4, 8], [26, 4], [28, 24], [6, 28]], 0.85); p.line(6, 14, 26, 10, 1.4, 0.6); p.line(7, 21, 27, 17, 1.4, 0.6)
		"log":
			p.rect(6, 10, 26, 22, 0.65); p.circle(26, 16, 6.2, 0.9); p.ring(26, 16, 3.2, 1.0, 0.65); p.circle(6, 16, 6.2, 0.65)
		"stone":
			p.poly([[4, 22], [7, 12], [15, 7], [25, 9], [29, 19], [24, 27], [10, 28]], 0.78); p.line(10, 15, 16, 11, 1.4, 1.0)
		"clay":
			p.poly([[3, 24], [6, 15], [12, 11], [20, 10], [27, 15], [29, 24], [16, 27]], 0.8); p.circle(13, 16, 2.0, 1.0)
		"sheaf":
			for i in 5:
				p.line(10 + i * 3, 28, 8 + i * 4, 4, 1.4, 0.7 + i * 0.06)
			p.line(8, 18, 24, 18, 2.4, 0.5)
		"drop":
			p.poly([[16, 3], [24, 17], [8, 17]], 0.9); p.circle(16, 20, 8, 0.9); p.circle(13, 18, 2.2, 1.0)
		"leaf":
			p.poly([[4, 28], [6, 15], [14, 6], [28, 4], [26, 17], [17, 26]], 0.82); p.line(5, 27, 22, 10, 1.4, 1.0)
		"meat":
			p.poly([[5, 14], [11, 6], [22, 5], [28, 13], [26, 24], [14, 28], [6, 23]], 0.8); p.circle(18, 15, 4, 1.0); p.circle(18, 15, 1.6, 0.6)
		"crowns":
			p.circle(16, 16, 10, 0.95); p.ring(16, 16, 7, 1.2, 0.65); p.star(16, 16, 5, 2.2, 5, 0.7)
		_:
			p.circle(16, 16, 10, 0.8)

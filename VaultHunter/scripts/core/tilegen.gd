extends RefCounted
## Builds a TileSet from procedurally generated 32x32 terrain textures.

const T := 32
const VARIANTS := 4

const NEUTRAL := Color(0.5, 0.5, 0.5)

## defs: Array of [name, base Color, style String].
## Each terrain is looked up as assets/sprites/tiles/<tile_set>/<name>.png (a 128x32 strip of four
## 32x32 variants). When tinted is true the file is painted around mid-grey and multiplied by the
## terrain colour, so one file serves every vault theme or mine depth.
static func build(defs: Array, seed_val: int = 1, tile_set: String = "", tinted: bool = false) -> Dictionary:
	var rows := defs.size()
	var img := Image.create(T * VARIANTS, T * rows, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var index := {}
	for r in rows:
		var d: Array = defs[r]
		index[d[0]] = r
		var src: Image = null
		if tile_set != "":
			var tex: Texture2D = Sprites.get_tex("tiles/%s/%s" % [tile_set, d[0]])
			if tex != null:
				src = tex.get_image()
				if src.is_compressed():
					src.decompress()
				src.convert(Image.FORMAT_RGBA8)
		if src != null and src.get_width() >= T * VARIANTS and src.get_height() >= T:
			if tinted:
				_tint(src, d[1])
			img.blit_rect(src, Rect2i(0, 0, T * VARIANTS, T), Vector2i(0, r * T))
		else:
			for v in VARIANTS:
				_paint(img, v * T, r * T, d[1], d[2], rng, v)
	var tex := ImageTexture.create_from_image(img)
	var src := TileSetAtlasSource.new()
	src.texture = tex
	src.texture_region_size = Vector2i(T, T)
	for r in rows:
		for v in VARIANTS:
			src.create_tile(Vector2i(v, r))
	var ts := TileSet.new()
	ts.tile_size = Vector2i(T, T)
	ts.add_source(src, 0)
	return {"tileset": ts, "index": index}

static func _tint(src: Image, c: Color) -> void:
	var k := Color(c.r / NEUTRAL.r, c.g / NEUTRAL.g, c.b / NEUTRAL.b)
	for y in src.get_height():
		for x in src.get_width():
			var p := src.get_pixel(x, y)
			src.set_pixel(x, y, Color(p.r * k.r, p.g * k.g, p.b * k.b, p.a))

## A 128x32 strip of four variants, as saved by the sprite baker.
static func paint_strip(base: Color, style: String, seed_val: int) -> Image:
	var img := Image.create(T * VARIANTS, T, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for v in VARIANTS:
		_paint(img, v * T, 0, base, style, rng, v)
	return img

static func _n(rng: RandomNumberGenerator, a: float) -> float:
	return rng.randf_range(-a, a)

static func _paint(img: Image, ox: int, oy: int, base: Color, style: String, rng: RandomNumberGenerator, variant: int) -> void:
	var px := []
	px.resize(T * T)
	for y in T:
		for x in T:
			var n := _n(rng, 0.035)
			px[y * T + x] = Color(base.r + n, base.g + n, base.b + n)
	match style:
		"grass":
			for i in 22:
				var x := rng.randi_range(0, T - 1)
				var y := rng.randi_range(2, T - 1)
				var c: Color = base.lightened(0.18) if rng.randf() < 0.5 else base.darkened(0.15)
				px[y * T + x] = c
				if y > 0:
					px[(y - 1) * T + x] = c
			if variant == 3:
				for i in 3:
					var fx := rng.randi_range(2, T - 3)
					var fy := rng.randi_range(2, T - 3)
					px[fy * T + fx] = Color(1, 0.9, 0.4) if i % 2 == 0 else Color(0.95, 0.6, 0.8)
		"dirt", "sand", "snow", "ash", "pale":
			for i in 14:
				var x := rng.randi_range(0, T - 2)
				var y := rng.randi_range(0, T - 2)
				var c: Color = base.darkened(0.2) if rng.randf() < 0.6 else base.lightened(0.15)
				px[y * T + x] = c
				px[y * T + x + 1] = c
		"water":
			for i in 4:
				var y := rng.randi_range(2, T - 3)
				var x0 := rng.randi_range(0, T - 10)
				for x in range(x0, x0 + rng.randi_range(5, 9)):
					px[y * T + x] = base.lightened(0.22)
		"cobble", "vfloor", "flag":
			var s := 16 if style != "cobble" else 8
			for y in T:
				for x in T:
					var bx := x % s
					var by := (y + (s / 2 if (x / s) % 2 == 1 else 0)) % s
					if bx == 0 or by == 0:
						px[y * T + x] = base.darkened(0.28)
					elif bx == 1 or by == 1:
						px[y * T + x] = (px[y * T + x] as Color).lightened(0.07)
			if style == "vfloor" and variant == 2:
				for i in 6:
					var x := rng.randi_range(2, T - 3)
					var y := rng.randi_range(2, T - 3)
					px[y * T + x] = base.darkened(0.35)
		"wood":
			for y in T:
				for x in T:
					if y % 8 == 0:
						px[y * T + x] = base.darkened(0.35)
					elif (x + (y / 8) * 11) % 32 == 0:
						px[y * T + x] = base.darkened(0.3)
		"farm":
			for y in T:
				for x in T:
					if y % 8 < 2:
						px[y * T + x] = base.darkened(0.25)
					elif y % 8 == 4 and (x + variant) % 5 == 0:
						px[y * T + x] = Color(0.45, 0.7, 0.3)
		"walltop":
			for y in T:
				for x in T:
					var c: Color = px[y * T + x]
					if (x + y * 3 + variant * 7) % 13 == 0:
						c = c.lightened(0.12)
					px[y * T + x] = c
		"wallface":
			for y in T:
				for x in T:
					var row := y / 8
					var bx := (x + (4 if row % 2 == 1 else 0)) % 12
					var c: Color = base.darkened(0.05 + 0.25 * float(y) / T)
					if y % 8 == 0 or bx == 0:
						c = base.darkened(0.45)
					if y < 3:
						c = base.lightened(0.2)
					px[y * T + x] = c
		"rock", "cave":
			for i in 10:
				var x := rng.randi_range(1, T - 3)
				var y := rng.randi_range(1, T - 3)
				px[y * T + x] = base.lightened(0.15)
				px[(y + 1) * T + x + 1] = base.darkened(0.2)
		"bog":
			for i in 6:
				var cx := rng.randi_range(3, T - 4)
				var cy := rng.randi_range(3, T - 4)
				for y in range(cy - 2, cy + 2):
					for x in range(cx - 3, cx + 3):
						px[y * T + x] = base.darkened(0.25)
		"lava":
			for i in 5:
				var y := rng.randi_range(2, T - 3)
				var x0 := rng.randi_range(0, T - 10)
				for x in range(x0, x0 + rng.randi_range(4, 9)):
					px[y * T + x] = Color(1.0, 0.8, 0.3)
	for y in T:
		for x in T:
			var c: Color = px[y * T + x]
			c.a = 1.0
			img.set_pixel(ox + x, oy + y, c)

extends Node2D
## Base class for every playable map: terrain grid, collision, entities, effects.

const TILE := 32
const FX = preload("res://scripts/entities/fx.gd")
const TileGen = preload("res://scripts/core/tilegen.gd")
const Pickup = preload("res://scripts/entities/pickup.gd")
const Projectile = preload("res://scripts/entities/projectile.gd")
const Enemy = preload("res://scripts/entities/enemy.gd")
const Decor = preload("res://scripts/entities/decor.gd")
const Station = preload("res://scripts/entities/station.gd")
const GatherNode = preload("res://scripts/entities/gather_node.gd")

var W := 100
var H := 100
var terrain := PackedByteArray()
var block := PackedByteArray() # 0 free, 1 wall (blocks everything), 2 water (blocks walking), 3 object (blocks walking)
var region := PackedByteArray()
var region_names: Array = []
var region_centers: Array = []
var tiles: TileMapLayer
var ent: Node2D
var fxl: Node2D
var enemies: Array = []
var interactables: Array = []
var stations: Array = []
var tdefs: Array = []
var tindex: Dictionary = {}
var world_name := ""
var kind := ""
var ambient := Color(1, 1, 1)
var spawn_point := Vector2(100, 100)
var minimap: ImageTexture
var water_fish: Dictionary = {} # region index -> [fish ids]
var level_hint := 1
var rng := RandomNumberGenerator.new()
var modulate_node: CanvasModulate

func _init() -> void:
	tiles = TileMapLayer.new()
	tiles.z_index = -10
	add_child(tiles)
	ent = Node2D.new()
	ent.y_sort_enabled = true
	add_child(ent)
	fxl = Node2D.new()
	fxl.z_index = 30
	add_child(fxl)

func setup_grid(w: int, h: int, fill_t: int = 0, fill_b: int = 0) -> void:
	W = w
	H = h
	terrain.resize(W * H)
	terrain.fill(fill_t)
	block.resize(W * H)
	block.fill(fill_b)
	region.resize(W * H)
	region.fill(0)

func tid(n: String) -> int:
	return tindex.get(n, 0)

func inb(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < W and y < H

func set_cell_t(x: int, y: int, tname: String, b: int = -1) -> void:
	if not inb(x, y):
		return
	terrain[y * W + x] = tid(tname)
	if b >= 0:
		block[y * W + x] = b

func get_b(x: int, y: int) -> int:
	if not inb(x, y):
		return 1
	return block[y * W + x]

func set_b(x: int, y: int, b: int) -> void:
	if inb(x, y):
		block[y * W + x] = b

func t_at(x: int, y: int) -> int:
	if not inb(x, y):
		return -1
	return terrain[y * W + x]

func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(int(floor(p.x / TILE)), int(floor(p.y / TILE)))

func center_of(c: Vector2i) -> Vector2:
	return Vector2(c.x * TILE + TILE * 0.5, c.y * TILE + TILE * 0.5)

func blocked_px(p: Vector2, proj: bool = false) -> bool:
	var x := int(floor(p.x / TILE))
	var y := int(floor(p.y / TILE))
	if not inb(x, y):
		return true
	var b := block[y * W + x]
	if proj:
		return b == 1
	return b != 0

func circle_free(p: Vector2, r: float) -> bool:
	var k := r * 0.8
	for o in [Vector2(-k, -k), Vector2(k, -k), Vector2(-k, k), Vector2(k, k), Vector2(0, r), Vector2(0, -r), Vector2(r, 0), Vector2(-r, 0)]:
		if blocked_px(p + o):
			return false
	return true

func move_circle(pos: Vector2, d: Vector2, r: float) -> Vector2:
	var p := pos
	var steps := int(ceil(d.length() / 10.0))
	steps = max(1, steps)
	var sd := d / steps
	for i in steps:
		var nx := p + Vector2(sd.x, 0)
		if circle_free(nx, r):
			p = nx
		var ny := p + Vector2(0, sd.y)
		if circle_free(ny, r):
			p = ny
	return p

func line_clear(a: Vector2, b: Vector2) -> bool:
	var d := a.distance_to(b)
	var n := int(d / 12.0) + 1
	for i in n:
		if blocked_px(a.lerp(b, float(i) / n), true):
			return false
	return true

func find_free_near(p: Vector2, r: float = 12.0) -> Vector2:
	if circle_free(p, r):
		return p
	for rad in range(1, 12):
		for i in 16:
			var a := TAU * i / 16.0
			var q := p + Vector2(cos(a), sin(a)) * rad * TILE * 0.6
			if circle_free(q, r):
				return q
	return p

func build_tiles(seed_val: int = 1, tile_set: String = "", tinted: bool = false) -> void:
	var b := TileGen.build(tdefs, seed_val, tile_set, tinted)
	tiles.tile_set = b["tileset"]
	tindex = b["index"]

func paint_tiles() -> void:
	var h := 0
	for y in H:
		for x in W:
			h = (x * 73856093) ^ (y * 19349663)
			tiles.set_cell(Vector2i(x, y), 0, Vector2i(abs(h) % 4, terrain[y * W + x]))

func make_minimap() -> void:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var cols: Array = []
	for d in tdefs:
		cols.append(d[1])
	for y in H:
		for x in W:
			var c: Color = cols[terrain[y * W + x]]
			if block[y * W + x] == 3:
				c = c.darkened(0.35)
			elif block[y * W + x] == 1:
				c = c.darkened(0.45)
			img.set_pixel(x, y, c)
	minimap = ImageTexture.create_from_image(img)

func location_at(p: Vector2) -> String:
	var c := cell_of(p)
	if inb(c.x, c.y) and region_names.size() > 0:
		var r := region[c.y * W + c.x]
		if r < region_names.size():
			return region_names[r]
	return world_name

func fish_at(p: Vector2) -> Array:
	var c := cell_of(p)
	if not inb(c.x, c.y):
		return []
	return water_fish.get(int(region[c.y * W + c.x]), [])

func is_water_px(p: Vector2) -> bool:
	var c := cell_of(p)
	return get_b(c.x, c.y) == 2

# ------------------------------------------------------------- spawning
func add_entity(n: Node2D) -> Node2D:
	ent.add_child(n)
	return n

func spawn_enemy(cfg: Dictionary, p: Vector2) -> Node2D:
	var e: Node2D = Enemy.new()
	e.world = self
	e.configure(cfg)
	e.position = find_free_near(p, e.radius)
	ent.add_child(e)
	enemies.append(e)
	return e

func spawn_pickup(id: String, n: int, p: Vector2, crowns: int = 0) -> void:
	var pk: Node2D = Pickup.new()
	pk.world = self
	pk.item_id = id
	pk.amount = n
	pk.crowns = crowns
	pk.position = p
	pk.vel = Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(40, 120)
	ent.add_child(pk)

func spawn_projectile(cfg: Dictionary) -> Node2D:
	var pr: Node2D = Projectile.new()
	pr.world = self
	pr.configure(cfg)
	fxl.add_child(pr)
	return pr

func add_station(type: String, p: Vector2, label: String = "", data: Dictionary = {}) -> Node2D:
	var s: Node2D = Station.new()
	s.world = self
	s.type = type
	s.label = label
	s.data = data
	s.position = p
	ent.add_child(s)
	interactables.append(s)
	stations.append(s)
	return s

func add_decor(type: String, p: Vector2, solid: bool = false, data: Dictionary = {}) -> Node2D:
	var d: Node2D = Decor.new()
	d.type = type
	d.data = data
	d.seed_val = rng.randi()
	d.position = p
	ent.add_child(d)
	if solid:
		var c := cell_of(p)
		if get_b(c.x, c.y) == 0:
			set_b(c.x, c.y, 3)
	return d

func add_gather(kind_name: String, item_id: String, p: Vector2, data: Dictionary = {}) -> Node2D:
	var g: Node2D = GatherNode.new()
	g.world = self
	g.kind = kind_name
	g.item_id = item_id
	g.data = data
	g.position = p
	ent.add_child(g)
	interactables.append(g)
	var c := cell_of(p)
	var solid: bool = GatherNode.KINDS.get(kind_name, {}).get("solid", true)
	if solid and get_b(c.x, c.y) == 0:
		set_b(c.x, c.y, 3)
	return g

func remove_interactable(n: Node) -> void:
	interactables.erase(n)
	stations.erase(n)

# ------------------------------------------------------------- fx
func fx_text(p: Vector2, s: String, c: Color, sz: int = 16) -> void:
	var f: Node2D = FX.new()
	f.setup_text(p, s, c, sz)
	fxl.add_child(f)

func fx_burst(p: Vector2, c: Color, n: int = 10, spd: float = 140.0, l: float = 0.45) -> void:
	var f: Node2D = FX.new()
	f.setup_burst(p, c, n, spd, l)
	fxl.add_child(f)

func fx_ring(p: Vector2, r: float, c: Color, l: float = 0.35) -> void:
	var f: Node2D = FX.new()
	f.setup_ring(p, r, c, l)
	fxl.add_child(f)

func fx_slash(p: Vector2, ang: float, a: float, r: float, c: Color) -> void:
	var f: Node2D = FX.new()
	f.setup_slash(p, ang, a, r, c)
	fxl.add_child(f)

func fx_anim(p: Vector2, key: String, c: Color, sc: float = 1.0) -> void:
	var f: Node2D = FX.new()
	f.setup_anim(p, key, c, sc)
	fxl.add_child(f)

func fx_beam(points: PackedVector2Array, c: Color) -> void:
	var f: Node2D = FX.new()
	f.setup_beam(points, c)
	fxl.add_child(f)

# ------------------------------------------------------------- hooks for subclasses
func on_enter(_player: Node2D) -> void:
	pass

func on_exit() -> void:
	pass

func world_process(_delta: float) -> void:
	pass

func on_enemy_killed(_e: Node2D) -> void:
	pass

func enemies_near(p: Vector2, r: float) -> Array:
	var out: Array = []
	for e in enemies:
		if is_instance_valid(e) and not e.dead and e.position.distance_to(p) <= r + e.radius:
			out.append(e)
	return out

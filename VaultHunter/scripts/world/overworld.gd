extends "res://scripts/world/world.gd"
## The Ashgrove Vale: Kindlemark in the centre, wild regions all around.

const Spawns = preload("res://scripts/core/spawns.gd")
const Painters = preload("res://scripts/gfx/painters.gd")

const REGIONS = {
	"Kindlemark": {"c": Vector2(100, 99), "ground": "grass", "decor": [], "dens": 0.0, "wild": []},
	"Highfold Pass": {"c": Vector2(100, 16), "ground": "snow", "decor": ["pine", "rock", "pine"], "dens": 0.06, "wild": ["stag", "wolf"]},
	"Stonebrow Hold": {"c": Vector2(60, 28), "ground": "rock", "decor": ["rock", "ruin", "pine"], "dens": 0.045, "wild": ["wolf", "footpad"]},
	"Hethelwatch Ruin": {"c": Vector2(142, 30), "ground": "grass2", "decor": ["ruin", "bush", "deadtree", "grave"], "dens": 0.05, "wild": ["footpad", "wolf"]},
	"The Listening Grove": {"c": Vector2(176, 52), "ground": "forest", "decor": ["tree", "mushroom", "crystal", "tree"], "dens": 0.11, "wild": ["stag", "hare"]},
	"Whisperwood Edge": {"c": Vector2(148, 70), "ground": "forest", "decor": ["tree", "pine", "bush", "tree"], "dens": 0.11, "wild": ["wolf", "boar"]},
	"Stagrun Thicket": {"c": Vector2(178, 102), "ground": "forest", "decor": ["tree", "bush", "tree"], "dens": 0.1, "wild": ["stag", "boar", "hare"]},
	"Milestone Waystation": {"c": Vector2(146, 104), "ground": "grass", "decor": ["bush", "flower", "tree"], "dens": 0.03, "wild": ["hare", "footpad"]},
	"Lantern Bog": {"c": Vector2(174, 152), "ground": "bog", "decor": ["deadtree", "reeds", "mushroom", "lilypad"], "dens": 0.07, "wild": ["wisp", "wisp", "boar"]},
	"Thornmere": {"c": Vector2(140, 168), "ground": "grass", "decor": ["bush", "reeds", "tree"], "dens": 0.05, "wild": ["boar", "hare"]},
	"Reedwater Banks": {"c": Vector2(98, 180), "ground": "grass", "decor": ["reeds", "bush", "flower"], "dens": 0.05, "wild": ["hare"]},
	"Hollin's Ford": {"c": Vector2(100, 144), "ground": "grass", "decor": ["tree", "reeds", "flower"], "dens": 0.04, "wild": ["stag", "hare"]},
	"Oldmill Farmsteads": {"c": Vector2(60, 148), "ground": "grass", "decor": ["flower", "bush", "tree"], "dens": 0.03, "wild": ["hare", "boar"]},
	"Smokewhistle Kilns": {"c": Vector2(26, 168), "ground": "ash", "decor": ["kiln", "deadtree", "rock"], "dens": 0.04, "wild": ["footpad", "wolf"]},
	"The Pale Footings": {"c": Vector2(22, 104), "ground": "pale", "decor": ["rock", "ruin", "statue"], "dens": 0.04, "wild": ["wolf"]},
	"Greystone Quarry": {"c": Vector2(56, 104), "ground": "rock", "decor": ["rock", "rock", "cart"], "dens": 0.04, "wild": ["footpad"]},
	"Coppervein Mine": {"c": Vector2(28, 46), "ground": "rock", "decor": ["rock", "cart", "pine"], "dens": 0.04, "wild": ["wolf", "footpad"]},
	"The Rattlewarren": {"c": Vector2(58, 66), "ground": "dirt", "decor": ["rock", "bones", "bush"], "dens": 0.05, "wild": ["wolf", "boar"]},
}
const GATHER_KIND = {
	"timber": "tree", "resin": "pine", "fieldstone": "boulder", "clay": "clay", "coal": "coal",
	"copper_ore": "copper", "iron_ore": "iron", "plant_fiber": "fiber", "wild_herbs": "herbs",
}
const TOWN = Rect2i(78, 80, 45, 39)
const TDEFS = [
	["grass", Color(0.36, 0.55, 0.28), "grass"], ["grass2", Color(0.42, 0.55, 0.3), "grass"], ["forest", Color(0.24, 0.4, 0.22), "grass"],
	["dirt", Color(0.5, 0.4, 0.28), "dirt"], ["path", Color(0.62, 0.52, 0.36), "dirt"], ["sand", Color(0.82, 0.75, 0.55), "sand"],
	["water", Color(0.2, 0.42, 0.62), "water"], ["deep", Color(0.13, 0.3, 0.5), "water"], ["cobble", Color(0.55, 0.54, 0.52), "cobble"],
	["walltop", Color(0.48, 0.47, 0.46), "walltop"], ["wallface", Color(0.5, 0.48, 0.46), "wallface"], ["snow", Color(0.88, 0.9, 0.94), "snow"],
	["rock", Color(0.5, 0.49, 0.47), "rock"], ["bog", Color(0.3, 0.35, 0.22), "bog"], ["farm", Color(0.45, 0.34, 0.22), "farm"],
	["ash", Color(0.36, 0.33, 0.3), "ash"], ["pale", Color(0.78, 0.76, 0.68), "pale"], ["bogwater", Color(0.22, 0.3, 0.24), "water"],
	["cliff", Color(0.3, 0.3, 0.32), "walltop"], ["wood", Color(0.5, 0.36, 0.22), "wood"],
]

var noise := FastNoiseLite.new()
var wild_timer := 0.0
var light_timer := 0.0
var region_wild: Dictionary = {}
var town_lights: Array = []
var arches: Array = []
var house_spot := Vector2.ZERO
var forge_station = null
var garden_station = null
var gate_spot := Vector2.ZERO
var banner_last := ""

func generate(seed_val: int = 1337) -> void:
	kind = "overworld"
	world_name = "Ashgrove Vale"
	rng.seed = seed_val
	noise.seed = seed_val
	noise.frequency = 0.035
	tdefs = TDEFS.duplicate()
	build_tiles(seed_val, "overworld", false)
	setup_grid(200, 200, tid("grass"), 0)
	region_names = REGIONS.keys()
	for n in region_names:
		region_centers.append(REGIONS[n]["c"])
	_assign_regions()
	_paint_ground()
	_water()
	_roads()
	_town()
	_border()
	_wall_faces()
	_scatter()
	_gatherables()
	_landmarks()
	_fish_tables()
	paint_tiles()
	make_minimap()
	for n in region_names:
		if n != "Kindlemark":
			for i in 5:
				_spawn_wild(n)

func _assign_regions() -> void:
	for y in H:
		for x in W:
			var p := Vector2(x, y) + Vector2(noise.get_noise_2d(x, y), noise.get_noise_2d(x + 500, y + 500)) * 22.0
			var best := 0
			var bd := 1e9
			for i in region_centers.size():
				if i == 0:
					continue
				var d: float = p.distance_squared_to(region_centers[i])
				if d < bd:
					bd = d
					best = i
			region[y * W + x] = best
	for y in range(TOWN.position.y, TOWN.end.y):
		for x in range(TOWN.position.x, TOWN.end.x):
			region[y * W + x] = 0

func rname_at(x: int, y: int) -> String:
	return region_names[region[y * W + x]]

func _paint_ground() -> void:
	for y in H:
		for x in W:
			var rn := rname_at(x, y)
			var g: String = REGIONS[rn]["ground"]
			var n := noise.get_noise_2d(x * 3.0, y * 3.0)
			if g == "forest" and n > 0.35:
				g = "grass"
			elif g == "rock" and n > 0.3:
				g = "dirt"
			elif g == "snow" and n < -0.35:
				g = "rock"
			elif g == "grass" and n > 0.45:
				g = "grass2"
			elif g == "bog" and n > 0.3:
				g = "forest"
			if rn == "Oldmill Farmsteads" and (x / 7 + y / 5) % 3 == 0 and n < 0.2:
				g = "farm"
			terrain[y * W + x] = tid(g)

func _water() -> void:
	# Thornmere: the mere
	var c: Vector2 = REGIONS["Thornmere"]["c"] + Vector2(4, 0)
	_lake(c, 13.0, 8.0)
	_lake(REGIONS["Oldmill Farmsteads"]["c"] + Vector2(-6, 6), 5.0, 3.5)
	# river from the town's south wall down through Hollin's Ford and Reedwater Banks
	var x := 104.0
	for y in range(TOWN.end.y + 3, H - 2):
		x += sin(y * 0.11) * 0.9 + noise.get_noise_1d(y * 2.0) * 0.8
		var w := 2.5 + (1.5 if y > 165 else 0.0) + noise.get_noise_1d(y * 5.0 + 99) * 0.8
		for dx in range(int(x - w - 2), int(x + w + 3)):
			if not inb(dx, y):
				continue
			var d: float = abs(dx - x)
			if d <= w:
				_set_water(dx, y, d < w - 1.5)
			elif d <= w + 1.5 and get_b(dx, y) == 0:
				terrain[y * W + dx] = tid("sand")
	# Lantern Bog pools
	for y in H:
		for x2 in W:
			if rname_at(x2, y) == "Lantern Bog" and noise.get_noise_2d(x2 * 4.0 + 33, y * 4.0) > 0.33:
				terrain[y * W + x2] = tid("bogwater")
				block[y * W + x2] = 2
	# Reedwater: a few side channels
	_lake(REGIONS["Reedwater Banks"]["c"] + Vector2(-14, 4), 7.0, 3.0)

func _lake(c: Vector2, rx: float, ry: float) -> void:
	for y in range(int(c.y - ry - 3), int(c.y + ry + 4)):
		for x in range(int(c.x - rx - 3), int(c.x + rx + 4)):
			if not inb(x, y):
				continue
			var nx := (x - c.x) / rx
			var ny := (y - c.y) / ry
			var d := sqrt(nx * nx + ny * ny) + noise.get_noise_2d(x * 6.0, y * 6.0) * 0.25
			if d < 1.0:
				_set_water(x, y, d < 0.6)
			elif d < 1.25 and get_b(x, y) == 0:
				terrain[y * W + x] = tid("sand")

func _set_water(x: int, y: int, deep: bool) -> void:
	terrain[y * W + x] = tid("deep" if deep else "water")
	block[y * W + x] = 2

func _road_line(a: Vector2, b: Vector2) -> void:
	var d := a.distance_to(b)
	var steps := int(d)
	for i in steps + 1:
		var p := a.lerp(b, float(i) / max(1, steps))
		p += Vector2(noise.get_noise_1d(i * 3.0 + a.x), noise.get_noise_1d(i * 3.0 + a.y + 77)) * 2.0
		for oy in range(-1, 1):
			for ox in range(-1, 1):
				var x := int(p.x) + ox
				var y := int(p.y) + oy
				if inb(x, y):
					if block[y * W + x] == 2:
						terrain[y * W + x] = tid("sand") # the ford
						block[y * W + x] = 0
					else:
						terrain[y * W + x] = tid("path")

func _roads() -> void:
	var gates := {"n": Vector2(100, TOWN.position.y - 1), "s": Vector2(100, TOWN.end.y), "w": Vector2(TOWN.position.x - 1, 99), "e": Vector2(TOWN.end.x, 99)}
	for n in region_names:
		if n == "Kindlemark":
			continue
		var c: Vector2 = REGIONS[n]["c"]
		var d: Vector2 = c - Vector2(100, 99)
		var g: Vector2
		if abs(d.x) > abs(d.y):
			g = gates["e"] if d.x > 0 else gates["w"]
		else:
			g = gates["s"] if d.y > 0 else gates["n"]
		_road_line(g, c)

func _building(bx: int, by: int, bname: String) -> Vector2:
	## bx,by = bottom-centre tile. Size comes from Painters.BUILDINGS. Returns the door position (px).
	var d: Dictionary = Painters.BUILDINGS[bname]
	var w: int = d["w"]
	var h: int = d["h"]
	for y in range(by - h, by):
		for x in range(bx - w / 2, bx - w / 2 + w):
			set_b(x, y, 1)
			terrain[y * W + x] = tid("cobble")
	var px := Vector2(bx * TILE + (TILE / 2 if w % 2 == 1 else 0), by * TILE)
	add_decor("building", px, false, {"name": bname})
	return px + Vector2(0, 22)

func _town() -> void:
	var r := TOWN
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			block[y * W + x] = 0
			terrain[y * W + x] = tid("grass")
			var edge := x == r.position.x or y == r.position.y or x == r.end.x - 1 or y == r.end.y - 1
			if edge:
				var gate: bool = (abs(x - 100) <= 2 and (y == r.position.y or y == r.end.y - 1)) or (abs(y - 99) <= 2 and (x == r.position.x or x == r.end.x - 1))
				if gate:
					terrain[y * W + x] = tid("path")
				else:
					terrain[y * W + x] = tid("walltop")
					block[y * W + x] = 1
	# main streets
	for x in range(r.position.x + 1, r.end.x - 1):
		for dy in range(-1, 2):
			terrain[(99 + dy) * W + x] = tid("cobble")
	for y in range(r.position.y + 1, r.end.y - 1):
		for dx in range(-1, 2):
			terrain[y * W + 100 + dx] = tid("cobble")
	# Gate Circle plaza
	for y in range(91, 108):
		for x in range(92, 109):
			if Vector2(x, y).distance_to(Vector2(100, 99)) <= 7.5:
				terrain[y * W + x] = tid("cobble")
	gate_spot = center_of(Vector2i(100, 99))
	add_station("gate", gate_spot)
	for i in 10:
		var a := -PI / 2 + TAU * i / 10.0
		var p := gate_spot + Vector2(cos(a), sin(a)) * 5.6 * TILE
		var arch := add_decor("gate_arch", p, true, {"glow": DB.TIER_COLORS[i + 1], "lit": false, "band": i + 1})
		arches.append(arch)
	add_station("sorrel", gate_spot + Vector2(70, 60))
	# Lodge (north)
	var door := _building(100, 90, "lodge")
	add_station("lodge", door + Vector2(-40, 8))
	add_station("board", door + Vector2(48, 4))
	# Forge Row (west)
	door = _building(87, 92, "smithy")
	add_station("anvil", door + Vector2(-26, 10))
	add_station("furnace", door + Vector2(60, 4))
	add_decor("barrel", door + Vector2(-60, -6), true)
	# Tempering Hall (east)
	door = _building(114, 92, "tempering_hall")
	add_station("temper", door + Vector2(-26, 10))
	# Lapidary
	door = _building(117, 105, "lapidary")
	add_station("lapidary", door + Vector2(0, 10))
	# Market Square
	for i in 3:
		add_decor("stall", center_of(Vector2i(106 + i * 4, 112)), true, {"variant": i})
	add_station("market", center_of(Vector2i(110, 114)))
	# Last Lantern Inn
	door = _building(86, 112, "inn")
	add_station("kitchen", door + Vector2(-34, 10))
	add_station("bed", door + Vector2(40, 12))
	add_decor("lamp", door + Vector2(-70, 0), true)
	# Hearthstone Lane house
	door = _building(83, 102, "house")
	house_spot = door
	add_station("house", door + Vector2(0, 6))
	# lamps, trees, well
	for p in [Vector2i(92, 92), Vector2i(108, 92), Vector2i(92, 107), Vector2i(108, 107), Vector2i(102, 84), Vector2i(102, 116), Vector2i(82, 101), Vector2i(118, 101), Vector2i(89, 97), Vector2i(111, 101)]:
		var l := add_decor("lamp", center_of(p) + Vector2(18, 0), true)
		town_lights.append(l)
	add_decor("well", center_of(Vector2i(92, 98)), true)
	for i in 26:
		var x := rng.randi_range(r.position.x + 2, r.end.x - 3)
		var y := rng.randi_range(r.position.y + 2, r.end.y - 3)
		if terrain[y * W + x] == tid("grass") and block[y * W + x] == 0 and Vector2(x, y).distance_to(Vector2(100, 99)) > 9:
			add_decor(["tree", "bush", "flower", "flower"][rng.randi() % 4], center_of(Vector2i(x, y)), false)
	refresh_home()

func refresh_home() -> void:
	if Game.forge_tier > 0 and forge_station == null:
		forge_station = add_station("home_forge", house_spot + Vector2(-80, 0))
	if forge_station:
		forge_station.label = "Home Forge (tier %d)" % Game.forge_tier
	if Game.garden and garden_station == null:
		garden_station = add_station("garden", house_spot + Vector2(90, 10))
	for a in arches:
		var b: int = a.data["band"]
		var any := false
		for v in DB.vaults:
			if v["band"] == b and Game.cleared.get(v["id"], 0) > 0:
				any = true
		a.data["lit"] = any
		a.queue_redraw()

func _border() -> void:
	for y in H:
		for x in W:
			var e: int = min(min(x, y), min(W - 1 - x, H - 1 - y))
			var nb := noise.get_noise_2d(x * 5.0, y * 5.0) * 2.0
			if e < 3 + nb:
				terrain[y * W + x] = tid("cliff")
				block[y * W + x] = 1

func _wall_faces() -> void:
	for y in range(0, H - 1):
		for x in W:
			var t := terrain[y * W + x]
			if (t == tid("walltop") or t == tid("cliff")) and block[(y + 1) * W + x] != 1:
				terrain[y * W + x] = tid("wallface")

func _free_ground(x: int, y: int) -> bool:
	if not inb(x, y) or block[y * W + x] != 0:
		return false
	var t := terrain[y * W + x]
	return t != tid("path") and t != tid("cobble") and t != tid("sand")

func _scatter() -> void:
	for y in range(3, H - 3):
		for x in range(3, W - 3):
			var rn := rname_at(x, y)
			if rn == "Kindlemark":
				continue
			var R: Dictionary = REGIONS[rn]
			var dens: float = R["dens"]
			if not _free_ground(x, y):
				continue
			if rng.randf() < dens:
				var types: Array = R["decor"]
				var t: String = types[rng.randi() % types.size()]
				var solid := t in ["tree", "pine", "rock", "ruin", "deadtree", "kiln", "statue", "cart", "grave"]
				var data := {}
				if t == "crystal":
					data["color"] = Color(0.6, 0.9, 1.0)
				if t == "lilypad":
					continue
				var p := center_of(Vector2i(x, y)) + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6))
				add_decor(t, p, solid, data)
			elif rng.randf() < 0.01:
				add_decor("flower", center_of(Vector2i(x, y)), false)
	# lilypads on water
	for i in 120:
		var x := rng.randi_range(3, W - 4)
		var y := rng.randi_range(3, H - 4)
		if block[y * W + x] == 2:
			add_decor("lilypad", center_of(Vector2i(x, y)) + Vector2(rng.randf_range(-8, 8), rng.randf_range(-8, 8)), false)

func _region_cells(rn: String) -> Array:
	var out: Array = []
	var ri := region_names.find(rn)
	for i in 4000:
		var x := rng.randi_range(3, W - 4)
		var y := rng.randi_range(3, H - 4)
		if region[y * W + x] == ri and _free_ground(x, y):
			out.append(Vector2i(x, y))
		if out.size() >= 400:
			break
	return out

func _gatherables() -> void:
	for rn in region_names:
		var mats: Array = DB.gather_table.get(rn, [])
		if mats.is_empty():
			continue
		var cells := _region_cells(rn)
		if rn == "Kindlemark":
			# town gardens: herbs and fibre by the walls
			for i in 6:
				for m in mats:
					var x := rng.randi_range(TOWN.position.x + 2, TOWN.end.x - 3)
					var y := rng.randi_range(TOWN.end.y - 5, TOWN.end.y - 3)
					if block[y * W + x] == 0:
						add_gather(GATHER_KIND.get(m, "herbs"), m, center_of(Vector2i(x, y)))
			continue
		var per := 14 if mats.size() <= 3 else 10
		for m in mats:
			if not GATHER_KIND.has(m):
				continue
			for i in per:
				if cells.is_empty():
					break
				var c: Vector2i = cells.pop_back()
				if block[c.y * W + c.x] != 0:
					continue
				add_gather(GATHER_KIND[m], m, center_of(c) + Vector2(rng.randf_range(-5, 5), rng.randf_range(-5, 5)))

func _landmarks() -> void:
	for rn in ["Milestone Waystation", "Whisperwood Edge", "Highfold Pass", "Thornmere", "Lantern Bog", "Coppervein Mine", "Stagrun Thicket", "Smokewhistle Kilns"]:
		var c: Vector2 = REGIONS[rn]["c"]
		var p := find_free_near(center_of(Vector2i(int(c.x), int(c.y))) + Vector2(64, 40), 16)
		add_station("campfire", p)
	var mc: Vector2 = REGIONS["Coppervein Mine"]["c"]
	var mp := center_of(Vector2i(int(mc.x), int(mc.y)))
	for y in range(int(mc.y) - 2, int(mc.y) + 3):
		for x in range(int(mc.x) - 2, int(mc.x) + 3):
			if inb(x, y):
				block[y * W + x] = 0
				terrain[y * W + x] = tid("dirt")
	add_station("deeps", mp)
	add_decor("cart", mp + Vector2(56, 10), true)
	add_decor("torch", mp + Vector2(-34, -10), true)
	add_decor("torch", mp + Vector2(34, -10), true)
	var wc: Vector2 = REGIONS["Milestone Waystation"]["c"]
	add_decor("sign", center_of(Vector2i(int(wc.x), int(wc.y))) + Vector2(-40, 0), true)
	add_decor("tent", center_of(Vector2i(int(wc.x), int(wc.y))) + Vector2(-80, -40), true)

func _fish_tables() -> void:
	for i in region_names.size():
		var f: Array = DB.fish_table.get(region_names[i], [])
		if f.size() > 0:
			water_fish[i] = f

# ------------------------------------------------------------------ runtime
func _region_level(rn: String) -> int:
	var c: Vector2 = REGIONS[rn]["c"]
	return clampi(1 + int(max(0.0, c.distance_to(Vector2(100, 99)) - 30.0) / 11.0), 1, 8)

func _spawn_wild(rn: String, near_player: bool = false) -> void:
	var R: Dictionary = REGIONS[rn]
	var kinds: Array = R["wild"]
	if kinds.is_empty():
		return
	var k: String = kinds[rng.randi() % kinds.size()]
	var lv := _region_level(rn) + rng.randi_range(-1, 1)
	lv = clampi(lv, 1, 10)
	var cells := []
	var ri := region_names.find(rn)
	for i in 200:
		var x := rng.randi_range(3, W - 4)
		var y := rng.randi_range(3, H - 4)
		if region[y * W + x] == ri and block[y * W + x] == 0:
			var p := center_of(Vector2i(x, y))
			if _near_any_hunter(p, 600.0):
				continue
			cells.append(p)
			break
	if cells.is_empty():
		return
	var n := 1
	if k == "wolf":
		n = rng.randi_range(2, 3 + (2 if is_night() else 0))
	elif k == "hare" or k == "footpad":
		n = rng.randi_range(1, 2)
	for i in n:
		var cfg := Spawns.wildlife(k, lv)
		cfg["region"] = rn
		spawn_enemy(cfg, cells[0] + Vector2(rng.randf_range(-40, 40), rng.randf_range(-40, 40)))

func _near_any_hunter(p: Vector2, r: float) -> bool:
	if Game.player and p.distance_to(Game.player.position) < r:
		return true
	for av in Net.targets_in(self):
		if p.distance_to(av.position) < r:
			return true
	return false

func is_night() -> bool:
	return Game.time_of_day < 0.22 or Game.time_of_day > 0.8

func night_factor() -> float:
	var t := Game.time_of_day
	if t > 0.28 and t < 0.72:
		return 0.0
	if t <= 0.28:
		return clampf((0.28 - t) / 0.1, 0.0, 1.0)
	return clampf((t - 0.72) / 0.1, 0.0, 1.0)

func ambient_color() -> Color:
	var nf := night_factor()
	var day := Color(1, 1, 1)
	var night := Color(0.32, 0.34, 0.55)
	var dusk := Color(1.0, 0.8, 0.7)
	var c := day.lerp(night, nf)
	if nf > 0.0 and nf < 1.0:
		c = c.lerp(dusk, (1.0 - abs(nf - 0.5) * 2.0) * 0.4)
	return c

func world_process(delta: float) -> void:
	Game.time_of_day += delta / 480.0
	if Game.time_of_day >= 1.0:
		Game.time_of_day -= 1.0
		Game.day += 1
		Game.msg("Day %d dawns over the Ashgrove Vale." % Game.day, Color(1, 0.9, 0.6))
	if modulate_node:
		modulate_node.color = ambient_color()
	light_timer -= delta
	if light_timer <= 0:
		light_timer = 0.5
		var nf := night_factor()
		for l in get_tree().get_nodes_in_group("dyn_light"):
			if is_ancestor_of(l):
				l.energy = 1.0 * nf
		if Game.player:
			Game.player.light.enabled = nf > 0.2
			Game.player.light.energy = 0.7 * nf
	wild_timer -= delta
	if wild_timer <= 0 and Net.is_auth():
		wild_timer = 6.0
		var counts := {}
		for e in enemies:
			if is_instance_valid(e):
				var rn: String = e.cfg.get("region", "")
				counts[rn] = counts.get(rn, 0) + 1
		for rn in region_names:
			if rn != "Kindlemark" and counts.get(rn, 0) < (7 if is_night() else 5):
				_spawn_wild(rn)
	if Game.player:
		var loc := location_at(Game.player.position)
		if loc != banner_last:
			banner_last = loc
			if Game.main:
				Game.main.show_banner(loc, "Lv %d" % _region_level(loc) if loc != "Kindlemark" else "Town of the Gate Circle")

func on_enter(_player: Node2D) -> void:
	banner_last = ""
	light_timer = 0.0
	refresh_home()
	world_process(0.0)

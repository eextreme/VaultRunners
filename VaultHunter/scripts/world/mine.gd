extends "res://scripts/world/world.gd"
## The Coppervein Deeps: cellular-automata caves, one per depth.

const Spawns = preload("res://scripts/core/spawns.gd")

var depth := 1

func generate(d: int) -> void:
	depth = d
	kind = "mine"
	world_name = "Coppervein Deeps · Depth %d" % d
	rng.seed = randi()
	var hue := 0.08 + d * 0.06
	var floor_c := Color.from_hsv(fmod(hue, 1.0), 0.22, 0.4 - d * 0.012)
	var wall_c := Color.from_hsv(fmod(hue + 0.5, 1.0), 0.18, 0.13 - d * 0.005)
	tdefs = [["cave", floor_c, "cave"], ["walltop", wall_c, "walltop"], ["wallface", wall_c.lightened(0.22), "wallface"], ["water", Color(0.15, 0.25, 0.35), "water"]]
	build_tiles(rng.randi(), "mine", true)
	setup_grid(72, 72, tid("walltop"), 1)
	var cells := PackedByteArray()
	cells.resize(W * H)
	for y in H:
		for x in W:
			var edge := x < 2 or y < 2 or x >= W - 2 or y >= H - 2
			cells[y * W + x] = 1 if edge or rng.randf() < 0.45 else 0
	for it in 5:
		var nc := cells.duplicate()
		for y in range(1, H - 1):
			for x in range(1, W - 1):
				var n := 0
				for oy in range(-1, 2):
					for ox in range(-1, 2):
						n += cells[(y + oy) * W + x + ox]
				nc[y * W + x] = 1 if n >= 5 else 0
		cells = nc
	# keep largest region
	var best: Array = []
	var seen := PackedByteArray()
	seen.resize(W * H)
	for y in H:
		for x in W:
			if cells[y * W + x] == 0 and seen[y * W + x] == 0:
				var reg := _flood(cells, seen, x, y)
				if reg.size() > best.size():
					best = reg
	for c in best:
		block[c.y * W + c.x] = 0
		terrain[c.y * W + c.x] = tid("cave")
	for y in range(0, H - 1):
		for x in W:
			if block[y * W + x] == 1 and block[(y + 1) * W + x] == 0:
				terrain[y * W + x] = tid("wallface")
	# start / exits
	var start: Vector2i = best[rng.randi() % best.size()]
	spawn_point = center_of(start)
	add_station("mine_up", spawn_point + Vector2(0, -20))
	var dist := _bfs(start)
	var far := start
	var fd := 0
	for c in best:
		var dv: int = dist.get(c, 0)
		if dv > fd:
			fd = dv
			far = c
	if depth < 9:
		add_station("mine_down", center_of(far))
	# ores along walls
	var ores: Array = DB.ORE_BY_DEPTH.get(depth, ["Iron Ore", "Silverine Ore"])
	var wallside: Array = []
	for c in best:
		var adj := 0
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if get_b(c.x + o.x, c.y + o.y) == 1:
				adj += 1
		if adj >= 1 and Vector2(c).distance_to(Vector2(start)) > 4:
			wallside.append(c)
	wallside.shuffle()
	var placed := 0
	for c in wallside:
		if placed >= 42:
			break
		if block[c.y * W + c.x] != 0:
			continue
		if c.distance_to(far) < 2:
			continue
		var oname: String = ores[0] if rng.randf() < 0.55 else ores[1]
		var id := DB.id_of(oname)
		if rng.randf() < 0.18:
			id = "coal"
		var rc: Color = wall_c.lightened(0.25)
		add_gather("ore" if id != "coal" else "coal", id, center_of(c), {"rock": rc})
		placed += 1
	# decor: crystals and stalagmites
	for i in 14:
		var c: Vector2i = best[rng.randi() % best.size()]
		if block[c.y * W + c.x] == 0 and c.distance_to(start) > 3:
			add_decor("crystal", center_of(c), true, {"color": DB.TIER_COLORS[clampi(depth + 1, 1, 10)]})
	for i in 30:
		var c: Vector2i = best[rng.randi() % best.size()]
		if block[c.y * W + c.x] == 0 and c.distance_to(start) > 3 and c.distance_to(far) > 2:
			add_decor("stalagmite", center_of(c), true, {"color": wall_c.lightened(0.2)})
	paint_tiles()
	make_minimap()
	level_hint = 4 + (depth - 1) * 10
	for i in 10 + depth * 2:
		var c: Vector2i = best[rng.randi() % best.size()]
		if Vector2(c).distance_to(Vector2(start)) > 12:
			spawn_enemy(Spawns.cave(depth), center_of(c))

func _flood(cells: PackedByteArray, seen: PackedByteArray, sx: int, sy: int) -> Array:
	var out: Array = []
	var stack: Array = [Vector2i(sx, sy)]
	seen[sy * W + sx] = 1
	while stack.size() > 0:
		var c: Vector2i = stack.pop_back()
		out.append(c)
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + o
			if n.x >= 0 and n.y >= 0 and n.x < W and n.y < H and cells[n.y * W + n.x] == 0 and seen[n.y * W + n.x] == 0:
				seen[n.y * W + n.x] = 1
				stack.append(n)
	return out

func _bfs(s: Vector2i) -> Dictionary:
	var d := {s: 0}
	var q: Array = [s]
	var i := 0
	while i < q.size():
		var c: Vector2i = q[i]
		i += 1
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + o
			if not d.has(n) and get_b(n.x, n.y) != 1:
				d[n] = d[c] + 1
				q.append(n)
	return d

func on_enter(_player: Node2D) -> void:
	if Game.main:
		Game.main.show_banner("Coppervein Deeps", "Depth %d · %s" % [depth, " & ".join(DB.ORE_BY_DEPTH.get(depth, []))])
	if Game.player:
		Game.player.light.enabled = true
		Game.player.light.energy = 1.0

func ambient_color() -> Color:
	return Color(0.32, 0.3, 0.36)

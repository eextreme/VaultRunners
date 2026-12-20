extends "res://scripts/world/world.gd"
## A Vault: Threshold, two wings, a hidden lair and the Heart where the guardian waits.

const Spawns = preload("res://scripts/core/spawns.gd")
const Trap = preload("res://scripts/entities/trap.gd")

var v: Dictionary = {}
var rooms: Array = []
var rare_stirring := false
var guardian = null
var guardian_dead := false
var band := 1

func generate(vault: Dictionary) -> void:
	v = vault
	band = v["band"]
	kind = "vault"
	world_name = v["name"]
	rng.seed = randi()
	var th: Dictionary = v["theme"]
	var fl: Color = th["floor"]
	var wl: Color = th["wall"]
	tdefs = [["vfloor", fl, "vfloor"], ["walltop", wl, "walltop"], ["wallface", wl.lightened(0.18), "wallface"],
		["water", fl.lerp(Color(0.15, 0.35, 0.5), 0.6), "water"], ["deep", fl.lerp(Color(0.08, 0.2, 0.35), 0.7), "water"], ["carpet", fl.lerp(th["accent"], 0.25), "flag"]]
	build_tiles(rng.randi(), "vault", true)
	setup_grid(120, 122, tid("walltop"), 1)
	_layout()
	for i in rooms.size():
		_carve_room(i)
	_connect()
	for y in range(0, H - 1):
		for x in W:
			if block[y * W + x] == 1 and block[(y + 1) * W + x] != 1:
				terrain[y * W + x] = tid("wallface")
	region_names = [v["name"]]
	for r in rooms:
		region_names.append(r["name"])
	rare_stirring = randf() < 0.3
	for i in rooms.size():
		_fill_room(i)
	paint_tiles()
	make_minimap()
	level_hint = v["lo"]

func _layout() -> void:
	var defs := [
		["Threshold", Vector2i(60, 106), Vector2i(16, 11), "threshold", 0],
		["West Wing I", Vector2i(32, 88), Vector2i(14, 11), "wing", 1],
		["West Wing II", Vector2i(22, 63), Vector2i(15, 13), "wing", 2],
		["West Wing III", Vector2i(32, 38), Vector2i(14, 12), "wing", 3],
		["East Wing I", Vector2i(88, 88), Vector2i(14, 11), "wing", 1],
		["East Wing II", Vector2i(98, 63), Vector2i(15, 13), "wing", 2],
		["East Wing III", Vector2i(88, 38), Vector2i(14, 12), "wing", 3],
		["The Heart", Vector2i(60, 15), Vector2i(26, 18), "heart", 4],
		[v["rare"]["lair"], Vector2i(60, 63), Vector2i(15, 13), "lair", 3],
	]
	var waters: Array = v["waters"].duplicate()
	waters.shuffle()
	for d in defs:
		var c: Vector2i = d[1] + Vector2i(rng.randi_range(-3, 3), rng.randi_range(-2, 2))
		var s: Vector2i = d[2] + Vector2i(rng.randi_range(-1, 2), rng.randi_range(-1, 2))
		if d[3] == "threshold" or d[3] == "heart":
			c = d[1]
		var r := {"name": d[0], "c": c, "s": s, "type": d[3], "depth": d[4], "water": ""}
		if d[3] == "wing" and waters.size() > 0 and rng.randf() < 0.7:
			r["water"] = waters.pop_back()
			r["name"] = r["water"]
		rooms.append(r)

func _carve_room(i: int) -> void:
	var r: Dictionary = rooms[i]
	var c: Vector2i = r["c"]
	var s: Vector2i = r["s"]
	var x0 := c.x - s.x / 2
	var y0 := c.y - s.y / 2
	for y in range(y0, y0 + s.y):
		for x in range(x0, x0 + s.x):
			var ok := true
			if r["type"] == "heart":
				var nx := (x - c.x) / (s.x * 0.5)
				var ny := (y - c.y) / (s.y * 0.5)
				ok = nx * nx + ny * ny <= 1.05
			if ok and inb(x, y):
				block[y * W + x] = 0
				terrain[y * W + x] = tid("vfloor")
				region[y * W + x] = i + 1
	r["rect"] = Rect2i(x0, y0, s.x, s.y)
	if r["type"] == "heart" or r["type"] == "lair":
		for y in range(y0 + 2, y0 + s.y - 2):
			for x in range(c.x - 1, c.x + 2):
				terrain[y * W + x] = tid("carpet")

func _corridor(a: Vector2i, b: Vector2i) -> void:
	var horizontal_first := rng.randf() < 0.5
	var mid := Vector2i(b.x, a.y) if horizontal_first else Vector2i(a.x, b.y)
	_seg(a, mid)
	_seg(mid, b)

func _seg(a: Vector2i, b: Vector2i) -> void:
	var x := a.x
	var y := a.y
	while true:
		for oy in range(-1, 2):
			for ox in range(-1, 2):
				var px := x + ox
				var py := y + oy
				if inb(px, py) and block[py * W + px] == 1:
					block[py * W + px] = 0
					terrain[py * W + px] = tid("vfloor")
		if x == b.x and y == b.y:
			break
		x += signi(b.x - x)
		if x == b.x:
			y += signi(b.y - y)

func _connect() -> void:
	var links := [[0, 1], [0, 4], [1, 2], [2, 3], [3, 7], [4, 5], [5, 6], [6, 7]]
	links.append([8, 2] if rng.randf() < 0.5 else [8, 5])
	for l in links:
		_corridor(rooms[l[0]]["c"], rooms[l[1]]["c"])

func _room_cell(r: Dictionary, margin: int = 2) -> Vector2:
	var rect: Rect2i = r["rect"]
	for i in 40:
		var x := rng.randi_range(rect.position.x + margin, rect.end.x - 1 - margin)
		var y := rng.randi_range(rect.position.y + margin, rect.end.y - 1 - margin)
		if get_b(x, y) == 0:
			return center_of(Vector2i(x, y))
	return center_of(r["c"])

func _potion_id() -> String:
	return Spawns._potion(band, "health")

func _fill_room(i: int) -> void:
	var r: Dictionary = rooms[i]
	var th: Dictionary = v["theme"]
	var rect: Rect2i = r["rect"]
	var flame: Color = th["accent"].lerp(Color(1, 0.6, 0.3), 0.5)
	# lighting
	for corner in [Vector2i(rect.position.x + 1, rect.position.y + 1), Vector2i(rect.end.x - 2, rect.position.y + 1), Vector2i(rect.position.x + 1, rect.end.y - 2), Vector2i(rect.end.x - 2, rect.end.y - 2)]:
		if get_b(corner.x, corner.y) == 0 and (r["type"] != "wing" or rng.randf() < 0.6):
			add_decor("brazier", center_of(corner), true, {"flame": flame, "light": flame})
	# water pool
	if r["water"] != "":
		var c: Vector2i = r["c"]
		var rx: float = r["s"].x * 0.28
		var ry: float = r["s"].y * 0.25
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var nx := (x - c.x) / rx
				var ny := (y - c.y) / ry
				var d := nx * nx + ny * ny
				if d < 1.0 and block[y * W + x] == 0:
					terrain[y * W + x] = tid("deep" if d < 0.4 else "water")
					block[y * W + x] = 2
		var fish: Array = DB.fish_table.get(r["water"], [])
		if fish.size() > 0:
			water_fish[i + 1] = fish
	# pillars and props
	if r["type"] in ["wing", "lair"] and r["s"].x >= 14 and r["water"] == "":
		for p in [Vector2i(-3, -2), Vector2i(3, -2), Vector2i(-3, 2), Vector2i(3, 2)]:
			if rng.randf() < 0.6:
				var cc: Vector2i = r["c"] + p
				if get_b(cc.x, cc.y) == 0:
					add_decor("pillar", center_of(cc), true, {"color": th["wall"].lightened(0.25)})
	for k in rng.randi_range(1, 4):
		add_decor(["bones", "mushroom", "crystal", "bones"][rng.randi() % 4], _room_cell(r, 1), false, {"color": th["accent"]})
	var lo: int = v["lo"]
	var hi: int = v["hi"]
	var lvl := clampi(lo + r["depth"] * 2 + rng.randi_range(0, 1), lo, hi)
	var cr := [1, int(5 * pow(band, 1.3))]
	match r["type"]:
		"threshold":
			var ap := center_of(Vector2i(r["c"].x, rect.end.y - 2))
			add_station("exit_arch", ap, "Arrival Arch", {"glow": th["accent"], "stone": th["wall"].lightened(0.3)})
			spawn_point = ap + Vector2(0, -140)
			for k in 2:
				add_gather("crate", "", _room_cell(r), {"loot": [[v["common_id"], 1, 2, 0.6], [_potion_id(), 1, 1, 0.2]], "crowns": cr})
		"wing":
			var n: int = 3 + r["depth"] + rng.randi_range(0, 2)
			for k in n:
				var elite: bool = rng.randf() < 0.12 + 0.03 * r["depth"]
				var cfg := Spawns.vault_creature(v, rng.randi_range(0, 2), lvl, elite)
				spawn_enemy(cfg, _room_cell(r))
			for k in rng.randi_range(1, 3):
				add_gather("crate", "", _room_cell(r), {"loot": [[v["common_id"], 1, 2, 0.6], [_potion_id(), 1, 1, 0.15], ["trail_ration", 1, 1, 0.1]], "crowns": cr})
			for k in rng.randi_range(0, 2):
				add_gather("scavenge", "", _room_cell(r), {"loot": [[v["common_id"], 1, 3, 1.0], [v["uncommon_id"], 1, 1, 0.35]], "color": th["wall"].lightened(0.3)})
			for k in rng.randi_range(0, 2):
				var t = Trap.new()
				t.position = _room_cell(r)
				t.dmg = 7.0 * Spawns.escale(lvl) * 1.1
				t.level = lvl
				ent.add_child(t)
			if r["depth"] == 3:
				if r["name"].begins_with("West") == (rng.randf() < 0.5):
					var e = spawn_enemy(Spawns.named_elite(v, min(hi, lvl + 2)), center_of(r["c"]))
					e.home = e.position
				else:
					add_gather("chest", "", center_of(r["c"]) + Vector2(0, -20), {"loot": [[v["common_id"], 2, 4, 1.0], [v["uncommon_id"], 1, 2, 0.8], [v["shard_id"], 1, 2, 0.6], [_potion_id(), 1, 1, 0.5]], "crowns": [cr[1] * 2, cr[1] * 5]})
		"lair":
			if rare_stirring:
				var e = spawn_enemy(Spawns.rare(v, hi), center_of(r["c"]))
				e.home = e.position
				for k in 2:
					spawn_enemy(Spawns.vault_creature(v, 1, lvl), _room_cell(r))
			else:
				for k in 2:
					spawn_enemy(Spawns.vault_creature(v, rng.randi_range(0, 2), lvl, true), _room_cell(r))
				add_gather("chest", "", center_of(r["c"]), {"loot": [[v["uncommon_id"], 1, 3, 1.0], [v["shard_id"], 1, 2, 0.8], [v["elite_id"], 1, 1, 0.3]], "crowns": [cr[1] * 3, cr[1] * 6]})
		"heart":
			var gcfg := Spawns.guardian(v, hi)
			gcfg["guardian"] = true
			guardian = spawn_enemy(gcfg, center_of(r["c"]) + Vector2(0, -60))
			guardian.home = guardian.position
			for k in 2:
				spawn_enemy(Spawns.vault_creature(v, rng.randi_range(0, 2), lvl), _room_cell(r))
			add_decor("statue", center_of(Vector2i(rect.position.x + 3, r["c"].y)), true, {"color": th["wall"].lightened(0.3)})
			add_decor("statue", center_of(Vector2i(rect.end.x - 4, r["c"].y)), true, {"color": th["wall"].lightened(0.3)})

func on_enter(_player: Node2D) -> void:
	if Game.main:
		Game.main.show_banner(v["name"], "Band %d · Levels %s · Guardian: %s" % [band, v["levels"], v["guardian"]])
	if rare_stirring:
		Game.msg("[☠ RARE STIRRING: %s lurks in the %s]" % [v["rare"]["name"], v["rare"]["lair"]], Color(1, 0.45, 0.4))
	if guardian and guardian.true_form:
		Game.msg("The air in the Heart is heavy. %s remembers you." % v["guardian"], Color(1, 0.6, 0.5))
	if Game.player:
		Game.player.light.enabled = true
		Game.player.light.energy = 0.9

func ambient_color() -> Color:
	var a: Color = v["theme"]["accent"]
	return Color(0.5, 0.48, 0.55).lerp(a, 0.08)

func net_clear_refs() -> void:
	guardian = null

func net_adopt(e) -> void:
	if e.cfg.get("guardian", false):
		guardian = e

func on_enemy_killed(e: Node2D) -> void:
	if e == guardian and not guardian_dead:
		guardian_dead = true
		Game.msg("[🏆 GUARDIAN DEFEATED: %s. The Heart Arch wakes.]" % v["guardian"], Color(1, 0.85, 0.3))
		Game.on_guardian_defeated(v)
		var hr: Dictionary = rooms[7]
		var p := center_of(hr["c"]) + Vector2(0, 60)
		add_station("heart_arch", find_free_near(p, 20), "Heart Arch", {"glow": Color(1, 0.85, 0.4), "stone": v["theme"]["wall"].lightened(0.3)})
		var cr := int(40 * pow(band, 1.5))
		add_gather("chest", "", find_free_near(center_of(hr["c"]) + Vector2(-80, 20), 16), {"loot": [[v["uncommon_id"], 2, 4, 1.0], [v["common_id"], 3, 6, 1.0], [v["shard_id"], 2, 3, 1.0], [_potion_id(), 1, 2, 1.0], [Spawns._potion(band, "mana"), 1, 1, 0.6]], "crowns": [cr, cr * 2]})
		if Game.main:
			Game.main.show_banner("Guardian Defeated", v["guardian"] + " falls. Its trophy is yours.")
	elif e.rare:
		Game.msg("[☠ RARE SLAIN: %s]" % v["rare"]["name"], Color(1, 0.7, 0.4))
	elif e.named:
		Game.msg("[⚔ ELITE SLAIN: %s]" % e.ename, Color(0.85, 0.65, 1))

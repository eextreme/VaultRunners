extends Node2D
## Harvestable resource: trees, rocks, plants, ore veins, crates and chests.

const KINDS = {
	"tree": {"verb": "Chop", "solid": true, "uses": 3, "time": 0.8},
	"pine": {"verb": "Tap", "solid": true, "uses": 3, "time": 0.8},
	"boulder": {"verb": "Quarry", "solid": true, "uses": 3, "time": 0.9},
	"clay": {"verb": "Dig", "solid": false, "uses": 3, "time": 0.7},
	"coal": {"verb": "Mine", "solid": true, "uses": 3, "time": 0.9},
	"copper": {"verb": "Mine", "solid": true, "uses": 3, "time": 0.9},
	"iron": {"verb": "Mine", "solid": true, "uses": 3, "time": 0.9},
	"fiber": {"verb": "Cut", "solid": false, "uses": 2, "time": 0.5},
	"herbs": {"verb": "Pick", "solid": false, "uses": 2, "time": 0.5},
	"ore": {"verb": "Mine", "solid": true, "uses": 4, "time": 1.0},
	"crate": {"verb": "Smash", "solid": true, "uses": 1, "time": 0.25},
	"chest": {"verb": "Open", "solid": true, "uses": 1, "time": 0.5},
	"scavenge": {"verb": "Search", "solid": false, "uses": 1, "time": 0.9},
}

var world
var kind := "tree"
var item_id := ""
var data: Dictionary = {}
var uses := 3
var depleted := false
var respawn_t := 0.0
var solid := true
var radius := 14.0
var seed_val := 0
var shake := 0.0

func _init() -> void:
	seed_val = randi()

func _ready() -> void:
	var k: Dictionary = KINDS.get(kind, KINDS["tree"])
	uses = k["uses"]
	solid = k["solid"]
	set_process(false)

func get_prompt() -> String:
	if depleted:
		return ""
	var k: Dictionary = KINDS[kind]
	if kind in ["crate", "chest", "scavenge"]:
		return "[F] %s %s" % [k["verb"], {"crate": "Crate", "chest": "Chest", "scavenge": "Rubble"}[kind]]
	return "[F] %s %s" % [k["verb"], DB.iname(item_id)]

func can_harvest() -> String:
	if depleted:
		return "Depleted."
	if kind == "ore":
		var t: int = max(1, DB.item(item_id).get("tier", 1))
		var pick: int = Game.st.get("pick", 0)
		if pick <= 0:
			return "You need a pickaxe to break Deeps rock. (Iron Pickaxe: 2 Iron Ingot, 2 Timber at the anvil)"
		if pick + 1 < t:
			return "Your pickaxe is too weak for %s. You need a %s Pickaxe or better." % [DB.iname(item_id), DB.grade_name(t - 1)]
	return ""

func interact(player) -> void:
	var r := can_harvest()
	if r != "":
		Game.msg(r, Color(1, 0.6, 0.4))
		return
	var k: Dictionary = KINDS[kind]
	player.start_channel(self, k["time"], k["verb"])

func harvest(_player) -> void:
	if depleted:
		return
	shake = 0.3
	set_process(true)
	var loc: String = world.location_at(position)
	match kind:
		"crate", "chest", "scavenge":
			_open_loot()
		_:
			var n := 1 + (1 if randf() < 0.55 else 0) + (1 if randf() < 0.12 else 0)
			if kind == "ore":
				n = 1 + (1 if randf() < 0.5 else 0)
			Game.add(item_id, n, true, "⛏ GATHERED at " + loc)
			world.fx_text(position + Vector2(0, -30), "+%d %s" % [n, DB.iname(item_id)], DB.item_color(item_id).lightened(0.3), 13)
			if kind == "pine" and randf() < 0.4:
				Game.add("timber", 1, true, "⛏ GATHERED at " + loc)
			if kind == "ore" or kind in ["coal", "copper", "iron", "boulder"]:
				if randf() < (0.06 if kind == "ore" else 0.02) * (1.0 + 0.02 * Game.st.get("luck", 0)):
					var gems := ["rough_ruby", "rough_topaz", "rough_emerald", "rough_sapphire", "rough_amethyst", "rough_opal"]
					var g: String = gems[randi() % gems.size()]
					Game.add(g, 1, true, "💎 FOUND while mining")
				if kind == "ore" and randf() < 0.2:
					Game.add("coal", 1, false)
			var extra: Array = DB.gather_table.get(loc, [])
			if kind != "ore" and extra.size() > 1 and randf() < 0.2:
				var e: String = extra[randi() % extra.size()]
				if e != item_id and e != "raw_hide" and e != "game_meat":
					Game.add(e, 1, true, "⛏ GATHERED at " + loc)
			world.fx_burst(position + Vector2(0, -10), DB.item_color(item_id), 8, 100, 0.35)
	uses -= 1
	if uses <= 0:
		depleted = true
		respawn_t = data.get("respawn", 90.0)
		if kind in ["crate", "chest", "scavenge"]:
			world.remove_interactable(self)
			var c: Vector2i = world.cell_of(position)
			if world.get_b(c.x, c.y) == 3:
				world.set_b(c.x, c.y, 0)
			if kind != "chest":
				queue_free()
				return
	queue_redraw()

func _open_loot() -> void:
	var loot: Array = data.get("loot", [])
	var got := 0
	for l in loot:
		if l[0] == "" or not DB.items.has(l[0]):
			continue
		var ch: float = l[3] if l.size() > 3 else 1.0
		if randf() <= ch:
			world.spawn_pickup(l[0], randi_range(l[1], l[2]), position)
			got += 1
	var cr: Array = data.get("crowns", [0, 0])
	if cr[1] > 0:
		world.spawn_pickup("", 0, position, randi_range(cr[0], cr[1]))
		got += 1
	if got == 0:
		world.fx_text(position + Vector2(0, -20), "Empty", Color(0.7, 0.7, 0.7), 12)
	world.fx_burst(position, Color(0.8, 0.6, 0.35), 12, 140, 0.4)

func hit_by_attack() -> void:
	if kind == "crate" and not depleted:
		harvest(null)

func _process(delta: float) -> void:
	shake = max(0.0, shake - delta)
	if depleted and respawn_t > 0 and not (kind in ["crate", "chest", "scavenge", "ore"]):
		respawn_t -= delta
		if respawn_t <= 0:
			depleted = false
			uses = KINDS[kind]["uses"]
	if shake <= 0 and not (depleted and respawn_t > 0 and not (kind in ["crate", "chest", "scavenge", "ore"])):
		set_process(false)
	queue_redraw()

func _draw() -> void:
	var off := Vector2(sin(shake * 60.0) * 3.0 * shake / 0.3, 0)
	var shadow_r := 14.0 if kind in ["tree", "pine", "boulder", "coal", "copper", "iron", "ore", "chest"] else 10.0
	if kind in ["tree", "pine"]:
		shadow_r = 15.0
	Sprites.shadow(self, Vector2(0, 4), shadow_r, 0.25)
	var dep := "_depleted" if depleted else ""
	match kind:
		"ore":
			var rc: Color = data.get("rock", Color(0.42, 0.38, 0.36))
			Sprites.draw(self, "gather/ore_rock" + dep, off, 0, Vector2.ONE, rc)
			if not depleted:
				Sprites.draw(self, "gather/ore_specks", off, 0, Vector2.ONE, DB.item_color(item_id).lightened(0.2))
		"chest":
			Sprites.draw(self, "gather/chest_open" if depleted else "gather/chest", off)
		"crate":
			Sprites.draw(self, "gather/crate", off)
		"scavenge":
			Sprites.draw(self, "gather/scavenge", off, 0, Vector2.ONE, data.get("color", Color(0.5, 0.45, 0.4)))
			draw_circle(Vector2(2, -4), 2, Color(1, 1, 0.8, 0.6 + 0.3 * sin(Time.get_ticks_msec() / 200.0)))
		_:
			Sprites.draw(self, "gather/" + kind + dep, off)

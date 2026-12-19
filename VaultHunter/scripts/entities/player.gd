extends Node2D
## The Vault Hunter. WASD to move, mouse to aim, LMB attack, RMB weapon skill,
## Space dodge, Shift sprint, Q cast, Tab/wheel cycle spells, E interact, 1-4 quick items.

const AOE = preload("res://scripts/entities/aoe.gd")
const Decor = preload("res://scripts/entities/decor.gd")

const SPELLS = [
	{"id": "firebolt", "name": "Firebolt", "elem": "fire", "lvl": 1, "cost": 8.0, "cd": 0.55, "mult": 1.2, "desc": "A fast bolt of flame that sets foes burning."},
	{"id": "frostnova", "name": "Frost Nova", "elem": "frost", "lvl": 4, "cost": 18.0, "cd": 4.0, "mult": 1.0, "desc": "A ring of frost around you that chills everything nearby."},
	{"id": "chain", "name": "Chain Lightning", "elem": "lightning", "lvl": 8, "cost": 16.0, "cd": 1.4, "mult": 1.1, "desc": "Lightning that arcs from foe to foe."},
	{"id": "smite", "name": "Holy Smite", "elem": "holy", "lvl": 14, "cost": 24.0, "cd": 3.0, "mult": 2.4, "desc": "A pillar of light falls at the cursor after a moment."},
	{"id": "venom", "name": "Venom Spray", "elem": "poison", "lvl": 18, "cost": 20.0, "cd": 2.5, "mult": 0.55, "desc": "A cone of poison darts."},
	{"id": "voidrift", "name": "Void Rift", "elem": "void", "lvl": 24, "cost": 30.0, "cd": 6.0, "mult": 0.45, "desc": "Tears open a rift that grinds foes for several seconds."},
	{"id": "shadowstep", "name": "Shadow Step", "elem": "shadow", "lvl": 30, "cost": 22.0, "cd": 5.0, "mult": 1.6, "desc": "Blink to the cursor and burst shadow where you land."},
	{"id": "arcane", "name": "Arcane Barrage", "elem": "arcane", "lvl": 36, "cost": 26.0, "cd": 2.2, "mult": 0.7, "desc": "Seven homing-ish arcane missiles."},
]

var world
var radius := 11.0
var aim := Vector2.RIGHT
var move_dir := Vector2.ZERO
var atk_cd := 0.0
var special_cd := 0.0
var spell_cds: Dictionary = {}
var potion_cd := 0.0
var dodge_t := 0.0
var dodge_dir := Vector2.ZERO
var invuln := 0.0
var swing_t := 0.0
var swing_dur := 0.2
var swing_ang := 0.0
var swing_arc := 1.5
var spin_t := 0.0
var walk := 0.0
var flash := 0.0
var dead := false
var kbv := Vector2.ZERO
var combat_t := 0.0
var shake_amt := 0.0
var channel: Dictionary = {}
var fishing: Dictionary = {}
var target = null
var cam: Camera2D
var light: PointLight2D
var sprinting := false
var draw_t := 0.0

func _ready() -> void:
	cam = Camera2D.new()
	cam.zoom = Vector2(1.6, 1.6)
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 9.0
	add_child(cam)
	cam.make_current()
	light = Decor.make_light(Color(1.0, 0.9, 0.75), 1.0, 2.6)
	light.enabled = false
	add_child(light)

func set_world(w) -> void:
	world = w
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = w.W * 32
	cam.limit_bottom = w.H * 32
	cam.reset_smoothing()

func shake(a: float) -> void:
	shake_amt = max(shake_amt, a)

func knock(v: Vector2) -> void:
	if dodge_t <= 0:
		kbv += v

func unlocked_spells() -> Array:
	var out: Array = []
	for s in SPELLS:
		if Game.level >= s["lvl"]:
			out.append(s)
	return out

func current_spell() -> Dictionary:
	var u := unlocked_spells()
	if u.is_empty():
		return {}
	return u[Game.spell_index % u.size()]

func spell_cost(s: Dictionary) -> float:
	return s["cost"] * (1.0 + 0.03 * (Game.level - 1))

func _unhandled_input(event: InputEvent) -> void:
	if dead or get_tree().paused:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			Game.spell_index = max(0, Game.spell_index - 1)
			Game.stats_changed.emit()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			Game.spell_index += 1
			Game.stats_changed.emit()

func _process(delta: float) -> void:
	draw_t += delta
	if dead or world == null:
		queue_redraw()
		return
	var st: Dictionary = Game.st
	atk_cd -= delta
	special_cd -= delta
	potion_cd -= delta
	invuln -= delta
	flash = max(0.0, flash - delta)
	combat_t -= delta
	for k in spell_cds.keys():
		spell_cds[k] -= delta
	aim = (get_global_mouse_position() - global_position)
	if aim.length() < 1:
		aim = Vector2.RIGHT
	aim = aim.normalized()
	# --- input
	move_dir = Vector2(Input.get_axis("left", "right"), Input.get_axis("up", "down"))
	if move_dir.length() > 1:
		move_dir = move_dir.normalized()
	var speed: float = 165.0 * st.get("speed", 1.0)
	sprinting = Input.is_action_pressed("sprint") and move_dir.length() > 0.1 and Game.stamina > 1
	if sprinting:
		speed *= 1.45
		Game.stamina = max(0.0, Game.stamina - 16.0 * delta)
	if channel.size() > 0 or fishing.size() > 0:
		if move_dir.length() > 0.1:
			_cancel_channel("Interrupted.")
		speed = 0
	if dodge_t > 0:
		dodge_t -= delta
		position = world.move_circle(position, dodge_dir * 520.0 * delta, radius)
		world.fx_burst(position, Color(1, 1, 1, 0.4), 1, 10, 0.25)
	else:
		position = world.move_circle(position, move_dir * speed * delta, radius)
	if kbv.length() > 4:
		position = world.move_circle(position, kbv * delta, radius)
		kbv = kbv.lerp(Vector2.ZERO, min(1.0, delta * 9.0))
	if move_dir.length() > 0.1:
		walk += delta * (14.0 if sprinting else 10.0)
	if Input.is_action_just_pressed("dodge") and dodge_t <= 0 and Game.stamina >= 22:
		Game.stamina -= 22
		dodge_t = 0.2
		invuln = 0.3
		dodge_dir = move_dir if move_dir.length() > 0.1 else aim
		_cancel_channel("")
	var ui_free: bool = Game.main == null or not Game.main.mouse_over_ui()
	if Input.is_action_pressed("attack") and atk_cd <= 0 and dodge_t <= 0 and ui_free and channel.is_empty():
		_attack()
	if Input.is_action_pressed("special") and special_cd <= 0 and dodge_t <= 0 and ui_free:
		_special()
	if Input.is_action_just_pressed("cast"):
		_cast()
	if Input.is_action_just_pressed("cycle_spell"):
		Game.spell_index += 1
		Game.stats_changed.emit()
	for i in 4:
		if Input.is_action_just_pressed("quick%d" % (i + 1)):
			_quick(i)
	_find_target()
	if Input.is_action_just_pressed("interact"):
		_interact()
	_channel_tick(delta)
	_fishing_tick(delta)
	# --- regen
	var regen: float = st.get("regen", 0.002)
	if Game.hunger <= 0:
		Game.hp = max(1.0, Game.hp - st["max_hp"] * 0.004 * delta)
	else:
		Game.hp = min(st["max_hp"], Game.hp + st["max_hp"] * regen * delta * (4.0 if combat_t <= 0 else 1.0))
	Game.mana = min(st["max_mana"], Game.mana + (1.5 + 0.015 * st["max_mana"]) * delta)
	if not sprinting:
		Game.stamina = min(st["max_sta"], Game.stamina + 26.0 * delta * (0.5 if Game.hunger < 25 else 1.0))
	# --- stations nearby
	Game.near = {}
	for s in world.stations:
		if is_instance_valid(s) and s.position.distance_to(position) < s.reach:
			Game.near[s.type] = true
	# --- camera shake
	if shake_amt > 0.1:
		cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake_amt
		shake_amt = lerpf(shake_amt, 0.0, min(1.0, delta * 12.0))
	else:
		cam.offset = Vector2.ZERO
	swing_t = max(0.0, swing_t - delta)
	spin_t = max(0.0, spin_t - delta)
	queue_redraw()

# ------------------------------------------------------------------ combat
func _packet(mult: float, magic: bool = false, phys_override: String = "", elem_override: String = "") -> Dictionary:
	var st: Dictionary = Game.st
	var prof: Dictionary = st["prof"]
	var base: float = st["wdmg"]
	var m: float
	if magic or prof.get("magic", false):
		m = st["magic"]
	elif prof["kind"] == "proj":
		m = st["ranged"]
	else:
		m = st["melee"]
	if st.has("cloth") and (magic or prof.get("magic", false)):
		m *= 1.0
	var crit: bool = randf() * 100.0 < st["crit"]
	var amt := base * mult * m * randf_range(0.92, 1.08) * (1.75 if crit else 1.0)
	var phys: String = phys_override if phys_override != "" else prof["phys"]
	var elem: String = elem_override if elem_override != "" else st["elem"]
	return {"amt": amt, "phys": phys, "elem": elem, "crit": crit, "kb": prof.get("kb", 100)}

func _spell_packet(s: Dictionary) -> Dictionary:
	var st: Dictionary = Game.st
	var crit: bool = randf() * 100.0 < st["crit"]
	var amt: float = st["spell_power"] * s["mult"] * st["magic"] * randf_range(0.92, 1.08) * (1.75 if crit else 1.0)
	return {"amt": amt, "phys": s["elem"], "elem": "", "crit": crit, "kb": 80, "pure": true}

func _attack() -> void:
	var st: Dictionary = Game.st
	var prof: Dictionary = st["prof"]
	combat_t = 4.0
	var cd: float = prof["cd"] / st["aspd"]
	atk_cd = cd
	if prof["kind"] == "melee":
		var rng: float = prof["range"]
		var arc := deg_to_rad(prof["arc"])
		swing_t = min(0.22, cd * 0.8)
		swing_dur = swing_t
		swing_ang = aim.angle()
		swing_arc = arc
		var elem: String = st["elem"]
		world.fx_slash(position, aim.angle(), arc, rng, DB.ELEMENT_COLORS.get(elem, Color(1, 1, 1)) if elem != "" else Color(0.95, 0.95, 1.0))
		_melee_hits(rng, arc, 1.0)
	else:
		var magic: bool = prof.get("magic", false)
		var style := "arrow"
		var col := Color(0.9, 0.85, 0.7)
		var r := 4.0
		if prof["phys"] == "pierce" and Game.st["weapon_id"] != "" and DB.item(Game.st["weapon_id"]).get("weapon_type", "") == "crossbow":
			style = "bolt"
		if magic:
			style = "magic"
			col = DB.ELEMENT_COLORS.get(st["elem"] if st["elem"] != "" else prof["phys"], Color(0.8, 0.5, 1))
			r = 6.0 if prof.get("splash", 0) == 0 else 8.0
		world.spawn_projectile({"pos": position + aim * 14, "vel": aim * prof["speed"], "team": "player", "packet": _packet(1.0),
			"pierce": prof.get("pierce", 0), "splash": prof.get("splash", 0.0), "life": prof.get("life", 1.0), "style": style, "color": col, "radius": r})
		swing_t = 0.12
		swing_dur = 0.12

func _melee_hits(rng: float, arc: float, mult: float) -> void:
	var hit_any := false
	for e in world.enemies.duplicate():
		if not is_instance_valid(e) or e.dead:
			continue
		var d: Vector2 = e.position - position
		if d.length() > rng + e.radius:
			continue
		if arc < TAU - 0.01 and abs(wrapf(d.angle() - aim.angle(), -PI, PI)) > arc / 2 + 0.2:
			continue
		if not world.line_clear(position, e.position):
			continue
		e.take_hit(_packet(mult), d.normalized())
		hit_any = true
	for n in world.interactables.duplicate():
		if is_instance_valid(n) and n.has_method("hit_by_attack") and n.position.distance_to(position) < rng + 10:
			n.hit_by_attack()
	if hit_any:
		shake(2.5)

func _special() -> void:
	var st: Dictionary = Game.st
	var prof: Dictionary = st["prof"]
	combat_t = 4.0
	if prof.get("magic", false):
		var cost := 15.0 * (1.0 + 0.03 * (Game.level - 1))
		if Game.mana < cost:
			_nope("Not enough mana")
			return
		Game.mana -= cost
		special_cd = 1.4
		var p := get_global_mouse_position()
		if p.distance_to(position) > 320:
			p = position + aim * 320
		var a = AOE.new()
		a.world = world
		a.team = "player"
		a.position = p
		a.radius = 72.0
		a.delay = 0.25
		a.packet = _packet(1.8, true)
		a.color = DB.ELEMENT_COLORS.get(st["elem"] if st["elem"] != "" else prof["phys"], Color(0.8, 0.5, 1))
		world.fxl.add_child(a)
		return
	if Game.stamina < 30:
		_nope("Not enough stamina")
		return
	Game.stamina -= 30
	if prof["kind"] == "proj":
		special_cd = 1.5
		var style := "bolt" if DB.item(st["weapon_id"]).get("weapon_type", "") == "crossbow" else "arrow"
		for i in 5:
			var a := aim.angle() + lerpf(-0.32, 0.32, i / 4.0)
			var v := Vector2(cos(a), sin(a))
			world.spawn_projectile({"pos": position + v * 14, "vel": v * prof["speed"], "team": "player", "packet": _packet(0.8),
				"pierce": prof.get("pierce", 0), "life": prof.get("life", 1.0), "style": style, "color": Color(0.9, 0.85, 0.7), "radius": 4.0})
	else:
		special_cd = 1.2
		spin_t = 0.35
		var rng: float = prof["range"] * 1.15
		world.fx_ring(position, rng, Color(1, 1, 1), 0.3)
		world.fx_slash(position, 0, TAU, rng, Color(0.95, 0.95, 1.0))
		_melee_hits(rng, TAU, 1.4)

func _nope(t: String) -> void:
	world.fx_text(position + Vector2(0, -30), t, Color(0.6, 0.7, 1.0), 12)

func _cast() -> void:
	var s := current_spell()
	if s.is_empty():
		return
	if spell_cds.get(s["id"], 0.0) > 0:
		return
	var cost := spell_cost(s)
	if Game.mana < cost:
		_nope("Not enough mana")
		return
	Game.mana -= cost
	spell_cds[s["id"]] = s["cd"]
	combat_t = 4.0
	var col: Color = DB.ELEMENT_COLORS[s["elem"]]
	var mp := get_global_mouse_position()
	match s["id"]:
		"firebolt":
			world.spawn_projectile({"pos": position + aim * 14, "vel": aim * 560.0, "team": "player", "packet": _spell_packet(s),
				"life": 1.0, "style": "fire", "color": col, "radius": 7.0, "splash": 40.0})
		"frostnova":
			for e in world.enemies_near(position, 130):
				e.take_hit(_spell_packet(s), (e.position - position).normalized())
			world.fx_ring(position, 130, col, 0.5)
			world.fx_burst(position, col, 30, 260, 0.5)
		"chain":
			var from := position
			var hitset := {}
			var pts := PackedVector2Array([position])
			var pk := _spell_packet(s)
			for jump in 4:
				var best = null
				var bd := 260.0 if jump == 0 else 180.0
				for e in world.enemies:
					if is_instance_valid(e) and not e.dead and not hitset.has(e):
						var d: float = e.position.distance_to(from if jump > 0 else mp)
						if jump == 0:
							d = e.position.distance_to(position) * 0.5 + e.position.distance_to(mp) * 0.5
						if d < bd and world.line_clear(from, e.position):
							bd = d
							best = e
				if best == null:
					break
				hitset[best] = true
				pts.append(best.position)
				var p2 := pk.duplicate()
				p2["amt"] = pk["amt"] * pow(0.8, jump)
				p2["chained"] = true
				best.take_hit(p2, Vector2.ZERO)
				from = best.position
			if pts.size() == 1:
				pts.append(position + aim * 120)
			world.fx_beam(pts, col)
		"smite":
			var p := mp if mp.distance_to(position) < 360 else position + aim * 360
			var a = AOE.new()
			a.world = world
			a.team = "player"
			a.position = p
			a.radius = 60.0
			a.delay = 0.5
			a.packet = _spell_packet(s)
			a.color = col
			world.fxl.add_child(a)
		"venom":
			for i in 7:
				var ang := aim.angle() + lerpf(-0.45, 0.45, i / 6.0)
				var v := Vector2(cos(ang), sin(ang))
				world.spawn_projectile({"pos": position + v * 12, "vel": v * 420.0, "team": "player", "packet": _spell_packet(s),
					"life": 0.6, "style": "magic", "color": col, "radius": 4.0})
		"voidrift":
			var p := mp if mp.distance_to(position) < 360 else position + aim * 360
			var a = AOE.new()
			a.world = world
			a.team = "player"
			a.position = p
			a.radius = 70.0
			a.dot = true
			a.dot_life = 4.0
			a.packet = _spell_packet(s)
			a.color = col
			world.fxl.add_child(a)
		"shadowstep":
			var p := mp if mp.distance_to(position) < 300 else position + aim * 300
			if world.circle_free(p, radius) and world.line_clear(position, p):
				world.fx_burst(position, col, 16, 160)
				position = p
				invuln = 0.3
			for e in world.enemies_near(position, 90):
				e.take_hit(_spell_packet(s), (e.position - position).normalized())
			world.fx_ring(position, 90, col, 0.4)
		"arcane":
			for i in 7:
				var ang := aim.angle() + lerpf(-0.7, 0.7, i / 6.0)
				var v := Vector2(cos(ang), sin(ang))
				world.spawn_projectile({"pos": position + v * 12, "vel": v * 480.0, "team": "player", "packet": _spell_packet(s),
					"life": 0.9, "style": "magic", "color": col, "radius": 5.0})

func throw_bomb(id: String) -> void:
	var it := DB.item(id)
	var t: int = max(1, it.get("tier", 1))
	var mp := get_global_mouse_position()
	if mp.distance_to(position) > 330:
		mp = position + aim * 330
	var elem := DB.throw_element(id)
	var amt: float = 28.0 * pow(1.6, t - 1) * Game.st["ranged"]
	world.spawn_projectile({"pos": position, "target": mp, "team": "player", "style": "bomb", "life": 0.45, "splash": 80.0,
		"color": DB.ELEMENT_COLORS.get(elem, Color(1, 0.5, 0.2)), "packet": {"amt": amt, "phys": elem, "elem": "", "crit": false, "kb": 200, "pure": true}})

func take_hit(amount: float, src_level: int) -> void:
	if dead or invuln > 0 or dodge_t > 0:
		return
	var st: Dictionary = Game.st
	if randf() < st.get("dodge", 0.0):
		world.fx_text(position + Vector2(0, -24), "Evaded", Color(0.7, 0.8, 1), 12)
		return
	var armor: float = st.get("armor", 0.0)
	var red := armor / (armor + 40.0 * pow(1.052, src_level - 1))
	var final := amount * (1.0 - red)
	if st.get("block", 0.0) > 0 and randf() < st["block"]:
		final *= 0.4
		world.fx_text(position + Vector2(0, -30), "Block", Color(0.8, 0.8, 0.9), 12)
	final = max(1.0, final)
	Game.hp -= final
	flash = 0.15
	invuln = 0.12
	combat_t = 5.0
	shake(5.0)
	_cancel_channel("")
	world.fx_text(position + Vector2(randf_range(-6, 6), -26), str(int(final)), Color(1, 0.35, 0.3), 15)
	if Game.hp <= 0:
		Game.hp = 0
		dead = true
		if Game.main:
			Game.main.on_player_death()

func fx_heal(c: Color) -> void:
	world.fx_burst(position, c, 14, 90, 0.6)
	world.fx_ring(position, 30, c, 0.4)

func _quick(i: int) -> void:
	var id: String = Game.quick[i]
	if id == "" or potion_cd > 0:
		return
	if Game.count(id) <= 0:
		_nope("None left: " + DB.iname(id))
		return
	if Game.use_item(id):
		potion_cd = 0.5

# ------------------------------------------------------------------ interaction
func _find_target() -> void:
	target = null
	if channel.size() > 0 or fishing.size() > 0:
		return
	var best := 64.0
	for n in world.interactables:
		if not is_instance_valid(n):
			continue
		if n.get("depleted") == true:
			continue
		var d: float = n.position.distance_to(position) - n.radius
		if d < best:
			best = d
			target = n

func prompt_text() -> String:
	if fishing.size() > 0:
		return "[E] Reel in!" if fishing.get("bite", false) else "Fishing... wait for a bite"
	if channel.size() > 0:
		return ""
	if target != null and is_instance_valid(target):
		return target.get_prompt()
	var wp := _water_point()
	if wp != Vector2.INF:
		return "[E] Fish (%s)" % world.location_at(wp)
	return ""

func _water_point() -> Vector2:
	for dist in [26.0, 42.0, 58.0]:
		var p: Vector2 = position + aim * dist
		if world.is_water_px(p) and world.fish_at(p).size() > 0:
			return p
	return Vector2.INF

func _interact() -> void:
	if fishing.size() > 0:
		if fishing.get("bite", false):
			_catch_fish()
		return
	if channel.size() > 0:
		return
	if target != null and is_instance_valid(target):
		target.interact(self)
		return
	var wp := _water_point()
	if wp != Vector2.INF:
		fishing = {"p": wp, "t": randf_range(1.5, 4.5), "bite": false, "fish": world.fish_at(wp), "loc": world.location_at(wp)}

func start_channel(node, dur: float, verb: String) -> void:
	channel = {"node": node, "t": 0.0, "dur": dur, "verb": verb}

func _cancel_channel(why: String) -> void:
	if channel.size() > 0 and why != "":
		_nope(why)
	channel = {}
	if fishing.size() > 0:
		if why != "":
			_nope("The line goes slack.")
		fishing = {}

func _channel_tick(delta: float) -> void:
	if channel.is_empty():
		return
	channel["t"] += delta
	if channel["t"] >= channel["dur"]:
		var n = channel["node"]
		channel = {}
		if is_instance_valid(n):
			n.harvest(self)

func _fishing_tick(delta: float) -> void:
	if fishing.is_empty():
		return
	fishing["t"] -= delta
	if not fishing["bite"] and fishing["t"] <= 0:
		fishing["bite"] = true
		fishing["t"] = 0.75
		world.fx_text(fishing["p"] + Vector2(0, -16), "!", Color(1, 0.9, 0.3), 22)
	elif fishing["bite"] and fishing["t"] <= 0:
		_nope("It got away...")
		fishing = {}

func _catch_fish() -> void:
	var pool: Array = fishing["fish"]
	var weights := {"common": 60.0, "uncommon": 28.0, "rare": 10.0, "legendary": 2.0}
	var total := 0.0
	for f in pool:
		total += weights.get(DB.rarity_of(f), 20.0)
	var r := randf() * total
	var pick: String = pool[0]
	for f in pool:
		r -= weights.get(DB.rarity_of(f), 20.0)
		if r <= 0:
			pick = f
			break
	Game.add(pick, 1, true, "🎣 CAUGHT at " + String(fishing["loc"]))
	world.fx_burst(fishing["p"], Color(0.6, 0.85, 1.0), 12, 120)
	if DB.rarity_of(pick) == "legendary":
		Game.msg("A legendary catch! The whole Vale will hear of the %s." % DB.iname(pick), Color(1, 0.6, 0.2))
	fishing = {}

# ------------------------------------------------------------------ drawing
func _anim_frame() -> int:
	if move_dir.length() <= 0.1:
		return 0
	return 1 + int(fposmod(walk, TAU) / TAU * 4.0) % 4

func _draw() -> void:
	var frame := _anim_frame()
	var bob := sin(float(frame - 1) / 4.0 * TAU) * 1.5 if frame > 0 else 0.0
	var flip := Vector2(1.0 if aim.x >= 0 else -1.0, 1.0)
	var alpha := 0.55 if dodge_t > 0 else 1.0
	var mod := Color(1, 1, 1, alpha)
	if flash > 0:
		mod = Color(2.2, 0.8, 0.8, alpha)
	Sprites.shadow(self, Vector2(0, 9), 12, 0.3)
	if spin_t > 0:
		draw_arc(Vector2.ZERO, 34, 0, TAU, 24, Color(1, 1, 1, spin_t * 2), 4)
	if aim.y < -0.3:
		_draw_weapon(bob)
	Sprites.draw(self, "characters/player_body", Vector2.ZERO, frame, flip, mod)
	var bi := Game.equipped_inst("body")
	if not bi.is_empty():
		var bc: Color = DB.TIER_COLORS[clampi(bi["tier"], 1, 10)].lerp(Color(0.45, 0.35, 0.28), 0.3)
		Sprites.draw(self, "characters/player_armor", Vector2.ZERO, frame, flip, Color(bc.r * mod.r, bc.g * mod.g, bc.b * mod.b, alpha))
	var hi := Game.equipped_inst("head")
	if not hi.is_empty():
		var hc: Color = DB.TIER_COLORS[clampi(hi["tier"], 1, 10)]
		Sprites.draw(self, "characters/player_helm", Vector2.ZERO, frame, flip, Color(hc, alpha))
	if aim.y >= -0.3:
		_draw_weapon(bob)
	if channel.size() > 0:
		var k: float = channel["t"] / channel["dur"]
		draw_rect(Rect2(-18, -34, 36, 5), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-18, -34, 36 * k, 5), Color(0.9, 0.8, 0.3))
	if fishing.size() > 0:
		var fx := flip.x
		var fp: Vector2 = fishing["p"] - position
		var bobber := fp + Vector2(0, sin(draw_t * (14.0 if fishing["bite"] else 3.0)) * (3.0 if fishing["bite"] else 1.0))
		draw_line(Vector2(6 * fx, -12), Vector2(16 * fx, -30), Color(0.5, 0.35, 0.2), 2)
		draw_line(Vector2(16 * fx, -30), bobber, Color(1, 1, 1, 0.6), 1)
		draw_circle(bobber, 3, Color(1, 0.3, 0.3))

func _draw_weapon(bob: float) -> void:
	var wid: String = Game.st.get("weapon_id", "")
	var hand := Vector2(0, -4 + bob)
	var ang := aim.angle()
	if swing_t > 0 and Game.st["prof"]["kind"] == "melee":
		var k: float = 1.0 - swing_t / maxf(0.01, swing_dur)
		ang = swing_ang - swing_arc / 2 + swing_arc * k
	if spin_t > 0:
		ang = draw_t * 30.0
	var dir := Vector2(cos(ang), sin(ang))
	if wid == "":
		draw_circle(hand + dir * 6, 3, Color(0.95, 0.8, 0.65))
	else:
		var wt: String = DB.item(wid).get("weapon_type", "longsword")
		var wc: Color = DB.TIER_COLORS[clampi(Game.st["weapon_tier"], 1, 10)]
		Sprites.draw(self, "weapons/" + wt, hand + dir * 6, 0, Vector2(1, -1 if dir.x < 0 else 1), wc, ang)
	var sh := Game.equipped_inst("offhand")
	if not sh.is_empty():
		var sp := Vector2(-8 * (1.0 if aim.x >= 0 else -1.0), -2 + bob)
		Sprites.draw(self, "characters/shield", sp, 0, Vector2.ONE, DB.TIER_COLORS[clampi(sh["tier"], 1, 10)])

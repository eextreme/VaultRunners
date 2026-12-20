extends Node2D
## The Vault Hunter. WASD to move, mouse to aim, LMB attack, ability slots on RMB / Q / E / R / T,
## Space dodge, Shift sprint, F interact, 1-4 quick items.

const AOE = preload("res://scripts/entities/aoe.gd")
const Decor = preload("res://scripts/entities/decor.gd")

const Skills = preload("res://scripts/core/skills.gd")
const Infusions = preload("res://scripts/entities/infusions.gd")
const Chains = preload("res://scripts/core/chains.gd")
const SPELLS = Skills.SPELLS

var world
var radius := 11.0
var aim := Vector2.RIGHT
var move_dir := Vector2.ZERO
var atk_cd := 0.0
var cds: Dictionary = {}  # cooldowns by ability id
var potion_cd := 0.0
var dodge_t := 0.0
var dodge_dir := Vector2.ZERO
var invuln := 0.0
var swing_t := 0.0
var swing_dur := 0.2
var swing_ang := 0.0
var swing_arc := 1.5
var swing_rev := false
# attack chains
var chain_step := 0          # the step the next attack will use
var chain_t := 0.0           # time left to continue the chain
var chain_wid := "x"         # weapon the chain was started with
var last_chain: Dictionary = {}
var crit_bonus := 0.0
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
var dash_t := 0.0
var dash_dir := Vector2.ZERO
var dash_hit: Dictionary = {}
var momentum := 0
var momentum_t := 0.0
var shots := 0
var phoenix_cd := 0.0
var stoneskin_cd := 0.0
var net_swings := 0
var net_swing: Array = [0.0, 1.5, 50.0, Color(0.95, 0.95, 1.0)]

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
		if Game.knows(s):
			out.append(s)
	return out

func art_kind() -> String:
	## "melee", "ranged", or "magic" for wands and staves.
	var prof: Dictionary = Game.st.get("prof", {})
	if prof.get("magic", false):
		return "magic"
	return "ranged" if prof.get("kind", "melee") == "proj" else "melee"

func resolve_art(a: Dictionary) -> Dictionary:
	## Weapon Skill becomes the equipped weapon's own move.
	if a.get("id", "") != "weaponskill":
		return a
	match art_kind():
		"magic":
			return {"id": "arcaneburst", "name": "Arcane Burst", "kind": "art", "school": "", "lvl": 1, "mana": 15.0, "cd": 1.4}
		"ranged":
			return Skills.ability("volley")
	return Skills.ability("whirlwind")

func slot_ability(slot: String) -> Dictionary:
	var a := Skills.ability(Game.binds.get(slot, ""))
	if a.get("kind", "") == "art":
		var r := resolve_art(a)
		r["kind"] = "art"
		return r
	return a

func cd_of(id: String) -> float:
	return maxf(0.0, cds.get(id, 0.0))

func imbue_elem() -> String:
	## the most recently charged element tints weapon hits.
	return Game.infusion.back() if Game.infusion.size() > 0 else ""

func spell_cost(s: Dictionary) -> float:
	return s["cost"] * (1.0 + 0.03 * (Game.level - 1))

func _process(delta: float) -> void:
	draw_t += delta
	if dead or world == null:
		queue_redraw()
		return
	var st: Dictionary = Game.st
	atk_cd -= delta
	potion_cd -= delta
	invuln -= delta
	flash = max(0.0, flash - delta)
	combat_t -= delta
	phoenix_cd -= delta
	stoneskin_cd -= delta
	momentum_t -= delta
	if momentum_t <= 0:
		momentum = 0
	for k in cds.keys():
		cds[k] -= delta
	aim = (get_global_mouse_position() - global_position)
	if aim.length() < 1:
		aim = Vector2.RIGHT
	aim = aim.normalized()
	# --- input (in co-op the world keeps running while a window or the chat box is open)
	var can_act: bool = Game.main == null or Game.main.player_can_act()
	move_dir = Vector2(Input.get_axis("left", "right"), Input.get_axis("up", "down")) if can_act else Vector2.ZERO
	if move_dir.length() > 1:
		move_dir = move_dir.normalized()
	var speed: float = 165.0 * st.get("speed", 1.0)
	sprinting = can_act and Input.is_action_pressed("sprint") and move_dir.length() > 0.1 and Game.stamina > 1
	if sprinting:
		speed *= 1.45
		Game.stamina = max(0.0, Game.stamina - 16.0 * delta)
	if channel.size() > 0 or fishing.size() > 0:
		if move_dir.length() > 0.1:
			_cancel_channel("Interrupted.")
		speed = 0
	if dash_t > 0:
		_dash_tick(delta)
	elif dodge_t > 0:
		dodge_t -= delta
		position = world.move_circle(position, dodge_dir * 520.0 * delta, radius)
		world.fx_burst(position, Color(1, 1, 1, 0.4), 1, 10, 0.25)
	else:
		var p0 := position
		position = world.move_circle(position, move_dir * speed * delta, radius)
		if move_dir.length() > 0.1 and not Game.tut.steps_done():
			Game.tut.on_event("move", position.distance_to(p0))
			if sprinting:
				Game.tut.on_event("sprint", delta)
	if kbv.length() > 4:
		position = world.move_circle(position, kbv * delta, radius)
		kbv = kbv.lerp(Vector2.ZERO, min(1.0, delta * 9.0))
	if move_dir.length() > 0.1:
		walk += delta * (14.0 if sprinting else 10.0)
	var dodge_cost := 11.0 if Game.has_perk("zephyr") else 22.0
	if not can_act:
		_find_target()
	elif Input.is_action_just_pressed("dodge") and dodge_t <= 0 and dash_t <= 0 and Game.stamina >= dodge_cost:
		_dodge(dodge_cost)
	var ui_free: bool = can_act and (Game.main == null or not Game.main.mouse_over_ui())
	if can_act:
		_inputs(ui_free)
	_channel_tick(delta)
	_fishing_tick(delta)
	_regen_and_near(st, delta)

func _inputs(ui_free: bool) -> void:
	if Input.is_action_pressed("attack") and atk_cd <= 0 and dodge_t <= 0 and dash_t <= 0 and ui_free and channel.is_empty():
		_attack()
	if dodge_t <= 0 and dash_t <= 0:
		for sl in Skills.SLOTS:
			var act: String = "ab_" + sl[0]
			if sl[0] == "rmb" and not ui_free:
				continue
			if Input.is_action_pressed(act):
				use_slot(sl[0], Input.is_action_just_pressed(act))
	for i in 4:
		if Input.is_action_just_pressed("quick%d" % (i + 1)):
			_quick(i)
	_find_target()
	if Input.is_action_just_pressed("interact"):
		_interact()

func _regen_and_near(st: Dictionary, delta: float) -> void:
	# --- regen
	var regen: float = st.get("regen", 0.002)
	if Game.hunger <= 0:
		Game.hp = max(1.0, Game.hp - st["max_hp"] * 0.004 * delta)
	else:
		Game.hp = min(st["max_hp"], Game.hp + st["max_hp"] * regen * delta * (4.0 if combat_t <= 0 else 1.0))
	Game.mana = min(st["max_mana"], Game.mana + (1.5 + 0.015 * st["max_mana"]) * st.get("mana_regen", 1.0) * delta)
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
	chain_t = maxf(0.0, chain_t - delta)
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
	var crit: bool = randf() * 100.0 < st["crit"] + crit_bonus
	var amt := base * mult * m * randf_range(0.92, 1.08) * (1.75 if crit else 1.0)
	var phys: String = phys_override if phys_override != "" else prof["phys"]
	var elem: String = elem_override if elem_override != "" else st["elem"]
	var school := ""
	var imb := imbue_elem()
	if imb != "" and elem_override == "":
		elem = imb
	if magic or prof.get("magic", false):
		school = imb
	elif prof["kind"] == "proj":
		school = "ranged"
	else:
		school = "melee"
		amt *= 1.0 + 0.03 * momentum
	amt *= Game.school_mult(school)
	return {"amt": amt, "phys": phys, "elem": elem, "crit": crit, "kb": prof.get("kb", 100), "school": school}

func _spell_packet(s: Dictionary) -> Dictionary:
	var st: Dictionary = Game.st
	var crit: bool = randf() * 100.0 < st["crit"]
	var school: String = s.get("school", "")
	var amt: float = st["spell_power"] * s["mult"] * st["magic"] * randf_range(0.92, 1.08) * (1.75 if crit else 1.0) * Game.school_mult(school)
	return {"amt": amt, "phys": s["elem"], "elem": "", "crit": crit, "kb": 80, "pure": true, "school": school}

func _with(pk: Dictionary, extra: Dictionary) -> Dictionary:
	for k in extra:
		pk[k] = extra[k]
	return pk

func _attack() -> void:
	var st: Dictionary = Game.st
	var prof: Dictionary = st["prof"]
	combat_t = 4.0
	# --- attack chain: which step of this weapon's combo is this?
	var wid: String = st["weapon_id"]
	if wid != chain_wid or chain_t <= 0.0:
		chain_step = 0
		chain_wid = wid
	var chain: Array = Chains.chain_of(wid)
	chain_step = clampi(chain_step, 0, chain.size() - 1)
	var stp: Dictionary = chain[chain_step]
	var fin: bool = chain_step == chain.size() - 1
	last_chain = {"name": stp["name"], "step": chain_step, "size": chain.size(), "fin": fin}
	chain_step = 0 if fin else chain_step + 1
	var cd: float = prof["cd"] / st["aspd"] * float(stp.get("cd", 1.0))
	atk_cd = cd
	chain_t = cd + Chains.WINDOW
	Game.event("attack")
	var dmg: float = float(stp.get("dmg", 1.0))
	var extra: Dictionary = stp.get("fx", {}).duplicate()
	if stp.has("kb"):
		extra["kb"] = float(prof.get("kb", 100)) * float(stp["kb"])
	if fin:
		shake(3.0)
		world.fx_text(position + Vector2(0, -38), stp["name"], Color(1, 0.88, 0.5), 13)
	if prof["kind"] == "melee":
		var rng: float = float(prof["range"]) * float(stp.get("range", 1.0))
		var arc: float = deg_to_rad(float(stp["arc_deg"])) if stp.has("arc_deg") else deg_to_rad(prof["arc"]) * float(stp.get("arc", 1.0))
		arc = minf(arc, TAU)
		if stp.has("lunge"):
			position = world.move_circle(position, aim * float(stp["lunge"]), radius)
		swing_t = min(0.22 if arc < PI * 1.5 else 0.3, cd * 0.8)
		swing_dur = swing_t
		swing_ang = aim.angle()
		swing_arc = arc
		swing_rev = stp.get("rev", false)
		var elem: String = imbue_elem() if imbue_elem() != "" else st["elem"]
		var sc: Color = DB.ELEMENT_COLORS.get(elem, Color(1, 1, 1)) if elem != "" else Color(0.95, 0.95, 1.0)
		if fin:
			sc = sc.lerp(Color(1, 0.9, 0.55), 0.35)
		world.fx_slash(position, aim.angle(), arc, rng, sc)
		net_swings += 1
		net_swing = [aim.angle(), arc, rng, sc]
		crit_bonus = float(stp.get("critb", 0.0))
		_melee_hits(rng, arc, dmg, extra)
		crit_bonus = 0.0
		for i in range(1, int(stp.get("hits", 1))):
			get_tree().create_timer(0.09 * i).timeout.connect(_chain_rehit.bind(rng, arc, dmg * 0.6, extra, sc))
		if stp.has("shock"):
			var sp: Vector2 = position + aim * minf(rng * 0.7, 56.0)
			if not world.line_clear(position, sp):
				sp = position + aim * 12.0
			var sr: float = float(stp["shock"])
			world.fx_ring(sp, sr, Color(0.85, 0.7, 0.45), 0.35)
			world.fx_burst(sp, Color(0.6, 0.5, 0.35), 14, 160, 0.4)
			shake(5.0)
			for e in world.enemies_near(sp, sr):
				e.take_hit(_with(_packet(dmg * 0.6), extra.duplicate()), (e.position - sp).normalized())
		var rel := Game.take_infusion()
		if rel.size() > 0:
			var reach: float = minf(rng, 70.0)
			var o: Vector2 = position + aim * reach
			if not world.line_clear(position, o):
				o = position + aim * 16.0
			Infusions.release(self, rel, o, aim)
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
		var imb := imbue_elem()
		if imb != "":
			col = DB.ELEMENT_COLORS[imb]
		if stp.has("radius"):
			r = float(stp["radius"])
		if fin:
			col = col.lerp(Color(1, 0.92, 0.6), 0.3)
		var rel := Game.take_infusion()
		var n: int = int(stp.get("shots", 1))
		var spread: float = deg_to_rad(float(stp.get("spread", 0.0)))
		var mid: int = n / 2
		var steady := false
		if not magic:
			shots += 1
			steady = shots % 4 == 0 and Game.has_perk("steadyaim")
		for i in n:
			var dir: Vector2 = aim.rotated((i - (n - 1) * 0.5) * spread)
			var pk := _with(_packet(dmg), extra.duplicate())
			var pierce: int = int(prof.get("pierce", 0)) + int(stp.get("pierce", 0))
			var scol := col
			if steady and i == mid:
				if not pk["crit"]:
					pk["amt"] *= 1.75
					pk["crit"] = true
				pierce += 2
				scol = Color(1, 0.9, 0.4)
				world.fx_ring(position + aim * 14, 14, scol, 0.25)
			var shot := {"pos": position + dir * 14, "vel": dir * float(prof["speed"]) * float(stp.get("speed", 1.0)), "team": "player", "packet": pk,
				"pierce": pierce, "splash": float(prof.get("splash", 0.0)) * float(stp.get("splash", 1.0)), "life": prof.get("life", 1.0), "style": style, "color": scol, "radius": r}
			if rel.size() > 0 and i == mid:
				# an infused shot flies as a glowing orb and releases the infusion where it lands
				shot["style"] = "magic"
				shot["color"] = Infusions.color_of(rel["key"])
				shot["radius"] = 8.0
				shot["pierce"] = 0
				shot["splash"] = 0.0
				shot["life"] = maxf(0.6, prof.get("life", 1.0))
				shot["on_impact"] = _release_at.bind(rel)
			world.spawn_projectile(shot)
		swing_t = 0.12
		swing_dur = 0.12

func _chain_rehit(rng: float, arc: float, mult: float, extra: Dictionary, col: Color) -> void:
	## the extra strikes of a multi-hit chain step (dagger Flurry).
	if dead or world == null or not is_inside_tree():
		return
	swing_t = 0.1
	swing_dur = 0.1
	swing_rev = not swing_rev
	world.fx_slash(position, aim.angle(), arc, rng, col)
	_melee_hits(rng, arc, mult, extra.duplicate())

func _release_at(p: Vector2, dir: Vector2, rel: Dictionary) -> void:
	if is_instance_valid(self) and world != null:
		Infusions.release(self, rel, p, dir)

func _melee_hits(rng: float, arc: float, mult: float, extra: Dictionary = {}) -> void:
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
		e.take_hit(_with(_packet(mult), extra), d.normalized())
		hit_any = true
	for n in world.interactables.duplicate():
		if is_instance_valid(n) and n.has_method("hit_by_attack") and n.position.distance_to(position) < rng + 10:
			n.hit_by_attack()
	if hit_any:
		shake(2.5)
		if Game.has_perk("momentum"):
			momentum = mini(10, momentum + 1)
			momentum_t = 2.0

func use_slot(slot: String, loud: bool = true) -> void:
	## fire whatever is bound to a slot (RMB, Q, E, R, T).
	var a := slot_ability(slot)
	if a.is_empty():
		if loud:
			_nope("Nothing bound: press K")
		return
	if not Game.knows(a) and a["id"] != "arcaneburst":
		if loud:
			_nope("%s is locked" % a["name"])
		return
	if cd_of(a["id"]) > 0:
		return
	if a["kind"] == "spell":
		_cast_spell(a, loud)
	else:
		_use_art(a, loud)

func _use_art(art: Dictionary, loud: bool = true) -> void:
	var st: Dictionary = Game.st
	var prof: Dictionary = st["prof"]
	var need: String = art.get("school", "")
	if need in ["melee", "ranged"] and art_kind() != need:
		if loud:
			_nope("%s needs a %s weapon" % [art["name"], "melee" if need == "melee" else "bow or crossbow"])
		return
	combat_t = 4.0
	if art["id"] == "arcaneburst":
		var cost := 15.0 * (1.0 + 0.03 * (Game.level - 1))
		if Game.mana < cost:
			if loud:
				_nope("Not enough mana")
			return
		Game.mana -= cost
		cds[art["id"]] = 1.4
		var p := _cursor(320)
		var a = AOE.new()
		a.world = world
		a.team = "player"
		a.position = p
		a.radius = 72.0
		a.delay = 0.25
		a.packet = _packet(1.8, true)
		a.color = DB.ELEMENT_COLORS.get(a.packet["elem"] if a.packet["elem"] != "" else prof["phys"], Color(0.8, 0.5, 1))
		world.fxl.add_child(a)
		return
	if Game.stamina < art["sta"]:
		if loud:
			_nope("Not enough stamina")
		return
	Game.stamina -= art["sta"]
	cds[art["id"]] = art["cd"]
	var bow_style := "bolt" if DB.item(st["weapon_id"]).get("weapon_type", "") == "crossbow" else "arrow"
	match art["id"]:
		"volley":
			for i in 5:
				var a := aim.angle() + lerpf(-0.32, 0.32, i / 4.0)
				var v := Vector2(cos(a), sin(a))
				world.spawn_projectile({"pos": position + v * 14, "vel": v * prof["speed"], "team": "player", "packet": _packet(0.8),
					"pierce": prof.get("pierce", 0), "life": prof.get("life", 1.0), "style": bow_style, "color": Color(0.9, 0.85, 0.7), "radius": 4.0})
		"rain":
			var a = AOE.new()
			a.world = world
			a.team = "player"
			a.position = _cursor(340)
			a.radius = 85.0
			a.dot = true
			a.dot_life = 2.4
			a.tick_rate = 0.3
			a.look = "arrows"
			a.packet = _with(_packet(0.55), {"xpk": 0.4, "kb": 20})
			a.color = Color(0.9, 0.85, 0.7)
			world.fxl.add_child(a)
		"pierceshot":
			world.spawn_projectile({"pos": position + aim * 14, "vel": aim * 1300.0, "team": "player", "packet": _packet(3.5),
				"pierce": 99, "life": 0.7, "style": bow_style, "color": Color(1, 0.95, 0.7), "radius": 6.0})
			world.fx_ring(position + aim * 16, 18, Color(1, 0.95, 0.7), 0.25)
			kbv -= aim * 160
			shake(3.0)
		"whirlwind":
			spin_t = 0.35
			var rng: float = prof["range"] * 1.15
			world.fx_ring(position, rng, Color(1, 1, 1), 0.3)
			world.fx_slash(position, 0, TAU, rng, Color(0.95, 0.95, 1.0))
			_melee_hits(rng, TAU, 1.4)
		"dashstrike":
			dash_t = 0.2
			dash_dir = aim
			dash_hit = {}
			invuln = maxf(invuln, 0.3)
			_cancel_channel("")
		"sunder":
			var rng2: float = prof["range"] * 1.25
			swing_t = 0.3
			swing_dur = 0.3
			swing_ang = aim.angle()
			swing_arc = deg_to_rad(70)
			world.fx_slash(position, aim.angle(), deg_to_rad(70), rng2, Skills.color("earth"))
			world.fx_burst(position + aim * rng2 * 0.7, Skills.color("earth"), 14, 160)
			_melee_hits(rng2, deg_to_rad(70), 2.8, {"stun": 1.2, "sunder": 5.0, "kb": 260})
			shake(6.0)

func _dash_tick(delta: float) -> void:
	dash_t -= delta
	var before := position
	position = world.move_circle(position, dash_dir * 950.0 * delta, radius)
	world.fx_burst(position, Color(0.95, 0.95, 1.0, 0.5), 2, 30, 0.25)
	for e in world.enemies_near(position, 30):
		if not dash_hit.has(e):
			dash_hit[e] = true
			e.take_hit(_packet(1.6), dash_dir.orthogonal() * (1.0 if randf() < 0.5 else -1.0))
			world.fx_slash(e.position, dash_dir.angle(), 1.2, 30, Color(0.95, 0.95, 1.0))
			shake(2.0)
	if position.distance_to(before) < 1.0:
		dash_t = 0.0
	if dash_t <= 0 and dash_hit.size() > 0 and Game.has_perk("momentum"):
		momentum = mini(10, momentum + dash_hit.size())
		momentum_t = 2.0

func _dodge(cost: float) -> void:
	var zephyr := Game.has_perk("zephyr")
	Game.stamina -= cost
	Game.event("dodge")
	dodge_t = 0.26 if zephyr else 0.2
	invuln = 0.36 if zephyr else 0.3
	dodge_dir = move_dir if move_dir.length() > 0.1 else aim
	_cancel_channel("")
	if Game.has_perk("eyestorm"):
		var col := Skills.color("wind")
		world.fx_ring(position, 100, col, 0.35)
		for e in world.enemies_near(position, 100):
			e.take_hit(_with(_spell_packet({"elem": "wind", "mult": 0.4, "school": "wind"}), {"kb": 420, "interrupt": true, "xpk": 0.5}), (e.position - position).normalized())

func _cursor(max_d: float) -> Vector2:
	var mp := get_global_mouse_position()
	return mp if mp.distance_to(position) < max_d else position + aim * max_d

func _nope(t: String) -> void:
	world.fx_text(position + Vector2(0, -30), t, Color(0.6, 0.7, 1.0), 12)

func _cast_spell(s: Dictionary, loud: bool = true) -> void:
	if cd_of(s["id"]) > 0:
		return
	var cost := spell_cost(s)
	if Game.mana < cost:
		if loud:
			_nope("Not enough mana")
		return
	Game.mana -= cost
	cds[s["id"]] = s["cd"]
	combat_t = 4.0
	Game.event("cast", s["id"])
	if s["school"] in Skills.ELEMENTS:
		Game.infuse(s["school"])
	var col: Color = DB.ELEMENT_COLORS[s["elem"]]
	var mp := get_global_mouse_position()
	if s["school"] != "":
		Game.train(s["school"], 8.0 if s.get("support", false) else 1.0)
	match s["id"]:
		"firebolt":
			world.spawn_projectile({"pos": position + aim * 14, "vel": aim * 560.0, "team": "player", "packet": _spell_packet(s),
				"life": 1.0, "style": "fire", "color": col, "radius": 7.0, "splash": 40.0})
		"frostnova":
			for e in world.enemies_near(position, 130):
				e.take_hit(_with(_spell_packet(s), {"soak": 4.0}), (e.position - position).normalized())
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
		"stoneshard":
			world.spawn_projectile({"pos": position + aim * 14, "vel": aim * 380.0, "team": "player", "packet": _with(_spell_packet(s), {"kb": 380}),
				"pierce": 1, "life": 1.2, "style": "rock", "color": col, "radius": 8.0})
		"waterjet":
			for i in 3:
				var ang := aim.angle() + (i - 1) * 0.1
				var v := Vector2(cos(ang), sin(ang))
				world.spawn_projectile({"pos": position + v * (12 + i * 6), "vel": v * 620.0, "team": "player", "packet": _spell_packet(s),
					"life": 0.55, "style": "magic", "color": col, "radius": 5.0})
		"gust":
			world.fx_slash(position, aim.angle(), deg_to_rad(100), 150, col)
			world.fx_burst(position + aim * 40, col, 14, 260, 0.35)
			for e in world.enemies_near(position, 150):
				var d: Vector2 = e.position - position
				if abs(wrapf(d.angle() - aim.angle(), -PI, PI)) < 0.9 and world.line_clear(position, e.position):
					e.take_hit(_with(_spell_packet(s), {"kb": 520, "interrupt": true}), d.normalized())
		"firewall":
			var c := _cursor(300)
			var perp := aim.orthogonal()
			var a = AOE.new()
			a.world = world
			a.team = "player"
			a.position = c - perp * 95
			a.is_line = true
			a.line_to = perp * 190
			a.width = 34.0
			a.dot = true
			a.dot_life = 4.0
			a.look = "flames"
			a.packet = _with(_spell_packet(s), {"xpk": 0.35, "kb": 0})
			a.color = col
			world.fxl.add_child(a)
		"spikes":
			for i in 7:
				var p: Vector2 = position + aim * (40 + i * 36)
				if world.blocked_px(p, true):
					break
				var a = AOE.new()
				a.world = world
				a.team = "player"
				a.position = p
				a.radius = 30.0
				a.delay = 0.12 + i * 0.05
				a.look = "spikes"
				a.packet = _with(_spell_packet(s), {"root": 1.5, "kb": 0, "xpk": 0.6})
				a.color = col
				world.fxl.add_child(a)
		"healtide":
			Game.add_buff({"key": "healtide", "name": "Healing Tide", "dur": 5.0, "hps": Game.st["max_hp"] * 0.06 * Game.school_mult("water")})
			fx_heal(col)
		"tailwind":
			Game.add_buff({"key": "tailwind", "name": "Tailwind", "dur": 6.0, "speed": 0.35, "aspd": 0.25})
			world.fx_ring(position, 40, col, 0.4)
			world.fx_burst(position, col, 16, 200, 0.4)
		"meteor":
			var a = AOE.new()
			a.world = world
			a.team = "player"
			a.position = _cursor(360)
			a.radius = 95.0
			a.delay = 1.0
			a.packet = _with(_spell_packet(s), {"kb": 300})
			a.color = col
			a.ground = {"radius": 70.0, "dot_life": 3.0, "look": "flames", "color": col, "packet": _with(_spell_packet(_with(s.duplicate(), {"mult": 0.25})), {"xpk": 0.3, "kb": 0})}
			world.fxl.add_child(a)
		"quake":
			world.fx_ring(position, 150, col, 0.45)
			world.fx_ring(position, 90, col, 0.3)
			world.fx_burst(position, col, 30, 260, 0.5)
			shake(9.0)
			for e in world.enemies_near(position, 150):
				e.take_hit(_with(_spell_packet(s), {"stun": 1.5, "kb": 160}), (e.position - position).normalized())
		"maelstrom":
			var a = AOE.new()
			a.world = world
			a.team = "player"
			a.position = _cursor(360)
			a.radius = 95.0
			a.dot = true
			a.dot_life = 4.0
			a.pull = 110.0
			a.look = "whirl"
			a.packet = _with(_spell_packet(s), {"soak": 4.0, "xpk": 0.35, "kb": 0})
			a.color = col
			world.fxl.add_child(a)
		"cyclone":
			var a = AOE.new()
			a.world = world
			a.team = "player"
			a.position = position + aim * 30
			a.vel = aim * 150.0
			a.radius = 55.0
			a.dot = true
			a.dot_life = 3.5
			a.tick_rate = 0.3
			a.pull = 160.0
			a.look = "whirl"
			a.packet = _with(_spell_packet(s), {"interrupt": true, "xpk": 0.3, "kb": 0})
			a.color = col
			world.fxl.add_child(a)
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
		"color": DB.ELEMENT_COLORS.get(elem, Color(1, 0.5, 0.2)), "packet": {"amt": amt * Game.school_mult("ranged"), "phys": elem, "elem": "", "crit": false, "kb": 200, "pure": true, "school": "ranged"}})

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
	final *= 1.0 - st.get("dr", 0.0)
	final = max(1.0, final)
	Game.hp -= final
	if Game.hp <= 0 and phoenix_cd <= 0 and Game.has_perk("phoenix"):
		phoenix_cd = 180.0
		Game.hp = st["max_hp"] * 0.4
		invuln = 1.0
		var fc := Skills.color("fire")
		world.fx_text(position + Vector2(0, -44), "PHOENIX HEART", fc, 18)
		world.fx_ring(position, 150, fc, 0.6)
		world.fx_anim(position, "vfx/explosion", fc, 2.4)
		for e in world.enemies_near(position, 150):
			e.take_hit(_spell_packet({"elem": "fire", "mult": 2.5, "school": "fire"}), (e.position - position).normalized())
	elif Game.hp > 0 and Game.hp < st["max_hp"] * 0.3 and stoneskin_cd <= 0 and Game.has_perk("stoneskin"):
		stoneskin_cd = 60.0
		Game.add_buff({"key": "stoneskin", "name": "Stoneskin", "dur": 6.0, "dr": 0.5})
		world.fx_text(position + Vector2(0, -44), "STONESKIN", Skills.color("earth"), 16)
		world.fx_ring(position, 34, Skills.color("earth"), 0.5)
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

func net_state() -> Dictionary:
	## what the other hunters in a co-op session see of this one.
	var fl := 0
	if dodge_t > 0 or dash_t > 0:
		fl |= 1
	if flash > 0:
		fl |= 2
	if dead:
		fl |= 4
	var s := {"x": position.x, "y": position.y, "ax": aim.x, "ay": aim.y, "mv": move_dir.length() > 0.1 or dodge_t > 0,
		"fl": fl, "hp": Game.hp / maxf(1.0, Game.st.get("max_hp", 100.0)), "lv": Game.level,
		"sw": net_swings, "sa": net_swing[0], "sr": net_swing[1], "sg": net_swing[2], "sc": net_swing[3]}
	var bi := Game.equipped_inst("body")
	var hi := Game.equipped_inst("head")
	var oi := Game.equipped_inst("offhand")
	var wid: String = Game.st.get("weapon_id", "")
	s["look"] = {"wt": DB.item(wid).get("weapon_type", "longsword") if wid != "" else "", "wti": int(Game.st.get("weapon_tier", 1)),
		"bt": int(bi.get("tier", 0)), "ht": int(hi.get("tier", 0)), "ot": int(oi.get("tier", 0)),
		"kind": "melee" if Game.st.get("prof", {}).get("kind", "melee") == "melee" else "proj"}
	return s

func fx_skill_up(school: String, lv: int) -> void:
	if world == null:
		return
	var c := Skills.color(school)
	world.fx_text(position + Vector2(0, -48), "%s %d!" % [Skills.school_name(school), lv], c, 18)
	world.fx_ring(position, 44, c, 0.6)
	world.fx_burst(position, c, 20, 160, 0.6)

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
		Game.event("quick", id)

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
		return "[F] Reel in!" if fishing.get("bite", false) else "Fishing... wait for a bite"
	if channel.size() > 0:
		return ""
	if target != null and is_instance_valid(target):
		return target.get_prompt()
	var wp := _water_point()
	if wp != Vector2.INF:
		return "[F] Fish (%s)" % world.location_at(wp)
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
	Game.event("fish", pick)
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
	var inf: Array = Game.infusion
	if inf.size() > 0:
		var ready := Game.infusion_ready().size() > 0
		for i in inf.size():
			var a := draw_t * 2.4 + TAU * i / inf.size()
			var op := Vector2(cos(a) * 17.0, -6.0 + sin(a) * 7.0)
			var oc: Color = DB.ELEMENT_COLORS[inf[i]]
			draw_circle(op, 5.0 if ready else 4.0, Color(oc, 0.35))
			draw_circle(op, 3.0, oc.lightened(0.2))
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
		if swing_rev:
			k = 1.0 - k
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

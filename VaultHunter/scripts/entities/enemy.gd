extends Node2D
## Creatures, elites, guardians and rare bosses.

const AOE = preload("res://scripts/entities/aoe.gd")
const Spawns = preload("res://scripts/core/spawns.gd")

var world
var cfg: Dictionary = {}
var ename := ""
var level := 1
var max_hp := 40.0
var hp := 40.0
var dmg := 8.0
var speed := 80.0
var radius := 12.0
var weak: Array = []
var resist: Array = []
var arch := "melee"
var shape := "beast"
var col := Color.RED
var elite := false
var named := false
var boss := false
var rare := false
var passive := false
var dead := false
var state := "idle"
var st_t := 0.0
var atk_cd := 1.0
var aggro_r := 240.0
var aggroed := false
var home := Vector2.ZERO
var wander_to := Vector2.ZERO
var face := Vector2.RIGHT
var flash := 0.0
var kb := Vector2.ZERO
var burn := 0.0
var burn_dps := 0.0
var poison := 0.0
var poison_dps := 0.0
var chill := 0.0
var soak := 0.0
var stun := 0.0
var root := 0.0
var sunder := 0.0
var mark := 0.0
var last_school := ""
var anim := 0.0
var lunge := Vector2.ZERO
var hit_done := false
var patterns: Array = []
var pat_i := 0
var phase := 1
var true_form := false
var cur_pattern := ""
var pat_data: Dictionary = {}
var death_t := 0.0
var show_hp_t := 0.0
var dot_tick := 0.0
var hurt_timer := 0.0
# co-op: see scripts/net/net.gd
var net_id := 0
var net_puppet := false   # true when another hunter's game runs this creature
var net_pos := Vector2.ZERO
var last_hitter := 0      # peer id of whoever hit it last (for kill credit)
var tgt = null            # the hunter it is after: the local one or a remote avatar

const SNAP_N := 10
const NET_PERKS := ["undertow", "aftershock", "executioner", "kindling", "huntersmark"]

func configure(c: Dictionary) -> void:
	cfg = c
	ename = c["name"]
	level = c["level"]
	max_hp = c["hp"]
	hp = max_hp
	dmg = c["dmg"]
	speed = c["speed"]
	radius = c["radius"]
	weak = c["weak"]
	resist = c["resist"]
	arch = c["arch"]
	shape = c["shape"]
	col = c["color"]
	elite = c.get("elite", false)
	named = c.get("named", false)
	boss = c.get("boss", false)
	rare = c.get("rare", false)
	passive = arch == "passive"
	patterns = c.get("patterns", [])
	true_form = c.get("true_form", false)
	if boss:
		aggro_r = 330.0
	anim = randf() * 10.0

func _ready() -> void:
	home = position
	wander_to = position

func _process(delta: float) -> void:
	if dead:
		death_t += delta
		if unit != "" and Sprites.has(unit + "/death"):
			# play the unit's death animation, then fade
			var dl := Sprites.duration(unit + "/death") + 0.25
			modulate.a = clampf((dl - death_t) / 0.35, 0.0, 1.0)
			queue_redraw()
			if death_t > dl:
				queue_free()
			return
		modulate.a = 1.0 - death_t / 0.35
		scale = Vector2.ONE * (1.0 + death_t)
		if death_t > 0.35:
			queue_free()
		return
	if net_puppet:
		_puppet_tick(delta)
		return
	var pl = _pick_target()
	tgt = pl
	if pl == null:
		return
	var to_pl: Vector2 = pl.position - position
	var dist := to_pl.length()
	if dist > 1300 and not boss:
		return # sleep when far away
	anim += delta
	flash = max(0.0, flash - delta)
	show_hp_t = max(0.0, show_hp_t - delta)
	atk_cd -= delta
	hurt_timer -= delta
	var slow := 0.5 if chill > 0 else (0.7 if soak > 0 else 1.0)
	chill = max(0.0, chill - delta)
	soak = maxf(0.0, soak - delta)
	root = maxf(0.0, root - delta)
	sunder = maxf(0.0, sunder - delta)
	mark = maxf(0.0, mark - delta)
	_tick_dots(delta)
	if dead:
		return
	if kb.length() > 5:
		if root <= 0:
			position = world.move_circle(position, kb * delta, radius)
		kb = kb.lerp(Vector2.ZERO, min(1.0, delta * 10.0))
	if stun > 0:
		stun -= delta
		if state in ["windup", "lunge"]:
			state = "recover"
			st_t = 0.2
		queue_redraw()
		return
	if pl.dead:
		state = "idle"
	if not aggroed and not passive and dist < aggro_r and not pl.dead:
		aggroed = true
		if boss and Game.main:
			Game.main.set_boss(self)
	if passive:
		_passive(delta, to_pl, dist)
	elif aggroed and not pl.dead:
		if boss:
			_boss_ai(delta, to_pl, dist, slow)
		else:
			_fight(delta, to_pl, dist, slow)
	else:
		_wander(delta)
	_separate(delta)
	queue_redraw()

func _pick_target():
	## the nearest hunter still standing: this game's own, or another player's avatar.
	var best = Game.player
	if not Net.online or world == null:
		return best
	var bd := INF if (best == null or best.dead) else position.distance_to(best.position)
	for av in Net.targets_in(world):
		var d := position.distance_to(av.position)
		if d < bd:
			bd = d
			best = av
	return best

func _tick_dots(delta: float) -> void:
	if burn <= 0 and poison <= 0:
		return
	dot_tick -= delta
	if burn > 0:
		burn -= delta
	if poison > 0:
		poison -= delta
	if dot_tick <= 0:
		dot_tick = 0.5
		var d := 0.0
		if burn > 0:
			d += burn_dps * 0.5
		if poison > 0:
			d += poison_dps * 0.5
		if d > 0:
			hp -= d
			var dc := Color(1, 0.6, 0.2) if burn > 0 else Color(0.5, 1, 0.3)
			world.fx_text(position + Vector2(0, -radius - 8), str(int(d)), dc, 12)
			if Net.online:
				Net.send_event("hit", net_id, [str(int(d)), dc, 12, "", hp, false])
			if hp <= 0:
				_die()

func _move(v: Vector2, delta: float) -> void:
	if v.length() > 0.01:
		face = v.normalized()
	if root > 0:
		return
	position = world.move_circle(position, v * delta, radius)

func _wander(delta: float) -> void:
	st_t -= delta
	if st_t <= 0:
		st_t = randf_range(1.5, 4.0)
		var a := randf() * TAU
		wander_to = home + Vector2(cos(a), sin(a)) * randf_range(20, 110)
	var d := wander_to - position
	if d.length() > 6:
		_move(d.normalized() * speed * 0.35, delta)

func _passive(delta: float, to_pl: Vector2, dist: float) -> void:
	if hurt_timer > 0 or dist < 110:
		_move(-to_pl.normalized() * speed * 1.2, delta)
	else:
		_wander(delta)

func _separate(delta: float) -> void:
	var i := 0
	for o in world.enemies:
		i += 1
		if i > 60:
			break
		if o == self or not is_instance_valid(o) or o.dead:
			continue
		var d: Vector2 = position - o.position
		var min_d: float = radius + o.radius
		if d.length() < min_d and d.length() > 0.1:
			position = world.move_circle(position, d.normalized() * (min_d - d.length()) * 0.5 * min(1.0, delta * 10.0), radius)

# ------------------------------------------------------------------ regular combat
func _fight(delta: float, to_pl: Vector2, dist: float, slow: float) -> void:
	var dir := to_pl.normalized()
	match state:
		"windup":
			st_t -= delta
			face = dir if arch != "charger" else face
			if st_t <= 0:
				_release(dir)
			return
		"lunge":
			st_t -= delta
			_move(lunge * slow, delta)
			var pl = tgt
			if not hit_done and position.distance_to(pl.position) < radius + pl.radius + 6:
				hit_done = true
				pl.take_hit(dmg, level)
				pl.knock(lunge.normalized() * 260)
			if st_t <= 0:
				state = "recover"
				st_t = 0.45
			return
		"recover":
			st_t -= delta
			if st_t <= 0:
				state = "chase"
			return
	state = "chase"
	match arch:
		"ranged", "caster":
			var want := 210.0
			if dist > want + 40 or not world.line_clear(position, tgt.position):
				_move(dir * speed * slow, delta)
			elif dist < want - 60:
				_move(-dir * speed * slow * 0.8, delta)
			else:
				_move(dir.orthogonal() * speed * 0.4 * slow * (1.0 if int(anim) % 4 < 2 else -1.0), delta)
			if atk_cd <= 0 and dist < 360 and world.line_clear(position, tgt.position):
				_start_windup(0.45 if arch == "ranged" else 0.6)
		"tank":
			if dist > radius + 40:
				_move(dir * speed * slow, delta)
			if atk_cd <= 0 and dist < 90:
				_start_windup(0.75)
		"charger":
			if dist > 140:
				_move(dir * speed * slow, delta)
			elif dist < 70:
				_move(-dir * speed * slow * 0.5, delta)
			if atk_cd <= 0 and dist < 260:
				face = dir
				_start_windup(0.6)
		_:
			if dist > radius + tgt.radius + 18:
				_move(dir * speed * slow, delta)
			if atk_cd <= 0 and dist < radius + 50:
				_start_windup(0.42 if arch == "melee" else 0.3)

func _start_windup(t: float) -> void:
	state = "windup"
	st_t = t
	if elite:
		st_t *= 0.85

func _release(dir: Vector2) -> void:
	hit_done = false
	match arch:
		"ranged":
			_shoot(dir, 1, 0.0, 300.0)
			atk_cd = randf_range(1.4, 2.0)
			state = "recover"
			st_t = 0.2
		"caster":
			_shoot(dir, 3, 0.35, 200.0)
			atk_cd = randf_range(2.0, 2.8)
			state = "recover"
			st_t = 0.3
		"tank":
			world.enemy_aoe({"pos": position, "radius": 78.0, "delay": 0.01, "dmg": dmg, "level": level, "color": col})
			atk_cd = randf_range(1.8, 2.4)
			state = "recover"
			st_t = 0.5
		"charger":
			lunge = face * 420.0
			state = "lunge"
			st_t = 0.5
			atk_cd = randf_range(2.0, 2.8)
		_:
			lunge = dir * 300.0
			state = "lunge"
			st_t = 0.14
			atk_cd = randf_range(0.9, 1.4) * (0.7 if arch == "fast" else 1.0)

func _shoot(dir: Vector2, n: int, spread: float, spd: float, d_mult: float = 1.0, style: String = "orb", r: float = 6.0) -> void:
	for i in n:
		var a := dir.angle() + (0.0 if n == 1 else lerpf(-spread, spread, float(i) / (n - 1)))
		world.spawn_projectile({"pos": position + Vector2(cos(a), sin(a)) * radius, "vel": Vector2(cos(a), sin(a)) * spd,
			"team": "enemy", "dmg": dmg * d_mult, "level": level, "color": col.lightened(0.3), "style": style, "radius": r, "life": 3.0})

# ------------------------------------------------------------------ boss combat
func _boss_ai(delta: float, to_pl: Vector2, dist: float, slow: float) -> void:
	var dir := to_pl.normalized()
	var spd_mult := 1.25 if phase == 2 else 1.0
	if cur_pattern == "":
		if dist > 110:
			_move(dir * speed * slow * spd_mult, delta)
		elif dist < 60:
			_move(-dir * speed * 0.5, delta)
		# contact damage
		if dist < radius + tgt.radius and atk_cd < 0.5:
			tgt.take_hit(dmg * 0.6, level)
			tgt.knock(dir * 300)
		if atk_cd <= 0:
			var pool := patterns.duplicate()
			if phase == 2 and cfg.has("phase2"):
				pool.append(cfg["phase2"])
			cur_pattern = pool[pat_i % pool.size()]
			pat_i += 1
			pat_data = {"t": 0.0, "n": 0}
			_pattern_start(cur_pattern, dir)
		return
	pat_data["t"] += delta
	_pattern_tick(cur_pattern, delta, dir, dist)

func _pattern_end(cd: float) -> void:
	cur_pattern = ""
	atk_cd = cd * (0.75 if phase == 2 else 1.0)

func _aoe(p: Vector2, r: float, delay: float, d_mult: float = 1.0) -> void:
	world.enemy_aoe({"pos": p, "radius": r, "delay": delay, "dmg": dmg * d_mult, "level": level, "color": Color(1, 0.25, 0.2).lerp(col, 0.3)})

func _pattern_start(p: String, dir: Vector2) -> void:
	match p:
		"slam":
			_aoe(position, 120.0, 0.9, 1.3)
		"charge":
			pat_data["dir"] = dir
			world.enemy_aoe({"pos": position, "is_line": true, "line_to": dir * 380, "width": radius * 2, "delay": 0.75, "dmg": 0.0, "level": level, "color": Color(1, 0.3, 0.2)})
		"rain":
			for i in 5 + phase:
				var off := Vector2(randf_range(-110, 110), randf_range(-110, 110)) if i > 0 else Vector2.ZERO
				_aoe(tgt.position + off, 54.0, 0.9 + i * 0.12, 0.9)
		"summon":
			if cfg.has("minion"):
				var count := 2 + phase
				for i in count:
					var a := TAU * i / count
					var e = world.spawn_enemy(cfg["minion"], position + Vector2(cos(a), sin(a)) * (radius + 40))
					e.aggroed = true
			world.fx_ring(position, 90, col, 0.5)

func _pattern_tick(p: String, delta: float, dir: Vector2, dist: float) -> void:
	var t: float = pat_data["t"]
	match p:
		"burst":
			if t > 0.6 and pat_data["n"] < (2 if phase == 1 else 3):
				pat_data["n"] += 1
				pat_data["t"] = 0.3
				var n := 14 + 4 * phase
				var off := randf() * TAU
				for i in n:
					var a := off + TAU * i / n
					world.spawn_projectile({"pos": position, "vel": Vector2(cos(a), sin(a)) * 170.0, "team": "enemy", "dmg": dmg * 0.7,
						"level": level, "color": col.lightened(0.4), "style": "orb", "radius": 7.0, "life": 4.0})
			elif pat_data["n"] >= (2 if phase == 1 else 3):
				_pattern_end(1.4)
		"aimed":
			if t > 0.45:
				pat_data["t"] = 0.0
				pat_data["n"] += 1
				_shoot(dir, 3 + phase * 2, 0.45, 260.0, 0.8, "orb", 7.0)
				if pat_data["n"] >= 3:
					_pattern_end(1.2)
		"slam":
			if t > 1.0:
				_pattern_end(1.3)
		"charge":
			if t > 0.75 and t < 1.6:
				var d: Vector2 = pat_data["dir"]
				_move(d * 480.0, delta)
				if position.distance_to(tgt.position) < radius + tgt.radius + 4 and not pat_data.has("hit"):
					pat_data["hit"] = true
					tgt.take_hit(dmg * 1.4, level)
					tgt.knock(d * 420)
			elif t >= 1.6:
				_pattern_end(1.2)
		"rain":
			if t > 1.8:
				_pattern_end(1.4)
		"summon":
			if t > 0.8:
				_pattern_end(2.5)
		"spiral":
			pat_data["acc"] = pat_data.get("acc", 0.0) + delta
			while pat_data["acc"] > 0.07:
				pat_data["acc"] -= 0.07
				pat_data["n"] += 1
				for k in 3:
					var a: float = pat_data["n"] * 0.38 + TAU * k / 3.0
					world.spawn_projectile({"pos": position, "vel": Vector2(cos(a), sin(a)) * 160.0, "team": "enemy", "dmg": dmg * 0.55,
						"level": level, "color": Color(1, 0.5, 0.9).lerp(col, 0.4), "style": "orb", "radius": 6.0, "life": 4.0})
			if t > 2.2:
				_pattern_end(1.6)
		_:
			_pattern_end(1.0)

# ------------------------------------------------------------------ damage
func _status_k() -> float:
	## how long crowd control lasts on this creature.
	return 0.35 if boss else (0.7 if elite else 1.0)

func _perk(packet: Dictionary, id: String) -> bool:
	## perks belong to whoever landed the hit, which may be another player.
	if packet.has("perks"):
		return id in packet["perks"]
	return Game.has_perk(id)

func take_hit(packet: Dictionary, dir: Vector2) -> void:
	if dead:
		return
	if net_puppet:
		_puppet_hit(packet, dir)
		return
	var remote: int = int(packet.get("remote", 0))
	last_hitter = remote if remote != 0 else Net.my_id()
	var amt: float = packet.get("amt", 1.0)
	var phys: String = packet.get("phys", "slash")
	var elem: String = packet.get("elem", "")
	var school: String = packet.get("school", "")
	var crit: bool = packet.get("crit", false)
	# the element that decides status effects and combos
	var se: String = elem if elem != "" else (phys if packet.get("pure", false) else "")
	var is_fire := se == "fire"
	var is_wind := se in ["wind", "lightning"]
	var is_earth := se == "earth"
	# --- status and passive modifiers
	if mark > 0:
		amt *= 1.2
	if soak > 0 and _perk(packet, "undertow"):
		amt *= 1.15
	if sunder > 0 and school in ["melee", "ranged"]:
		amt *= 1.2
	if school == "earth" and (stun > 0 or root > 0) and _perk(packet, "aftershock"):
		amt *= 1.5
	if school == "melee" and hp < max_hp * 0.25 and _perk(packet, "executioner"):
		amt *= 2.0
	# --- elemental combos
	var combo := ""
	var steam := false
	var magma := false
	if not packet.get("combo", false):
		if is_fire and soak > 0:
			combo = "Steam"
			steam = true
			soak = 0.0
		elif is_wind and soak > 0:
			combo = "Conduct"
			amt *= 1.3
			stun = maxf(stun, 0.6 * _status_k())
		elif is_earth and soak > 0:
			combo = "Mudlock"
			root = maxf(root, 1.6 * _status_k())
		if is_wind and burn > 0:
			combo = "Firestorm" if combo == "" else combo + " + Firestorm"
			for o in world.enemies_near(position, 110):
				if o != self:
					o.burn = maxf(o.burn, 3.0)
					o.burn_dps = maxf(o.burn_dps, burn_dps)
					world.fx_beam(PackedVector2Array([position, o.position]), DB.ELEMENT_COLORS["fire"])
		if is_fire and sunder > 0:
			combo = "Magma" if combo == "" else combo + " + Magma"
			amt *= 1.3
			magma = true
	var total := 0.0
	var tag := ""
	var parts: Array = [[phys, 1.0]] if elem == "" else [[phys, 0.5], [elem, 0.5]]
	if packet.get("pure", false):
		parts = [[phys, 1.0]]
	var best_mult := 1.0
	for pt in parts:
		var key: String = DB.ELEMENT_ALIAS.get(pt[0], pt[0])
		var m := 1.0
		if key in weak:
			m = 1.5
		elif key in resist:
			m = 0.5
		total += amt * pt[1] * m
		if m > best_mult:
			best_mult = m
		elif m < 1.0 and best_mult <= 1.0:
			best_mult = min(best_mult, m)
	if best_mult > 1.0:
		tag = " WEAK"
	elif best_mult < 1.0:
		tag = " resist"
	hp -= total
	flash = 0.12
	hurt_at = Time.get_ticks_msec()
	show_hp_t = 4.0
	hurt_timer = 2.0
	if not aggroed and not passive:
		aggroed = true
		if boss and Game.main:
			Game.main.set_boss(self)
	var kbv: float = packet.get("kb", 0.0)
	if not boss and dir != Vector2.ZERO:
		kb += dir * kbv * (0.4 if elite else 1.0)
	var c := Color(1, 1, 1)
	if crit:
		c = Color(1, 0.85, 0.2)
	if se != "":
		c = DB.ELEMENT_COLORS.get(se, c)
	var htxt := str(int(total)) + ("!" if crit else "") + tag
	world.fx_text(position + Vector2(randf_range(-8, 8), -radius - 10), htxt, c, 18 if crit else 15)
	if combo != "":
		world.fx_text(position + Vector2(0, -radius - 30), combo.to_upper() + "!", Color(1, 0.95, 0.6), 14)
	if Net.online:
		Net.send_event("hit", net_id, [htxt, c, 18 if crit else 15, combo, hp, true])
	world.fx_burst(position, DB.ELEMENT_COLORS.get(se if se != "" else phys, Color.WHITE), 5, 120, 0.3)
	world.fx_anim(position + Vector2(randf_range(-6, 6), -radius * 0.4), "vfx/hit", DB.ELEMENT_COLORS.get(se if se != "" else phys, Color.WHITE), clampf(radius / 14.0, 0.8, 2.0))
	# --- status effects
	match se:
		"fire":
			var kind := _perk(packet, "kindling")
			burn = 4.5 if kind else 3.0
			burn_dps = max(burn_dps * 0.5, total * 0.12 * (1.25 if kind else 1.0) * (1.5 if magma else 1.0))
		"frost":
			chill = 2.0
		"water":
			soak = 4.0
		"earth":
			sunder = 4.0
		"poison":
			poison = 4.0
			poison_dps = max(poison_dps * 0.5, total * 0.1)
		"lightning":
			if not packet.get("chained", false):
				var best = null
				var bd := 160.0
				for o in world.enemies:
					if o != self and is_instance_valid(o) and not o.dead and o.position.distance_to(position) < bd:
						bd = o.position.distance_to(position)
						best = o
				if best:
					var p2 := packet.duplicate()
					p2["amt"] = amt * 0.5
					p2["chained"] = true
					world.fx_beam(PackedVector2Array([position, best.position]), DB.ELEMENT_COLORS["lightning"])
					best.take_hit(p2, Vector2.ZERO)
	if packet.has("soak"):
		soak = maxf(soak, float(packet["soak"]))
	if packet.has("chill"):
		chill = maxf(chill, float(packet["chill"]))
	if packet.get("ignite", false) and se != "fire":
		burn = maxf(burn, 3.0)
		burn_dps = maxf(burn_dps, total * 0.15)
	if packet.has("sunder"):
		sunder = maxf(sunder, float(packet["sunder"]))
	if packet.has("root"):
		root = maxf(root, float(packet["root"]) * _status_k())
	if packet.has("stun"):
		if stun <= 0:
			world.fx_text(position + Vector2(0, -radius - 22), "Stunned", Color(1, 0.9, 0.4), 12)
		stun = maxf(stun, float(packet["stun"]) * _status_k())
	if packet.get("interrupt", false) and state == "windup" and not boss:
		state = "recover"
		st_t = 0.5
		atk_cd = maxf(atk_cd, 0.6)
		world.fx_text(position + Vector2(0, -radius - 22), "Interrupted", Color(0.7, 1, 0.85), 12)
	if crit and school == "ranged" and _perk(packet, "huntersmark"):
		mark = 5.0
	# --- use-based training (a remote hunter trains in their own game)
	if school != "" and remote == 0:
		last_school = school
		Game.train(school, (1.5 + 0.3 * level) * float(packet.get("xpk", 1.0)) * (0.3 if passive else 1.0))
	if steam:
		world.fx_burst(position, Color(0.9, 0.95, 1.0), 16, 160, 0.5)
		world.fx_ring(position, 85, Color(0.9, 0.95, 1.0), 0.35)
		for o in world.enemies_near(position, 85):
			if o != self:
				var sp := {"amt": total * 0.6, "phys": "fire", "pure": true, "combo": true, "kb": 80}
				if remote != 0:
					sp["remote"] = remote
				o.take_hit(sp, (o.position - position).normalized())
	if hp <= 0:
		_die()

func _die() -> void:
	if dead:
		return
	if boss and phase == 1 and true_form:
		true_form = false
		phase = 2
		hp = max_hp * 0.6
		dmg *= 1.25
		ename = ename + ", True Form"
		Game.msg("[☠ %s RISES AGAIN IN ITS TRUE FORM]" % cfg["name"].to_upper(), Color(1, 0.4, 0.4))
		world.fx_ring(position, 140, Color(1, 0.3, 0.3), 0.7)
		cur_pattern = ""
		atk_cd = 1.0
		if Net.online:
			Net.send_event("rise", net_id, [ename, hp, dmg])
		return
	if Net.online:
		Net.send_event("die", net_id, last_hitter)
	_finish_death(last_hitter == 0 or last_hitter == Net.my_id())

func _finish_death(mine: bool) -> void:
	## every hunter in the instance gets the kill: XP, quest credit and their own loot roll.
	if dead:
		return
	dead = true
	world.enemies.erase(self)
	world.net_forget(self)
	if mine:
		_on_death_perks()
	elif last_school != "":
		Game.train(last_school, float(cfg.get("xp", 10)) * (0.15 if passive else 0.5))
	Game.event("kill", cfg["name"])
	Game.seen_creatures[cfg["name"]] = {"weak": weak, "resist": resist, "vault": cfg.get("vault", "")}
	Game.gain_xp(int(cfg["xp"]))
	_drop_loot()
	world.fx_burst(position, col, 18, 180, 0.6)
	world.on_enemy_killed(self)
	if boss and Game.main:
		Game.main.clear_boss(self)

func _on_death_perks() -> void:
	var st: Dictionary = Game.st
	if last_school != "":
		Game.train(last_school, float(cfg.get("xp", 10)) * (0.15 if passive else 0.5))
	if last_school == "melee" and Game.has_perk("bloodthirst"):
		Game.hp = minf(st["max_hp"], Game.hp + st["max_hp"] * 0.04)
	if soak > 0 and Game.has_perk("wellspring"):
		Game.hp = minf(st["max_hp"], Game.hp + st["max_hp"] * 0.05)
		Game.mana = minf(st["max_mana"], Game.mana + st["max_mana"] * 0.05)
		world.fx_burst(position, DB.ELEMENT_COLORS["water"], 8, 90, 0.4)
	if burn > 0 and Game.has_perk("wildfire"):
		var pk := {"amt": maxf(burn_dps * 5.0, 6.0), "phys": "fire", "pure": true, "combo": true, "kb": 140}
		world.fx_ring(position, 90, DB.ELEMENT_COLORS["fire"], 0.35)
		world.fx_anim(position, "vfx/explosion", DB.ELEMENT_COLORS["fire"], 1.4)
		for o in world.enemies_near(position, 90):
			o.take_hit(pk, (o.position - position).normalized())

func _drop_loot() -> void:
	var luck: float = Game.st.get("luck", 0.0)
	var lm := 1.0 + 0.02 * luck
	for d in cfg.get("drops", []):
		if d[0] == "" or not DB.items.has(d[0]):
			continue
		var ch: float = d[1]
		if ch >= 1.0 or randf() < ch * lm:
			var n := randi_range(d[2], d[3])
			world.spawn_pickup(d[0], n, position)
	var cr: Array = cfg.get("crowns", [0, 0])
	if cr[1] > 0:
		var c := randi_range(cr[0], cr[1])
		if c > 0:
			world.spawn_pickup("", 0, position, c)

# ------------------------------------------------------------------ co-op
func _my_perks() -> Array:
	var out: Array = []
	for p in NET_PERKS:
		if Game.has_perk(p):
			out.append(p)
	return out

func _puppet_hit(packet: Dictionary, dir: Vector2) -> void:
	## hit locally but run elsewhere: send the hit to the authority and train here.
	var pk := packet.duplicate()
	pk["perks"] = _my_perks()
	Net.send_hit(net_id, pk, dir)
	flash = 0.12
	hurt_at = Time.get_ticks_msec()
	show_hp_t = 4.0
	var school: String = packet.get("school", "")
	if school != "":
		last_school = school
		Game.train(school, (1.5 + 0.3 * level) * float(packet.get("xpk", 1.0)) * (0.3 if passive else 1.0))

func _puppet_tick(delta: float) -> void:
	anim += delta
	flash = maxf(0.0, flash - delta)
	show_hp_t = maxf(0.0, show_hp_t - delta)
	if state == "windup":
		st_t = maxf(0.0, st_t - delta)
	var d := net_pos - position
	if d.length() > 180:
		position = net_pos
	else:
		position = position.lerp(net_pos, minf(1.0, delta * 12.0))
	queue_redraw()

func net_snap() -> PackedFloat32Array:
	var fl := 0
	for i in 9:
		var v: float = [burn, chill, soak, poison, stun, root, sunder, mark, 1.0 if aggroed else 0.0][i]
		if v > 0:
			fl |= 1 << i
	return PackedFloat32Array([net_id, position.x, position.y, face.x, face.y, hp, STATES_I.get(state, 0), st_t, fl, phase])

const STATES := ["idle", "chase", "windup", "lunge", "recover"]
const STATES_I := {"idle": 0, "chase": 1, "windup": 2, "lunge": 3, "recover": 4}

func net_apply(b: PackedFloat32Array, i: int) -> void:
	net_pos = Vector2(b[i + 1], b[i + 2])
	var f := Vector2(b[i + 3], b[i + 4])
	if f.length() > 0.1:
		face = f
	hp = b[i + 5]
	var ns: String = STATES[clampi(int(b[i + 6]), 0, 4)]
	if ns != state or ns != "windup":
		st_t = b[i + 7]
	state = ns
	var fl := int(b[i + 8])
	burn = 1.0 if fl & 1 else 0.0
	chill = 1.0 if fl & 2 else 0.0
	soak = 1.0 if fl & 4 else 0.0
	poison = 1.0 if fl & 8 else 0.0
	stun = 1.0 if fl & 16 else 0.0
	root = 1.0 if fl & 32 else 0.0
	sunder = 1.0 if fl & 64 else 0.0
	mark = 1.0 if fl & 128 else 0.0
	var ag := fl & 256 != 0
	if ag and not aggroed and boss and Game.main:
		Game.main.set_boss(self)
	aggroed = ag
	phase = int(b[i + 9])

func net_hit_fx(d: Array) -> void:
	world.fx_text(position + Vector2(randf_range(-8, 8), -radius - 10), String(d[0]), d[1], int(d[2]))
	if String(d[3]) != "":
		world.fx_text(position + Vector2(0, -radius - 30), String(d[3]).to_upper() + "!", Color(1, 0.95, 0.6), 14)
	hp = float(d[4])
	if d[5]:
		flash = 0.12
		hurt_at = Time.get_ticks_msec()
		show_hp_t = 4.0

func net_rise(d: Array) -> void:
	true_form = false
	phase = 2
	ename = String(d[0])
	hp = float(d[1])
	dmg = float(d[2])
	Game.msg("[☠ %s RISES AGAIN IN ITS TRUE FORM]" % cfg["name"].to_upper(), Color(1, 0.4, 0.4))
	world.fx_ring(position, 140, Color(1, 0.3, 0.3), 0.7)

func net_die(mine: bool) -> void:
	_finish_death(mine)

func net_record() -> Dictionary:
	return {"id": net_id, "cfg": cfg, "x": position.x, "y": position.y, "hx": home.x, "hy": home.y, "hp": hp, "ph": phase,
		"nm": ename, "dmg": dmg, "tf": true_form, "ag": aggroed}

func net_load(r: Dictionary) -> void:
	position = Vector2(r["x"], r["y"])
	net_pos = position
	home = Vector2(r.get("hx", position.x), r.get("hy", position.y))
	wander_to = home
	hp = float(r["hp"])
	phase = int(r.get("ph", 1))
	ename = String(r.get("nm", ename))
	dmg = float(r.get("dmg", dmg))
	true_form = bool(r.get("tf", true_form))
	aggroed = bool(r.get("ag", false))

# ------------------------------------------------------------------ drawing
var sprite_key := ""
var sprite_tinted := true
## Animated unit folder (enemies/units/<unit>) with idle, run, attack, hit and death strips, or "".
var unit := ""
var hurt_at := -100000
var cur_anim := ""
var anim_start := 0
var _last_draw_pos := Vector2.INF
var _moving := 0.0

func _resolve_sprite() -> void:
	## 1. enemies/creatures/<slug>.png overrides everything for one creature (drawn untinted).
	## 2. enemies/units/creature_map.json gives many creatures an animated unit (drawn untinted).
	## 3. otherwise the generic body for the creature's shape, tinted per creature.
	var base_name: String = String(cfg.get("name", ename)).trim_prefix("Elite ")
	var k := "enemies/creatures/" + Sprites.slug(base_name)
	unit = ""
	if Sprites.has(k):
		sprite_key = k
		sprite_tinted = false
		return
	unit = Sprites.creature_unit(base_name)
	if unit == "" and ename != base_name:
		unit = Sprites.creature_unit(ename.trim_prefix("Elite "))
	if unit != "":
		sprite_key = unit + "/idle"
		sprite_tinted = false
	else:
		sprite_key = "enemies/" + shape
		sprite_tinted = true

## Picks the unit animation for the current state and returns [key, frame].
func _unit_anim() -> Array:
	var now := Time.get_ticks_msec()
	if _last_draw_pos != Vector2.INF:
		var moved := position.distance_to(_last_draw_pos) > 0.15
		_moving = clampf(_moving + (0.25 if moved else -0.12), 0.0, 1.0)
	_last_draw_pos = position
	var want := "idle"
	if dead:
		want = "death" if Sprites.has(unit + "/death") else "hit"
	elif state in ["windup", "lunge"]:
		want = "attack"
	elif now - hurt_at < 260:
		want = "hit"
	elif _moving > 0.4:
		want = "run"
	# attack is checked before hit, so a flinch never interrupts a swing in progress
	if want != cur_anim:
		cur_anim = want
		anim_start = now
	var key := unit + "/" + cur_anim
	return [key, Sprites.frame_at(key, float(now - anim_start) / 1000.0)]

## Draw scale for unit art: 1 at radius 16, growing more slowly than the radius so guardians
## stand about twice the player's height instead of three times.
static func unit_size(r: float) -> float:
	return pow(r / 16.0, 0.75)

## How far above the entity's position the art reaches, for bars, names and the crown.
func _art_top(r: float) -> float:
	if unit == "":
		return r * 1.7
	return 48.0 * unit_size(r) - r * 0.7

func _draw() -> void:
	if sprite_key == "":
		_resolve_sprite()
	var r := radius
	Sprites.shadow(self, Vector2(0, r * 0.7), r * 1.0, 0.25)
	var c := col if sprite_tinted else Color.WHITE
	if flash > 0:
		c = Color(3, 3, 3)
	elif burn > 0:
		c = c.lerp(Color(1, 0.5, 0.2), 0.35)
	elif chill > 0:
		c = c.lerp(Color(0.6, 0.85, 1), 0.45)
	elif soak > 0:
		c = c.lerp(Color(0.35, 0.6, 1), 0.35)
	elif poison > 0:
		c = c.lerp(Color(0.5, 1, 0.3), 0.35)
	var fx := 1.0 if face.x >= 0 else -1.0
	# windup telegraph
	if state == "windup" and not boss:
		var k := 1.0 - clampf(st_t / 0.6, 0.0, 1.0)
		var tc := Color(1, 0.2, 0.15, 0.25 + 0.35 * k)
		match arch:
			"tank":
				Sprites.draw(self, "vfx/telegraph_circle", Vector2.ZERO, 0, Vector2.ONE * 78.0 / 62.0, Color(1, 0.2, 0.15, 0.25))
				Sprites.draw(self, "vfx/telegraph_circle", Vector2.ZERO, 0, Vector2.ONE * 78.0 / 62.0 * k, Color(1, 0.2, 0.15, 0.45))
			"charger":
				Sprites.draw(self, "vfx/telegraph_line", Vector2.ZERO, 0, Vector2(210.0 / 64.0, r * 2.0 / 30.0), Color(1, 0.2, 0.15, 0.3 + 0.3 * k), face.angle())
			"ranged", "caster":
				Sprites.draw(self, "vfx/proj_orb", face * (r + 4), 0, Vector2.ONE * (0.5 + 0.6 * k), col.lightened(0.5))
			_:
				var a := face.angle()
				draw_arc(Vector2.ZERO, r + 30, a - 0.7, a + 0.7, 12, tc, 14.0)
	if elite or boss:
		var gc := Color(1, 0.8, 0.2, 0.3) if not boss else Color(1, 0.25, 0.2, 0.25)
		if unit != "":
			# a glow on the ground under the unit's feet
			draw_set_transform(Vector2(0, r * 0.7), 0.0, Vector2(1.0, 0.45))
			draw_circle(Vector2.ZERO, r * 1.25, gc)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_circle(Vector2.ZERO, r + 3, gc)
	var key := sprite_key
	var frame := 0
	if unit != "":
		var ua := _unit_anim()
		key = ua[0]
		frame = ua[1]
	else:
		frame = Sprites.anim_frame(sprite_key, anim)
	if unit != "":
		# keep the feet on the shadow (0.7 r below the position) whatever the size
		var us := unit_size(r)
		Sprites.draw(self, key, Vector2(0, r * 0.7 - 11.2 * us), frame, Vector2(fx, 1.0) * us, c)
	else:
		Sprites.draw(self, key, Vector2.ZERO, frame, Vector2(fx, 1.0) * (r / 16.0), c)
	if dead:
		return
	_draw_status(r)
	var top := _art_top(r)
	if boss:
		Sprites.draw(self, "enemies/boss_crown", Vector2(0, -top + r * 0.45 if unit != "" else -r * 1.25), 0, Vector2.ONE * clampf(r / 22.0, 0.8, 1.8))
	# health bar and name
	if not boss and (show_hp_t > 0 or elite) and not dead:
		var w := maxf(26.0, r * 2.2)
		var y := -top - 6
		draw_rect(Rect2(-w / 2, y, w, 4), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-w / 2, y, w * clampf(hp / max_hp, 0, 1), 4), Color(0.9, 0.2, 0.2) if not elite else Color(1, 0.75, 0.2))
	if elite or rare or boss or show_hp_t > 0:
		var f := ThemeDB.fallback_font
		var label := ename + "  Lv%d" % level
		var fs := 11 if not (boss or named) else 13
		var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var ly := -top - 10
		draw_string_outline(f, Vector2(-tw / 2, ly), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0, 0, 0, 0.8))
		draw_string(f, Vector2(-tw / 2, ly), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.85, 0.4) if (elite or boss) else Color(0.95, 0.95, 0.95))

func _draw_status(r: float) -> void:
	if root > 0:
		var rc := Color(0.6, 0.45, 0.25, 0.9)
		for i in 5:
			var a := TAU * i / 5.0 + 0.3
			var b := Vector2(cos(a) * r * 0.9, r * 0.75 + sin(a) * r * 0.3)
			draw_line(b, b + Vector2(0, -r * 0.6), rc, 3.0)
	if soak > 0:
		for i in 3:
			var a := anim * 2.5 + TAU * i / 3.0
			draw_circle(Vector2(cos(a) * r * 0.9, -r * 0.2 + sin(a) * r * 0.4), 2.2, Color(0.35, 0.65, 1.0, 0.85))
	if sunder > 0:
		var sc := Color(0.85, 0.62, 0.35)
		draw_line(Vector2(-r * 0.5, -r * 0.4), Vector2(0, r * 0.1), sc, 2.0)
		draw_line(Vector2(0, r * 0.1), Vector2(r * 0.35, -r * 0.3), sc, 2.0)
	if mark > 0:
		var mc := Color(1, 0.3, 0.25, 0.8)
		draw_arc(Vector2.ZERO, r + 6, 0, TAU, 24, mc, 1.5)
		for i in 4:
			var d := Vector2.RIGHT.rotated(TAU * i / 4.0)
			draw_line(d * (r + 2), d * (r + 11), mc, 1.5)
	if stun > 0:
		for i in 3:
			var a := anim * 5.0 + TAU * i / 3.0
			draw_circle(Vector2(cos(a) * r * 0.6, -r * 1.25 + sin(a) * 3.0), 2.5, Color(1, 0.92, 0.4))

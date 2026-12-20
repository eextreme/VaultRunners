extends Node
## Two-process co-op test. Run one copy with --nettest-host and another with --nettest-join
## (tools/nettest.sh starts both headless). Each prints [NETTEST] lines and PASS / FAIL.

const PORT := 24575
var main
var role := ""
var fails := 0
var chat_in: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	role = "host" if "--nettest-host" in OS.get_cmdline_user_args() else "join"
	Game.save_path = "user://nettest_%s.json" % role
	Net.my_name = "HostBot" if role == "host" else "JoinBot"
	Net.chat.connect(func(f, t, _c): chat_in.append([f, t]))
	if role == "host":
		_host()
	else:
		_join()

func say(s: String) -> void:
	print("[NETTEST %s] %s" % [role, s])

func check(ok: bool, what: String) -> void:
	say(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func wait_for(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return cond.call()

func wait_chat(prefix: String, secs: float) -> String:
	var got := [""]  # lambdas capture locals by value, so hand back the result in an array
	await wait_for(func():
		for c in chat_in:
			if String(c[1]).begins_with(prefix):
				got[0] = String(c[1])
				return true
		return false, secs)
	return got[0]

func block_hash() -> int:
	return hash(Game.world.block) if Game.world else 0

func finish() -> void:
	await frames(30)
	say("DONE %s" % ("ALL PASS" if fails == 0 else "%d FAILED" % fails))
	get_tree().quit(0 if fails == 0 else 1)

# ------------------------------------------------------------------ host
func _host() -> void:
	await frames(5)
	var err := Net.host(PORT)
	check(err == "", "host on port %d %s" % [PORT, err])
	await frames(10)
	check(Game.in_game and Game.world == main.overworld, "host started a game in the Vale")
	check(await wait_for(func(): return Net.peers.size() == 2, 20.0), "joiner connected")
	check(await wait_for(func(): return Net.targets_in(Game.world).size() == 1, 10.0), "joiner's avatar stands in the host's Vale")
	# a creature run by the host goes after the joiner and hurts them
	var av = Net.targets_in(Game.world)[0]
	await wait_chat("MOVED", 10.0)
	await frames(20)
	var wolf = Game.world.spawn_enemy(load("res://scripts/core/spawns.gd").wildlife("wolf", 5), av.position + Vector2(24, 0))
	wolf.aggroed = true
	Net.say("BITE")
	var bit := await wait_chat("BITTEN", 12.0)
	check(bit != "", "the host's creature attacked the joiner's hunter")
	if is_instance_valid(wolf):
		wolf.take_hit({"amt": 99999.0, "phys": "slash"}, Vector2.ZERO)
	await frames(20)
	# a creature spawned by the host shows up on the joiner
	var p = Game.player
	var e = Game.world.spawn_enemy(load("res://scripts/core/spawns.gd").wildlife("wolf", 1), p.position + Vector2(400, 0))
	e.max_hp = 500.0
	e.hp = 500.0
	Net.say("EID:%d" % e.net_id)
	var hit := await wait_chat("HIT_SENT", 10.0)
	check(hit != "", "joiner hit the creature")
	await frames(20)
	check(is_instance_valid(e) and e.hp < 500.0, "the joiner's hit landed on the host's creature (hp %.0f)" % (e.hp if is_instance_valid(e) else -1.0))
	var xp0 := Game.xp
	e.take_hit({"amt": 99999.0, "phys": "slash"}, Vector2.ZERO)
	check(e.dead, "host killed it")
	check(Game.xp > xp0 or Game.level > 1, "host got kill XP")
	var died := await wait_chat("DIED_OK", 10.0)
	check(died != "", "joiner saw the death and got credit")
	# a vault run: host opens, joiner follows
	main.enter_vault(DB.vault_by_id["rootcellar_warrens"])
	await frames(10)
	var inst: String = Game.world.net_inst
	check(inst.begins_with("v:rootcellar_warrens:"), "host is in a vault instance %s" % inst)
	Net.say("VAULT:%s:%d:%d" % [inst, block_hash(), Game.world.enemies.size()])
	var jr := await wait_chat("INVAULT", 20.0)
	check(jr != "", "joiner followed into the vault")
	check(await wait_for(func(): return Net.targets_in(Game.world).size() == 1, 10.0), "joiner's avatar is in the vault")
	await frames(60)
	# leave: the joiner should take over the vault's creatures
	main.leave_vault()
	var pr := await wait_chat("PROMOTED", 15.0)
	check(pr != "", "joiner took over the vault when the host left")
	var bye := await wait_chat("BYE", 15.0)
	await finish()

# ------------------------------------------------------------------ joiner
func _join() -> void:
	await frames(60)
	var err := Net.join("127.0.0.1", PORT)
	check(err == "", "join started")
	check(await wait_for(func(): return Net.online and Game.in_game, 20.0), "connected and in game")
	check(await wait_for(func(): return Game.world != null and Game.world.net_puppets, 10.0), "the Vale's creatures are puppets of the host")
	check(await wait_for(func(): return Net.targets_in(Game.world).size() == 1, 10.0), "host's avatar is visible")
	Game.player.position = Game.world.find_free_near(Game.player.position + Vector2(-260, 0), 12)
	Game.player.invuln = 0.0
	Net.say("MOVED")
	await wait_chat("BITE", 10.0)
	var hp0: float = Game.hp
	check(await wait_for(func(): return Game.hp < hp0, 10.0), "joiner took damage from the host's creature (%.0f -> %.0f)" % [hp0, Game.hp])
	Net.say("BITTEN")
	var eid_s := await wait_chat("EID:", 15.0)
	var eid := int(eid_s.substr(4))
	check(await wait_for(func(): return Game.world.by_id.has(eid), 10.0), "creature %d spawned here as a puppet" % eid)
	var e = Game.world.by_id.get(eid)
	var xp0 := Game.xp
	if e:
		e.take_hit({"amt": 40.0, "phys": "slash", "school": "melee"}, Vector2.ZERO)
	Net.say("HIT_SENT")
	check(await wait_for(func(): return e == null or not is_instance_valid(e) or e.dead, 10.0), "the creature died here too")
	check(Game.xp > xp0, "joiner got shared kill XP (%d -> %d)" % [xp0, Game.xp])
	Net.say("DIED_OK")
	var vs := await wait_chat("VAULT:", 20.0)
	var parts := vs.split(":")
	# VAULT:v:<vid>:<owner>:<seed>:<hash>:<count>
	var inst := ":".join(parts.slice(1, 5))
	var host_hash := int(parts[5])
	var host_count := int(parts[6])
	check(await wait_for(func(): return Net.party_vaults().size() == 1, 10.0), "the party vault is listed at the gate")
	check(await wait_for(func(): return Net.invite_valid() and Net.invite["inst"] == inst, 10.0), "the host's gate invited us (press G)")
	main.follow_invite()
	await frames(10)
	check(Game.world.net_inst == inst, "joined the same instance")
	check(block_hash() == host_hash, "vault layout matches the host's (shared seed)")
	check(await wait_for(func(): return Game.world.enemies.size() == host_count, 10.0), "roster arrived: %d creatures (host has %d)" % [Game.world.enemies.size(), host_count])
	Net.say("INVAULT")
	check(await wait_for(func(): return not Game.world.net_puppets and Net.is_auth(), 20.0), "promoted to authority after the host left")
	Net.say("PROMOTED")
	await frames(30)
	Net.say("BYE")
	await finish()

extends Node
## Headless smoke test: godot --headless --path . -- --autotest

var main

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.save_path = "user://test_save.json"
	run()

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func say(s: String) -> void:
	print("[AUTOTEST] ", s)

func run() -> void:
	await frames(5)
	say("start new game")
	main.start_game(false)
	await frames(30)
	var p = Game.player
	say("player at %s in %s, enemies %d, interactables %d" % [p.position, Game.world.world_name, Game.world.enemies.size(), Game.world.interactables.size()])
	# windows
	for w in ["inventory", "market", "temper", "gate", "lodge", "house", "map"]:
		main.open_window(w)
		await frames(2)
		main.open_win.close()
	main.open_window("journal", "journal")
	await frames(2)
	main.open_win.close()
	for m in ["craft", "smelt", "cook", "cut", "exalt"]:
		main.open_window("craft", m)
		var cw = main.windows["craft"]
		if cw.list.item_count > 0:
			cw.list.select(0)
			cw._on_select(0)
		await frames(2)
		main.open_win.close()
	say("windows ok")
	# quest + crafting
	Game.talk_hesk()
	Game.add("fieldstone", 2)
	Game.add("copper_ore", 1)
	Game.add("resin", 1)
	Game.add("timber", 4)
	Game.craft("blank_keystone")
	Game.craft("rootcellar_warrens_keystone")
	say("quest stage %d, keystones %d" % [Game.quest_stage, Game.count("rootcellar_warrens_keystone")])
	Game.add("iron_ore", 10)
	Game.add("coal", 10)
	Game.near = {"furnace": true, "anvil": true}
	Game.craft("smelt_iron_ore")
	Game.craft("smelt_iron_ore")
	Game.craft("iron_pickaxe")
	Game.recalc()
	say("pick power %d" % Game.st["pick"])
	# temper windows with gear
	main.open_window("temper")
	var tw = main.windows["temper"]
	for m in ["upgrade", "exalt", "socket", "salvage"]:
		tw._mode(m)
		if tw.list.item_count > 0:
			tw.list.select(0)
			tw._on_sel(0)
		await frames(1)
	main.open_win.close()
	main.open_window("inventory")
	var iw = main.windows["inventory"]
	if iw.gear_list.item_count > 0:
		iw._select("gear", iw.gear_list.get_item_metadata(0))
	iw._select("item", "trail_ration")
	await frames(2)
	main.open_win.close()
	# combat in the overworld
	Game.level = 40
	Game.recalc()
	for i in 8:
		p._attack()
		p._special()
		Game.mana = 999
		Game.spell_index = i
		p.spell_cds = {}
		p._cast()
		await frames(3)
	say("combat ok")
	# vault
	var v = DB.vault_by_id["rootcellar_warrens"]
	Game.take("rootcellar_warrens_keystone", 1)
	main.enter_vault(v)
	await frames(20)
	var vw = Game.world
	say("in vault %s: rooms %d enemies %d rare %s" % [vw.world_name, vw.rooms.size(), vw.enemies.size(), vw.rare_stirring])
	p.position = vw.guardian.position + Vector2(0, 120)
	Game.hp = 99999
	await frames(60)
	vw.guardian.true_form = false
	vw.guardian.take_hit({"amt": 1e9, "phys": "fire", "elem": ""}, Vector2.ZERO)
	await frames(10)
	say("guardian dead %s cleared %s quest %d" % [vw.guardian_dead, Game.cleared, Game.quest_stage])
	for e in vw.enemies.duplicate():
		if is_instance_valid(e):
			e.take_hit({"amt": 1e9, "phys": "slash", "elem": "lightning"}, Vector2.RIGHT)
	await frames(40)
	say("pickups collected, stacks %d" % Game.stacks.size())
	main.leave_vault()
	await frames(10)
	# mine
	main.enter_mine(1)
	await frames(10)
	var mw = Game.world
	say("mine depth 1, ores %d, enemies %d" % [mw.interactables.size(), mw.enemies.size()])
	for n in mw.interactables:
		if n.get("kind") == "ore":
			n.interact(p)
			n.harvest(p)
			break
	main.enter_mine(2)
	await frames(10)
	main.on_station({"type": "mine_up"} if false else main._find_station(Game.world, "mine_up"), p)
	await frames(5)
	say("climbed to %s" % Game.world.world_name)
	main.enter_world(main.overworld, main.overworld.gate_spot)
	await frames(5)
	# gathering & fishing
	var g = null
	for n in Game.world.interactables:
		if n.get("kind") == "tree":
			g = n
			break
	if g:
		g.harvest(p)
	p.fishing = {"p": p.position, "t": 0.0, "bite": true, "fish": DB.fish_table["Thornmere"], "loc": "Thornmere"}
	p._catch_fish()
	# use items
	Game.add("cinder_bomb", 1)
	Game.use_item("cinder_bomb")
	Game.add("lantern_pie", 1)
	Game.use_item("lantern_pie")
	Game.add("fen_mint_broth", 1)
	Game.use_item("fen_mint_broth")
	await frames(30)
	# time passes
	for i in 120:
		Game.world.world_process(1.0)
	await frames(5)
	say("time %f day %d enemies %d" % [Game.time_of_day, Game.day, Game.world.enemies.size()])
	# save/load
	Game.save_game()
	var d = Game.load_game()
	say("save/load ok: level %d crowns %d" % [Game.level, Game.crowns])
	main.start_game(true)
	await frames(20)
	# death
	Game.hp = 1
	p.invuln = 0
	p.dodge_t = 0
	p.take_hit(99999, 1)
	await frames(3)
	main.respawn()
	await frames(10)
	# input simulation
	var p2 = Game.player
	var before: Vector2 = p2.position
	Input.action_press("right")
	await frames(30)
	Input.action_release("right")
	say("moved right by %.1f px" % (p2.position.x - before.x))
	Input.action_press("dodge")
	await frames(2)
	Input.action_release("dodge")
	await frames(20)
	# shops / house / lodge
	Game.crowns = 100000
	main.open_window("market")
	var mk = main.windows["market"]
	mk._buy("fieldstone", 5)
	mk._sell("fieldstone", 2)
	main.open_win.close()
	main.open_window("house")
	var hw = main.windows["house"]
	hw._buy_house()
	hw._forge()
	hw._forge()
	hw._garden()
	main.open_win.close()
	main.open_window("lodge", Game.talk_hesk())
	var lw = main.windows["lodge"]
	for i in Game.contracts.size():
		if not Game.contracts[i]["accepted"]:
			lw._accept(i)
	lw._reroll()
	main.open_win.close()
	say("house %s forge %d garden %s contracts %d" % [Game.house, Game.forge_tier, Game.garden, Game.contracts.size()])
	main.on_station(main._find_station(Game.world, "garden"), p2)
	main.on_station(main._find_station(Game.world, "sorrel"), p2)
	await frames(30)
	say("fox %s" % (main.fox != null))
	# upgrade path
	var sw = Game.equipped_inst("weapon")
	Game.add("silversteel_ingot", 4)
	Game.add("vaultshard_i", 4)
	Game.add("resonant_catalyst", 1)
	var res = Game.upgrade(sw["uid"], true)
	say("upgrade result %d tier %d" % [res, sw["tier"]])
	# boss fight sim
	Game.level = 12
	Game.recalc()
	var gv = DB.vault_by_id["cinderpit_mine"]
	Game.guardian_beaten[gv["id"]] = true
	main.enter_vault(gv)
	await frames(10)
	var vw2 = Game.world
	var gd = vw2.guardian
	gd.true_form = true
	p2.position = gd.position + Vector2(0, 150)
	for i in 900:
		Game.hp = Game.st["max_hp"]
		p2.dead = false
		if i % 20 == 0:
			p2._attack()
		await get_tree().process_frame
		if i == 400:
			gd.take_hit({"amt": gd.hp + 1, "phys": "slash", "elem": ""}, Vector2.ZERO)
	say("boss phase %d hp %.0f / %.0f dead %s name %s enemies %d" % [gd.phase, gd.hp, gd.max_hp, gd.dead, gd.ename, vw2.enemies.size()])
	var rcfg = load("res://scripts/core/spawns.gd").rare(gv, 10)
	var rb = vw2.spawn_enemy(rcfg, p2.position + Vector2(100, 0))
	for i in 300:
		Game.hp = Game.st["max_hp"]
		await get_tree().process_frame
	rb.take_hit({"amt": 1e9, "phys": "slash", "elem": ""}, Vector2.ZERO)
	await frames(5)
	say("rare dead %s" % rb.dead)
	main.leave_vault()
	await frames(5)
	# free forge + undergate
	Game.near = {"anvil": true}
	Game.add("emberglass_ingot", 3)
	Game.add("rootmothers_heartwood", 1)
	Game.add("tinsels_ring_crown", 1)
	var ff = Game.free_forge("iron_greataxe", "emberglass_ingot", "rootmothers_heartwood")
	say("forged: %s" % DB.describe(ff["id"], ff["tier"], ff["mw"], ff.get("x", {})).split("\n")[0])
	Game.add("silversteel_ingot", 2)
	var ff2 = Game.free_forge("iron_band", "silversteel_ingot", "tinsels_ring_crown")
	say("forged: %s elem %s" % [DB.gear_display_name(ff2["id"], ff2["tier"], ff2["mw"], ff2["x"]), ff2["x"].get("e", "")])
	main.open_window("craft", "forge")
	var cw2 = main.windows["craft"]
	cw2.selected = "forge:iron_longsword"
	cw2.forge_ingot = "iron_ingot"
	cw2.refresh()
	await frames(2)
	main.open_win.close()
	Game.add("deep_keystone", 1)
	main.open_window("gate")
	main.windows["gate"].sel = "the_undergate"
	main.windows["gate"].refresh()
	await frames(2)
	main.open_win.close()
	main.enter_vault(DB.undergate)
	await frames(20)
	say("undergate: %s enemies %d guardian %s" % [Game.world.world_name, Game.world.enemies.size(), Game.world.guardian.ename])
	main.leave_vault()
	await frames(5)
	Game.save_game()
	Game.load_game()
	say("forged survives save: %s" % Game.gear_inst(ff["uid"]).get("x", {}).get("src", "LOST"))
	# sprite overrides: per-creature and per-item files take priority over the shared placeholders
	var cdir := ProjectSettings.globalize_path("res://assets/sprites/enemies/creatures")
	var idir := ProjectSettings.globalize_path("res://assets/sprites/items/id")
	DirAccess.make_dir_recursive_absolute(cdir)
	DirAccess.make_dir_recursive_absolute(idir)
	var img := Image.load_from_file("res://assets/sprites/enemies/construct.png")
	img.save_png(cdir + "/burrow_gnawer.png")
	Image.load_from_file("res://assets/sprites/items/star.png").save_png(idir + "/timber.png")
	Sprites.reload()
	var K2 = load("res://scripts/core/icons.gd")
	K2.cache.clear()
	var tv = DB.vault_by_id["rootcellar_warrens"]
	var oe = Game.world.spawn_enemy(load("res://scripts/core/spawns.gd").vault_creature(tv, 0, 1), Game.player.position + Vector2(400, 0))
	oe._resolve_sprite()
	say("override creature sprite: %s tinted %s | item override tint %s | variants tree %s" % [oe.sprite_key, oe.sprite_tinted, K2.item_mod("timber"), Sprites.variant("props/tree", 5)])
	DirAccess.remove_absolute(cdir + "/burrow_gnawer.png")
	DirAccess.remove_absolute(idir + "/timber.png")
	DirAccess.remove_absolute(cdir)
	DirAccess.remove_absolute(idir)
	Sprites.reload()
	K2.cache.clear()
	# all vaults generate
	for vv in DB.vaults:
		var vt = load("res://scripts/world/vault.gd").new()
		vt.generate(vv)
		vt.free()
	say("all 40 vaults generate")
	for dpt in range(1, 10):
		var mt = load("res://scripts/world/mine.gd").new()
		mt.generate(dpt)
		mt.free()
	say("all 9 depths generate")
	say("DONE")
	get_tree().quit()

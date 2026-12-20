extends Node
## Headless smoke test: godot --headless --path . -- --autotest

const Skills = preload("res://scripts/core/skills.gd")
var main

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.save_path = "user://test_save.json"
	run()

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func tracker(tag: String) -> void:
	var QL = load("res://scripts/core/quest_log.gd")
	var es: Array = QL.entries()
	var g: Dictionary = QL.guide_for(Game.tracked, es)
	say("tracker %s: %s | arrow -> %s" % [tag, " ; ".join(es.map(func(e): return "%s [%s]" % [e["title"], ", ".join(e["subs"].map(func(x): return "%s %d/%d" % x))])), g.get("label", "-")])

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
	# tutorial: First Steps advance in order
	var tu = Game.tut
	say("tutorial step %d (%s)" % [tu.step, tu.current().get("id", "-")])
	tu.on_event("move", 400.0)
	tu.on_event("sprint", 2.0)
	for i in 2:
		Game.event("dodge")
	Game.event("cast", "firebolt")
	say("tutorial after cast-before-attack: step %s (attack must come first)" % tu.current().get("id", "-"))
	for i in 3:
		Game.event("attack")
	Game.event("cast", "firebolt")
	Game.event("infuse", "fire_fire")
	main.open_window("inventory")
	main.open_win.close()
	Game.event("gather", "tree")
	Game.event("kill", "Hare")
	Game.event("quick", "minor_healing_draught")
	var c0 := Game.crowns
	main.open_window("journal", "journal")
	main.open_win.close()
	say("tutorial steps done %s, reward %d crowns, tracked task %s" % [tu.steps_done(), Game.crowns - c0, tu.tracked_task().get("id", "-")])
	Game.event("sell", "timber")
	Game.event("craft_method", "cook")
	say("tasks done %s" % [tu.tasks.keys()])
	# tree collision: only the trunk blocks
	var ow = Game.world
	var tree_n = null
	for n in ow.interactables:
		if n.get("kind") == "tree" and ow.circle_free(n.position + Vector2(0, -40), 11.0):
			tree_n = n
			break
	if tree_n:
		var tp: Vector2 = tree_n.position
		say("tree collision: trunk blocked %s, 20px left free %s, under canopy free %s, 18px below free %s" % [not ow.circle_free(tp, 11.0), ow.circle_free(tp + Vector2(-20, 0), 11.0), ow.circle_free(tp + Vector2(0, -24), 11.0), ow.circle_free(tp + Vector2(0, 16), 11.0)])
	# quest + crafting
	tracker("start")
	Game.talk_hesk()
	Game.add("fieldstone", 1)
	tracker("stage1")
	Game.add("fieldstone", 1)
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
	# disciplines: use-based XP and unlocks
	say("start spells: %s" % ", ".join(p.unlocked_spells().map(func(x): return x["id"])))
	Game.train("fire", 600)
	say("fire after 600 xp: lv %d xp %d, kindling %s" % [Game.skill_lv("fire"), Game.skill_xp("fire"), Game.has_perk("kindling")])
	main.open_window("skills")
	var skw = main.windows["skills"]
	for sc in ["fire", "earth", "water", "wind", "melee", "ranged", "combos"]:
		skw._pick(sc)
		await frames(1)
	main.open_win.close()
	# combat in the overworld, every spell and art with every discipline mastered
	Game.level = 40
	for sk in Game.skills:
		Game.skills[sk] = {"lv": 30, "xp": 0}
	Game.recalc()
	var tgt = Game.world.spawn_enemy(load("res://scripts/core/spawns.gd").vault_creature(DB.vault_by_id["rootcellar_warrens"], 0, 1), p.position + Vector2(60, 0))
	tgt.max_hp = 1e9
	tgt.hp = 1e9
	for s in p.unlocked_spells():
		Game.mana = 999
		p.cds = {}
		p._cast_spell(s)
		await frames(3)
	say("cast %d spells, infusion now %s" % [p.unlocked_spells().size(), Game.infusion])
	# bindings: swap and use every slot
	Game.bind("q", "meteor")
	Game.bind("t", "firebolt")
	say("binds after swaps: %s" % Game.binds)
	for sl in Skills.SLOTS:
		Game.mana = 999
		Game.stamina = 999
		p.cds = {}
		p.use_slot(sl[0])
		await frames(3)
	Game.binds = Skills.DEFAULT_BINDS.duplicate()
	# infusion: two casts then a swing releases the pair
	Game.infusion = []
	tgt.position = p.position + p.aim * 50
	for sid in ["firebolt", "waterjet"]:
		p.cds = {}
		Game.mana = 999
		p._cast_spell(Skills.spell(sid))
	say("charged %s -> ready %s" % [Game.infusion, Game.infusion_ready().get("name", "-")])
	p.atk_cd = 0
	p._attack()
	await frames(20)
	say("after swing: infusion %s, found %s" % [Game.infusion, Game.infusions_found.keys()])
	# every pair and triple releases, melee and ranged
	var Inf = load("res://scripts/core/infusion.gd")
	var Infx = load("res://scripts/entities/infusions.gd")
	var n_ok := 0
	for st_set in Inf.all_sets():
		Game.infusion = st_set.duplicate()
		var rr: Dictionary = Game.take_infusion()
		if rr.size() > 0:
			n_ok += 1
			Infx.release(p, rr, p.position + p.aim * 60, p.aim)
			await frames(4)
	say("released %d / %d infusion sets" % [n_ok, Inf.all_sets().size()])
	await frames(150)
	var bow := ""
	var staff := ""
	for id in DB.items:
		if DB.items[id].get("weapon_type", "") == "shortbow" and bow == "":
			bow = id
		if DB.items[id].get("weapon_type", "") == "staff" and staff == "":
			staff = id
	var sword_uid: int = Game.equipped["weapon"]
	for wid in ["", bow, staff]:
		if wid != "":
			var gi := Game.add_gear(wid, 1, false, false)
			Game.equipped["weapon"] = gi["uid"]
		else:
			Game.equipped["weapon"] = sword_uid
		Game.recalc()
		var names: Array = []
		for aid in ["weaponskill", "whirlwind", "dashstrike", "sunder", "volley", "rain", "pierceshot"]:
			Game.binds["rmb"] = aid
			var ar: Dictionary = p.slot_ability("rmb")
			Game.stamina = 999
			Game.mana = 999
			p.cds = {}
			var before_sta: float = Game.stamina + Game.mana
			p.use_slot("rmb")
			if Game.stamina + Game.mana < before_sta:
				names.append(ar.get("name", "?"))
			await frames(4)
		# a ranged infusion: the shot releases where it lands
		Game.infusion = ["earth", "earth", "earth"]
		p.atk_cd = 0
		p._attack()
		for j in 3:
			p.atk_cd = 0
			p._attack()
			await frames(2)
		await frames(15)
		say("arts usable with %s: %s" % [wid if wid != "" else "sword", ", ".join(names)])
	Game.binds = Skills.DEFAULT_BINDS.duplicate()
	Game.equipped["weapon"] = sword_uid
	Game.recalc()
	# combos and statuses
	tgt.position = p.position + Vector2(60, 0)
	var wpk := {"amt": 5.0, "phys": "water", "elem": "", "pure": true, "school": "water"}
	tgt.take_hit(wpk, Vector2.ZERO)
	var soaked: bool = tgt.soak > 0
	tgt.take_hit({"amt": 5.0, "phys": "fire", "elem": "", "pure": true, "school": "fire"}, Vector2.ZERO)
	say("combo steam: soaked %s -> soak %.1f burn %.1f" % [soaked, tgt.soak, tgt.burn])
	tgt.take_hit(wpk, Vector2.ZERO)
	tgt.take_hit({"amt": 5.0, "phys": "wind", "elem": "", "pure": true, "school": "wind"}, Vector2.ZERO)
	say("combo conduct+firestorm: stun %.2f" % tgt.stun)
	tgt.take_hit(wpk, Vector2.ZERO)
	tgt.take_hit({"amt": 5.0, "phys": "earth", "elem": "", "pure": true, "school": "earth"}, Vector2.ZERO)
	say("combo mudlock: root %.2f sunder %.1f" % [tgt.root, tgt.sunder])
	tgt.hp = 1
	tgt.take_hit({"amt": 50.0, "phys": "slash", "elem": "", "school": "melee"}, Vector2.ZERO)
	say("training target dead %s" % tgt.dead)
	# defensive passives
	Game.hp = 5
	p.invuln = 0
	p.dodge_t = 0
	p.take_hit(99999, 1)
	say("phoenix heart: dead %s hp %d" % [p.dead, Game.hp])
	p.invuln = 0
	p.take_hit(Game.st["max_hp"] * 0.3, 1)
	say("stoneskin buff %s dr %.2f" % [Game.buffs.has("stoneskin"), Game.st["dr"]])
	Game.hp = Game.st["max_hp"]
	await frames(30)
	# attack chains: every weapon family runs its whole chain against a sturdy target
	var Ch = load("res://scripts/core/chains.gd")
	var keep_w: int = Game.equipped["weapon"]
	for fam in Ch.CHAINS:
		var wid := ""
		for id in DB.items:
			if DB.items[id].get("weapon_type", "") == fam:
				wid = id
				break
		if fam != "fists" and wid == "":
			say("chain %s: no weapon in the data" % fam)
			continue
		if wid != "":
			var g := Game.add_gear(wid, 1, false, false)
			Game.equipped["weapon"] = g["uid"]
		else:
			Game.equipped["weapon"] = 0
		Game.recalc()
		var dummy = Game.world.spawn_enemy(load("res://scripts/core/spawns.gd").wildlife("boar", 1), p.position + p.aim * 40)
		dummy.max_hp = 1e7
		dummy.hp = 1e7
		dummy.passive = true
		var names: Array = []
		var n: int = Ch.CHAINS[fam].size()
		for i in n + 1:
			# keep the target just ahead (lunges and knockback move things around)
			dummy.position = p.position + Vector2(minf(56.0, float(Game.st["prof"].get("range", 200)) * 0.8), 0)
			dummy.kb = Vector2.ZERO
			p.aim = Vector2.RIGHT
			p.atk_cd = 0
			p._attack()
			names.append(p.last_chain["name"])
			await frames(3)
		await frames(20)
		say("chain %s (%s): %s | dmg %.0f" % [fam, wid if wid != "" else "-", " > ".join(names), 1e7 - dummy.hp])
		dummy.queue_free()
		Game.world.enemies.erase(dummy)
	Game.equipped["weapon"] = keep_w
	Game.recalc()
	say("combat ok")
	# vault
	var v = DB.vault_by_id["rootcellar_warrens"]
	Game.take("rootcellar_warrens_keystone", 1)
	main.enter_vault(v)
	await frames(20)
	var vw = Game.world
	say("in vault %s: rooms %d enemies %d rare %s" % [vw.world_name, vw.rooms.size(), vw.enemies.size(), vw.rare_stirring])
	tracker("vault")
	p.position = vw.guardian.position + Vector2(0, 120)
	Game.hp = 99999
	await frames(60)
	vw.guardian.true_form = false
	vw.guardian.take_hit({"amt": 1e9, "phys": "fire", "elem": ""}, Vector2.ZERO)
	await frames(10)
	say("guardian dead %s cleared %s quest %d" % [vw.guardian_dead, Game.cleared, Game.quest_stage])
	tracker("vault cleared")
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
	say("save/load ok: level %d crowns %d fire lv %d binds %s found %d" % [Game.level, Game.crowns, Game.skill_lv("fire"), Game.binds["q"], Game.infusions_found.size()])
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

extends Node
## Visual check: godot --path . -- --shots   (writes PNGs to user://shots)

const Skills = preload("res://scripts/core/skills.gd")
var main
var dir := "user://shots"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.save_path = "user://test_save.json"
	DirAccess.make_dir_recursive_absolute(dir)
	run()

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir + "/" + n + ".png")
	print("[SHOT] ", ProjectSettings.globalize_path(dir + "/" + n + ".png"))

func run() -> void:
	await frames(5)
	await shot("00_title")
	main.open_window("net")
	await frames(3)
	await shot("00_coop")
	main.open_win.close()
	await frames(3)
	main.start_game(false)
	await frames(60)
	await shot("01_town")
	var p = Game.player
	var ow = main.overworld
	for rn in ["Whisperwood Edge", "Thornmere", "Lantern Bog", "Highfold Pass"]:
		var c: Vector2 = ow.REGIONS[rn]["c"]
		main.enter_world(ow, Vector2(c.x * 32, c.y * 32))
		await frames(40)
		await shot("02_" + rn.replace(" ", "_"))
	Game.time_of_day = 0.9
	main.enter_world(ow, ow.gate_spot + Vector2(0, 80))
	await frames(30)
	ow.world_process(0.6)
	await frames(10)
	await shot("03_town_night")
	Game.time_of_day = 0.4
	Game.add("fieldstone", 4)
	Game.add("timber", 4)
	Game.add("iron_ingot", 6)
	Game.add("vaultshard_i", 6)
	main.open_window("craft", "craft")
	var cw = main.windows["craft"]
	cw.selected = "blank_keystone"
	cw.refresh()
	await frames(3)
	await shot("04_craft")
	main.open_win.close()
	main.open_window("inventory")
	await frames(3)
	await shot("05_inventory")
	main.open_win.close()
	main.open_window("gate")
	var gw = main.windows["gate"]
	gw.sel = "rootcellar_warrens"
	gw.refresh()
	await frames(3)
	await shot("06_gate")
	main.open_win.close()
	Game.level = 8
	Game.recalc()
	main.enter_vault(DB.vault_by_id["rootcellar_warrens"])
	await frames(40)
	await shot("07_vault_threshold")
	var vw = Game.world
	p.position = vw.find_free_near(vw.center_of(vw.rooms[1]["c"]) + Vector2(0, 60), 12)
	Game.hp = 9999
	await frames(50)
	p._attack()
	await frames(4)
	await shot("08_vault_fight")
	p.position = vw.guardian.position + Vector2(0, 160)
	await frames(90)
	await shot("09_guardian")
	main.enter_vault(DB.vault_by_id["drowned_chapel"])
	await frames(40)
	await shot("10_drowned_chapel")
	main.enter_mine(3)
	await frames(40)
	await shot("11_mine")
	main.enter_world(main.overworld, main.overworld.gate_spot)
	await frames(5)
	Game.near = {"anvil": true}
	Game.add("emberglass_ingot", 3)
	Game.add("rootmothers_heartwood", 1)
	main.open_window("craft", "forge")
	var cw2 = main.windows["craft"]
	cw2.selected = "forge:iron_greataxe"
	cw2.forge_ingot = "emberglass_ingot"
	cw2.forge_bonus = "rootmothers_heartwood"
	cw2.refresh()
	await frames(3)
	await shot("13_forge")
	main.open_win.close()
	main.open_window("map")
	await frames(3)
	await shot("12_map")
	main.open_win.close()
	# disciplines
	for pair in [["fire", 12], ["earth", 22], ["water", 20], ["wind", 20], ["melee", 15], ["ranged", 6]]:
		Game.skills[pair[0]] = {"lv": pair[1], "xp": int(Skills.xp_next(pair[1]) * 0.4)}
	Game.recalc()
	main.open_window("skills", "earth")
	await frames(3)
	await shot("14_disciplines")
	main.windows["skills"]._pick("combos")
	await frames(3)
	await shot("15_combos")
	main.open_win.close()
	main.enter_vault(DB.vault_by_id["rootcellar_warrens"])
	await frames(30)
	var vw3 = Game.world
	p.position = vw3.find_free_near(vw3.center_of(vw3.rooms[1]["c"]), 12)
	Game.hp = 9999
	for e in vw3.enemies_near(p.position, 600):
		e.aggroed = true
	await frames(40)
	for sid in ["maelstrom", "firewall", "cyclone", "spikes"]:
		Game.mana = 999
		p.cds = {}
		p._cast_spell(Skills.spell(sid))
		await frames(8)
	await frames(10)
	await shot("16_spells")
	Game.mana = 999
	p.cds = {}
	p._cast_spell(Skills.spell("quake"))
	await frames(6)
	await shot("17_quake")
	# infusions
	await frames(90)
	for sid in ["waterjet", "gust"]:
		p.cds = {}
		Game.mana = 999
		p._cast_spell(Skills.spell(sid))
	await frames(2)
	await shot("18_infusion_ready")
	p.atk_cd = 0
	p._attack()
	await frames(25)
	await shot("19_thunderhead")
	Game.infusion = ["fire", "fire", "fire"]
	p.atk_cd = 0
	p._attack()
	await frames(30)
	await shot("20_inferno")
	main.enter_world(main.overworld, main.overworld.gate_spot)
	await frames(5)
	main.open_window("skills", "infusions")
	await frames(3)
	await shot("21_infusions_page")
	main.open_win.close()
	print("[SHOT] DONE")
	get_tree().quit()

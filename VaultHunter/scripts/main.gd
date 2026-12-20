extends Node
## Root: owns the worlds, the player, the HUD and every window.

const Overworld = preload("res://scripts/world/overworld.gd")
const Mine = preload("res://scripts/world/mine.gd")
const Vault = preload("res://scripts/world/vault.gd")
const Player = preload("res://scripts/entities/player.gd")
const Fox = preload("res://scripts/entities/fox.gd")
const K = preload("res://scripts/ui/kit.gd")
const HUD = preload("res://scripts/ui/hud.gd")
const CraftWin = preload("res://scripts/ui/craft_window.gd")
const InvWin = preload("res://scripts/ui/inventory_window.gd")
const MarketWin = preload("res://scripts/ui/market_window.gd")
const TemperWin = preload("res://scripts/ui/temper_window.gd")
const GateWin = preload("res://scripts/ui/gate_window.gd")
const Misc = preload("res://scripts/ui/misc_windows.gd")
const SkillsWin = preload("res://scripts/ui/skills_window.gd")
const NetWin = preload("res://scripts/ui/net_window.gd")

var world_root: Node2D
var overworld = null
var current = null
var player = null
var fox = null
var canvas_mod: CanvasModulate
var ui_layer: CanvasLayer
var ui_root: Control
var hud
var windows: Dictionary = {}
var open_win = null
var autosave_t := 150.0
var mine_depth := 0

func _ready() -> void:
	Game.main = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	world_root = Node2D.new()
	world_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world_root)
	canvas_mod = CanvasModulate.new()
	add_child(canvas_mod)
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)
	ui_root = Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = K.make_theme()
	ui_layer.add_child(ui_root)
	hud = HUD.new()
	ui_root.add_child(hud)
	_make_windows()
	get_tree().paused = true
	open_window("menu", "title")
	if "--catalogue" in OS.get_cmdline_user_args():
		load("res://scripts/gfx/catalogue.gd").write()
		print("[CATALOGUE] written")
		get_tree().quit()
		return
	if "--bake-sprites" in OS.get_cmdline_user_args():
		var bk = load("res://scripts/gfx/sprite_baker.gd").new()
		add_child(bk)
		return
	if "--shots" in OS.get_cmdline_user_args():
		var sh = load("res://scripts/shots.gd").new()
		sh.main = self
		add_child(sh)
	if "--autotest" in OS.get_cmdline_user_args():
		var t = load("res://scripts/autotest.gd").new()
		t.main = self
		add_child(t)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nettest"):
			var nt = load("res://scripts/nettest.gd").new()
			nt.main = self
			add_child(nt)
			break

func _make_windows() -> void:
	var defs := [
		["craft", CraftWin.new(), "Crafting", Vector2(1180, 720)],
		["inventory", InvWin.new(), "Vault Hunter", Vector2(1300, 760)],
		["market", MarketWin.new(), "Market Square", Vector2(1000, 640)],
		["temper", TemperWin.new(), "Tempering Hall", Vector2(1040, 660)],
		["gate", GateWin.new(), "The Gate Circle", Vector2(1180, 740)],
		["journal", null, "", Vector2.ZERO],
		["skills", SkillsWin.new(), "Disciplines", Vector2(1040, 720)],
		["lodge", Misc.LodgeWin.new(), "Vault Hunters' Lodge", Vector2(1000, 560)],
		["house", Misc.HouseWin.new(), "Hearthstone Lane", Vector2(640, 440)],
		["map", Misc.MapWin.new(), "Map", Vector2(760, 800)],
		["menu", Misc.MenuWin.new(), "Vault Hunter", Vector2(560, 460)],
		["net", NetWin.new(), "Co-op", Vector2(860, 520)],
	]
	for d in defs:
		if d[1] == null:
			continue
		var w = d[1]
		ui_root.add_child(w)
		w.setup(self, d[2], d[3])
		windows[d[0]] = w
	windows["journal"] = windows["gate"]

# ------------------------------------------------------------------ game flow
func start_game(load_save: bool) -> void:
	var d := {}
	if load_save:
		d = Game.load_game()
	else:
		Game.new_game()
	if overworld:
		overworld.queue_free()
	overworld = Overworld.new()
	overworld.generate(1337)
	overworld.net_inst = "ow"
	overworld.net_meta = {"kind": "overworld"}
	if player == null:
		player = Player.new()
	Game.player = player
	player.dead = false
	var pos: Vector2 = overworld.gate_spot + Vector2(0, 110)
	if d.has("pos"):
		pos = overworld.find_free_near(Vector2(d["pos"][0], d["pos"][1]), 12)
	Game.in_game = true
	_close_all()
	get_tree().paused = false
	enter_world(overworld, pos)
	if Game.fox_bound:
		_spawn_fox()
	Game.recalc()
	hud._update_quest()
	if not load_save:
		Game.msg("Welcome to Kindlemark, Initiate. Warden Hesk Morrow waits at the Lodge, north of the Gate Circle.", K.GOLD)
		Game.msg("WASD to move, mouse to aim and attack. Press J for the journal and help.", K.DIM)

func enter_world(w, pos: Vector2) -> void:
	Net.detach_all()
	if current != null and current != w:
		current.on_exit()
		world_root.remove_child(current)
		if current != overworld:
			current.queue_free()
	if player.get_parent():
		player.get_parent().remove_child(player)
	if fox and fox.get_parent():
		fox.get_parent().remove_child(fox)
	current = w
	Game.world = w
	if w.get_parent() == null:
		world_root.add_child(w)
	w.ent.add_child(player)
	player.position = w.find_free_near(pos, 12)
	player.set_world(w)
	player.kbv = Vector2.ZERO
	player.channel = {}
	player.fishing = {}
	player.light.enabled = false
	if fox:
		w.ent.add_child(fox)
		fox.world = w
		fox.position = player.position + Vector2(-20, 10)
	w.modulate_node = canvas_mod
	canvas_mod.color = w.ambient_color() if w.has_method("ambient_color") else Color.WHITE
	hud.boss = null
	w.on_enter(player)
	Net.enter(w.net_inst, w.net_meta)

# ------------------------------------------------------------------ co-op
func player_can_act() -> bool:
	## in co-op the world keeps running behind windows, so the hunter just stands still.
	return open_win == null and not hud.chat_open()

func on_net_session() -> void:
	## the co-op window calls this once hosting starts or the host accepts us.
	if Game.in_game:
		if current == overworld:
			Net.enter(overworld.net_inst, overworld.net_meta)
		else:
			Game.msg("Joining the session: back to the Gate Circle.", Color(0.7, 0.85, 1))
			mine_depth = 0
			enter_world(overworld, overworld.gate_spot + Vector2(0, 110))
		_close_all()
		get_tree().paused = false
	else:
		start_game(Game.has_save() and windows["net"].use_save)

func follow_invite() -> void:
	## G: follow a party member into the vault they just opened.
	if not Net.invite_valid():
		Game.msg("That party has already left the vault.", K.DIM)
		Net.invite = {}
		return
	if current and current.kind == "vault":
		Game.msg("Leave this vault first (the arch at the Threshold or the Heart), then press G.", K.DIM)
		return
	var inst: String = Net.invite["inst"]
	Net.invite = {}
	join_party_vault(inst)

func join_party_vault(inst: String) -> void:
	var d: Dictionary = Net.instances.get(inst, {})
	if d.is_empty() or Net.members(inst).is_empty():
		Game.msg("That party has already left the vault.", K.DIM)
		return
	var m: Dictionary = d["meta"]
	var v: Dictionary = m.get("v", {})
	if v.is_empty():
		v = DB.vault_by_id.get(m.get("vid", ""), {})
	if v.is_empty():
		return
	enter_vault(v, int(m["seed"]), inst)

func _seeded(seed_val: int, f: Callable) -> void:
	## build a map from a seed every player shares, then go back to fresh randomness.
	seed(seed_val)
	f.call()
	randomize()
func _spawn_fox() -> void:
	if fox == null:
		fox = Fox.new()
	if fox.get_parent() == null and current:
		current.ent.add_child(fox)
		fox.world = current
		fox.position = player.position + Vector2(-20, 10)

func _process(delta: float) -> void:
	if not Game.in_game or get_tree().paused or current == null:
		return
	current.world_process(delta)
	if current.kind == "overworld":
		autosave_t -= delta
		if autosave_t <= 0:
			autosave_t = 180.0
			Game.save_game()

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if not Game.in_game:
		return
	if Net.online and open_win == null and event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not hud.chat_open():
		hud.open_chat()
		get_viewport().set_input_as_handled()
		return
	if event.is_action("pause"):
		if open_win != null:
			if open_win == windows["menu"] and windows["menu"].mode == "death":
				return
			open_win.close()
		else:
			open_window("menu", "pause")
		get_viewport().set_input_as_handled()
		return
	if player and player.dead:
		return
	for pair in [["inventory", "inventory", null], ["craft", "craft", "craft"], ["map", "map", null], ["journal", "journal", "journal"], ["skills", "skills", null]]:
		if event.is_action(pair[0]):
			if open_win == windows[pair[1]] and (pair[0] != "journal" or windows["gate"].readonly):
				open_win.close()
			else:
				open_window(pair[1], pair[2])
			get_viewport().set_input_as_handled()
			return
	if event.is_action("tracker"):
		Game.tracker_mode = (Game.tracker_mode + 1) % 3
		Game.msg(["Quest tracker: full", "Quest tracker: compact", "Quest tracker hidden (L to show)"][Game.tracker_mode], K.DIM)
		get_viewport().set_input_as_handled()
		return
	if event.is_action("follow") and Net.invite.size() > 0:
		follow_invite()
		get_viewport().set_input_as_handled()
		return
	if event.is_action("quicksave") and current and current.kind == "overworld":
		Game.save_game()
	elif event.is_action("quicksave"):
		Game.msg("You can only save in the Ashgrove Vale.", K.DIM)

func open_window(wname: String, arg = null) -> void:
	if open_win != null and open_win != windows[wname]:
		open_win.visible = false
	open_win = windows[wname]
	open_win.open(arg)
	if Game.in_game:
		Game.event("window", wname)
	get_tree().paused = not (Net.online and Game.in_game)

func _close_all() -> void:
	for k in windows:
		windows[k].visible = false
	open_win = null

func on_window_closed() -> void:
	open_win = null
	if Game.in_game:
		get_tree().paused = false
	else:
		open_window.call_deferred("menu", "title")

func mouse_over_ui() -> bool:
	if open_win != null:
		return true
	return get_viewport().gui_get_hovered_control() != null

func quit_game() -> void:
	get_tree().quit()

func manual_save() -> void:
	if current and current.kind == "overworld":
		Game.save_game()
	else:
		Game.msg("You can only save in the Ashgrove Vale. Your progress is saved when you return.", K.DIM)
	open_win.close()

func save_and_quit() -> void:
	if current and current.kind == "overworld":
		Game.save_game()
	get_tree().quit()

# ------------------------------------------------------------------ hooks used by entities/UI
func show_banner(t: String, sub: String) -> void:
	hud.show_banner(t, sub)

func set_boss(e) -> void:
	hud.boss = e

func clear_boss(e) -> void:
	if hud.boss == e:
		hud.boss = null

func refresh_home() -> void:
	if overworld:
		overworld.refresh_home()

func contract_text(c: Dictionary) -> String:
	if c["type"] == "slay":
		return "Slay %s in %s: %d / %d  (%d Crowns, %d XP)%s" % [c["target"], c["where"], c["have"], c["need"], c["reward"], c["xp"], "" if c["accepted"] else "  [not taken]"]
	return "Deliver %d %s: %d / %d  (%d Crowns, %d XP)" % [c["need"], DB.iname(c["target"]), min(Game.count(c["target"]), c["need"]), c["need"], c["reward"], c["xp"]]

func rest(cost: int) -> void:
	if Game.crowns < cost:
		Game.msg("Nan Hobble: \"A bed's 10 Crowns, love.\"", K.BAD)
		return
	Game.crowns -= cost
	Game.recalc()
	Game.hp = Game.st["max_hp"]
	Game.mana = Game.st["max_mana"]
	Game.stamina = Game.st["max_sta"]
	Game.hunger = max(Game.hunger, 40.0)
	if Game.time_of_day > 0.27:
		Game.day += 1
	Game.time_of_day = 0.27
	Game.msg("[🛏 RESTED: you wake on day %d, fully restored]" % Game.day, Color(0.7, 0.85, 1))
	Game.event("rest")
	Game.save_game()

func on_station(s, _p) -> void:
	match s.type:
		"anvil":
			open_window("craft", "craft")
		"furnace", "home_forge":
			open_window("craft", "smelt")
		"kitchen", "campfire":
			open_window("craft", "cook")
		"lapidary":
			open_window("craft", "cut")
		"temper":
			open_window("temper")
		"market":
			open_window("market")
		"lodge":
			open_window("lodge", Game.talk_hesk())
		"board":
			open_window("lodge")
		"gate":
			open_window("gate")
		"house":
			open_window("house")
		"bed":
			rest(10)
		"garden":
			if Game.garden_ready_day <= Game.day:
				Game.add("wild_herbs", 4, true, "🌿 HARVESTED from your garden")
				Game.add("plant_fiber", 3, true, "🌿 HARVESTED from your garden")
				Game.garden_ready_day = Game.day + 1
			else:
				Game.msg("The garden needs another day.", K.DIM)
		"sorrel":
			if not Game.fox_bound:
				Game.fox_bound = true
				_spawn_fox()
				Game.msg("Sorrel the gate fox bounds after you. She will fetch loot, and grows a tail for every grade you clear.", Color(1, 0.7, 0.4))
				Game.event("sorrel")
				current.remove_interactable(s)
				s.queue_free()
		"deeps":
			enter_mine(1)
		"mine_down":
			enter_mine(mine_depth + 1)
		"mine_up":
			if mine_depth <= 1:
				mine_depth = 0
				var d = _find_station(overworld, "deeps")
				enter_world(overworld, d.position + Vector2(0, 50))
			else:
				enter_mine(mine_depth - 1, true)
		"exit_arch", "heart_arch":
			leave_vault()

func _find_station(w, t: String):
	for s in w.stations:
		if is_instance_valid(s) and s.type == t:
			return s
	return null

func enter_mine(depth: int, from_below: bool = false) -> void:
	mine_depth = depth
	Game.event("enter_mine", depth)
	var m = Mine.new()
	# share a cave with any party member already at this depth
	var prefix := "m:%d:" % depth
	var inst := Net.find_instance(prefix)
	var sd := int(inst.substr(prefix.length())) if inst != "" else randi() % 1000000000
	_seeded(sd, m.generate.bind(depth))
	m.net_inst = prefix + str(sd)
	m.net_meta = {"kind": "mine", "depth": depth, "seed": sd}
	var pos: Vector2 = m.spawn_point
	if from_below:
		var d = _find_station(m, "mine_down")
		if d:
			pos = d.position + Vector2(0, 40)
	enter_world(m, pos)

func enter_vault(v: Dictionary, seed_val: int = -1, join_inst: String = "") -> void:
	_close_all()
	get_tree().paused = false
	if join_inst != "":
		Game.msg("[🗝 You step through the arch after your party into the %s.]" % v["name"], Color(0.7, 0.85, 1))
	else:
		Game.msg("[🗝 GATE OPENED: the %s arch blazes. The Keystone is spent.]" % v["name"], Color(0.7, 0.85, 1))
	Game.event("open_vault", v["id"])
	if v.get("secret", false) and join_inst == "":
		DB.reroll_undergate()
		v = DB.undergate
		Game.msg("Nobody at the Lodge will talk about the Undergate. Now you know why.", Color(0.85, 0.7, 1.0))
	if seed_val < 0:
		seed_val = randi() % 1000000000
	var vw = Vault.new()
	_seeded(seed_val, vw.generate.bind(v))
	vw.net_inst = join_inst if join_inst != "" else "v:%s:%d:%d" % [v["id"], Net.my_id(), seed_val]
	vw.net_meta = {"kind": "vault", "vid": v["id"], "name": v["name"], "band": v["band"], "seed": seed_val}
	if v.get("secret", false):
		vw.net_meta["v"] = Net.clean(v)
	enter_world(vw, vw.spawn_point)
	if join_inst == "":
		Net.invite_party(vw.net_inst, v["name"])

func leave_vault() -> void:
	Game.msg("You step back through the arch into the Gate Circle.", Color(0.7, 0.85, 1))
	enter_world(overworld, overworld.gate_spot + Vector2(0, 110))
	Game.save_game()

func on_player_death() -> void:
	Game.msg("[☠ YOU HAVE FALLEN]", K.BAD)
	open_window("menu", "death")

func respawn() -> void:
	var loss := int(Game.crowns * 0.1)
	Game.crowns -= loss
	Game.recalc()
	Game.hp = Game.st["max_hp"] * 0.6
	Game.mana = Game.st["max_mana"] * 0.5
	Game.stamina = Game.st["max_sta"]
	player.dead = false
	player.invuln = 2.0
	if open_win:
		open_win.visible = false
		open_win = null
	get_tree().paused = false
	mine_depth = 0
	enter_world(overworld, overworld.gate_spot + Vector2(0, 110))
	Game.msg("Lodge healers patch you up at the Gate Circle. (-%d Crowns)" % loss, K.DIM)

extends RefCounted
## Smaller windows: Lodge, House, Map and the menus.


class LodgeWin extends "res://scripts/ui/win.gd":
	var talk: Label
	var rank_box: VBoxContainer
	var con_box: VBoxContainer
	var said := ""
	func build() -> void:
		talk = K.label("", 15, K.TEXT, true)
		body.add_child(talk)
		body.add_child(K.sep())
		var row := K.hbox(16)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.add_child(row)
		rank_box = K.vbox(4)
		rank_box.custom_minimum_size.x = 380
		row.add_child(rank_box)
		con_box = K.vbox(6)
		K.expand(con_box)
		row.add_child(con_box)
	func open(arg = null) -> void:
		said = arg if arg is String else ""
		super.open(arg)
	func refresh() -> void:
		title_lbl.text = "Vault Hunters' Lodge · Warden Hesk Morrow"
		talk.text = said if said != "" else "Warden Hesk: \"%s.\"" % Game.quest_text()
		K.clear(rank_box)
		var r := Game.rank()
		rank_box.add_child(K.label("Vault Hunter Card", 17, K.GOLD))
		rank_box.add_child(K.label("Rank: %s   Level %d" % [DB.RANK_NAMES[r], Game.level], 15))
		rank_box.add_child(K.label("You may wear gear up to %s." % DB.grade_name(Game.max_equip_tier()), 13, K.DIM))
		if r < 10:
			rank_box.add_child(K.label("Next rank: %s. Clear every band %d Vault:" % [DB.RANK_NAMES[r + 1], r + 1], 14, K.TEXT, true))
			for v in DB.vaults:
				if v["band"] == r + 1:
					var done: bool = Game.cleared.get(v["id"], 0) > 0
					rank_box.add_child(K.label(("✔ " if done else "· ") + v["name"], 14, K.GOOD if done else K.DIM))
		K.clear(con_box)
		con_box.add_child(K.label("Contracts board", 17, K.GOLD))
		for i in Game.contracts.size():
			var c: Dictionary = Game.contracts[i]
			var h := K.hbox(8)
			h.add_child(K.expand(K.label(main.contract_text(c), 14, K.GOOD if Game.contract_done(c) else K.TEXT, true)))
			if not c["accepted"]:
				h.add_child(K.button("Accept", _accept.bind(i)))
			else:
				var b := K.button("Turn in", _turn_in.bind(i))
				b.disabled = not Game.contract_done(c)
				h.add_child(b)
			con_box.add_child(h)
		var rr := K.button("Post new contracts (25 Crowns)", _reroll)
		rr.disabled = Game.crowns < 25
		con_box.add_child(rr)
	func _accept(i: int) -> void:
		Game.contracts[i]["accepted"] = true
		Game.event("contract", i)
		Game.quest_changed.emit()
		refresh()
	func _turn_in(i: int) -> void:
		Game.turn_in(i)
		refresh()
	func _reroll() -> void:
		Game.crowns -= 25
		Game.gen_contracts()
		Game.quest_changed.emit()
		refresh()

class HouseWin extends "res://scripts/ui/win.gd":
	var box: VBoxContainer
	func build() -> void:
		box = K.vbox(10)
		body.add_child(box)
	func refresh() -> void:
		title_lbl.text = "Hearthstone Lane · %d Crowns" % Game.crowns
		K.clear(box)
		if not Game.house:
			box.add_child(K.label("A narrow timber house with a yard for a forge and a garden. Yours for %d Crowns." % Game.HOUSE_COST, 15, K.TEXT, true))
			var b := K.button("Buy the house (%d Crowns)" % Game.HOUSE_COST, _buy_house, 260)
			b.disabled = Game.crowns < Game.HOUSE_COST
			box.add_child(b)
			return
		box.add_child(K.label("Your house on Hearthstone Lane. Sleeping here is free and saves the game.", 15, K.TEXT, true))
		box.add_child(K.button("Sleep until morning", _sleep, 240))
		box.add_child(K.sep())
		var ft := Game.forge_tier
		box.add_child(K.label("Home Forge: tier %d (melts up to %s)" % [ft, DB.grade_name(Game.FORGE_MAX_SMELT[ft])], 15, K.GOLD))
		if ft < 3:
			var cost: int = Game.FORGE_COST[ft + 1]
			var b := K.button("%s the Home Forge to tier %d (melts %s) · %d Crowns" % ["Build" if ft == 0 else "Upgrade", ft + 1, DB.grade_name(Game.FORGE_MAX_SMELT[ft + 1]), cost], _forge, 460)
			b.disabled = Game.crowns < cost
			box.add_child(b)
		box.add_child(K.sep())
		if not Game.garden:
			var g := K.button("Plant a garden (300 Crowns): herbs and fibre every day", _garden, 460)
			g.disabled = Game.crowns < 300
			box.add_child(g)
		else:
			box.add_child(K.label("Garden: ready on day %d (today is day %d)." % [Game.garden_ready_day, Game.day], 14))
	func _buy_house() -> void:
		if Game.crowns < Game.HOUSE_COST:
			return
		Game.crowns -= Game.HOUSE_COST
		Game.house = true
		Game.msg("[🏠 HOUSE BOUGHT: Hearthstone Lane is home]", K.GOLD)
		refresh()
	func _forge() -> void:
		var cost: int = Game.FORGE_COST[Game.forge_tier + 1]
		if Game.crowns < cost:
			return
		Game.crowns -= cost
		Game.forge_tier += 1
		Game.msg("[🔥 HOME FORGE: tier %d. It melts up to %s]" % [Game.forge_tier, DB.grade_name(Game.FORGE_MAX_SMELT[Game.forge_tier])], K.GOLD)
		main.refresh_home()
		refresh()
	func _garden() -> void:
		if Game.crowns < 300:
			return
		Game.crowns -= 300
		Game.garden = true
		Game.garden_ready_day = Game.day + 1
		main.refresh_home()
		refresh()
	func _sleep() -> void:
		main.rest(0)
		close()

class MapWin extends "res://scripts/ui/win.gd":
	var tex: TextureRect
	var overlay: Control
	func build() -> void:
		var c := Control.new()
		c.custom_minimum_size = Vector2(720, 720)
		c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		body.add_child(c)
		tex = TextureRect.new()
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_SCALE
		tex.size = Vector2(720, 720)
		tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		c.add_child(tex)
		overlay = Control.new()
		overlay.size = Vector2(720, 720)
		overlay.draw.connect(_draw_overlay)
		c.add_child(overlay)
	func refresh() -> void:
		var w = Game.world
		title_lbl.text = "Map · " + (w.world_name if w else "")
		if w:
			tex.texture = w.minimap
		overlay.queue_redraw()
	func _draw_overlay() -> void:
		var w = Game.world
		if w == null:
			return
		var sx: float = 720.0 / w.W
		var sy: float = 720.0 / w.H
		var f := ThemeDB.fallback_font
		if w.kind == "overworld":
			for i in w.region_names.size():
				var c: Vector2 = w.region_centers[i]
				var n: String = w.region_names[i]
				var ts := f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
				var p := Vector2(c.x * sx - ts.x / 2, c.y * sy)
				overlay.draw_string_outline(f, p, n, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.9))
				overlay.draw_string(f, p, n, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.95, 0.8))
		for s in w.stations:
			if is_instance_valid(s) and s.type in ["deeps", "mine_down", "mine_up", "exit_arch", "heart_arch", "gate", "campfire"]:
				overlay.draw_circle(Vector2(s.position.x / 32.0 * sx, s.position.y / 32.0 * sy), 4, Color(0.5, 0.8, 1.0))
		if Game.player:
			var pp: Vector2 = Game.player.position / 32.0 * Vector2(sx, sy)
			overlay.draw_circle(pp, 6, Color(0, 0, 0))
			overlay.draw_circle(pp, 4, Color(1, 0.9, 0.3))

class MenuWin extends "res://scripts/ui/win.gd":
	var box: VBoxContainer
	var mode := "title"
	func build() -> void:
		box = K.vbox(10)
		body.add_child(box)
	func open(arg = null) -> void:
		mode = arg if arg is String else "pause"
		super.open(arg)
	func refresh() -> void:
		K.clear(box)
		match mode:
			"title":
				title_lbl.text = "VAULT HUNTER · Ashgrove Vale"
				box.add_child(K.label("Forty Vaults. Forty Guardians. One key at a time.", 17, K.GOLD))
				box.add_child(K.label("You are a fresh Initiate of the Vault Hunters' Lodge in Kindlemark. Your pockets are empty. Your blade is iron. The Vaults are waiting.", 15, K.TEXT, true))
				box.add_child(K.sep())
				if Game.has_save():
					box.add_child(K.button("Continue", main.start_game.bind(true), 300))
				box.add_child(K.button("New Hunter", main.start_game.bind(false), 300))
				box.add_child(K.button("Co-op (ZeroTier / LAN)", main.open_window.bind("net"), 300))
				box.add_child(K.button("Quit", main.quit_game, 300))
				box.add_child(K.label("WASD move · mouse aim · LMB attack · RMB/Q/E/R/T abilities · Space dodge · F interact · I/K/C/J/M menus", 13, K.DIM, true))
			"pause":
				title_lbl.text = "Menu (co-op: the world keeps running)" if Net.online else "Paused"
				box.add_child(K.button("Resume", close, 300))
				box.add_child(K.button("Save game", main.manual_save, 300))
				box.add_child(K.button("Journal & help", main.open_window.bind("journal", "journal"), 300))
				box.add_child(K.button("Co-op: %s" % ("session" if Net.online else "host or join"), main.open_window.bind("net"), 300))
				if Net.online:
					box.add_child(K.label("Co-op: the world keeps running while menus are open.", 13, K.DIM, true))
				box.add_child(K.button("Save and quit", main.save_and_quit, 300))
			"death":
				title_lbl.text = "You have fallen"
				var where := "the Gate Circle" if Game.world and Game.world.kind == "vault" else "Kindlemark"
				box.add_child(K.label("Lodge healers drag you back to %s. You lose 10%% of your Crowns." % where, 15, K.TEXT, true))
				box.add_child(K.button("Rise again", main.respawn, 300))

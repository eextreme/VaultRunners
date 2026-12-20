extends "res://scripts/ui/win.gd"
## Marla Coin's Market Square: buy Vale goods, sell anything at half value.

var tabs: TabContainer
var buy_list: ItemList
var sell_list: ItemList
var detail: VBoxContainer
var sel := {}

func build() -> void:
	var row := K.hbox(10)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	tabs = TabContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(tabs)
	buy_list = K.item_list()
	buy_list.name = "Buy"
	buy_list.item_selected.connect(func(i): _sel({"mode": "buy", "id": buy_list.get_item_metadata(i)}))
	tabs.add_child(buy_list)
	sell_list = K.item_list()
	sell_list.name = "Sell"
	sell_list.item_selected.connect(func(i): _sel(sell_list.get_item_metadata(i)))
	tabs.add_child(sell_list)
	detail = K.vbox(8)
	detail.custom_minimum_size.x = 340
	row.add_child(detail)

func refresh() -> void:
	title_lbl.text = "Market Square · Marla Coin · You carry %d Crowns" % Game.crowns
	buy_list.clear()
	var ids: Array = DB.buyable.duplicate()
	ids.sort_custom(func(a, b): return DB.items[a]["buy_price"] < DB.items[b]["buy_price"])
	for id in ids:
		K.add_item(buy_list, "%s  —  %d Crowns" % [DB.iname(id), DB.items[id]["buy_price"]], id)
	sell_list.clear()
	var sids := Game.stacks.keys()
	sids.sort_custom(func(a, b): return DB.iname(a) < DB.iname(b))
	for id in sids:
		K.add_item(sell_list, "%s x%d  —  %d each" % [DB.iname(id), Game.stacks[id], DB.sell_value(id)], id, -1, {"mode": "sell", "id": id})
	for g in Game.gear:
		if Game.is_equipped(g["uid"]):
			continue
		K.add_item(sell_list, "%s  —  %d" % [DB.gear_display_name(g["id"], g["tier"], g["mw"], g.get("x", {})), DB.sell_value(g["id"], g["tier"])], g["id"], g["tier"], {"mode": "sellgear", "uid": g["uid"]})
	_detail()

func _sel(d: Dictionary) -> void:
	sel = d
	_detail()

func _detail() -> void:
	K.clear(detail)
	if sel.is_empty():
		detail.add_child(K.label("\"Fieldstone, copper and resin for your first Keystone? 14 Crowns the lot, love.\"\n\nEverything sells back at half its value.", 14, K.DIM, true))
		return
	match sel["mode"]:
		"buy":
			var id: String = sel["id"]
			var price: int = DB.items[id]["buy_price"]
			detail.add_child(K.icon(id, -1, 48))
			detail.add_child(K.label(DB.describe(id), 13, K.TEXT, true))
			var h := K.hbox(6)
			for n in [1, 5, 10]:
				var b := K.button("Buy %d (%d)" % [n, price * n], _buy.bind(id, n))
				b.disabled = Game.crowns < price * n
				h.add_child(b)
			detail.add_child(h)
		"sell":
			var id: String = sel["id"]
			if Game.count(id) <= 0:
				sel = {}
				_detail()
				return
			detail.add_child(K.icon(id, -1, 48))
			detail.add_child(K.label(DB.describe(id), 13, K.TEXT, true))
			var h := K.hbox(6)
			h.add_child(K.button("Sell 1 (%d)" % DB.sell_value(id), _sell.bind(id, 1)))
			h.add_child(K.button("Sell all (%d)" % (DB.sell_value(id) * Game.count(id)), _sell.bind(id, Game.count(id))))
			detail.add_child(h)
		"sellgear":
			var g := Game.gear_inst(sel["uid"])
			if g.is_empty():
				sel = {}
				_detail()
				return
			detail.add_child(K.icon(g["id"], g["tier"], 48))
			detail.add_child(K.label(DB.describe(g["id"], g["tier"], g["mw"], g.get("x", {})), 13, K.TEXT, true))
			detail.add_child(K.button("Sell (%d Crowns)" % DB.sell_value(g["id"], g["tier"]), _sell_gear.bind(g["uid"])))

func _buy(id: String, n: int) -> void:
	var price: int = DB.items[id]["buy_price"] * n
	if Game.crowns < price:
		return
	Game.crowns -= price
	Game.add(id, n, true, "🛒 BOUGHT for %d Crowns" % price)
	refresh()

func _sell(id: String, n: int) -> void:
	if Game.take(id, n):
		var v := DB.sell_value(id) * n
		Game.crowns += v
		Game.msg("[💰 SOLD: %dx %s for %d Crowns]" % [n, DB.iname(id), v], Color(1, 0.85, 0.4))
		Game.event("sell", id)
	refresh()

func _sell_gear(uid: int) -> void:
	var g := Game.gear_inst(uid)
	if g.is_empty():
		return
	var v := DB.sell_value(g["id"], g["tier"])
	Game.remove_gear(uid)
	Game.crowns += v
	Game.msg("[💰 SOLD: %s for %d Crowns]" % [DB.gear_display_name(g["id"], g["tier"], g["mw"], g.get("x", {})), v], Color(1, 0.85, 0.4))
	Game.event("sell", g["id"])
	sel = {}
	refresh()

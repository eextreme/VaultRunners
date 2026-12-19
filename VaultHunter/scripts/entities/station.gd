extends Node2D
## Interactable places and people: anvils, furnaces, traders, arches, ladders.

const DEFS = {
	"anvil": {"npc": "Bryn Tallow", "prompt": "Craft at the anvil", "reach": 130.0},
	"furnace": {"npc": "", "prompt": "Smelt ore at the furnace", "reach": 130.0},
	"temper": {"npc": "Orrin Vey", "prompt": "Tempering Hall: upgrade, exalt, socket", "reach": 120.0},
	"market": {"npc": "Marla Coin", "prompt": "Trade at the Market Square", "reach": 110.0},
	"lapidary": {"npc": "Tamsin Reed", "prompt": "Cut gems", "reach": 110.0},
	"kitchen": {"npc": "Nan Hobble", "prompt": "Cook at the Last Lantern kitchen", "reach": 120.0},
	"campfire": {"npc": "", "prompt": "Cook at the campfire", "reach": 110.0},
	"lodge": {"npc": "Warden Hesk Morrow", "prompt": "Talk to Warden Hesk", "reach": 110.0},
	"board": {"npc": "", "prompt": "Read the contracts board", "reach": 90.0},
	"gate": {"npc": "", "prompt": "Gate Circle: open a Vault", "reach": 150.0},
	"house": {"npc": "", "prompt": "Hearthstone Lane house", "reach": 100.0},
	"home_forge": {"npc": "", "prompt": "Use your Home Forge", "reach": 130.0},
	"bed": {"npc": "", "prompt": "Rest at the Last Lantern Inn (10 Crowns)", "reach": 80.0},
	"deeps": {"npc": "", "prompt": "Descend into the Coppervein Deeps", "reach": 80.0},
	"mine_up": {"npc": "", "prompt": "Climb up", "reach": 70.0},
	"mine_down": {"npc": "", "prompt": "Descend deeper", "reach": 70.0},
	"exit_arch": {"npc": "", "prompt": "Leave the Vault through the Arrival Arch", "reach": 80.0},
	"heart_arch": {"npc": "", "prompt": "Leave through the Heart Arch", "reach": 90.0},
	"garden": {"npc": "", "prompt": "Tend the garden", "reach": 80.0},
	"sorrel": {"npc": "Sorrel", "prompt": "Pet Sorrel the gate fox", "reach": 60.0},
	"waystone": {"npc": "", "prompt": "Waystone: travel", "reach": 80.0},
}

var world
var type := "anvil"
var label := ""
var data: Dictionary = {}
var reach := 120.0
var radius := 18.0
var t := 0.0
var npc_col := Color.WHITE

func _ready() -> void:
	var d: Dictionary = DEFS.get(type, {})
	reach = d.get("reach", 110.0)
	if label == "":
		label = d.get("npc", "")
	var h := float(abs(label.hash()) % 1000) / 1000.0
	npc_col = Color.from_hsv(h, 0.45, 0.75)
	if type in ["furnace", "campfire", "gate", "home_forge", "deeps", "exit_arch", "heart_arch", "waystone", "mine_down"]:
		var Decor = load("res://scripts/entities/decor.gd")
		var lc := Color(1.0, 0.6, 0.3)
		if type in ["gate", "exit_arch", "heart_arch", "waystone"]:
			lc = data.get("glow", Color(0.5, 0.7, 1.0))
		var l: PointLight2D = Decor.make_light(lc, 0.5 if type == "gate" else 0.9, 1.5)
		l.add_to_group("dyn_light")
		add_child(l)

func get_prompt() -> String:
	var p: String = DEFS.get(type, {}).get("prompt", "Use")
	if type == "garden":
		p = "Harvest the garden" if Game.garden_ready_day <= Game.day else "The garden is still growing"
	return "[E] " + p

func interact(player) -> void:
	if Game.main:
		Game.main.on_station(self, player)

func _process(delta: float) -> void:
	t += delta
	queue_redraw()

func _npc_key() -> String:
	var k := "npcs/" + Sprites.slug(label)
	return k if Sprites.has(k) else "npcs/npc"

func _draw_npc() -> void:
	Sprites.shadow(self, Vector2(0, 8), 10, 0.25)
	var k := _npc_key()
	Sprites.draw(self, k, Vector2.ZERO, Sprites.anim_frame(k, t))
	if Game.quest_stage in [0, 6] and type == "lodge":
		var f := ThemeDB.fallback_font
		draw_string_outline(f, Vector2(-4, -34 + sin(t * 4) * 3), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 4, Color.BLACK)
		draw_string(f, Vector2(-4, -34 + sin(t * 4) * 3), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.85, 0.2))

func _draw_label(y: float) -> void:
	if label == "":
		return
	var f := ThemeDB.fallback_font
	var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string_outline(f, Vector2(-w / 2, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0, 0, 0, 0.8))
	draw_string(f, Vector2(-w / 2, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 0.95, 0.75))

func _sprite(k: String, pos: Vector2 = Vector2.ZERO, mod: Color = Color.WHITE, shadow_r: float = 0.0) -> void:
	if shadow_r > 0:
		Sprites.shadow(self, pos + Vector2(0, 4), shadow_r, 0.25)
	Sprites.draw(self, k, pos, Sprites.anim_frame(k, t), Vector2.ONE, mod)

func _draw() -> void:
	match type:
		"anvil":
			_sprite("stations/anvil", Vector2(28, 0), Color.WHITE, 12)
			_draw_npc()
			_draw_label(-32)
		"temper":
			_sprite("stations/temper_anvil", Vector2(27, 0), Color.WHITE, 12)
			_draw_npc()
			_draw_label(-32)
		"furnace", "home_forge":
			_sprite("stations/" + type, Vector2.ZERO, Color.WHITE, 22)
			if label == "":
				label = "Forge Row Furnace" if type == "furnace" else "Home Forge (tier %d)" % Game.forge_tier
			_draw_label(-66)
		"market", "lapidary", "kitchen", "lodge":
			_draw_npc()
			_draw_label(-32)
		"sorrel":
			_draw_fox()
			_draw_label(-26)
		"campfire":
			_sprite("props/campfire", Vector2.ZERO, Color.WHITE, 14)
		"board":
			_sprite("stations/board")
			if label == "":
				label = "Contracts"
			_draw_label(-46)
		"gate":
			_sprite("stations/gate_altar")
			label = "Gate Circle"
			_draw_label(-46)
		"house":
			if label == "":
				label = "Your House" if Game.house else "House for sale (%d Crowns)" % Game.HOUSE_COST
			_draw_label(-40)
		"bed":
			_sprite("stations/bed")
			label = "Bed"
			_draw_label(-26)
		"deeps", "mine_down":
			_sprite("stations/pit")
			if label == "":
				label = "Coppervein Deeps" if type == "deeps" else "Descend"
			_draw_label(-30)
		"mine_up":
			_sprite("stations/ladder")
			label = "Climb up"
			_draw_label(-36)
		"exit_arch", "heart_arch", "waystone":
			_sprite("stations/arch", Vector2.ZERO, data.get("stone", Color(0.55, 0.55, 0.6)), 24)
			_sprite("stations/arch_glow", Vector2.ZERO, data.get("glow", Color(0.5, 0.7, 1.0)))
			if label == "":
				label = {"exit_arch": "Arrival Arch", "heart_arch": "Heart Arch", "waystone": "Waystone"}[type]
			_draw_label(-80)
		"garden":
			_sprite("stations/garden_ready" if Game.garden_ready_day <= Game.day else "stations/garden_growing")
			label = "Garden"
			_draw_label(-30)

func _draw_fox() -> void:
	var tails := Game.tails()
	Sprites.shadow(self, Vector2(0, 6), 9, 0.25)
	for i in tails:
		var spread: float = 1.6 * (float(i) / maxi(1, tails - 1) - 0.5) if tails > 1 else 0.0
		Sprites.draw(self, "characters/sorrel_tail", Vector2(-4, -1), 0, Vector2.ONE, Color.WHITE, spread + sin(t * 2.0 + i) * 0.1)
	Sprites.draw(self, "characters/sorrel_body", Vector2.ZERO, Sprites.anim_frame("characters/sorrel_body", t, 0.4))

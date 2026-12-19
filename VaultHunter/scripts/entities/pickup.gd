extends Node2D
## Loot lying on the ground. Walk over it (or let Sorrel fetch it).

const Icons = preload("res://scripts/core/icons.gd")

var world
var item_id := ""
var amount := 1
var crowns := 0
var vel := Vector2.ZERO
var t := 0.0
var tex: Texture2D
var col := Color.WHITE
var glow := Color(1, 1, 1, 0.3)
var collected := false

func _ready() -> void:
	if item_id == "":
		tex = Icons.item_tex("")
		col = Color(1, 0.85, 0.3)
	else:
		tex = Icons.item_tex(item_id)
		col = Icons.item_mod(item_id)
	var r := DB.rarity_of(item_id)
	glow = Color(DB.RARITY_COLORS.get(r, col), 0.35)
	if r in ["trophy", "rare", "legendary", "elite"]:
		glow.a = 0.6

func _process(delta: float) -> void:
	t += delta
	position = world.move_circle(position, vel * delta, 4.0)
	vel = vel.lerp(Vector2.ZERO, min(1.0, delta * 5.0))
	var pl = Game.player
	if pl and t > 0.35 and not pl.dead:
		var d: float = pl.position.distance_to(position)
		if d < 80.0:
			position = position.move_toward(pl.position, delta * (420.0 - d * 2.0))
		if d < 16.0:
			collect()
			return
	if t > 180.0:
		queue_free()
	queue_redraw()

func collect() -> void:
	if collected:
		return
	collected = true
	if crowns > 0:
		Game.crowns += crowns
		world.fx_text(position + Vector2(0, -12), "+%d Crowns" % crowns, Color(1, 0.85, 0.3), 13)
		Game.stats_changed.emit()
	elif item_id != "":
		Game.add(item_id, amount, true, "🎒 LOOT")
		world.fx_text(position + Vector2(0, -12), "+%d %s" % [amount, DB.iname(item_id)], col.lightened(0.3), 12)
	queue_free()

func _draw() -> void:
	var bob := sin(t * 4.0) * 3.0
	draw_circle(Vector2(0, 6), 7, Color(0, 0, 0, 0.25))
	draw_circle(Vector2(0, -4 + bob), 12 + sin(t * 3.0) * 1.5, glow)
	if tex:
		draw_texture_rect(tex, Rect2(-10, -14 + bob, 20, 20), false, col)

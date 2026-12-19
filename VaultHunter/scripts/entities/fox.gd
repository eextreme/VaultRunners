extends Node2D
## Sorrel the gate fox: follows you, fetches loot, grows a tail per band cleared.

var world
var t := 0.0
var target = null
var face := 1.0
var radius := 8.0

func _process(delta: float) -> void:
	t += delta
	var pl = Game.player
	if pl == null or world == null:
		return
	if target != null and (not is_instance_valid(target) or target.collected):
		target = null
	if target == null and int(t * 4) % 2 == 0:
		var best := 220.0
		for n in world.ent.get_children():
			if n.has_method("collect") and not n.collected:
				var d: float = n.position.distance_to(position)
				if d < best and n.position.distance_to(pl.position) < 360:
					best = d
					target = n
	var goal: Vector2 = pl.position + Vector2(-30 * face, 18)
	var spd := 150.0
	if target != null:
		goal = target.position
		spd = 260.0
		if position.distance_to(goal) < 14:
			target.collect()
			target = null
	var d := goal - position
	if d.length() > 600:
		position = pl.position + Vector2(-24, 16)
	elif d.length() > 6:
		var step := d.normalized() * minf(d.length(), spd * delta * (1.6 if d.length() > 160 else 1.0))
		position = world.move_circle(position, step, 6.0)
		if abs(step.x) > 0.3:
			face = sign(step.x)
	queue_redraw()

func _draw() -> void:
	var tails := Game.tails()
	var moving: bool = target != null
	Sprites.shadow(self, Vector2(0, 5), 8, 0.25)
	for i in tails:
		var spread: float = 1.6 * (float(i) / maxi(1, tails - 1) - 0.5) if tails > 1 else 0.0
		Sprites.draw(self, "characters/sorrel_tail", Vector2(-4 * face, -1), 0, Vector2(face, 1), Color.WHITE, (spread + sin(t * 4 + i) * 0.12) * face)
	Sprites.draw(self, "characters/sorrel_body", Vector2.ZERO, Sprites.anim_frame("characters/sorrel_body", t, 1.5 if moving else 0.6), Vector2(face, 1))

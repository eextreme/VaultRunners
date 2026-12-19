extends Node2D
## Spike plate: rises and falls; stepping on raised spikes hurts.

var dmg := 10.0
var level := 1
var t := 0.0
var period := 2.4
var hit_cd := 0.0
var col := Color(0.7, 0.7, 0.75)

func _ready() -> void:
	z_index = -6
	t = randf() * period

func up() -> bool:
	return fmod(t, period) > period * 0.6

func _process(delta: float) -> void:
	t += delta
	hit_cd -= delta
	var pl = Game.player
	if pl and up() and hit_cd <= 0 and pl.position.distance_to(position) < 18:
		hit_cd = 0.8
		pl.take_hit(dmg, level)
	queue_redraw()

func _draw() -> void:
	var warn := fmod(t, period) > period * 0.45
	Sprites.draw(self, "props/trap_up" if up() else ("props/trap_warn" if warn else "props/trap_down"), Vector2.ZERO)

extends Node2D
## Another hunter in the session, drawn from the state their game sends ~15 times a second.
## Creatures can target it; hits on it are sent to its owner, whose own game applies armor, dodge and death.

var peer := 0
var pname := "Hunter"
var inst := ""
var world
var radius := 11.0
var dead := false
var target_pos := Vector2.ZERO
var aim := Vector2.RIGHT
var moving := false
var walk := 0.0
var flags := 0
var hp_k := 1.0
var level := 1
var look: Dictionary = {}
var swings := -1
var swing_t := 0.0
var swing_dur := 0.2
var swing_ang := 0.0
var swing_arc := 1.5
var draw_t := 0.0
var _have := false

func apply(s: Dictionary) -> void:
	target_pos = Vector2(s.get("x", 0.0), s.get("y", 0.0))
	aim = Vector2(s.get("ax", 1.0), s.get("ay", 0.0))
	if aim.length() < 0.1:
		aim = Vector2.RIGHT
	moving = bool(s.get("mv", false))
	flags = int(s.get("fl", 0))
	dead = flags & 4 != 0
	hp_k = float(s.get("hp", 1.0))
	level = int(s.get("lv", 1))
	if s.has("look"):
		look = s["look"]
	var sw: int = int(s.get("sw", 0))
	if swings >= 0 and sw != swings and world != null and get_parent() != null:
		_on_swing(s)
	swings = sw
	if not _have:
		_have = true
		position = target_pos

func snap_to_target() -> void:
	if _have:
		position = target_pos

func _on_swing(s: Dictionary) -> void:
	swing_ang = float(s.get("sa", aim.angle()))
	swing_arc = float(s.get("sr", 1.5))
	swing_t = 0.2
	swing_dur = 0.2
	if String(look.get("kind", "melee")) == "melee":
		var c: Color = s.get("sc", Color(0.95, 0.95, 1.0))
		world.fx_slash(position, swing_ang, swing_arc, float(s.get("sg", 50.0)), c)

# creatures call these; the owner's game decides what actually happens
func take_hit(amount: float, src_level: int) -> void:
	if dead:
		return
	Net.hit_player(peer, amount, src_level, Vector2.ZERO)

func knock(v: Vector2) -> void:
	Net.hit_player(peer, 0.0, 1, v)

func _process(delta: float) -> void:
	draw_t += delta
	var d := target_pos - position
	if d.length() > 240:
		position = target_pos
	else:
		position = position.lerp(target_pos, minf(1.0, delta * 14.0))
	if moving:
		walk += delta * 10.0
	swing_t = maxf(0.0, swing_t - delta)
	queue_redraw()

func _frame() -> int:
	if not moving:
		return 0
	return 1 + int(fposmod(walk, TAU) / TAU * 4.0) % 4

func _tier_col(t: int) -> Color:
	return DB.TIER_COLORS[clampi(t, 1, 10)]

func _draw() -> void:
	var frame := _frame()
	var bob := sin(float(frame - 1) / 4.0 * TAU) * 1.5 if frame > 0 else 0.0
	var flip := Vector2(1.0 if aim.x >= 0 else -1.0, 1.0)
	var alpha := 0.55 if flags & 1 else 1.0
	if dead:
		alpha = 0.35
	var mod := Color(1, 1, 1, alpha)
	if flags & 2:
		mod = Color(2.2, 0.8, 0.8, alpha)
	Sprites.shadow(self, Vector2(0, 9), 12, 0.3)
	# a soft ring so friends stand out from creatures
	draw_arc(Vector2(0, 9), 13, 0, TAU, 20, Color(0.45, 0.85, 1.0, 0.55 * alpha), 2.0)
	if aim.y < -0.3:
		_draw_weapon(bob, alpha)
	Sprites.draw(self, "characters/player_body", Vector2.ZERO, frame, flip, mod)
	var bt: int = int(look.get("bt", 0))
	if bt > 0:
		var bc: Color = _tier_col(bt).lerp(Color(0.45, 0.35, 0.28), 0.3)
		Sprites.draw(self, "characters/player_armor", Vector2.ZERO, frame, flip, Color(bc.r * mod.r, bc.g * mod.g, bc.b * mod.b, alpha))
	var ht: int = int(look.get("ht", 0))
	if ht > 0:
		Sprites.draw(self, "characters/player_helm", Vector2.ZERO, frame, flip, Color(_tier_col(ht), alpha))
	if aim.y >= -0.3:
		_draw_weapon(bob, alpha)
	# name and health
	var f := ThemeDB.fallback_font
	var label := "%s  Lv%d" % [pname, level] + ("  (down)" if dead else "")
	var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string_outline(f, Vector2(-tw / 2, -40), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0, 0, 0, 0.85))
	draw_string(f, Vector2(-tw / 2, -40), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.6, 0.9, 1.0))
	draw_rect(Rect2(-16, -36, 32, 4), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(-16, -36, 32 * clampf(hp_k, 0, 1), 4), Color(0.3, 0.85, 0.4))

func _draw_weapon(bob: float, alpha: float) -> void:
	var wt: String = String(look.get("wt", ""))
	var hand := Vector2(0, -4 + bob)
	var ang := aim.angle()
	if swing_t > 0 and String(look.get("kind", "melee")) == "melee":
		var k: float = 1.0 - swing_t / maxf(0.01, swing_dur)
		ang = swing_ang - swing_arc / 2 + swing_arc * k
	var dir := Vector2(cos(ang), sin(ang))
	if wt == "":
		draw_circle(hand + dir * 6, 3, Color(0.95, 0.8, 0.65, alpha))
	else:
		Sprites.draw(self, "weapons/" + wt, hand + dir * 6, 0, Vector2(1, -1 if dir.x < 0 else 1), Color(_tier_col(int(look.get("wti", 1))), alpha), ang)
	var ot: int = int(look.get("ot", 0))
	if ot > 0:
		var sp := Vector2(-8 * (1.0 if aim.x >= 0 else -1.0), -2 + bob)
		Sprites.draw(self, "characters/shield", sp, 0, Vector2.ONE, Color(_tier_col(ot), alpha))

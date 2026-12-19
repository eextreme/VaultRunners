extends Node2D
## Static scenery. Each type draws a sprite from assets/sprites/props or /buildings.

static var light_tex: Texture2D

const VARIANT_TYPES = ["tree", "pine", "bush", "rock", "flower", "reeds", "mushroom", "ruin", "lilypad", "stalagmite"]
const ANIMATED = ["brazier", "torch", "campfire_d", "lamp", "crystal"]
const SHADOWS = {"tree": 15, "pine": 13, "deadtree": 9, "bush": 11, "rock": 12, "ruin": 12, "pillar": 14, "statue": 15, "barrel": 9,
	"kiln": 19, "tent": 23, "gate_arch": 19, "stalagmite": 9, "crystal": 8, "brazier": 8, "lamp": 6, "grave": 8, "cart": 18, "well": 18, "stall": 30}

var type := "tree"
var data: Dictionary = {}
var seed_val := 0
var t := 0.0
var key := ""
var tint := Color.WHITE

static func get_light_tex() -> Texture2D:
	if light_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 256
		gt.height = 256
		light_tex = gt
	return light_tex

static func make_light(col: Color, energy: float, scale_v: float) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = get_light_tex()
	l.color = col
	l.energy = energy
	l.texture_scale = scale_v
	return l

func _ready() -> void:
	if type in VARIANT_TYPES:
		key = Sprites.variant("props/" + type, seed_val)
	elif type == "building":
		key = "buildings/" + String(data.get("name", "house"))
	elif type == "stall":
		key = "props/stall_%d" % int(data.get("variant", 0))
	elif type == "campfire_d":
		key = "props/campfire"
	else:
		key = "props/" + type
	if data.has("color") and type in ["pillar", "crystal", "statue", "stalagmite", "mushroom", "rock"]:
		tint = data["color"]
	elif type == "mushroom":
		tint = Color(0.85, 0.3, 0.3)
	if type in ["brazier", "torch", "campfire_d", "lamp", "crystal"]:
		var lc: Color = data.get("light", Color(1.0, 0.75, 0.45))
		if type == "crystal":
			lc = data.get("color", Color(0.5, 0.8, 1.0))
		var l := make_light(lc, 0.9, 1.6 if type != "crystal" else 1.0)
		l.add_to_group("dyn_light")
		add_child(l)
	if not (type in ANIMATED):
		set_process(false)
	t = float(seed_val % 100) / 13.0

func _process(delta: float) -> void:
	t += delta
	queue_redraw()

func _draw() -> void:
	if type == "wallseg":
		return
	var sh: float = SHADOWS.get(type, 0)
	if sh > 0:
		Sprites.shadow(self, Vector2(0, 3), sh, 0.25)
	var frame := Sprites.anim_frame(key, t) if type in ANIMATED else 0
	Sprites.draw(self, key, Vector2.ZERO, frame, Vector2.ONE, tint)
	if type == "gate_arch" and data.get("lit", false):
		Sprites.draw(self, "props/gate_arch_glow", Vector2.ZERO, 0, Vector2.ONE, data.get("glow", Color(0.5, 0.7, 1.0)))

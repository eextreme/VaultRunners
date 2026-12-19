extends Node
## Runtime sprite loader. Every visual in the game is a PNG under res://assets/sprites/.
##
## A sprite file is a horizontal strip of equal frames. assets/sprites/sprites.json says, per key:
##   fw, fh   frame size in pixels
##   frames   number of frames in the strip
##   ox, oy   anchor inside a frame (the point that sits on the entity's position, usually the feet)
##   fps      animation speed
## If a key is missing from the manifest the sprite is treated as square frames (fw = fh = image
## height) anchored at the bottom centre.
##
## Replace any PNG with real art. Keep the frame layout, or edit its sprites.json entry.

const ROOT := "res://assets/sprites/"
const MANIFEST := "res://assets/sprites/sprites.json"

var manifest: Dictionary = {}
var cache: Dictionary = {}
var variants: Dictionary = {}

func _ready() -> void:
	reload()

func reload() -> void:
	cache.clear()
	variants.clear()
	manifest = {}
	if FileAccess.file_exists(MANIFEST):
		var d = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		if typeof(d) == TYPE_DICTIONARY:
			manifest = d

func path_of(key: String) -> String:
	return ROOT + key + ".png"

func get_tex(key: String) -> Texture2D:
	if cache.has(key):
		return cache[key]
	var p := path_of(key)
	var t: Texture2D = null
	if ResourceLoader.exists(p):
		t = load(p)
	elif FileAccess.file_exists(p):
		var img := Image.load_from_file(p)
		if img:
			t = ImageTexture.create_from_image(img)
	cache[key] = t
	return t

func has(key: String) -> bool:
	return get_tex(key) != null

func meta(key: String) -> Dictionary:
	var t := get_tex(key)
	var m: Dictionary = manifest.get(key, {})
	if t == null:
		return {"fw": 16, "fh": 16, "frames": 1, "ox": 8, "oy": 16, "fps": 8}
	var fh: int = m.get("fh", t.get_height())
	var fw: int = m.get("fw", fh if t.get_width() % fh == 0 else t.get_width())
	return {"fw": fw, "fh": fh, "frames": maxi(1, t.get_width() / fw), "ox": m.get("ox", fw / 2), "oy": m.get("oy", fh), "fps": m.get("fps", 8)}

func frames(key: String) -> int:
	return meta(key)["frames"]

func anim_frame(key: String, time: float, speed: float = 1.0) -> int:
	var m := meta(key)
	return int(time * float(m["fps"]) * speed) % int(m["frames"])

## Returns key_0..key_N picked by seed when variants exist, else key.
func variant(key: String, seed_val: int) -> String:
	if not variants.has(key):
		var n := 0
		while has("%s_%d" % [key, n]):
			n += 1
		variants[key] = n
	var count: int = variants[key]
	if count == 0:
		return key
	return "%s_%d" % [key, abs(seed_val) % count]

## Draws one frame of a sprite with its anchor at pos. Draws a magenta box if the file is missing.
func draw(ci: CanvasItem, key: String, pos: Vector2 = Vector2.ZERO, frame: int = 0, scl: Vector2 = Vector2.ONE, mod: Color = Color.WHITE, rot: float = 0.0) -> bool:
	var t := get_tex(key)
	ci.draw_set_transform(pos, rot, scl)
	if t == null:
		ci.draw_rect(Rect2(-8, -16, 16, 16), Color(1, 0, 1, 0.8))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return false
	var m := meta(key)
	var fw: float = m["fw"]
	var fh: float = m["fh"]
	var src := Rect2((frame % int(m["frames"])) * fw, 0, fw, fh)
	ci.draw_texture_rect_region(t, Rect2(-float(m["ox"]), -float(m["oy"]), fw, fh), src, mod)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true

## Soft oval shadow under props and creatures.
func shadow(ci: CanvasItem, pos: Vector2, r: float, a: float = 0.25) -> void:
	ci.draw_set_transform(pos, 0.0, Vector2(1.0, 0.5))
	ci.draw_circle(Vector2.ZERO, r, Color(0, 0, 0, a))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func slug(s: String) -> String:
	var out := ""
	for ch in s.to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif not out.ends_with("_") and out != "":
			out += "_"
	return out.trim_suffix("_")

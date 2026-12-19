extends Node
## Bakes placeholder sprites into res://assets/sprites/.
##   Godot4.7.exe --path VaultHunter -- --bake-sprites          (only writes missing files)
##   Godot4.7.exe --path VaultHunter -- --bake-sprites --force  (overwrites everything)
## Needs a real window (not --headless): sprites are rendered by the GPU through SubViewports.

const Specs = preload("res://scripts/gfx/sprite_specs.gd")
const Painters = preload("res://scripts/gfx/painters.gd")
const Icons = preload("res://scripts/core/icons.gd")
const TileGen = preload("res://scripts/core/tilegen.gd")
const OverworldScript = preload("res://scripts/world/overworld.gd")

const MINE_TILES = [["cave", "cave"], ["walltop", "walltop"], ["wallface", "wallface"], ["water", "water"]]
const VAULT_TILES = [["vfloor", "vfloor"], ["walltop", "walltop"], ["wallface", "wallface"], ["water", "water"], ["deep", "water"], ["carpet", "flag"]]

class Painter extends Node2D:
	var key := ""
	var f := 0
	var nf := 1
	var params: Dictionary = {}
	func _draw() -> void:
		Painters.paint(self, key, f, nf, params)

var force := false
var written := 0
var skipped := 0
var premult := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	force = "--force" in OS.get_cmdline_user_args()
	run()

func _abs(path: String) -> String:
	return ProjectSettings.globalize_path(path)

func _save(img: Image, key: String) -> bool:
	var path := Sprites.path_of(key)
	if FileAccess.file_exists(path) and not force:
		skipped += 1
		return false
	DirAccess.make_dir_recursive_absolute(_abs(path.get_base_dir()))
	img.save_png(_abs(path))
	written += 1
	return true

func _make_vp(sz: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = sz
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	return vp

func _fix_alpha(img: Image) -> void:
	img.convert(Image.FORMAT_RGBA8)
	if not premult:
		return
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.004 and c.a < 0.996:
				img.set_pixel(x, y, Color(minf(1.0, c.r / c.a), minf(1.0, c.g / c.a), minf(1.0, c.b / c.a), c.a))

func _detect_premultiplied() -> void:
	var vp := _make_vp(Vector2i(8, 8))
	var p := ColorRect.new()
	p.color = Color(1, 1, 1, 0.5)
	p.size = Vector2(8, 8)
	vp.add_child(p)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var c := vp.get_texture().get_image().get_pixel(4, 4)
	premult = c.r < 0.75
	print("[BAKE] viewport alpha test: ", c, " premultiplied=", premult)
	vp.queue_free()

func run() -> void:
	await get_tree().process_frame
	await _detect_premultiplied()
	var specs := Specs.all()
	var manifest: Dictionary = {}
	if FileAccess.file_exists(Sprites.MANIFEST):
		var old = JSON.parse_string(FileAccess.get_file_as_string(Sprites.MANIFEST))
		if typeof(old) == TYPE_DICTIONARY:
			manifest = old
	# render in batches: one SubViewport per frame
	var jobs: Array = []
	for sp in specs:
		if FileAccess.file_exists(Sprites.path_of(sp["key"])) and not force:
			skipped += 1
			if not manifest.has(sp["key"]):
				manifest[sp["key"]] = _entry(sp)
			continue
		jobs.append(sp)
	var batch := 40
	var i := 0
	while i < jobs.size():
		var group: Array = jobs.slice(i, i + batch)
		var vps: Array = []
		for sp in group:
			var frames_vp: Array = []
			for fi in sp["frames"]:
				var vp := _make_vp(Vector2i(sp["fw"], sp["fh"]))
				var pn := Painter.new()
				pn.key = sp["key"]
				pn.f = fi
				pn.nf = sp["frames"]
				pn.params = sp["params"]
				pn.position = Vector2(sp["ox"], sp["oy"])
				vp.add_child(pn)
				frames_vp.append(vp)
			vps.append(frames_vp)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		for gi in group.size():
			var sp: Dictionary = group[gi]
			var strip := Image.create(sp["fw"] * sp["frames"], sp["fh"], false, Image.FORMAT_RGBA8)
			strip.fill(Color(0, 0, 0, 0))
			for fi in sp["frames"]:
				var vp: SubViewport = vps[gi][fi]
				var img := vp.get_texture().get_image()
				_fix_alpha(img)
				strip.blit_rect(img, Rect2i(0, 0, sp["fw"], sp["fh"]), Vector2i(fi * sp["fw"], 0))
				vp.queue_free()
			_save(strip, sp["key"])
			manifest[sp["key"]] = _entry(sp)
		i += batch
		print("[BAKE] rendered %d / %d" % [min(i, jobs.size()), jobs.size()])
	# item icons (32x32 greyscale, tinted per item)
	for k in Specs.ICON_KEYS:
		_save(Icons.raster(k), "items/" + k)
		manifest["items/" + k] = {"fw": 32, "fh": 32, "frames": 1, "ox": 16, "oy": 16, "fps": 8, "tint": k != "crowns", "note": "item icon"}
	# tiles
	for d in OverworldScript.TDEFS:
		_save(TileGen.paint_strip(d[1], d[2], 7), "tiles/overworld/" + d[0])
	for d in MINE_TILES:
		_save(TileGen.paint_strip(TileGen.NEUTRAL, d[1], 7), "tiles/mine/" + d[0])
	for d in VAULT_TILES:
		_save(TileGen.paint_strip(TileGen.NEUTRAL, d[1], 7), "tiles/vault/" + d[0])
	var f := FileAccess.open(Sprites.MANIFEST, FileAccess.WRITE)
	f.store_string(JSON.stringify(manifest, "\t", true))
	f.close()
	_write_catalogue(specs)
	print("[BAKE] DONE: %d written, %d kept (existing files are never overwritten without --force)" % [written, skipped])
	get_tree().quit()

func _entry(sp: Dictionary) -> Dictionary:
	return {"fw": sp["fw"], "fh": sp["fh"], "frames": sp["frames"], "ox": sp["ox"], "oy": sp["oy"], "fps": sp["fps"], "tint": sp["tint"], "note": sp["note"]}

func _write_catalogue(specs: Array) -> void:
	var lines: Array = []
	lines.append("# Sprite catalogue")
	lines.append("")
	lines.append("Generated by the sprite baker. Every file below is placeholder art; replace any of them with real art.")
	lines.append("Sizes are per frame; animated sprites are horizontal strips (`frames` x frame width). Anchor = the pixel")
	lines.append("that sits on the entity's position. \"Tinted\" sprites are painted light grey and coloured in game.")
	lines.append("")
	lines.append("| File | Frame | Frames @ fps | Anchor | Tinted | Notes |")
	lines.append("|---|---|---|---|---|---|")
	for sp in specs:
		lines.append("| `%s.png` | %dx%d | %d @ %d | %d,%d | %s | %s |" % [sp["key"], sp["fw"], sp["fh"], sp["frames"], sp["fps"], sp["ox"], sp["oy"], "yes" if sp["tint"] else "", sp["note"]])
	for k in Specs.ICON_KEYS:
		lines.append("| `items/%s.png` | 32x32 | 1 | 16,16 | %s | item icon |" % [k, "yes" if k != "crowns" else ""])
	for d in OverworldScript.TDEFS:
		lines.append("| `tiles/overworld/%s.png` | 128x32 | 4 variants | - | | terrain |" % d[0])
	for d in MINE_TILES:
		lines.append("| `tiles/mine/%s.png` | 128x32 | 4 variants | - | yes (by depth) | terrain |" % d[0])
	for d in VAULT_TILES:
		lines.append("| `tiles/vault/%s.png` | 128x32 | 4 variants | - | yes (by vault theme) | terrain |" % d[0])
	var f := FileAccess.open("res://assets/sprites/CATALOGUE.md", FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()

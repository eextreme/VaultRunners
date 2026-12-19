extends RefCounted
## UI theme and small widget helpers.

const Icons = preload("res://scripts/core/icons.gd")

const BG := Color(0.09, 0.085, 0.1, 0.96)
const BG2 := Color(0.14, 0.13, 0.15, 1.0)
const BORDER := Color(0.55, 0.45, 0.3)
const GOLD := Color(1.0, 0.84, 0.45)
const TEXT := Color(0.93, 0.9, 0.82)
const DIM := Color(0.62, 0.6, 0.56)
const GOOD := Color(0.55, 0.95, 0.55)
const BAD := Color(1.0, 0.5, 0.42)

static func sb(bg: Color, border: Color = BORDER, bw: int = 2, radius: int = 6, pad: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 15
	t.set_stylebox("panel", "PanelContainer", sb(BG))
	t.set_stylebox("panel", "Panel", sb(BG))
	t.set_stylebox("normal", "Button", sb(Color(0.2, 0.18, 0.17), Color(0.45, 0.38, 0.28), 1, 4, 6))
	t.set_stylebox("hover", "Button", sb(Color(0.3, 0.26, 0.2), GOLD, 1, 4, 6))
	t.set_stylebox("pressed", "Button", sb(Color(0.38, 0.3, 0.2), GOLD, 1, 4, 6))
	t.set_stylebox("disabled", "Button", sb(Color(0.14, 0.13, 0.13), Color(0.25, 0.23, 0.2), 1, 4, 6))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.43, 0.4))
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "ItemList", sb(Color(0.06, 0.055, 0.065), Color(0.3, 0.26, 0.2), 1, 4, 4))
	t.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	t.set_stylebox("selected", "ItemList", sb(Color(0.35, 0.28, 0.18), GOLD, 1, 3, 2))
	t.set_stylebox("selected_focus", "ItemList", sb(Color(0.35, 0.28, 0.18), GOLD, 1, 3, 2))
	t.set_stylebox("hovered", "ItemList", sb(Color(0.2, 0.18, 0.15), Color(0, 0, 0, 0), 0, 3, 2))
	t.set_color("font_color", "ItemList", TEXT)
	t.set_color("font_selected_color", "ItemList", GOLD)
	t.set_constant("v_separation", "ItemList", 3)
	t.set_stylebox("normal", "LineEdit", sb(Color(0.06, 0.055, 0.065), Color(0.3, 0.26, 0.2), 1, 4, 6))
	t.set_stylebox("focus", "LineEdit", sb(Color(0.06, 0.055, 0.065), GOLD, 1, 4, 6))
	t.set_stylebox("normal", "OptionButton", sb(Color(0.2, 0.18, 0.17), Color(0.45, 0.38, 0.28), 1, 4, 6))
	t.set_stylebox("hover", "OptionButton", sb(Color(0.3, 0.26, 0.2), GOLD, 1, 4, 6))
	t.set_stylebox("pressed", "OptionButton", sb(Color(0.3, 0.26, 0.2), GOLD, 1, 4, 6))
	t.set_stylebox("focus", "OptionButton", StyleBoxEmpty.new())
	t.set_stylebox("panel", "TabContainer", sb(BG2, Color(0.3, 0.26, 0.2), 1, 4, 8))
	t.set_stylebox("tab_selected", "TabContainer", sb(Color(0.3, 0.25, 0.18), GOLD, 1, 4, 6))
	t.set_stylebox("tab_unselected", "TabContainer", sb(Color(0.14, 0.13, 0.13), Color(0.3, 0.26, 0.2), 1, 4, 6))
	t.set_stylebox("tab_hovered", "TabContainer", sb(Color(0.22, 0.2, 0.16), GOLD, 1, 4, 6))
	t.set_color("font_selected_color", "TabContainer", GOLD)
	t.set_color("font_unselected_color", "TabContainer", DIM)
	t.set_stylebox("panel", "PopupMenu", sb(BG, BORDER, 1, 4, 4))
	t.set_stylebox("panel", "TooltipPanel", sb(Color(0.05, 0.05, 0.06, 0.97), BORDER, 1, 4, 8))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_stylebox("normal", "RichTextLabel", StyleBoxEmpty.new())
	t.set_stylebox("background", "ProgressBar", sb(Color(0.05, 0.05, 0.05, 0.85), Color(0.25, 0.22, 0.2), 1, 3, 0))
	return t

static func label(text: String, size: int = 15, color: Color = TEXT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func button(text: String, cb: Callable, min_w: int = 0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	if min_w > 0:
		b.custom_minimum_size.x = min_w
	return b

static func hbox(sep: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func vbox(sep: int = 6) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func icon(id: String, tier: int = -1, sz: int = 28) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Icons.item_tex(id)
	t.modulate = Icons.item_mod(id, tier)
	t.custom_minimum_size = Vector2(sz, sz)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

static func item_list() -> ItemList:
	var il := ItemList.new()
	il.fixed_icon_size = Vector2i(26, 26)
	il.size_flags_vertical = Control.SIZE_EXPAND_FILL
	il.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	il.focus_mode = Control.FOCUS_NONE
	il.allow_reselect = true
	return il

static func add_item(il: ItemList, text: String, id: String, tier: int = -1, meta: Variant = null) -> int:
	var i := il.add_item(text, Icons.item_tex(id))
	il.set_item_icon_modulate(i, Icons.item_mod(id, tier))
	il.set_item_metadata(i, meta if meta != null else id)
	if id != "":
		il.set_item_tooltip(i, DB.describe(id, tier))
	return i

static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

static func sep() -> HSeparator:
	var s := HSeparator.new()
	s.add_theme_stylebox_override("separator", sb(Color(0.4, 0.33, 0.24, 0.6), Color(0, 0, 0, 0), 0, 0, 0))
	return s

static func expand(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

static func cost_row(id: String, need: int, have: int) -> HBoxContainer:
	var h := hbox(6)
	h.add_child(icon(id, -1, 22))
	var ok := have >= need
	h.add_child(label("%s  %d / %d" % [DB.iname(id), have, need], 14, GOOD if ok else BAD))
	return h

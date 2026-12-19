extends PanelContainer
## Base class for modal windows. Subclasses implement build() and refresh().

const K = preload("res://scripts/ui/kit.gd")

var title := "Window"
var body: VBoxContainer
var title_lbl: Label
var win_size := Vector2(900, 600)
var main

func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP

func setup(m, t: String, sz: Vector2) -> void:
	main = m
	title = t
	win_size = sz
	custom_minimum_size = sz
	var outer := K.vbox(8)
	add_child(outer)
	var head := K.hbox()
	title_lbl = K.label(t, 20, K.GOLD)
	head.add_child(K.expand(title_lbl))
	head.add_child(K.button("✕", close))
	outer.add_child(head)
	outer.add_child(K.sep())
	body = K.vbox(8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(body)
	build()

func build() -> void:
	pass

func refresh() -> void:
	pass

func open(_arg = null) -> void:
	visible = true
	size = win_size
	position = ((get_viewport_rect().size - win_size) / 2).floor()
	refresh()

func close() -> void:
	visible = false
	if main:
		main.on_window_closed()

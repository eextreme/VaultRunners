extends "res://scripts/ui/win.gd"
## Co-op: host a session or join one by IP. Works over ZeroTier (a virtual LAN) or a real LAN.

var name_edit: LineEdit
var port_edit: LineEdit
var ip_edit: LineEdit
var jport_edit: LineEdit
var status_lbl: Label
var addr_lbl: Label
var found_list: ItemList
var peers_lbl: Label
var save_chk: CheckBox
var host_box: VBoxContainer
var join_box: VBoxContainer
var session_box: VBoxContainer
var use_save := true
var _search_t := 0.0

func build() -> void:
	body.add_child(K.label("Play together over a ZeroTier network (or the same LAN). Everyone keeps their own hunter, pack and save. Creatures are shared; loot and gathering are your own.", 14, K.DIM, true))
	var nrow := K.hbox(8)
	nrow.add_child(K.label("Your name", 15, K.GOLD))
	name_edit = LineEdit.new()
	name_edit.max_length = 20
	name_edit.custom_minimum_size.x = 260
	name_edit.text_changed.connect(func(t): Net.my_name = t.strip_edges() if t.strip_edges() != "" else "Hunter")
	nrow.add_child(name_edit)
	save_chk = CheckBox.new()
	save_chk.text = "Bring my saved hunter"
	save_chk.button_pressed = true
	save_chk.focus_mode = Control.FOCUS_NONE
	save_chk.toggled.connect(func(b): use_save = b)
	nrow.add_child(save_chk)
	body.add_child(nrow)
	body.add_child(K.sep())
	var cols := K.hbox(18)
	body.add_child(cols)
	# --- host
	host_box = K.vbox(6)
	host_box.custom_minimum_size.x = 380
	cols.add_child(host_box)
	host_box.add_child(K.label("Host", 18, K.GOLD))
	var prow := K.hbox(6)
	prow.add_child(K.label("Port", 14))
	port_edit = LineEdit.new()
	port_edit.custom_minimum_size.x = 90
	prow.add_child(port_edit)
	prow.add_child(K.button("Host a session", _host, 160))
	host_box.add_child(prow)
	addr_lbl = K.label("", 13, K.TEXT, true)
	host_box.add_child(addr_lbl)
	# --- join
	join_box = K.vbox(6)
	K.expand(join_box)
	cols.add_child(join_box)
	join_box.add_child(K.label("Join", 18, K.GOLD))
	var jrow := K.hbox(6)
	ip_edit = LineEdit.new()
	ip_edit.placeholder_text = "Host's ZeroTier IP, e.g. 10.147.17.5"
	ip_edit.custom_minimum_size.x = 230
	ip_edit.text_submitted.connect(func(_t): _join())
	jrow.add_child(ip_edit)
	jport_edit = LineEdit.new()
	jport_edit.custom_minimum_size.x = 80
	jrow.add_child(jport_edit)
	jrow.add_child(K.button("Join", _join, 80))
	join_box.add_child(jrow)
	var srow := K.hbox(6)
	srow.add_child(K.button("Search the network", _search, 180))
	srow.add_child(K.label("Double-click a host to join", 12, K.DIM))
	join_box.add_child(srow)
	found_list = K.item_list()
	found_list.custom_minimum_size.y = 160
	found_list.size_flags_vertical = Control.SIZE_FILL
	found_list.item_selected.connect(_on_found)
	found_list.item_activated.connect(func(i): _on_found(i); _join())
	join_box.add_child(found_list)
	# --- session
	session_box = K.vbox(6)
	body.add_child(session_box)
	status_lbl = K.label("", 14, K.TEXT, true)
	body.add_child(status_lbl)
	peers_lbl = K.label("", 14, K.TEXT, true)
	session_box.add_child(peers_lbl)
	session_box.add_child(K.button("Leave the session", _leave, 200))
	body.add_child(K.label("Help: everyone joins the same ZeroTier network first, then one player hosts and shares their ZeroTier IP. See BETA_TESTING.md.", 12, K.DIM, true))
	Net.status_changed.connect(func(_t): if visible: refresh())
	Net.peers_changed.connect(func(): if visible: refresh())
	Net.session_started.connect(_on_session)

func open(arg = null) -> void:
	name_edit.text = Net.my_name
	port_edit.text = str(Net.pref("host_port", Net.PORT))
	ip_edit.text = String(Net.pref("ip", ""))
	jport_edit.text = str(Net.pref("port", Net.PORT))
	save_chk.visible = Game.has_save() and not Game.in_game
	use_save = save_chk.button_pressed
	super.open(arg)
	_fit.call_deferred()

func _fit() -> void:
	## shrink to the content once wrapped labels know their width, then re-centre.
	size = Vector2(win_size.x, 0)
	position = ((get_viewport_rect().size - size) / 2).floor()

func refresh() -> void:
	var on := Net.online
	host_box.visible = not on
	join_box.visible = not on
	session_box.visible = on
	name_edit.editable = not on
	var zt: Array = Net.zerotier_ips()
	var lan: Array = Net.local_ipv4().filter(func(a): return not a in zt)
	var t := ""
	if zt.size() > 0:
		t += "Your ZeroTier IP (share this): %s\n" % ", ".join(zt)
	else:
		t += "No ZeroTier network found on this PC. Join one in ZeroTier first, or use a LAN address.\n"
	if lan.size() > 0:
		t += "LAN: %s\n" % ", ".join(lan)
	t += "Friends join on port %s (UDP)." % port_edit.text
	addr_lbl.text = t
	status_lbl.text = Net.status
	if on:
		var names: Array = []
		for id in Net.peers:
			names.append(Net.peer_name(id) + (" (host)" if int(id) == 1 else "") + (" (you)" if int(id) == Net.my_id() else ""))
		var zs := ""
		if Net.is_host and zt.size() > 0:
			zs = "\nShare: %s port %d" % [zt[0], int(port_edit.text) if port_edit.text.is_valid_int() else Net.PORT]
		peers_lbl.text = "In the session: " + ", ".join(names) + zs
	found_list.clear()
	for k in Net.found:
		var h: Dictionary = Net.found[k]
		var ok: bool = h["ver"] == Net.NET_VERSION
		var i := found_list.add_item("%s  ·  %s:%d  ·  %d player%s%s" % [h["name"], h["ip"], h["port"], h["players"], "" if h["players"] == 1 else "s", "" if ok else "  (different version)"])
		found_list.set_item_metadata(i, k)
		if not ok:
			found_list.set_item_custom_fg_color(i, K.BAD)

func _process(delta: float) -> void:
	if not visible:
		return
	if _search_t > 0:
		_search_t -= delta
		if _search_t <= 0:
			Net.stop_search()

func _host() -> void:
	var port := int(port_edit.text) if port_edit.text.is_valid_int() else Net.PORT
	Net.my_name = name_edit.text.strip_edges() if name_edit.text.strip_edges() != "" else "Hunter"
	Net.save_prefs()
	var cfg := ConfigFile.new()
	cfg.load("user://net.cfg")
	cfg.set_value("net", "host_port", port)
	cfg.save("user://net.cfg")
	var err := Net.host(port)
	if err != "":
		status_lbl.text = err
	refresh()

func _join() -> void:
	var port := int(jport_edit.text) if jport_edit.text.is_valid_int() else Net.PORT
	Net.my_name = name_edit.text.strip_edges() if name_edit.text.strip_edges() != "" else "Hunter"
	Net.save_prefs(ip_edit.text.strip_edges(), port)
	var err := Net.join(ip_edit.text, port)
	if err != "":
		status_lbl.text = err
	else:
		status_lbl.text = Net.status

func _search() -> void:
	Net.start_search()
	_search_t = 3.0
	status_lbl.text = "Searching the network for hosts..."
	refresh()

func _on_found(i: int) -> void:
	var h: Dictionary = Net.found.get(found_list.get_item_metadata(i), {})
	if h.is_empty():
		return
	ip_edit.text = h["ip"]
	jport_edit.text = str(h["port"])

func _leave() -> void:
	Net.leave()
	refresh()

func _on_session() -> void:
	if main:
		main.on_net_session()

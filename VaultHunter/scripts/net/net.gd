extends Node
## Co-op multiplayer over ENet. Built for LAN-style play over a ZeroTier virtual network
## (or a real LAN): one player hosts, the others join by the host's IP.
##
## Model
## - Every player keeps their own character, inventory and save. Loot and gathering are per player.
## - The world is split into instances: the overworld ("ow"), one per mine depth visit and one per vault run.
##   Layouts come from a shared seed, so every member builds the same map locally.
## - In each instance one member is the authority (whoever got there first). It runs the creatures and sends
##   snapshots; the others show puppets and forward their hits to it. If the authority leaves, the next member
##   takes over from the last snapshot.
## - The host (peer 1) keeps the roster of players and instances and keeps time of day.

signal peers_changed
signal status_changed(text: String)
signal chat(from_name: String, text: String, color: Color)
signal session_started

const PORT := 24565
const DISCOVERY_PORT := 24566
const NET_VERSION := "vh-coop-1"
const MAX_PLAYERS := 8
const AV_RATE := 1.0 / 15.0
const SNAP_RATE := 1.0 / 10.0
const SNAP_RANGE := 1500.0
const STATES := ["idle", "chase", "windup", "lunge", "recover"]
const CH_AV := 1
const CH_SNAP := 2

const Avatar = preload("res://scripts/net/avatar.gd")

var online := false        # a session is up (hosting, or joined and accepted)
var is_host := false
var connecting := false
var my_name := "Hunter"
var my_inst := ""
var peers: Dictionary = {}      # id -> {"name": String}
var instances: Dictionary = {}  # inst -> {"members": [ids], "meta": {}}
var avatars: Dictionary = {}    # id -> avatar node
var status := ""
var _av_t := 0.0
var _snap_t := 0.0
var _time_t := 0.0
var _was_auth := false
var _disc: PacketPeerUDP = null      # host: answers discovery pings
var _probe: PacketPeerUDP = null     # client: looks for hosts
var found: Dictionary = {}           # "ip:port" -> {"name", "players", "ip", "port", "t"}
var invite: Dictionary = {}          # a party member opened a vault: {"inst", "name", "from", "t"}
const INVITE_TIME := 90.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_gone)
	var cfg := ConfigFile.new()
	if cfg.load("user://net.cfg") == OK:
		my_name = String(cfg.get_value("net", "name", my_name))

func my_id() -> int:
	return multiplayer.get_unique_id() if online else 1

func save_prefs(last_ip: String = "", last_port: int = PORT) -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://net.cfg")
	cfg.set_value("net", "name", my_name)
	if last_ip != "":
		cfg.set_value("net", "ip", last_ip)
		cfg.set_value("net", "port", last_port)
	cfg.save("user://net.cfg")

func pref(key: String, def):
	var cfg := ConfigFile.new()
	if cfg.load("user://net.cfg") != OK:
		return def
	return cfg.get_value("net", key, def)

func _set_status(t: String) -> void:
	status = t
	status_changed.emit(t)
	print("[NET] ", t)

# ------------------------------------------------------------------ session
func host(port: int = PORT) -> String:
	leave()
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		return "Could not open port %d (error %d). Is another copy already hosting?" % [port, err]
	multiplayer.multiplayer_peer = p
	online = true
	is_host = true
	peers = {1: {"name": my_name}}
	instances = {"ow": {"members": [], "meta": {"kind": "overworld"}}}
	_start_discovery_responder(port)
	_set_status("Hosting on port %d" % port)
	peers_changed.emit()
	session_started.emit()
	return ""

func join(ip: String, port: int = PORT) -> String:
	leave()
	ip = ip.strip_edges()
	if ip == "":
		return "Enter the host's IP address (their ZeroTier IP)."
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(ip, port)
	if err != OK:
		return "Could not start connecting (error %d)." % err
	multiplayer.multiplayer_peer = p
	connecting = true
	_set_status("Connecting to %s:%d ..." % [ip, port])
	return ""

func leave() -> void:
	var was := online or connecting
	online = false
	is_host = false
	connecting = false
	if _disc:
		_disc.close()
		_disc = null
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	peers = {}
	instances = {}
	invite = {}
	my_inst = ""
	for id in avatars.keys():
		_drop_avatar(id)
	if was:
		_go_solo()
		_set_status("Offline")
		peers_changed.emit()

func _go_solo() -> void:
	## The session ended: whatever world we are in becomes ours to run.
	if Game.world and Game.world.has_method("net_promote"):
		Game.world.net_promote()
	_was_auth = true

func _on_connected() -> void:
	_hello.rpc_id(1, my_name, NET_VERSION)

func _on_failed() -> void:
	connecting = false
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_set_status("Could not reach the host. Check the IP, that you are both on the ZeroTier network, and the host's firewall.")

func _on_server_gone() -> void:
	Game.msg("[⚠ The host ended the session. You are playing solo now.]", Color(1, 0.6, 0.4))
	leave()

func _on_peer_connected(_id: int) -> void:
	pass

func _on_peer_disconnected(id: int) -> void:
	if peers.has(id):
		var n: String = peers[id]["name"]
		peers.erase(id)
		_post_system("%s left." % n)
	_drop_avatar(id)
	if is_host:
		_srv_remove_member(id)
		_push_peers()
	peers_changed.emit()

@rpc("any_peer", "call_remote", "reliable")
func _hello(pname: String, ver: String) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if ver != NET_VERSION:
		_rejected.rpc_id(id, "Version mismatch: host runs %s, you run %s. Get the same build as the host." % [NET_VERSION, ver])
		_kick_later(id)
		return
	if peers.size() >= MAX_PLAYERS:
		_rejected.rpc_id(id, "The session is full.")
		_kick_later(id)
		return
	pname = pname.strip_edges().substr(0, 20)
	if pname == "":
		pname = "Hunter %d" % (peers.size() + 1)
	peers[id] = {"name": pname}
	_welcome.rpc_id(id, Game.time_of_day, Game.day)
	_push_peers()
	_push_instances()
	_post_system("%s joined." % pname)
	_chat_in.rpc("", "%s joined." % pname, true)

func _kick_later(id: int) -> void:
	await get_tree().create_timer(0.5).timeout
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.disconnect_peer(id)

@rpc("authority", "call_remote", "reliable")
func _rejected(reason: String) -> void:
	_set_status(reason)
	connecting = false

@rpc("authority", "call_remote", "reliable")
func _welcome(tod: float, day: int) -> void:
	connecting = false
	online = true
	Game.time_of_day = tod
	Game.day = day
	_set_status("Connected")
	peers_changed.emit()
	session_started.emit()

func _push_peers() -> void:
	_peers_in.rpc(peers)
	peers_changed.emit()

@rpc("authority", "call_remote", "reliable")
func _peers_in(p: Dictionary) -> void:
	peers = p
	for id in avatars.keys():
		if not peers.has(id):
			_drop_avatar(id)
	peers_changed.emit()

func peer_name(id: int) -> String:
	return String(peers.get(id, {}).get("name", "Hunter"))

# ------------------------------------------------------------------ instances
func enter(inst: String, meta: Dictionary) -> void:
	## Called by main whenever the local player arrives in a world.
	my_inst = inst
	for id in avatars.keys():
		_detach_avatar(id)
	if not online:
		return
	var w = Game.world
	var others: Array = members(inst).filter(func(m): return m != my_id())
	if others.size() > 0 and w:
		# someone is already here: their creatures are the real ones
		w.net_make_puppets()
		_was_auth = false
		_roster_req.rpc_id(others[0], inst)
	else:
		_was_auth = true
	if is_host:
		_srv_enter(inst, meta)
	else:
		_srv_enter.rpc_id(1, inst, meta)
	_place_avatars()

@rpc("any_peer", "call_remote", "reliable")
func _srv_enter(inst: String, meta: Dictionary) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if id == 0:
		id = 1
	_srv_remove_member(id, false)
	if not instances.has(inst):
		meta["owner"] = peer_name(id)
		instances[inst] = {"members": [], "meta": meta}
	instances[inst]["members"].append(id)
	_push_instances()

func _srv_remove_member(id: int, push: bool = true) -> void:
	for k in instances.keys():
		instances[k]["members"].erase(id)
		if instances[k]["members"].is_empty() and k != "ow":
			instances.erase(k)
	if push:
		_push_instances()

func _push_instances() -> void:
	_inst_in.rpc(instances)
	_inst_in(instances)

@rpc("authority", "call_remote", "reliable")
func _inst_in(d: Dictionary) -> void:
	instances = d
	var auth := is_auth()
	if auth and not _was_auth and Game.world and Game.world.has_method("net_promote"):
		Game.world.net_promote()
		Game.msg("You now run the creatures here.", Color(0.6, 0.75, 0.9))
	elif not auth and _was_auth and Game.world:
		# a race: someone else got here first. Take their creatures instead.
		var a := auth_of(my_inst)
		if a != 0 and a != my_id():
			Game.world.net_make_puppets()
			_roster_req.rpc_id(a, my_inst)
	_was_auth = auth
	_place_avatars()
	peers_changed.emit()

func members(inst: String) -> Array:
	return instances.get(inst, {}).get("members", [])

func auth_of(inst: String) -> int:
	var m := members(inst)
	return int(m[0]) if m.size() > 0 else 0

func is_auth() -> bool:
	## true when this client runs the creatures of its own world (always true offline).
	if not online:
		return true
	var a := auth_of(my_inst)
	return a == 0 or a == my_id()

func others_here() -> Array:
	return members(my_inst).filter(func(m): return m != my_id())

func find_instance(prefix: String) -> String:
	## an instance id starting with prefix that has players in it, or "".
	for k in instances:
		if String(k).begins_with(prefix) and members(k).size() > 0:
			return k
	return ""

func invite_party(inst: String, vname: String) -> void:
	## we just opened a vault: invite everyone else in the session to follow us in, free.
	if not online:
		return
	for id in peers:
		if int(id) != my_id():
			_invite_in.rpc_id(int(id), inst, vname, my_name)

@rpc("any_peer", "call_remote", "reliable")
func _invite_in(inst: String, vname: String, from: String) -> void:
	if inst == my_inst:
		return
	invite = {"inst": inst, "name": vname, "from": from, "t": INVITE_TIME}
	var in_vault: bool = Game.world != null and Game.world.kind == "vault"
	if in_vault:
		Game.msg("[⚑ %s opened the %s. Leave your vault, then press G to follow (or ⚑ Join at the Gate Circle).]" % [from, vname], Color(0.55, 0.85, 1.0))
	else:
		Game.msg("[⚑ %s opened the %s gate. Press G to follow them in, no Keystone needed.]" % [from, vname], Color(0.55, 0.85, 1.0))
	peers_changed.emit()

func invite_valid() -> bool:
	return online and invite.size() > 0 and invite["t"] > 0 and members(invite["inst"]).size() > 0 and invite["inst"] != my_inst

func party_vaults() -> Array:
	var out: Array = []
	for k in instances:
		var m: Dictionary = instances[k]["meta"]
		if m.get("kind", "") == "vault" and members(k).size() > 0 and k != my_inst:
			out.append({"inst": k, "meta": m, "count": members(k).size()})
	return out

# ------------------------------------------------------------------ creatures: roster, snapshots, events
@rpc("any_peer", "call_remote", "reliable")
func _roster_req(inst: String) -> void:
	var from := multiplayer.get_remote_sender_id()
	if inst != my_inst or Game.world == null:
		return
	_roster_in.rpc_id(from, inst, Game.world.net_roster())

@rpc("any_peer", "call_remote", "reliable")
func _roster_in(inst: String, list: Array) -> void:
	if inst == my_inst and Game.world and not is_auth():
		Game.world.net_apply_roster(list)

func _send_snapshots() -> void:
	var w = Game.world
	if w == null:
		return
	var targets := others_here()
	if targets.is_empty():
		return
	var players: Array = [Game.player.position] if Game.player else []
	for id in targets:
		var av = avatars.get(id)
		if av and is_instance_valid(av) and av.inst == my_inst:
			players.append(av.position)
	var buf := PackedFloat32Array()
	for e in w.enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var near := false
		for pp in players:
			if e.position.distance_to(pp) < SNAP_RANGE:
				near = true
				break
		if not near and not e.boss:
			continue
		buf.append_array(e.net_snap())
	if buf.is_empty():
		return
	for id in targets:
		_snap_in.rpc_id(id, my_inst, buf)

@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func _snap_in(inst: String, buf: PackedFloat32Array) -> void:
	if inst != my_inst or Game.world == null or is_auth():
		return
	Game.world.net_apply_snapshot(buf)

func send_event(kind: String, id: int, data) -> void:
	## authority -> everyone else in the instance (spawns, deaths, damage numbers).
	if not online:
		return
	for m in others_here():
		_event_in.rpc_id(m, my_inst, kind, id, clean(data))

@rpc("any_peer", "call_remote", "reliable")
func _event_in(inst: String, kind: String, id: int, data) -> void:
	if inst != my_inst or Game.world == null:
		return
	Game.world.net_event(kind, id, data, multiplayer.get_remote_sender_id())

func send_hit(id: int, packet: Dictionary, dir: Vector2) -> void:
	## a puppet was hit here: tell the authority.
	var a := auth_of(my_inst)
	if a == 0 or a == my_id():
		return
	_hit_in.rpc_id(a, my_inst, id, clean(packet), dir)

@rpc("any_peer", "call_remote", "reliable")
func _hit_in(inst: String, id: int, packet: Dictionary, dir: Vector2) -> void:
	if inst != my_inst or Game.world == null or not is_auth():
		return
	packet["remote"] = multiplayer.get_remote_sender_id()
	Game.world.net_remote_hit(id, packet, dir)

func send_enemy_fx(kind: String, cfg: Dictionary) -> void:
	## authority: an enemy projectile or ground attack. Every client runs its own copy against its own hunter.
	if not online:
		return
	var c: Dictionary = clean(cfg)
	for m in others_here():
		_efx_in.rpc_id(m, my_inst, kind, c)

@rpc("any_peer", "call_remote", "reliable")
func _efx_in(inst: String, kind: String, cfg: Dictionary) -> void:
	if inst != my_inst or Game.world == null:
		return
	if kind == "proj":
		Game.world.spawn_projectile(cfg, false)
	elif kind == "aoe":
		Game.world.enemy_aoe(cfg, false)

func send_ghost(cfg: Dictionary) -> void:
	## a local hunter's shot, shown to the others as a harmless visual.
	if not online or others_here().is_empty():
		return
	var c := {}
	for k in ["pos", "vel", "life", "radius", "style", "color"]:
		if cfg.has(k):
			c[k] = cfg[k]
	if c.get("style", "") == "bomb" or not c.has("vel"):
		return
	c["team"] = "ghost"
	for m in others_here():
		_efx_in.rpc_id(m, my_inst, "proj", c)

# ------------------------------------------------------------------ hits on remote hunters
func hit_player(id: int, amount: float, level: int, knock: Vector2) -> void:
	_phit_in.rpc_id(id, amount, level, knock)

@rpc("any_peer", "call_remote", "reliable")
func _phit_in(amount: float, level: int, knock: Vector2) -> void:
	var p = Game.player
	if p == null or p.dead:
		return
	if amount > 0:
		p.take_hit(amount, level)
	if knock != Vector2.ZERO:
		p.knock(knock)

# ------------------------------------------------------------------ avatars
func _process(delta: float) -> void:
	_poll_discovery()
	if not online:
		return
	if invite.size() > 0:
		invite["t"] -= delta
		# the opener's arrival reaches the host a moment after their invite reaches us, so allow a grace period
		if invite["t"] <= 0 or (invite["t"] < INVITE_TIME - 8.0 and members(invite["inst"]).is_empty()):
			invite = {}
	_av_t -= delta
	if _av_t <= 0:
		_av_t = AV_RATE
		if Game.in_game and Game.player and my_inst != "":
			_av_in.rpc(my_inst, Game.player.net_state())
	if is_auth():
		_snap_t -= delta
		if _snap_t <= 0:
			_snap_t = SNAP_RATE
			_send_snapshots()
	if is_host:
		_time_t -= delta
		if _time_t <= 0:
			_time_t = 4.0
			_time_in.rpc(Game.time_of_day, Game.day)

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _av_in(inst: String, s: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not peers.has(id):
		return
	var av = avatars.get(id)
	if av == null or not is_instance_valid(av):
		av = Avatar.new()
		av.peer = id
		avatars[id] = av
	av.pname = peer_name(id)
	var moved: bool = av.inst != inst
	av.inst = inst
	av.apply(s)
	if moved:
		_place_one(id)

func _place_avatars() -> void:
	for id in avatars:
		_place_one(id)

func _place_one(id: int) -> void:
	var av = avatars.get(id)
	if av == null or not is_instance_valid(av):
		return
	var w = Game.world
	if w != null and av.inst == my_inst and my_inst != "":
		if av.get_parent() != w.ent:
			_detach_avatar(id)
			w.ent.add_child(av)
			av.world = w
			av.snap_to_target()
	else:
		_detach_avatar(id)

func detach_all() -> void:
	## called before the local hunter changes maps, so avatars are not freed with the old map.
	for id in avatars.keys():
		_detach_avatar(id)

func _detach_avatar(id: int) -> void:
	var av = avatars.get(id)
	if av and is_instance_valid(av) and av.get_parent():
		av.get_parent().remove_child(av)

func _drop_avatar(id: int) -> void:
	var av = avatars.get(id)
	if av and is_instance_valid(av):
		if av.get_parent():
			av.get_parent().remove_child(av)
		av.queue_free()
	avatars.erase(id)

var _tcache: Array = []
var _tframe := -1
var _tworld = null

func targets_in(w) -> Array:
	## remote hunters standing in world w (for creature AI). Cached per frame: every creature asks.
	var f := Engine.get_process_frames()
	if f == _tframe and w == _tworld:
		return _tcache
	_tframe = f
	_tworld = w
	_tcache = []
	if w == null:
		return _tcache
	for id in avatars:
		var av = avatars[id]
		if is_instance_valid(av) and av.get_parent() == w.ent and not av.dead:
			_tcache.append(av)
	return _tcache

@rpc("authority", "call_remote", "unreliable")
func _time_in(tod: float, day: int) -> void:
	if absf(Game.time_of_day - tod) > 0.01:
		Game.time_of_day = tod
	Game.day = day

# ------------------------------------------------------------------ chat
func say(text: String) -> void:
	text = text.strip_edges().substr(0, 200)
	if text == "":
		return
	chat.emit(my_name, text, Color(0.75, 0.95, 1.0))
	if online:
		_chat_in.rpc(my_name, text, false)

@rpc("any_peer", "call_remote", "reliable")
func _chat_in(from: String, text: String, system: bool) -> void:
	if system:
		chat.emit("", text, Color(0.7, 0.8, 0.7))
	else:
		chat.emit(from, text, Color(0.85, 0.9, 1.0))

func _post_system(t: String) -> void:
	chat.emit("", t, Color(0.7, 0.8, 0.7))

# ------------------------------------------------------------------ LAN / ZeroTier discovery
## Clients send a small UDP broadcast; a host answers with its name and player count.
## ZeroTier networks pass broadcast traffic by default, so hosts on the same network show up in the list.
func _start_discovery_responder(port: int) -> void:
	_disc = PacketPeerUDP.new()
	if _disc.bind(DISCOVERY_PORT) != OK:
		_disc = null # another host on this machine already answers
		return
	_disc.set_meta("game_port", port)

func start_search() -> void:
	found = {}
	if _probe == null:
		_probe = PacketPeerUDP.new()
		_probe.set_broadcast_enabled(true)
		_probe.bind(0)
	var msg := ("VH?|" + NET_VERSION).to_utf8_buffer()
	for addr in broadcast_targets():
		_probe.set_dest_address(addr, DISCOVERY_PORT)
		_probe.put_packet(msg)

func stop_search() -> void:
	if _probe:
		_probe.close()
		_probe = null

func broadcast_targets() -> Array:
	var out := ["255.255.255.255"]
	for ip in local_ipv4():
		var p: PackedStringArray = ip.split(".")
		for a in ["%s.%s.%s.255" % [p[0], p[1], p[2]], "%s.%s.255.255" % [p[0], p[1]]]:
			if not a in out:
				out.append(a)
	return out

func _poll_discovery() -> void:
	if _disc:
		while _disc.get_available_packet_count() > 0:
			var pk := _disc.get_packet().get_string_from_utf8()
			var ip := _disc.get_packet_ip()
			var port := _disc.get_packet_port()
			if pk.begins_with("VH?|") and ip != "":
				var reply := "VH!|%s|%s|%d|%d" % [NET_VERSION, my_name.replace("|", "/"), int(_disc.get_meta("game_port", PORT)), peers.size()]
				_disc.set_dest_address(ip, port)
				_disc.put_packet(reply.to_utf8_buffer())
	if _probe:
		while _probe.get_available_packet_count() > 0:
			var pk := _probe.get_packet().get_string_from_utf8()
			var ip := _probe.get_packet_ip()
			var parts := pk.split("|")
			if parts.size() >= 5 and parts[0] == "VH!":
				var key := "%s:%s" % [ip, parts[3]]
				found[key] = {"ip": ip, "port": int(parts[3]), "name": parts[2], "players": int(parts[4]), "ver": parts[1]}
				peers_changed.emit()

static func local_ipv4() -> Array:
	var out: Array = []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return out

static func zerotier_ips() -> Array:
	## IPv4 addresses on ZeroTier adapters (their names start with "ZeroTier" on Windows, "zt" on Linux and macOS).
	var out: Array = []
	for itf in IP.get_local_interfaces():
		var nm := String(itf.get("friendly", "")) + " " + String(itf.get("name", ""))
		var lower := nm.to_lower()
		if "zerotier" in lower or String(itf.get("name", "")).begins_with("zt") or String(itf.get("name", "")).begins_with("feth"):
			for a in itf.get("addresses", []):
				if String(a).count(".") == 3:
					out.append(a)
	return out

# ------------------------------------------------------------------ helpers
static func clean(v):
	## strip anything RPC cannot carry (objects, callables) from nested data.
	match typeof(v):
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				var t := typeof(v[k])
				if t == TYPE_OBJECT or t == TYPE_CALLABLE or t == TYPE_SIGNAL or t == TYPE_RID:
					continue
				d[k] = clean(v[k])
			return d
		TYPE_ARRAY:
			var a: Array = []
			for x in v:
				var t := typeof(x)
				if t == TYPE_OBJECT or t == TYPE_CALLABLE or t == TYPE_SIGNAL or t == TYPE_RID:
					continue
				a.append(clean(x))
			return a
	return v

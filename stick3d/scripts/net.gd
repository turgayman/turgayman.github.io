extends Node
## Play over the local network (two phones on the same Wi-Fi, no internet needed).
##
## Finding a room: the host shouts a small UDP beacon to the network's broadcast address twice
## a second; a phone that is looking listens on the beacon port and lists who it hears. When
## broadcasts are blocked (some routers and phones do that) the host's address can be typed in.
##
## The game link is ENet (UDP with optional reliability), used directly as a packet pipe:
## messages are small arrays, [type, ...]. The fight itself runs in lockstep (see duel.gd):
## both phones simulate the same fight from the same inputs, so only inputs travel.

signal joined  # the other phone is connected (host: a guest arrived; guest: we got in)
signal left(reason: String)
signal got(msg: Array)

const VERSION := 2
const GAME_PORT := 47812
const BEACON_PORT := 47811
const MAGIC := "SKF3D"

# message types
const HELLO := 0  # guest -> host: [HELLO, version, look]
const START := 1  # host -> guest: [START, epoch, seed, delay, arena, host_look]
const INPUT := 2  # both: [INPUT, epoch, last_tick, PackedByteArray of the last inputs]
const CHECK := 3  # host -> guest: [CHECK, epoch, tick, state]
const PING := 4
const PONG := 5
const REMATCH := 6  # [REMATCH, wants]
const BYE := 7
const REJECT := 8  # host -> guest: [REJECT, reason]
const COOP := 9  # host -> guest: [COOP, mode, stage, seed, delay, epoch, host_look]

var role := ""  # "", "host", "search", "client"
var peer  # ENetMultiplayerPeer (not in web builds)
var rooms := {}  # ip -> {"name": String, "t": float, "busy": bool}
var remote_look := {}
var rtt := 0.0  # seconds, smoothed
var _udp: PacketPeerUDP
var _beacon_t := 0.0
var _remote := 0
var _t := 0.0
var _join_t := -1.0
var _ping_t := 0.0
var _connected := false

# online: both phones talk through the relay server over a WebSocket (see server/relay.py)
signal room_code(code: String)
signal online_info(msg: Dictionary)  # {"op": "rank"} after a score, {"op": "board"} for the week
const DEFAULT_SERVER := ""  # wss://... once the relay is hosted
var online := false
var _ws: WebSocketPeer
var _ws_open := false
var _ws_wait := 0.0
var _ws_first := {}
var _side: WebSocketPeer  # short calls: scores and the weekly board
var _side_q: Array = []
var _side_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func room_name() -> String:
	var m := OS.get_model_name()
	if m == "" or m == "GenericDevice":
		m = OS.get_name()
	return m


func connected() -> bool:
	return _connected and (peer != null or _ws != null)


## This device's addresses on the local network (to show, and to type in on the other phone).
func local_ips() -> Array:
	var out: Array = []
	var other: Array = []
	for a in IP.get_local_addresses():
		var s := String(a)
		if s.count(".") != 3 or s.begins_with("127.") or s.begins_with("169.254."):
			continue
		if s.begins_with("192.168.") or s.begins_with("10.") or _is_172(s):
			out.append(s)
		else:
			other.append(s)
	return out if not out.is_empty() else other


func _is_172(s: String) -> bool:
	if not s.begins_with("172."):
		return false
	var b := int(s.split(".")[1])
	return b >= 16 and b <= 31


# ---------------------------------------------------------------- roles

func host() -> Error:
	stop()
	if not ClassDB.class_exists("ENetMultiplayerPeer"):
		return ERR_UNAVAILABLE
	peer = ClassDB.instantiate("ENetMultiplayerPeer")
	var err: Error = peer.create_server(GAME_PORT, 1)
	if err != OK:
		peer = null
		return err
	role = "host"
	peer.peer_connected.connect(_on_peer_in)
	peer.peer_disconnected.connect(_on_peer_out)
	_udp = PacketPeerUDP.new()
	_udp.set_broadcast_enabled(true)
	_beacon_t = 0.0
	return OK


func search() -> Error:
	stop()
	rooms.clear()
	_udp = PacketPeerUDP.new()
	var err := _udp.bind(BEACON_PORT, "*")
	if err != OK:
		_udp = null
		return err
	role = "search"
	return OK


func join(ip: String) -> Error:
	stop()
	if not ClassDB.class_exists("ENetMultiplayerPeer"):
		return ERR_UNAVAILABLE
	peer = ClassDB.instantiate("ENetMultiplayerPeer")
	var err: Error = peer.create_client(ip, GAME_PORT)
	if err != OK:
		peer = null
		return err
	role = "client"
	_join_t = 0.0
	peer.peer_connected.connect(_on_peer_in)
	peer.peer_disconnected.connect(_on_peer_out)
	return OK


func stop() -> void:
	if _ws != null:
		if _connected:
			send([BYE])
			_ws.poll()
		_ws.close()
	_ws = null
	_ws_open = false
	online = false
	if peer != null:
		if _connected:
			send([BYE])
			peer.poll()
		peer.close()
	peer = null
	if _udp != null:
		_udp.close()
	_udp = null
	role = ""
	_remote = 0
	_connected = false
	_join_t = -1.0
	rtt = 0.0


func _on_peer_in(id: int) -> void:
	if _connected:
		return  # one guest only
	_remote = id
	_connected = true
	_join_t = -1.0
	if role == "client":
		send([HELLO, VERSION, remote_look_mine()])
	joined.emit()


func _on_peer_out(id: int) -> void:
	if id != _remote:
		return
	_connected = false
	_remote = 0
	left.emit("gone")


## The look this phone sends: the costume chosen in the Dojo.
func remote_look_mine() -> Dictionary:
	var mk: Dictionary = Meta.mask()
	# on the internet the other side sees the game nickname, never the phone's model
	return {"head": mk["col"], "eye": mk["eye"], "scarf": Meta.scarf_color(), "name": Meta.nick() if online else room_name()}


## The message that sends both phones into a co-op game (see main.start_coop for opts).
func coop_msg(opts: Dictionary) -> Array:
	return [COOP, String(opts.get("mode", "story")), int(opts.get("stage", 0)), int(opts.get("seed", 1)),
		int(opts.get("delay", 3)), int(opts.get("epoch", 1)), remote_look_mine()]


## The guest's side of coop_msg.
func coop_opts(msg: Array, host: bool) -> Dictionary:
	return {"mode": String(msg[1]), "stage": int(msg[2]), "seed": int(msg[3]), "delay": int(msg[4]),
		"epoch": int(msg[5]), "host": host, "look": [msg[6], remote_look_mine()]}


# ---------------------------------------------------------------- traffic

func send(msg: Array, reliable: bool = true) -> void:
	if _ws != null:
		if _connected and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			_ws.send(var_to_bytes(msg))
		return
	if peer == null or _remote == 0:
		return
	peer.set_target_peer(_remote)
	peer.transfer_channel = 0 if reliable else 1
	peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	peer.put_packet(var_to_bytes(msg))


## Reads everything that has arrived. Called every frame, and by the duel every physics step.
func poll() -> void:
	if peer != null:
		peer.poll()
		while peer != null and peer.get_available_packet_count() > 0:
			_handle(bytes_to_var(peer.get_packet()))
	if _ws != null:
		_ws_poll()
	if role == "search" and _udp != null:
		while _udp.get_available_packet_count() > 0:
			var pk := _udp.get_packet().get_string_from_utf8()
			var ip := _udp.get_packet_ip()
			var parts := pk.split("|")
			if parts.size() >= 4 and parts[0] == MAGIC and int(parts[1]) == VERSION:
				rooms[ip] = {"name": parts[2], "t": _t, "busy": parts[3] == "1"}


func _handle(v) -> void:
	if typeof(v) != TYPE_ARRAY or (v as Array).is_empty():
		return
	var msg: Array = v
	match int(msg[0]):
		PING:
			send([PONG, msg[1]], false)
		PONG:
			var r := float(Time.get_ticks_msec() - int(msg[1])) / 1000.0
			rtt = r if rtt <= 0.0 else lerpf(rtt, r, 0.2)
		BYE:
			_connected = false
			_remote = 0
			left.emit("bye")
		_:
			got.emit(msg)


func _process(dt: float) -> void:
	_t += dt
	poll()
	_side_poll()
	if _ws != null and not _ws_open:
		_ws_wait += dt
		if _ws_wait > 8.0:
			stop()
			left.emit("server")
	if role == "host" and _udp != null:
		_beacon_t -= dt
		if _beacon_t <= 0.0:
			_beacon_t = 0.5
			_beacon()
	if role == "search":
		for ip in rooms.keys():
			if _t - float(rooms[ip]["t"]) > 3.0:
				rooms.erase(ip)
	if role == "client" and _join_t >= 0.0:
		_join_t += dt
		if _join_t > 6.0:
			stop()
			left.emit("timeout")
	if _connected:
		_ping_t -= dt
		if _ping_t <= 0.0:
			_ping_t = 0.5
			send([PING, Time.get_ticks_msec()], false)


func _beacon() -> void:
	var msg := ("%s|%d|%s|%s" % [MAGIC, VERSION, room_name(), "1" if _connected else "0"]).to_utf8_buffer()
	var targets := ["255.255.255.255"]
	for a in local_ips():
		var p := String(a).split(".")
		targets.append("%s.%s.%s.255" % [p[0], p[1], p[2]])
	for t in targets:
		_udp.set_dest_address(t, BEACON_PORT)
		_udp.put_packet(msg)


# ---------------------------------------------------------------- online

## The relay's address: --server=ws://... on the command line, user://online.cfg, or the default.
func server_url() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--server="):
			return a.substr(9)
	var cf := ConfigFile.new()
	if cf.load("user://online.cfg") == OK:
		var u := String(cf.get_value("online", "server", ""))
		if u != "":
			return u
	return DEFAULT_SERVER


func online_ready() -> bool:
	return server_url() != ""


func online_host() -> Error:
	return _ws_start({"op": "host", "v": VERSION})


func online_join(code: String) -> Error:
	return _ws_start({"op": "join", "code": code.to_upper().strip_edges(), "v": VERSION})


func online_quick() -> Error:
	return _ws_start({"op": "quick", "v": VERSION})


## How many steps ahead the controls are sent: more over the internet, by the measured ping.
func suggest_delay() -> int:
	if not online:
		return 3
	return clampi(int(ceil(rtt * 30.0)) + 2, 4, 10)


func _ws_start(first: Dictionary) -> Error:
	stop()
	var url := server_url()
	if url == "":
		return ERR_UNCONFIGURED
	_ws = WebSocketPeer.new()
	var err := _ws.connect_to_url(url)
	if err != OK:
		_ws = null
		return err
	role = "online"
	online = true
	_ws_open = false
	_ws_wait = 0.0
	_ws_first = first
	return OK


func _ws_poll() -> void:
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not _ws_open:
			_ws_open = true
			_ws.send_text(JSON.stringify(_ws_first))
		while _ws != null and _ws.get_available_packet_count() > 0:
			var raw := _ws.get_packet()
			if _ws.was_string_packet():
				var d = JSON.parse_string(raw.get_string_from_utf8())
				if typeof(d) == TYPE_DICTIONARY:
					_ws_control(d)
			else:
				_handle(bytes_to_var(raw))
	elif st == WebSocketPeer.STATE_CLOSED:
		var was := _connected
		var opened := _ws_open
		_ws = null
		_ws_open = false
		_connected = false
		_remote = 0
		role = ""
		online = false
		left.emit("gone" if was else ("server" if not opened else "closed"))


func _ws_control(d: Dictionary) -> void:
	match String(d.get("op", "")):
		"room":
			room_code.emit(String(d.get("code", "")))
		"paired":
			role = "host" if bool(d.get("host", false)) else "client"
			_remote = 1
			_connected = true
			_ping_t = 0.0
			if role == "client":
				send([HELLO, VERSION, remote_look_mine()])
			joined.emit()
		"left":
			_connected = false
			_remote = 0
			left.emit("gone")
		"error":
			var why := String(d.get("reason", "bad"))
			stop()
			left.emit("err_" + why)
		_:
			online_info.emit(d)


## Sends a Hayatta Kalma result to this week's board; the rank comes back as online_info.
func submit_score(wave: int, theme: int) -> void:
	_side_call([{"op": "score", "name": Meta.nick(), "wave": wave, "theme": theme}, {"op": "top"}])


func fetch_board() -> void:
	_side_call([{"op": "top"}])


func _side_call(msgs: Array) -> void:
	if not online_ready():
		return
	if _side != null:
		_side.close()
	_side = WebSocketPeer.new()
	if _side.connect_to_url(server_url()) != OK:
		_side = null
		return
	_side_q = msgs.duplicate()
	_side_t = 0.0


func _side_poll() -> void:
	if _side == null:
		return
	_side.poll()
	_side_t += get_process_delta_time()
	var st := _side.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		for m in _side_q:
			_side.send_text(JSON.stringify(m))
		_side_q = []
		while _side.get_available_packet_count() > 0:
			var d = JSON.parse_string(_side.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY:
				online_info.emit(d)
				if String(d.get("op", "")) == "board":
					_side.close()
	elif st == WebSocketPeer.STATE_CLOSED:
		_side = null
		return
	if _side_t > 10.0:
		_side.close()
		_side = null

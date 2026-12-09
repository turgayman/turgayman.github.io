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


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func room_name() -> String:
	var m := OS.get_model_name()
	if m == "" or m == "GenericDevice":
		m = OS.get_name()
	return m


func connected() -> bool:
	return _connected and peer != null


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
	return {"head": mk["col"], "eye": mk["eye"], "scarf": Meta.scarf_color(), "name": room_name()}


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
			var raw: PackedByteArray = peer.get_packet()
			var v = bytes_to_var(raw)
			if typeof(v) != TYPE_ARRAY or (v as Array).is_empty():
				continue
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
	if role == "search" and _udp != null:
		while _udp.get_available_packet_count() > 0:
			var pk := _udp.get_packet().get_string_from_utf8()
			var ip := _udp.get_packet_ip()
			var parts := pk.split("|")
			if parts.size() >= 4 and parts[0] == MAGIC and int(parts[1]) == VERSION:
				rooms[ip] = {"name": parts[2], "t": _t, "busy": parts[3] == "1"}


func _process(dt: float) -> void:
	_t += dt
	poll()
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

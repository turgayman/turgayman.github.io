extends Node3D
## One-on-one duel: best of three rounds in a small arena.
##
## Modes: "net" (two phones on the same Wi-Fi), "bot" (training against the computer) and
## "watch" (computer against computer, for the capture tours).
##
## Network play is lockstep: each phone sends only its controls, stamped with the step they are
## for, a few steps ahead (the input delay hides the trip over the air). A step is simulated
## only when both players' controls for it are known, so both phones run the very same fight:
## every hit, spark and sound happens on both. The host also sends a fingerprint of the state
## now and then; the guest snaps to it if anything ever drifted.

const WorldScript = preload("res://scripts/world.gd")
const SceneryScript = preload("res://scripts/scenery.gd")
const FxScript = preload("res://scripts/fx.gd")
const HudScript = preload("res://scripts/duel_hud.gd")
const TouchScript = preload("res://scripts/touch.gd")
const PlayerScript = preload("res://scripts/player.gd")
const CinemaScript = preload("res://scripts/cinema.gd")
const MenuScript = preload("res://scripts/ui_menu.gd")
const StageData = preload("res://scripts/stage_data.gd")

const HP := 12
const WINS_NEEDED := 2
const ROUND_T := 60.0
const CAM_FOV := 38.0
const CAM_PITCH := 5.0
const SEND_WINDOW := 16
const CHECK_EVERY := 20

const ARENAS := [
	{"name": "BAMBU AÇIKLIĞI", "theme_of": 0, "music": "forest"},
	{"name": "AKÇAAĞAÇ AVLUSU", "theme_of": 1, "music": "temple"},
]

# setup
var mode := "bot"  # net, bot, watch
var is_host := true
var epoch := 0
var seed := 1
var delay := 3
var arena := 0
var looks := [{}, {}]
var names := ["", ""]
var colors := [Color(0.85, 0.12, 0.1), Color(0.92, 0.9, 0.85)]
var local_index := 0
var bot_controls := false  # capture tours: the computer plays our side too

# the stage-like interface the fighters use
var data := {}
var world
var scenery
var fx
var hud
var touch
var cinema
var cam: Camera3D
var player  # the local fighter (the cinema and the touch layer look at it)
var finished := false

var fighters: Array = []
var wins := [0, 0]
var round_num := 1
var round_left := ROUND_T
var phase := "intro"  # intro, fight, ko, end
var phase_t := 0.0
var waiting := 0.0

var _tick := 0
var _sent_upto := -1
var _local := {}
var _remote := {}
var _checks := {}
var _stop := 0  # hit stop, in steps
var _rng := RandomNumberGenerator.new()
var _bot_rng := RandomNumberGenerator.new()
var _bot := [{}, {}]
var _projs: Array = []
var _shake := 0.0
var _noise := FastNoiseLite.new()
var _nt := 0.0
var _cam_pos := Vector3(9.0, 2.0, 11.0)
var _menu_layer: CanvasLayer
var _menu
var _want := [false, false]
var _gone_t := -1.0
var _desyncs := 0
var _ann_round := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	Engine.physics_ticks_per_second = 60
	_noise.frequency = 2.0
	_build_arena()
	fx = FxScript.new()
	add_child(fx)
	cinema = CinemaScript.new()
	cinema.stage = self
	add_child(cinema)
	cinema.enabled = false
	for i in 2:
		var p = PlayerScript.new()
		p.stage = self
		p.world = world
		p.look = looks[i] if not (looks[i] as Dictionary).is_empty() else _default_look(i)
		p.rng = RandomNumberGenerator.new()
		add_child(p)
		fighters.append(p)
	player = fighters[local_index]
	colors[0] = (fighters[0].look["scarf"] as Color).lightened(0.05)
	colors[1] = (fighters[1].look["scarf"] as Color).lightened(0.05)
	if colors[0].is_equal_approx(colors[1]):
		colors[1] = Color(0.92, 0.9, 0.85)
	hud = HudScript.new()
	hud.duel = self
	add_child(hud)
	hud.exit_pressed.connect(_ask_exit)
	touch = TouchScript.new()
	add_child(touch)
	touch.visible = Game.touch_enabled and mode != "watch"
	_build_menu()
	if mode == "net":
		Net.got.connect(_on_net)
		Net.left.connect(_on_net_left)
	Sfx.music(String(ARENAS[arena]["music"]))
	Sfx.ambience("ambient_night")
	_start_match()


func _exit_tree() -> void:
	if Net.got.is_connected(_on_net):
		Net.got.disconnect(_on_net)
	if Net.left.is_connected(_on_net_left):
		Net.left.disconnect(_on_net_left)
	Engine.time_scale = 1.0
	Sfx.ambience("")


func _default_look(i: int) -> Dictionary:
	if i == local_index and mode != "watch":
		var mk: Dictionary = Meta.mask()
		return {"head": mk["col"], "eye": mk["eye"], "scarf": Meta.scarf_color()}
	if i == 0:
		return {"head": Color(0.03, 0.03, 0.038), "eye": Color(0.95, 0.97, 1.0), "scarf": Color(0.8, 0.06, 0.09)}
	return {"head": Color(0.03, 0.03, 0.038), "eye": Color(1.0, 0.25, 0.15), "scarf": Color(0.92, 0.92, 0.95)}


func _build_arena() -> void:
	var a: Dictionary = ARENAS[arena]
	var src: Dictionary = StageData.STAGES[int(a["theme_of"])]
	data = {
		"name": a["name"], "theme": src["theme"], "music": a["music"],
		"cam_min_x": 0.0, "cam_max_x": 20.0, "cam_min_y": -1.0,
		"solids": [[-14.0, -10.0, 0.0, 26.0], [0.0, -10.0, 20.0, 0.0], [20.0, -10.0, 34.0, 26.0]],
		"oneways": [[3.2, 6.0, 2.3], [14.0, 16.8, 2.3]],
		"hazards": [], "shrines": [],
	}
	world = WorldScript.new()
	for s in data["solids"]:
		world.add_solid(s[0], s[1], s[2], s[3])
	for o in data["oneways"]:
		world.add_oneway(o[0], o[1], o[2])
	scenery = SceneryScript.new()
	add_child(scenery)
	scenery.build(data, world)
	cam = Camera3D.new()
	cam.fov = CAM_FOV
	cam.near = 0.3
	cam.far = 400.0
	add_child(cam)
	cam.current = true
	scenery.make_sky(cam)
	var amb := Node3D.new()
	cam.add_child(amb)
	amb.position = Vector3(0, -1.0, -10.0)
	scenery.make_ambient_particles(amb)


# ---------------------------------------------------------------- match flow

func _start_match() -> void:
	wins = [0, 0]
	round_num = 1
	_want = [false, false]
	_rng.seed = seed
	_bot_rng.seed = seed * 7 + 3 + local_index
	for i in 2:
		fighters[i].rng.seed = seed * 31 + i
	_tick = 0
	_sent_upto = -1
	_local.clear()
	_remote.clear()
	_checks.clear()
	for t in delay:
		_local[t] = 0
		_remote[t] = 0
	_sent_upto = delay - 1
	_menu_layer.visible = false
	_start_round()


func _start_round() -> void:
	phase = "intro"
	phase_t = 0.0
	round_left = ROUND_T
	_stop = 0
	for pr in _projs:
		(pr["node"] as Node3D).queue_free()
	_projs.clear()
	for i in 2:
		var p = fighters[i]
		p.max_hp = HP
		p.spawn_at(Vector2(6.5 if i == 0 else 13.5, 0.0))
		p.max_hp = HP
		p.hp = HP
		p.chi = 0
		p.invuln = 0.0
		p.facing = 1.0 if i == 0 else -1.0
		p.rig.face(p.facing, true)
		p.controls = false
		p.vel = Vector2.ZERO
	_cam_pos = Vector3(10.0, 2.2, 11.0)


func _on_round_over(winner: int) -> void:
	phase = "ko"
	phase_t = 0.0
	for p in fighters:
		p.controls = false
	if winner >= 0:
		wins[winner] += 1
	var txt := "BERABERE" if winner < 0 else "K.O."
	var sub := ""
	if winner >= 0:
		sub = ("SEN KAZANDIN" if winner == local_index else "%s KAZANDI" % names[winner]) if mode != "watch" else "%s KAZANDI" % names[winner]
	hud.announce(txt, sub, Color(1.0, 0.85, 0.6) if winner >= 0 else Color(0.9, 0.9, 0.9))
	Sfx.play("gong", -4.0, 0.9)
	_shake = 0.6
	if winner >= 0:
		var loser = fighters[1 - winner]
		fx.ring(Vector3(loser.pos.x, loser.pos.y + 0.9, 0), Color(1, 0.9, 0.7), 3.0)


func _on_match_over() -> void:
	phase = "end"
	phase_t = 0.0
	var w := 0 if wins[0] > wins[1] else 1
	var me_won := w == local_index
	if mode == "watch":
		hud.announce("%s KAZANDI" % names[w], "%d - %d" % [wins[0], wins[1]])
	else:
		hud.announce("ZAFER" if me_won else "YENİLGİ", "%d - %d" % [wins[local_index], wins[1 - local_index]],
			Color(1.0, 0.85, 0.5) if me_won else Color(0.75, 0.75, 0.8))
		Meta.track("duels")
		if me_won:
			Meta.track("duel_wins")
		if me_won and mode == "bot":
			Meta.add_gold(15)
		elif me_won:
			Meta.add_gold(30)
		Meta.save()
	Sfx.play("victory" if me_won else "gong", -4.0)


func _show_end_menu() -> void:
	if mode == "watch":
		return
	_menu_layer.visible = true
	_menu.enabled = true
	_menu.set_items(["TEKRAR DÖVÜŞ", "ÇIK"], 0)


func _build_menu() -> void:
	_menu_layer = CanvasLayer.new()
	_menu_layer.layer = 20
	add_child(_menu_layer)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu = MenuScript.new()
	_menu_layer.add_child(_menu)
	_menu.anchor_left = 0.5
	_menu.anchor_right = 0.5
	_menu.anchor_top = 0.6
	_menu.anchor_bottom = 0.6
	_menu.chosen.connect(_on_menu)
	_menu_layer.visible = false


func _on_menu(i: int) -> void:
	var items: Array = _menu.items
	var it := String(items[i]) if i < items.size() else ""
	if it == "TEKRAR DÖVÜŞ":
		if mode == "net":
			_want[local_index] = true
			Net.send([Net.REMATCH, true])
			_menu.set_items(["Rakip bekleniyor…", "ÇIK"], 1)
			_try_rematch()
		else:
			seed += 1
			_start_match()
	elif it == "ÇIK" or it == "DÜELLODAN ÇIK":
		_leave()
	elif it == "DEVAM":
		_menu_layer.visible = false


func _ask_exit() -> void:
	if phase == "end":
		_leave()
		return
	_menu_layer.visible = true
	_menu.enabled = true
	_menu.set_items(["DEVAM", "DÜELLODAN ÇIK"], 0)


func _leave() -> void:
	finished = true
	if mode == "net":
		Net.stop()
	Game.main.show_lobby()


func toggle_pause() -> void:
	# the Android back button and Esc: no real pause in a duel, just the leave menu
	if _menu_layer.visible and phase != "end":
		_menu_layer.visible = false
	else:
		_ask_exit()


func _try_rematch() -> void:
	if not is_host or not (_want[0] and _want[1]):
		return
	epoch += 1
	seed += 1
	Net.send([Net.START, epoch, seed, delay, arena, Net.remote_look_mine()])
	_start_match()


# ---------------------------------------------------------------- network

func _on_net(msg: Array) -> void:
	match int(msg[0]):
		Net.INPUT:
			if int(msg[1]) != epoch:
				return
			var last := int(msg[2])
			var bits: PackedByteArray = msg[3]
			var n := bits.size()
			for k in n:
				var t := last - n + 1 + k
				if t >= _tick and not _remote.has(t):
					_remote[t] = int(bits[k])
		Net.CHECK:
			if int(msg[1]) == epoch and not is_host:
				_checks[int(msg[2])] = msg[3]
		Net.REMATCH:
			_want[1 - local_index] = bool(msg[1])
			_try_rematch()
		Net.START:
			if not is_host:
				epoch = int(msg[1])
				seed = int(msg[2])
				delay = int(msg[3])
				_start_match()


func _on_net_left(_reason: String) -> void:
	if finished:
		return
	hud.announce("BAĞLANTI KOPTU", "Rakip ayrıldı")
	_gone_t = 0.0
	finished = true


func _send_inputs() -> void:
	var from := maxi(0, _sent_upto - SEND_WINDOW + 1)
	var bits := PackedByteArray()
	while from < _sent_upto and not _local.has(from):
		from += 1
	for t in range(from, _sent_upto + 1):
		bits.append(int(_local[t]))
	Net.send([Net.INPUT, epoch, _sent_upto, bits], false)


func _state_sig() -> Array:
	var out: Array = []
	for p in fighters:
		out.append_array([p.pos.x, p.pos.y, p.vel.x, p.vel.y, p.hp, p.chi, p.facing, p.alive])
	out.append_array([wins[0], wins[1], round_num])
	return out


func _check(t: int) -> void:
	if not _checks.has(t):
		return
	var want: Array = _checks[t]
	_checks.erase(t)
	var have := _state_sig()
	var off := false
	for k in have.size():
		if typeof(have[k]) == TYPE_FLOAT:
			if absf(float(have[k]) - float(want[k])) > 0.001:
				off = true
		elif have[k] != want[k]:
			off = true
	if not off:
		return
	_desyncs += 1
	var diff: Array = []
	for k in have.size():
		if str(have[k]) != str(want[k]):
			diff.append("%d:%s/%s" % [k, str(have[k]), str(want[k])])
	print("duel: snapped to the host's state at step %d (%d) %s" % [t, _desyncs, " ".join(diff)])
	for i in 2:
		var p = fighters[i]
		var b := i * 8
		p.pos = Vector2(float(want[b]), float(want[b + 1]))
		p.vel = Vector2(float(want[b + 2]), float(want[b + 3]))
		p.hp = int(want[b + 4])
		p.chi = int(want[b + 5])
		p.facing = float(want[b + 6])
		p.alive = bool(want[b + 7])
	wins = [int(want[16]), int(want[17])]
	round_num = int(want[18])


# ---------------------------------------------------------------- the loop

func _physics_process(dt: float) -> void:
	if _gone_t >= 0.0:
		_gone_t += dt
		if _gone_t > 2.5:
			_gone_t = -1.0
			Net.stop()
			Game.main.show_lobby()
		return
	if finished:
		return
	if mode != "net":
		_step(dt, _bits_for(0), _bits_for(1))
		return
	Net.poll()
	var steps := 0
	while steps < 4:
		# our controls go out `delay` steps ahead
		while _sent_upto < _tick + delay:
			_sent_upto += 1
			_local[_sent_upto] = _bits_for(local_index)
		if not _remote.has(_tick):
			break
		var mine: int = _local[_tick]
		var theirs: int = _remote[_tick]
		if is_host:
			_step(dt, mine, theirs)
		else:
			_step(dt, theirs, mine)
		if is_host and _tick % CHECK_EVERY == 0:
			Net.send([Net.CHECK, epoch, _tick, _state_sig()], false)
		elif not is_host:
			_check(_tick)
		_local.erase(_tick - SEND_WINDOW - delay - 8)
		_remote.erase(_tick - 2)
		_tick += 1
		steps += 1
		# catch up only when we are clearly behind
		if not _remote.has(_tick + delay):
			break
	_send_inputs()
	waiting = waiting + dt if steps == 0 else 0.0
	if waiting > 10.0:
		_on_net_left("timeout")


func _bits_for(i: int) -> int:
	if mode == "watch" or (mode == "bot" and i != local_index) or bot_controls:
		return _bot_bits(i)
	if _menu_layer.visible:
		return 0
	return PlayerScript.sample_bits()


## One step of the fight. Everything here is the same on both phones.
func _step(dt: float, in0: int, in1: int) -> void:
	fighters[0].net_in = in0
	fighters[1].net_in = in1
	phase_t += dt
	match phase:
		"intro":
			if phase_t >= 0.0 and _ann_round != round_num * 10 and phase_t < 0.1:
				_ann_round = round_num * 10
				hud.announce("RAUNT %d" % round_num, String(data["name"]) if round_num == 1 else "")
				Sfx.play("gong", -6.0, 1.1)
			if phase_t >= 1.3 and _ann_round != round_num * 10 + 1:
				_ann_round = round_num * 10 + 1
				hud.announce("DÖVÜŞ!", "", Color(1.0, 0.75, 0.55))
				Sfx.play("swing_heavy", -2.0, 0.8)
				for p in fighters:
					p.controls = true
				phase = "fight"
				phase_t = 0.0
		"fight":
			round_left -= dt
			var a0: bool = fighters[0].alive
			var a1: bool = fighters[1].alive
			if not a0 or not a1:
				_on_round_over(-1 if (not a0 and not a1) else (1 if not a0 else 0))
			elif round_left <= 0.0:
				var f0 := float(fighters[0].hp)
				var f1 := float(fighters[1].hp)
				_on_round_over(-1 if f0 == f1 else (0 if f0 > f1 else 1))
		"ko":
			if phase_t > 3.0:
				if wins[0] >= WINS_NEEDED or wins[1] >= WINS_NEEDED:
					_on_match_over()
				else:
					round_num += 1
					_start_round()
		"end":
			if phase_t > 1.6 and not _menu_layer.visible:
				_show_end_menu()
	if _stop > 0:
		_stop -= 1
		return
	for p in fighters:
		p.tick(dt)
	_face_and_part()
	_tick_projs(dt)
	_combat()


## Fighters turn to face each other when idle, and cannot stand inside one another.
func _face_and_part() -> void:
	var a = fighters[0]
	var b = fighters[1]
	for p in fighters:
		var o = b if p == a else a
		if p.alive and p.on_floor and not p.attacking() and p.state == "move" and p._axis() == 0.0:
			var want := signf(o.pos.x - p.pos.x)
			if want != 0.0:
				p.facing = want
	if a.alive and b.alive and absf(a.pos.y - b.pos.y) < 1.2:
		var dx: float = float(b.pos.x) - float(a.pos.x)
		var gap := 0.48
		if absf(dx) < gap:
			var push := (gap - absf(dx)) * 0.5
			var s := signf(dx) if dx != 0.0 else 1.0
			a.pos.x = clampf(a.pos.x - s * push, 0.3, 19.7)
			b.pos.x = clampf(b.pos.x + s * push, 0.3, 19.7)


func _combat() -> void:
	# find every blow first, then land them: a trade hits both
	var blows: Array = []
	for i in 2:
		var a = fighters[i]
		var b = fighters[1 - i]
		if not a.alive or not b.alive or not a.attacking():
			continue
		var hb: Rect2 = a.hitbox()
		if hb.size.x <= 0.0 or a.atk_hits.has(b):
			continue
		var hurt: Rect2 = b.hurtbox()
		if hb.intersects(hurt):
			a.atk_hits.append(b)
			blows.append([i, hb.intersection(hurt).get_center(), a.atk.duplicate(), String(a.atk_name)])
	for bl in blows:
		_land(int(bl[0]), bl[1], bl[2], String(bl[3]))


func _land(i: int, at: Vector2, a: Dictionary, nm: String) -> void:
	var att = fighters[i]
	var vic = fighters[1 - i]
	if vic.dodging():
		fx.ring(Vector3(vic.pos.x, vic.pos.y + 0.9, 0), Color(0.7, 0.9, 1.0), 1.8)
		Sfx.play("whoosh", -4.0, 1.3)
		return
	var dir: float = att.facing
	var kbv: Vector2 = a.get("kb", Vector2(4, 2))
	var kb := Vector2(kbv.x * dir, kbv.y)
	if nm == "pogo":
		kb = Vector2(signf(vic.pos.x - att.pos.x) * 3.0, 5.0)
	var dmg := int(a.get("dmg", 1))
	var info := {"atk": nm, "dir": dir, "heavy": bool(a.get("heavy", false)), "from": att}
	if vic.take_hit(dmg, kb, info):
		vic.invuln = 0.1
		var heavy: bool = bool(a.get("heavy", false)) or dmg >= 2
		var p3 := Vector3(at.x, at.y, 0.3)
		fx.hit(p3, dir, heavy)
		Sfx.play("hit_heavy" if heavy else "hit", -2.0 if heavy else -4.0, 1.0, 0.12)
		Sfx.play("land", -9.0, 0.75, 0.15)
		_stop = maxi(_stop, int(round(float(a.get("stop", 0.05)) * 60.0)))
		_shake = maxf(_shake, 0.32 if heavy else 0.18)
		att.on_hit_landed(vic, info)
		hud.hit(1 - i)


# ---------------------------------------------------------------- chi palm

func spawn_palm_wave(f) -> void:
	var node := Node3D.new()
	add_child(node)
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	var core := MeshInstance3D.new()
	core.mesh = s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.55, 0.8, 1.0, 0.6)
	core.material_override = m
	core.scale = Vector3(0.7, 1.5, 0.5)
	node.add_child(core)
	var dir: float = f.facing
	var p := Vector2(f.pos.x + dir * 0.7, f.pos.y + 0.95)
	node.position = Vector3(p.x, p.y, 0)
	node.visible = false
	_projs.append({"p": p, "v": Vector2(dir * 16.0, 0.0), "t": 0.0, "delay": 0.17, "life": 0.6, "owner": fighters.find(f), "node": node})
	Sfx.play("palm", -2.0)


func _tick_projs(dt: float) -> void:
	var keep: Array = []
	for pr in _projs:
		var node: Node3D = pr["node"]
		pr["t"] += dt
		if pr["t"] < float(pr["delay"]):
			keep.append(pr)
			continue
		node.visible = true
		pr["p"] += pr["v"] * dt
		var p: Vector2 = pr["p"]
		node.position = Vector3(p.x, p.y, 0)
		var vic = fighters[1 - int(pr["owner"])]
		var box := Rect2(p.x - 0.55, p.y - 0.75, 1.1, 1.5)
		var done: bool = pr["t"] > float(pr["delay"]) + float(pr["life"]) or p.x < 0.2 or p.x > 19.8
		if not done and vic.alive and box.intersects(vic.hurtbox()):
			if vic.dodging():
				pass
			elif vic.take_hit(2, Vector2(signf(pr["v"].x) * 8.0, 4.0), {"atk": "palm", "heavy": true}):
				vic.invuln = 0.1
				fx.hit(Vector3(p.x, p.y, 0.3), signf(pr["v"].x), true, Color(0.7, 0.9, 1.0))
				Sfx.play("hit_heavy", -2.0)
				_stop = maxi(_stop, 5)
				_shake = maxf(_shake, 0.4)
				hud.hit(1 - int(pr["owner"]))
				fighters[int(pr["owner"])].on_hit_landed(vic, {})
			done = true
		if done:
			fx.burst(Vector3(p.x, p.y, 0), Color(0.6, 0.85, 1.0), 14, 3.0)
			node.queue_free()
		else:
			keep.append(pr)
	_projs = keep


# ---------------------------------------------------------------- the computer opponent

func _bot_bits(i: int) -> int:
	if phase != "fight":
		return 0
	var me = fighters[i]
	var foe = fighters[1 - i]
	var st: Dictionary = _bot[i]
	var r := _bot_rng
	var t := int(st.get("t", 0))
	st["t"] = t + 1
	var b := 0
	var dx: float = foe.pos.x - me.pos.x
	var adx := absf(dx)
	var toward := 2 if dx > 0.0 else 1
	var away := 1 if dx > 0.0 else 2
	var plan := String(st.get("plan", "close"))
	var left := int(st.get("left", 0)) - 1
	if left <= 0:
		# choose what to do next
		var roll := r.randf()
		if adx > 1.5:
			plan = "close" if roll < 0.8 else ("leap" if roll < 0.92 else "dash")
		else:
			plan = "combo" if roll < 0.55 else ("back" if roll < 0.75 else ("up" if roll < 0.87 else "wait"))
		left = r.randi_range(14, 40)
		st["plan"] = plan
	st["left"] = left
	match plan:
		"close":
			b |= toward
		"leap":
			b |= toward
			if t % 30 < 3:
				b |= 16
		"dash":
			b |= toward
			if t % 40 == 0:
				b |= 64
		"combo":
			if adx > 1.1:
				b |= toward
			elif t % 7 < 2:
				b |= 32
		"back":
			b |= away
			if t % 25 == 0 and r.randf() < 0.5:
				b |= 64
		"up":
			if t % 9 < 2:
				b |= 4 | 32
	if me.chi >= 3 and adx > 2.0 and adx < 6.0 and r.randf() < 0.01:
		b = 128
	return b


# ---------------------------------------------------------------- camera

func _process(dt: float) -> void:
	if fighters.size() < 2:
		return
	var a = fighters[0]
	var b = fighters[1]
	var pa: Vector2 = a.pos
	var pb: Vector2 = b.pos
	var mid := (pa + pb) * 0.5
	var sep := absf(pa.x - pb.x) + absf(pa.y - pb.y) * 0.6
	var dist := clampf(7.5 + sep * 0.62, 8.5, 15.0)
	var lift := dist * tan(deg_to_rad(CAM_PITCH))
	var want := Vector3(clampf(mid.x, 5.0, 15.0), mid.y + 1.7 + lift, dist)
	_cam_pos = _cam_pos.lerp(want, 1.0 - exp(-dt * 4.0))
	_shake = maxf(0.0, _shake - dt * 1.6)
	_nt += dt
	var sk := _shake * _shake * 0.55
	var off := Vector2(_noise.get_noise_2d(_nt * 40.0, 0.0), _noise.get_noise_2d(0.0, _nt * 40.0)) * sk
	cam.position = _cam_pos + Vector3(off.x, off.y, 0)
	cam.rotation_degrees = Vector3(-CAM_PITCH, 0.0, off.x * 2.0)
	cam.fov = CAM_FOV


# ---------------------------------------------------------------- what the fighters call

func shake(amount: float) -> void:
	if Game.get_setting("shake", true):
		_shake = maxf(_shake, amount)


func hitstop(t: float) -> void:
	_stop = maxi(_stop, int(round(t * 60.0)))


func _place_camera(_dt: float) -> void:
	pass


func enemy_near(_p: Vector2, _r: float) -> bool:
	return false


func on_player_hurt(_info: Dictionary, _who = null) -> void:
	pass


func on_player_died(_who = null) -> void:
	pass


func player_hazard(_who = null) -> void:
	pass

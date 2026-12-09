extends Node3D
## One playable stage: builds the world and its 3D scenery from stage_data, runs the fighters at
## a fixed physics rate, resolves hits (with hitstop and screen shake), runs projectiles, arenas
## that lock with bamboo gates and spawn waves, shrine checkpoints, the boss fight and the exit.

const WorldScript = preload("res://scripts/world.gd")
const SceneryScript = preload("res://scripts/scenery.gd")
const FxScript = preload("res://scripts/fx.gd")
const HudScript = preload("res://scripts/hud.gd")
const TouchScript = preload("res://scripts/touch.gd")
const PlayerScript = preload("res://scripts/player.gd")
const EnemyScript = preload("res://scripts/foes.gd")
const MenuScript = preload("res://scripts/ui_menu.gd")
const StageData = preload("res://scripts/stage_data.gd")
const CinemaScript = preload("res://scripts/cinema.gd")
const ResultsScript = preload("res://scripts/results.gd")

const CAM_DIST := 10.0
const CAM_FOV := 38.0
const CAM_PITCH := 5.0

var idx := 0
var data := {}
var world
var scenery
var fx
var hud
var touch
var player
var cam: Camera3D
var enemies: Array = []
var projectiles: Array = []
var arenas: Array = []
var arena_x0 := -INF
var arena_x1 := INF
var boss
var boss_state := "wait"  # wait, intro, fight, dead, done
var boss_gates: Array = []
var respawn := Vector2.ZERO
var time := 0.0
var cam_zoom := 1.0  # < 1 frames tighter (capture close-ups)
var deaths := 0
var finished := false
var auto_play := false  # capture mode: keeps the player from dying
var cinema_test := false  # capture mode with the cinematic moments on
var cinema

# two heroes over Wi-Fi ("coop"), and the endless waves of Hayatta Kalma ("survival")
var coop := false
var survival := false
var is_host := true
var local_index := 0
var net_seed := 1
var net_delay := 3
var epoch := 1
var looks := [{}, {}]
var players: Array = []  # in a fixed order on both phones: [host, guest]
var ally
var wave := 0
var best_wave := 0

var _hitstop := 0.0
var _shake := 0.0
var _cam_pos := Vector2.ZERO
var _look := 0.0
var _cam_y_anchor := 0.0
var _hazard_t := 0.0
var _dead_t := -1.0
var _shrine_cd := 0.0
var _atk_seen := {}
var _pause_layer: CanvasLayer
var _pause_menu
var _clear_layer: CanvasLayer
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _nt := 0.0
var _boss_timer := 0.0
var _red_k := 0.0
var _pause_cd := 0.0
var coins: Array = []
var gold_run := 0
var _dmg_carry := 0.0
var _coin_mesh: CylinderMesh
var _coin_mat: StandardMaterial3D

const COIN_DROP := {"bandit": 3, "guard": 5, "spear": 5, "archer": 4, "lantern": 2, "shade": 4, "monk": 6}


func setup(stage_index: int, opts: Dictionary = {}) -> void:
	idx = stage_index
	survival = bool(opts.get("survival", false))
	coop = bool(opts.get("coop", false))
	is_host = bool(opts.get("host", true))
	local_index = 0 if is_host else 1
	net_seed = int(opts.get("seed", 1))
	net_delay = int(opts.get("delay", 3))
	epoch = int(opts.get("epoch", 1))
	looks = opts.get("look", [{}, {}])
	if survival:
		data = StageData.survival_arena(idx)
	else:
		data = StageData.STAGES[idx]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if coop:
		_rng.seed = net_seed
	else:
		_rng.randomize()
	_noise.frequency = 2.0
	world = WorldScript.new()
	for s in data["solids"]:
		world.add_solid(s[0], s[1], s[2], s[3])
	for o in data["oneways"]:
		world.add_oneway(o[0], o[1], o[2])
	for hz in data["hazards"]:
		world.add_hazard(hz[0], hz[1], hz[2], hz[3])
	for a in data.get("arenas", []):
		var g0: int = world.add_gate(a["x0"], a["y"], 7.0)
		var g1: int = world.add_gate(a["x1"], a["y"], 7.0)
		arenas.append({"def": a, "gates": [g0, g1], "state": "wait", "wave": 0, "alive": [], "t": 0.0})
	var bd: Dictionary = data.get("boss", {})
	if not bd.is_empty():
		boss_gates = [world.add_gate(bd["x0"], bd["y"], 8.0), world.add_gate(bd["x1"], bd["y"], 8.0)]

	scenery = SceneryScript.new()
	add_child(scenery)
	scenery.build(data, world)
	_build_saws()

	cam = Camera3D.new()
	cam.fov = CAM_FOV
	cam.near = 0.3
	cam.far = 400.0
	cam.rotation_degrees = Vector3(-CAM_PITCH, 0, 0)
	add_child(cam)
	cam.current = true
	scenery.make_sky(cam)
	var amb := Node3D.new()
	cam.add_child(amb)
	amb.position = Vector3(0, -1.0, -CAM_DIST)
	scenery.make_ambient_particles(amb)

	fx = FxScript.new()
	add_child(fx)

	var sp: Array = data["spawn"]
	respawn = Vector2(sp[0], sp[1])
	if coop:
		# two ninjas must be told apart at a glance: same scarf, the guest's turns blue
		var lk: Array = []
		for i in 2:
			lk.append((looks[i] as Dictionary).duplicate() if not (looks[i] as Dictionary).is_empty() else _coop_look(i))
		if (lk[0]["scarf"] as Color).is_equal_approx(lk[1]["scarf"] as Color):
			lk[1]["scarf"] = Color(0.15, 0.45, 0.9)
		looks = lk
	for i in (2 if coop else 1):
		var pl = PlayerScript.new()
		pl.stage = self
		pl.world = world
		if coop:
			pl.rng = RandomNumberGenerator.new()
			pl.rng.seed = net_seed + i
			pl.look = looks[i]
		add_child(pl)
		if coop:
			pl.max_hp = COOP_HP  # the same body on both phones, whatever each bought
		pl.spawn_at(respawn + Vector2(-1.2 * float(i), 0.0))
		players.append(pl)
	player = players[local_index if coop else 0]
	ally = players[1 - local_index] if coop else null

	for ed in data.get("enemies", []):
		spawn_enemy(ed[0], Vector2(ed[1], ed[2]), false)

	hud = HudScript.new()
	add_child(hud)
	hud.player = player
	hud.pause_pressed.connect(toggle_pause)
	touch = TouchScript.new()
	add_child(touch)
	cinema = CinemaScript.new()
	cinema.stage = self
	add_child(cinema)
	_add_film_overlay()
	if (auto_play and not cinema_test) or coop:
		cinema.enabled = false
	if coop:
		Net.got.connect(_on_net)
		Net.left.connect(_on_net_left)
		hud.ally = ally
		hud.ally_name = "YOLDAŞ"
	if survival:
		arena_x0 = 0.5
		arena_x1 = 29.5
		best_wave = int(Meta.stat("survival_best"))
		hud.best_wave = best_wave
	_build_pause()

	_cam_pos = Vector2(player.pos.x + 2.0, player.pos.y + _cam_height())
	_cam_y_anchor = player.pos.y
	_place_camera(0.0)
	Sfx.music(String(data.get("music", "forest")))
	Sfx.ambience("ambient_night")
	hud.banner(String(data["num"]), String(data["name"]), String(data.get("subtitle", "")))
	if not survival:
		cinema.intro_cam(player)


func _exit_tree() -> void:
	if Net.online_info.is_connected(_on_online_info):
		Net.online_info.disconnect(_on_online_info)
	if coop:
		if Net.got.is_connected(_on_net):
			Net.got.disconnect(_on_net)
		if Net.left.is_connected(_on_net_left):
			Net.left.disconnect(_on_net_left)
	Meta.save()
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0
	Sfx.ambience("")


func spawn_enemy(kind: String, at: Vector2, fx_in: bool, opts: Dictionary = {}):
	var e = EnemyScript.new()
	e.stage = self
	e.world = world
	add_child(e)
	var o := opts.duplicate()
	o["spawn_fx"] = fx_in
	e.setup_kind(kind, at, o)
	enemies.append(e)
	if fx_in:
		var c := Vector3(at.x, at.y + 0.8, 0)
		fx.ink_death(c, 0.7, Color(0.8, 0.2, 0.15))
		Sfx.play("dash", -8.0, 0.6, 0.1)
	return e


# ---------------------------------------------------------------- main loop

func _physics_process(dt: float) -> void:
	if _gone_t >= 0.0:
		_gone_t += dt
		if _gone_t > 2.5:
			_gone_t = -1.0
			Net.stop()
			Game.main.show_lobby()
		return
	if finished and not coop:
		return
	_pause_cd = maxf(0.0, _pause_cd - dt)
	if Input.is_action_just_pressed("pause") and not Game.is_changing() and _pause_cd <= 0.0:
		toggle_pause()
		if not coop:
			return
	if coop:
		_net_loop(dt)
		return
	_sim_step(dt)


## One step of the world. With two heroes it runs the same on both phones.
func _sim_step(dt: float) -> void:
	if finished:
		return
	if _hitstop > 0.0:
		_hitstop -= dt
		for e in enemies:
			e.hit_jitter(_hitstop > 0.0)
		return
	time += dt
	_shrine_cd = maxf(0.0, _shrine_cd - dt)
	if _hazard_t > 0.0:
		_hazard_t -= dt
		if _hazard_t <= 0.0:
			_hazard_respawn()
	else:
		for p in players:
			p.tick(dt)
			if auto_play and p.hp < 2:
				p.hp = p.max_hp
			if p.alive and p.pos.y < -14.0:
				player_hazard(p)
	_tick_saws(dt)
	if survival:
		_tick_survival(dt)
	if coop:
		_tick_coop_revive(dt)
	for e in enemies:
		e.tick(dt)
	_enemy_attack_fx()
	_tick_projectiles(dt)
	_tick_coins(dt)
	_resolve_combat()
	_tick_arenas(dt)
	_tick_boss(dt)
	_tick_shrines()
	_tick_exit()
	# clean up defeated enemies
	var keep: Array = []
	for e in enemies:
		if e.gone():
			fx.ink_death(Vector3(e.center().x, e.center().y, 0), 0.5 if not e.is_boss() else 1.6, Color(0.3, 0.3, 0.35))
			e.queue_free()
		else:
			keep.append(e)
	enemies = keep
	if _dead_t >= 0.0:
		_dead_t += dt
		if _dead_t > 1.5:
			_dead_t = -1.0
			if survival:
				_survival_over()
			elif coop:
				# no fade: both phones must come back on the same step
				_respawn_after_death()
			else:
				Game.change(_respawn_after_death, 0.5, 0.6)


func _process(dt: float) -> void:
	_place_camera(dt)
	# the moon turns red when the boss is enraged
	if boss != null and is_instance_valid(boss) and boss.phase2 and boss.alive:
		_red_k = minf(1.0, _red_k + dt * 0.5)
	else:
		_red_k = maxf(0.0, _red_k - dt * 0.3)
	if scenery.moon != null:
		var base: Color = data["theme"]["moon_light"]
		scenery.moon.light_color = base.lerp(Color(1.0, 0.45, 0.35), _red_k * 0.7)
	if _eclipse_to != _eclipse_k:
		_eclipse_k = move_toward(_eclipse_k, _eclipse_to, dt * 0.6)
		if scenery.sky_mat != null:
			scenery.sky_mat.set_shader_parameter("eclipse", _eclipse_k)
		if scenery.env != null:
			scenery.env.ambient_light_energy = _amb0 * (1.0 - 0.45 * _eclipse_k)
			scenery.env.fog_light_color = _fog0.lerp(Color(0.25, 0.05, 0.3), _eclipse_k * 0.6)


var _eclipse_k := 0.0
var _eclipse_to := 0.0
var _eclipse_init := false
var _amb0 := 1.0
var _fog0 := Color.BLACK


## The final boss swallows the moon: the sky darkens to an eclipse.
func set_eclipse(v: float) -> void:
	if not _eclipse_init and scenery.env != null:
		_eclipse_init = true
		_amb0 = scenery.env.ambient_light_energy
		_fog0 = scenery.env.fog_light_color
		_eclipse_k = float(data["theme"].get("eclipse", 0.0))
	_eclipse_to = v


# ---------------------------------------------------------------- camera

func _cam_height() -> float:
	return 2.1 if Game.touch_enabled else 1.7


func _half_extents() -> Vector2:
	var vs := get_viewport().get_visible_rect().size
	var hh := CAM_DIST * tan(deg_to_rad(CAM_FOV * 0.5))
	return Vector2(hh * vs.x / maxf(vs.y, 1.0), hh)


func _place_camera(dt: float) -> void:
	var half := _half_extents()
	if dt > 0.0:
		var want_look: float = player.facing * 1.6 + clampf(player.vel.x * 0.12, -1.0, 1.0)
		_look = lerpf(_look, want_look, 1.0 - exp(-dt * 1.8))
		if player.on_floor or player.state == "dead" or absf(player.pos.y - _cam_y_anchor) > 2.4 or player.vel.y < -12.0:
			_cam_y_anchor = lerpf(_cam_y_anchor, player.pos.y, 1.0 - exp(-dt * (3.0 if player.on_floor else 2.0)))
			if player.vel.y < -12.0:
				_cam_y_anchor = minf(_cam_y_anchor, player.pos.y + 1.6)
		var target := Vector2(player.pos.x + _look, _cam_y_anchor + _cam_height())
		target = _clamp_cam(target, half)
		_cam_pos.x = lerpf(_cam_pos.x, target.x, 1.0 - exp(-dt * 7.0))
		_cam_pos.y = lerpf(_cam_pos.y, target.y, 1.0 - exp(-dt * 5.0))
		_cam_pos = _clamp_cam(_cam_pos, half, 0.6)
		_shake = maxf(0.0, _shake - dt * 1.6)
		_nt += dt
	var sk := _shake * _shake * 0.55
	var off := Vector2(_noise.get_noise_2d(_nt * 40.0, 0.0), _noise.get_noise_2d(0.0, _nt * 40.0)) * sk
	var lift := CAM_DIST * tan(deg_to_rad(CAM_PITCH))
	cam.position = Vector3(_cam_pos.x + off.x, _cam_pos.y + lift + off.y, CAM_DIST)
	cam.rotation_degrees = Vector3(-CAM_PITCH, 0.0, off.x * 2.0)
	if cinema != null:
		cinema.apply_camera(cam, CAM_FOV * cam_zoom)


func _clamp_cam(p: Vector2, half: Vector2, slack: float = 0.0) -> Vector2:
	var x0: float = float(data["cam_min_x"]) - slack
	var x1: float = float(data["cam_max_x"]) + slack
	if arena_x0 > -INF:
		var ax0 := arena_x0 - 0.8 + half.x
		var ax1 := arena_x1 + 0.8 - half.x
		if ax0 > ax1:
			ax0 = (arena_x0 + arena_x1) * 0.5
			ax1 = ax0
		x0 = maxf(x0, ax0 - slack)
		x1 = minf(x1, ax1 + slack)
	p.x = clampf(p.x, x0, maxf(x0, x1))
	p.y = maxf(p.y, float(data["cam_min_y"]))
	return p


func shake(amount: float) -> void:
	if Game.get_setting("shake", true):
		_shake = maxf(_shake, amount)


func hitstop(t: float) -> void:
	_hitstop = maxf(_hitstop, t)


# ---------------------------------------------------------------- combat

func _resolve_combat() -> void:
	var me = player
	for p in players:
		player = p
		_combat_for()
	player = me


func _combat_for() -> void:
	# the player's strikes
	if player.alive and player.attacking():
		var hb: Rect2 = player.hitbox()
		if hb.size.x > 0.0:
			for e in enemies:
				if not e.alive or e.ai == "spawn" or player.atk_hits.has(e):
					continue
				var hurt: Rect2 = e.hurtbox()
				if not hb.intersects(hurt):
					continue
				player.atk_hits.append(e)
				_player_hits(e, hb.intersection(hurt).get_center())
			# arrows and thrown blades can be struck out of the air
			for pr in projectiles:
				if pr["team"] != 1 or not (pr["kind"] in ["arrow", "blade"]) or pr["t"] <= 0.0:
					continue
				if hb.intersects(_proj_box(pr)):
					pr["cut"] = true
					var cp: Vector2 = pr["p"]
					fx.sparks(Vector3(cp.x, cp.y, 0.3), Color(1.0, 0.85, 0.5), 10, player.facing)
					fx.ring(Vector3(cp.x, cp.y, 0.3), Color(1.0, 0.9, 0.7), 1.2)
					Sfx.play("clash", -4.0, 1.3, 0.1)
					hitstop(0.04)
	# enemy strikes and contact damage
	if player.alive and _hazard_t <= 0.0:
		var pr: Rect2 = player.hurtbox().grow(-0.04)
		for e in enemies:
			if not e.alive:
				continue
			if e.attacking():
				var ehb: Rect2 = e.hitbox()
				if ehb.size.x > 0.0 and not e.atk_hits.has(player) and ehb.intersects(pr):
					e.atk_hits.append(player)
					if player.dodging():
						_perfect_dodge(player)
						continue
					var kb: Vector2 = e.atk.get("kb", Vector2(6, 5))
					var dir := signf(player.pos.x - e.pos.x)
					if dir == 0.0:
						dir = e.facing
					player.take_hit(int(e.atk.get("dmg", 1)), Vector2(kb.x * dir, kb.y), {"dir": dir, "from": e})
			var cb: Rect2 = e.contact_box()
			if cb.size.x > 0.0 and cb.intersects(pr):
				var d2 := signf(player.pos.x - e.pos.x)
				if d2 == 0.0:
					d2 = -player.facing
				player.take_hit(1, Vector2(d2 * 7.0, 6.0), {"dir": d2, "from": e})


func _player_hits(e, at: Vector2) -> void:
	var a: Dictionary = player.atk
	var nm: String = player.atk_name
	var info := {"atk": nm, "dir": player.facing, "heavy": bool(a.get("heavy", false))}
	var p3 := Vector3(at.x, at.y, 0.3)
	if e.blocks(player, info):
		info["blocked"] = true
		fx.blocked(p3, -player.facing)
		Sfx.play("clash", -3.0, 1.0, 0.1)
		player.vel.x = -player.facing * 5.0
		player.on_hit_landed(e, info)
		hitstop(0.06)
		shake(0.15)
		return
	var kbv: Vector2 = a.get("kb", Vector2(4, 2))
	var kb := Vector2(kbv.x * player.facing, kbv.y)
	if nm == "pogo":
		kb = Vector2(signf(e.pos.x - player.pos.x) * 2.0, -4.0)
	var dmg := scaled_dmg(int(a.get("dmg", 1)))
	if e.take_hit(dmg, kb, info):
		var heavy := bool(a.get("heavy", false)) or dmg >= 2
		fx.hit(p3, player.facing, heavy)
		Sfx.play("hit_heavy" if heavy else "hit", -2.0 if heavy else -4.0, 1.0, 0.12)
		# layers: a body thud under every blow, a low boom under the heavy ones
		Sfx.play("land", -9.0, 0.75, 0.15)
		if heavy:
			Sfx.play("boom", -13.0, 1.3, 0.1)
		hitstop(float(a.get("stop", 0.05)) * (1.4 if e.is_boss() and heavy else 1.0))
		shake(0.32 if heavy else 0.18)
		player.on_hit_landed(e, info)
		if not e.alive and not e.is_boss():
			cinema.kill_cam(player, e, _last_of_fight(e), heavy or nm in ["air", "airup", "up", "pogo"])
		elif heavy:
			cinema.punch(0.3)


## Orange swipes for enemy strikes, so their attacks read as clearly as the hero's.
func _enemy_attack_fx() -> void:
	for e in enemies:
		if not e.alive or not e.attacking():
			continue
		var key: int = e.get_instance_id()
		if _atk_seen.has(key) and is_same(_atk_seen[key], e.atk):
			continue
		_atk_seen[key] = e.atk
		if e.kind == "tao" and e.atk_name == "punch":
			fx.boss_swipe(e)
		elif e.kind == "lotus" and (e.atk_name == "slash" or e.atk_name == "fan"):
			fx.boss_swipe(e)
		elif e.kind == "bandit" or e.kind == "guard" or e.kind == "spear" or e.kind == "shade":
			fx.boss_swipe_small(e)
		elif e.kind in ["frost", "storm", "emperor"] and e.atk_name in ["slash", "thrust", "palm"]:
			fx.boss_swipe(e)


# ---------------------------------------------------------------- projectiles

func _new_proj(kind: String, p: Vector2, v: Vector2, life: float, w: float, hgt: float, dmg: int, team: int, node: Node3D, delay: float = 0.0) -> Dictionary:
	var pr := {"kind": kind, "p": p, "v": v, "t": 0.0, "life": life, "w": w, "h": hgt, "dmg": dmg, "team": team,
		"node": node, "hit": [], "delay": delay, "warn": 0.0}
	projectiles.append(pr)
	if node != null:
		node.position = Vector3(p.x, p.y, 0)
		node.visible = delay <= 0.0
	return pr


func _glow_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = c
	m.disable_fog = true
	return m


func spawn_palm_wave(f) -> void:
	var node := Node3D.new()
	add_child(node)
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	var core := MeshInstance3D.new()
	core.mesh = s
	core.material_override = _glow_mat(Color(0.55, 0.8, 1.0, 0.55))
	core.scale = Vector3(0.7, 1.5, 0.5)
	node.add_child(core)
	var inner := MeshInstance3D.new()
	inner.mesh = s
	inner.material_override = _glow_mat(Color(1.0, 1.0, 1.0, 0.8))
	inner.scale = Vector3(0.35, 0.9, 0.3)
	node.add_child(inner)
	var dir: float = f.facing
	var pp := _new_proj("palm", Vector2(f.pos.x + dir * 0.7, f.pos.y + 0.95), Vector2(dir * 16.0, 0.0), 0.6, 1.1, 1.5, 2, 0, node, 0.17)
	pp["owner"] = f
	Sfx.play("palm", -2.0)


func spawn_shockwave(e, dir: float, col: Color = Color(1.0, 0.5, 0.15, 0.7)) -> void:
	var node := Node3D.new()
	add_child(node)
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	var mi := MeshInstance3D.new()
	mi.mesh = s
	mi.material_override = _glow_mat(col)
	mi.scale = Vector3(0.5, 1.3, 0.9)
	mi.position = Vector3(0, 0.3, 0)
	node.add_child(mi)
	var gy: float = e.pos.y
	var pw := _new_proj("wave", Vector2(e.pos.x + dir * 1.2, gy), Vector2(dir * 9.5, 0.0), 2.0, 0.7, 0.85, 1, 1, node)
	pw["col"] = Color(col.r, col.g, col.b, 0.9)


func drop_debris(e, look: String = "rock", n: int = 3) -> void:
	for i in n:
		var x: float = _rng.randf_range(arena_x0 + 1.5, arena_x1 - 1.5) if arena_x0 > -INF else e.pos.x + _rng.randf_range(-8, 8)
		if i == 0:
			x = clampf(target_for(e).pos.x + _rng.randf_range(-1.0, 1.0), arena_x0 + 1.0, arena_x1 - 1.0)
		var node := Node3D.new()
		add_child(node)
		var rock := MeshInstance3D.new()
		var rm := StandardMaterial3D.new()
		if look == "ice":
			# a long icicle, point down
			var cn := CylinderMesh.new()
			cn.top_radius = 0.28
			cn.bottom_radius = 0.0
			cn.height = 1.3
			cn.radial_segments = 6
			rock.mesh = cn
			rm.albedo_color = Color(0.75, 0.9, 1.0, 0.85)
			rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rm.roughness = 0.1
			rm.metallic = 0.3
			rm.emission_enabled = true
			rm.emission = Color(0.3, 0.55, 0.8)
			rock.position = Vector3(0, 0.65, 0)
		else:
			var b := BoxMesh.new()
			b.size = Vector3(0.8, 0.7, 0.8)
			rock.mesh = b
			rm.albedo_color = Color(0.3, 0.28, 0.27)
			rm.roughness = 0.9
			rock.rotation = Vector3(_rng.randf(), _rng.randf(), _rng.randf())
			rock.position = Vector3(0, 0.35, 0)
		rock.material_override = rm
		node.add_child(rock)
		var gy: float = world.ground_below(x, 12.0)
		var pr := _new_proj("rock", Vector2(x, gy + 11.0), Vector2.ZERO, 4.0, 0.7, 0.7, 1, 1, node, 0.0)
		pr["warn"] = 0.75 + float(i) * 0.25
		pr["ground"] = gy
		pr["look"] = look
		# warning glow on the floor
		var disc := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.6
		cyl.bottom_radius = 0.6
		cyl.height = 0.02
		disc.mesh = cyl
		disc.material_override = _glow_mat(Color(1.0, 0.35, 0.1, 0.5) if look != "ice" else Color(0.5, 0.8, 1.0, 0.55))
		add_child(disc)
		disc.position = Vector3(x, gy + 0.03, 0)
		pr["disc"] = disc


func boss_slam_fx(e, delay: float) -> void:
	var t := get_tree().create_timer(delay, false, true)
	t.timeout.connect(func() -> void:
		if is_instance_valid(e) and e.alive and e.ai == "slam":
			e.slam_impact())


func _tick_projectiles(dt: float) -> void:
	var keep: Array = []
	for pr in projectiles:
		var node: Node3D = pr["node"]
		if pr["delay"] > 0.0:
			pr["delay"] -= dt
			var po = pr.get("owner", player)
			if pr["delay"] <= 0.0 and pr["kind"] == "palm" and po.alive:
				# launch from where the palm actually is now
				var dir: float = po.facing
				pr["p"] = Vector2(po.pos.x + dir * 0.7, po.pos.y + 0.95)
				pr["v"] = Vector2(dir * 16.0, 0.0)
				fx.ring(Vector3(pr["p"].x, pr["p"].y, 0.3), Color(0.6, 0.85, 1.0), 2.0)
				cinema.punch(0.55)
			node.visible = pr["delay"] <= 0.0
			keep.append(pr)
			continue
		if (pr["kind"] == "rock" or pr["kind"] == "petal" or pr["kind"] == "zone") and pr["warn"] > 0.0:
			pr["warn"] -= dt
			var disc: MeshInstance3D = pr["disc"]
			disc.scale = Vector3.ONE * (0.6 + 0.4 * sin(time * 20.0) * 0.5 + 0.4)
			keep.append(pr)
			node.position = Vector3(pr["p"].x, pr["p"].y, 0)
			if pr["kind"] == "zone" and pr["warn"] <= 0.0:
				_zone_strike(pr)
			continue
		pr["t"] += dt
		if pr["kind"] == "petal" and not pr.has("snd"):
			pr["snd"] = true
			Sfx.play("dash", -14.0, 1.8, 0.2)
		if pr["kind"] == "rock":
			var rv: Vector2 = pr["v"]
			rv.y -= 30.0 * dt
			pr["v"] = rv
		var p: Vector2 = pr["p"] + pr["v"] * dt
		pr["p"] = p
		node.position = Vector3(p.x, p.y, 0)
		var done: bool = pr["t"] >= pr["life"]
		var box := _proj_box(pr)
		if pr.get("cut", false):
			done = true
		match pr["kind"]:
			"arrow", "blade":
				if pr["kind"] == "arrow":
					fx.trail(Vector3(p.x - signf(pr["v"].x) * 0.4, p.y, 0.1), Color(1.0, 0.85, 0.55, 0.6), 0.26)
				else:
					node.rotation.z += dt * 22.0 * signf(pr["v"].x)
					fx.trail(Vector3(p.x, p.y, 0.1), pr.get("trail", Color(1.0, 0.3, 0.25, 0.5)) if not pr.has("star") else Color(0.8, 0.8, 0.95, 0.35), 0.4 if not pr.has("star") else 0.2)
				if world.point_solid(p):
					done = true
					fx.sparks(Vector3(p.x, p.y, 0.2), Color(0.9, 0.8, 0.6), 6)
					Sfx.play("wood", -12.0, 1.6, 0.2)
				if not done and pr["team"] == 0:
					# the hero's own shuriken
					for e in enemies:
						if e.alive and e.ai != "spawn" and not pr["hit"].has(e) and box.intersects(e.hurtbox()):
							pr["hit"].append(e)
							var sd := signf(pr["v"].x)
							if e.take_hit(scaled_dmg(1), Vector2(sd * 3.0, 2.0), {"atk": "star", "dir": sd}):
								fx.hit(Vector3(e.center().x, e.center().y, 0.3), sd, false, Color(1.0, 0.9, 0.7))
								Sfx.play("hit", -4.0, 1.4, 0.1)
								hitstop(0.02)
								if not e.alive and not e.is_boss():
									cinema.kill_cam(player, e, _last_of_fight(e), false)
							done = true
							break
				elif not done and _enemy_proj_hits(pr, box):
					done = true
			"petal":
				var pv: Vector2 = pr["v"]
				pv.x = sin(pr["t"] * 5.0 + float(pr["seed"])) * 2.2
				pr["v"] = pv
				node.rotation.z += dt * 4.0
				node.rotation.y += dt * 3.0
				var pgy: float = pr["ground"]
				if p.y <= pgy + 0.2:
					done = true
					fx.burst(Vector3(p.x, pgy + 0.2, 0.1), Color(1.0, 0.35, 0.4), 8, 2.0)
				elif _enemy_proj_hits(pr, box):
					done = true
			"palm":
				fx.trail(Vector3(p.x - signf(pr["v"].x) * 0.3, p.y, 0.2), Color(0.55, 0.8, 1.0, 0.6), 0.35)
				if world.point_solid(p):
					done = true
					fx.burst(Vector3(p.x, p.y, 0.2), Color(0.6, 0.85, 1.0), 14, 4.0)
				for e in enemies:
					if e.alive and e.ai != "spawn" and not pr["hit"].has(e) and box.intersects(e.hurtbox()):
						pr["hit"].append(e)
						var info := {"atk": "palm", "dir": signf(pr["v"].x), "heavy": true}
						if e.take_hit(scaled_dmg(int(pr["dmg"])), Vector2(signf(pr["v"].x) * 9.0, 4.0), info):
							fx.hit(Vector3(e.center().x, e.center().y, 0.3), signf(pr["v"].x), true, Color(0.7, 0.9, 1.0))
							Sfx.play("hit_heavy", -2.0, 1.1, 0.1)
							hitstop(0.06)
							shake(0.25)
							if not e.alive and not e.is_boss():
								cinema.kill_cam(player, e, _last_of_fight(e), true)
			"wave":
				if int(pr["t"] * 30.0) % 2 == 0:
					fx.embers(Vector3(p.x, p.y + 0.1, 0), pr.get("col", Color(1.0, 0.5, 0.15, 0.9)), 1)
				if int(pr["t"] * 20.0) % 3 == 0:
					fx.dust(Vector3(p.x, p.y, 0), 1, 0.8)
				var ahead := Rect2(p.x - 0.2, p.y + 0.1, 0.4, 0.6)
				var gb: float = world.ground_below(p.x, p.y + 0.3)
				if not world.solids_in(ahead).is_empty() or gb < p.y - 0.6:
					done = true
				node.scale = Vector3.ONE * (1.0 - clampf((pr["t"] - pr["life"] + 0.3) / 0.3, 0.0, 1.0))
				for hp_ in _heroes_in(pr, box):
					var d := signf(pr["v"].x)
					hp_.take_hit(1, Vector2(d * 6.0, 7.0), {"dir": d})
			"zone":
				var k: float = clampf(pr["t"] / 0.07, 0.0, 1.0) * (1.0 - clampf((pr["t"] - pr["life"] + 0.15) / 0.15, 0.0, 1.0))
				node.scale = Vector3(1.0, maxf(0.01, k), 1.0)
				for hz_ in _heroes_in(pr, box):
					if not pr["hit"].has(hz_):
						pr["hit"].append(hz_)
						hz_.take_hit(int(pr["dmg"]), Vector2(signf(hz_.pos.x - p.x + 0.01) * 4.0, 9.0), {})
			"rock":
				var gy: float = pr["ground"]
				var ice: bool = pr.get("look", "") == "ice"
				if not ice:
					node.rotation.x += dt * 4.0
				if p.y <= gy + 0.35:
					done = true
					fx.dust(Vector3(p.x, gy, 0), 10, 1.5)
					fx.sparks(Vector3(p.x, gy + 0.3, 0), Color(0.9, 0.8, 0.6) if not ice else Color(0.7, 0.9, 1.0), 6 if not ice else 14)
					Sfx.play("wood", -6.0, 1.3 if not ice else 2.0, 0.15)
					shake(0.15)
				for hr_ in _heroes_in(pr, box):
					hr_.take_hit(1, Vector2(signf(hr_.pos.x - p.x + 0.01) * 5.0, 6.0), {})
					done = true
		if done:
			node.queue_free()
			if pr.has("disc"):
				(pr["disc"] as Node).queue_free()
		else:
			keep.append(pr)
	projectiles = keep


## The hero's damage with the Dojo's Tiger Claw: fractions carry over to the next blow.
func scaled_dmg(base: int) -> int:
	var f := float(base) * Meta.power_mult() + _dmg_carry
	var d := int(floor(f))
	_dmg_carry = f - float(d)
	return maxi(1, d)


func _proj_box(pr: Dictionary) -> Rect2:
	var p: Vector2 = pr["p"]
	var centred: bool = pr["kind"] != "wave" and pr["kind"] != "rock" and pr["kind"] != "zone"
	return Rect2(p.x - pr["w"] * 0.5, p.y - (pr["h"] * 0.5 if centred else 0.0), pr["w"], pr["h"])


## An enemy missile reaching the hero: a hit, or a perfect dodge through it.
func _enemy_proj_hits(pr: Dictionary, box: Rect2) -> bool:
	for h in _heroes_in(pr, box):
		var d := signf(pr["v"].x)
		if d == 0.0:
			d = signf(h.pos.x - pr["p"].x + 0.01)
		h.take_hit(int(pr["dmg"]), Vector2(d * 5.0, 4.5), {"dir": d})
		return true
	return false


## The heroes an enemy missile's box reaches; a hero dodging through it makes a perfect dodge.
func _heroes_in(pr: Dictionary, box: Rect2) -> Array:
	var out: Array = []
	for h in players:
		if not h.alive or (h == player and _hazard_t > 0.0) or not box.intersects(h.hurtbox()):
			continue
		if h.dodging():
			if not pr.has("dodged"):
				pr["dodged"] = true
				_perfect_dodge(h)
			continue
		out.append(h)
	return out


## The hero an enemy goes after: the nearest one still standing (the same on both phones).
func target_for(e):
	if players.size() == 1:
		return players[0]
	var best = players[0]
	var bd := INF
	for h in players:
		var d: float = absf(h.pos.x - e.pos.x) + absf(h.pos.y - e.pos.y) * 0.5 + (0.0 if h.alive else 1000.0)
		if d < bd:
			bd = d
			best = h
	return best


func spawn_arrow(e, aim: float) -> void:
	var node := Node3D.new()
	add_child(node)
	var shaft := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.03
	cy.bottom_radius = 0.03
	cy.height = 0.95
	cy.radial_segments = 5
	shaft.mesh = cy
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.45, 0.32, 0.2)
	shaft.material_override = wm
	shaft.rotation.z = PI * 0.5
	node.add_child(shaft)
	var tip := MeshInstance3D.new()
	var cn := CylinderMesh.new()
	cn.top_radius = 0.0
	cn.bottom_radius = 0.05
	cn.height = 0.16
	cn.radial_segments = 4
	tip.mesh = cn
	tip.material_override = _glow_mat(Color(1.0, 0.75, 0.4, 1.0))
	tip.rotation.z = -PI * 0.5
	tip.position = Vector3(0.5, 0, 0)
	node.add_child(tip)
	var fl := MeshInstance3D.new()
	var fb := BoxMesh.new()
	fb.size = Vector3(0.22, 0.16, 0.01)
	fl.mesh = fb
	fl.material_override = _glow_mat(Color(0.9, 0.2, 0.15, 0.9))
	fl.position = Vector3(-0.42, 0, 0)
	node.add_child(fl)
	var dir: float = e.facing
	var v := Vector2(cos(aim) * dir, sin(aim)) * 16.0
	node.rotation.z = atan2(v.y, v.x)
	var from: Vector2 = e.bow_point()
	_new_proj("arrow", from, v, 1.6, 0.6, 0.2, 1, 1, node)
	fx.sparks(Vector3(from.x, from.y, 0.2), Color(1.0, 0.85, 0.5), 4, dir)
	Sfx.play("twang", -3.0, 1.0, 0.1)


## The Lotus flicks her sword and three crimson crescents fan out at the hero.
func spawn_blades(e, target: Vector2, col: Color = Color(1.0, 0.25, 0.2, 0.9)) -> void:
	var from: Vector2 = e.pos + Vector2(e.facing * 0.8, 1.1)
	var base := (target - from).angle()
	var spread: Array = [-0.22, 0.0, 0.22] if not e.phase2 else [-0.3, -0.1, 0.1, 0.3]
	for a in spread:
		var node := Node3D.new()
		add_child(node)
		var mi := MeshInstance3D.new()
		mi.mesh = fx._arc_mesh(0.42, 70.0, -70.0, 0.12, 14)
		mi.material_override = _glow_mat(col)
		node.add_child(mi)
		var core := MeshInstance3D.new()
		core.mesh = fx._arc_mesh(0.42, 50.0, -50.0, 0.05, 12)
		core.material_override = _glow_mat(Color(1.0, 0.9, 0.8, 1.0))
		node.add_child(core)
		var ang: float = base + float(a)
		var v := Vector2(cos(ang), sin(ang)) * 11.5
		var pb := _new_proj("blade", from, v, 1.6, 0.6, 0.6, 1, 1, node)
		pb["trail"] = Color(col.r, col.g, col.b, 0.5)
	fx.ring(Vector3(from.x, from.y, 0.3), Color(col.r, col.g, col.b), 1.8)
	Sfx.play("palm", -6.0, 1.4, 0.1)


## A spot on the floor glows, then strikes: ice spikes bursting up, a bolt of lightning or a
## pillar of shadow. The damage box stands on the ground, `hgt` tall, for `active` seconds.
func spawn_zone(x: float, gy: float, w: float, hgt: float, warn: float, active: float, look: String, col: Color) -> void:
	var node := Node3D.new()
	add_child(node)
	match look:
		"ice":
			for i in 3:
				var sp := MeshInstance3D.new()
				var cn := CylinderMesh.new()
				cn.top_radius = 0.0
				cn.bottom_radius = w * (0.3 if i == 1 else 0.2)
				cn.height = hgt * (1.0 if i == 1 else 0.65)
				cn.radial_segments = 5
				sp.mesh = cn
				var im := StandardMaterial3D.new()
				im.albedo_color = Color(0.78, 0.92, 1.0, 0.9)
				im.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				im.roughness = 0.08
				im.emission_enabled = true
				im.emission = Color(0.35, 0.6, 0.9)
				sp.material_override = im
				sp.position = Vector3((float(i) - 1.0) * w * 0.3, cn.height * 0.5, (float(i) - 1.0) * 0.15)
				sp.rotation.z = (1.0 - float(i)) * 0.25
				node.add_child(sp)
		_:
			var core := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.top_radius = w * 0.5
			cy.bottom_radius = w * 0.5
			cy.height = hgt
			cy.radial_segments = 10
			core.mesh = cy
			core.material_override = _glow_mat(col)
			core.position = Vector3(0, hgt * 0.5, 0)
			node.add_child(core)
			var inner := MeshInstance3D.new()
			inner.mesh = cy
			inner.material_override = _glow_mat(Color(1, 1, 1, 0.9))
			inner.scale = Vector3(0.35, 1.0, 0.35)
			inner.position = core.position
			node.add_child(inner)
	var pr := _new_proj("zone", Vector2(x, gy), Vector2.ZERO, active, w, hgt, 1, 1, node, 0.0)
	pr["warn"] = warn
	pr["ground"] = gy
	pr["look"] = look
	pr["col"] = col
	node.scale = Vector3(1.0, 0.01, 1.0)
	var disc := MeshInstance3D.new()
	var dc := CylinderMesh.new()
	dc.top_radius = w * 0.6
	dc.bottom_radius = w * 0.6
	dc.height = 0.02
	disc.mesh = dc
	disc.material_override = _glow_mat(Color(col.r, col.g, col.b, 0.55))
	add_child(disc)
	disc.position = Vector3(x, gy + 0.03, 0)
	pr["disc"] = disc


func _zone_strike(pr: Dictionary) -> void:
	var p: Vector2 = pr["p"]
	var col: Color = pr["col"]
	match String(pr["look"]):
		"ice":
			fx.sparks(Vector3(p.x, p.y + 0.4, 0.2), Color(0.8, 0.95, 1.0), 10)
			Sfx.play("wood", -7.0, 2.2, 0.2)
		"bolt":
			fx.ring(Vector3(p.x, p.y + 0.2, 0.0), col, 3.0)
			fx.sparks(Vector3(p.x, p.y + 0.2, 0.2), Color(0.85, 0.95, 1.0), 12)
			Sfx.play("boom", -6.0, 1.6, 0.1)
			shake(0.25)
			cinema.punch(0.25)
		_:
			fx.ring(Vector3(p.x, p.y + 0.2, 0.0), col, 2.2)
			Sfx.play("palm", -8.0, 0.7, 0.1)


## A spinning throwing star, thrown by a shadow ninja (or by the hero).
func spawn_shuriken(from: Vector2, target: Vector2, team: int = 1, col: Color = Color(0.75, 0.4, 1.0, 0.9)) -> Dictionary:
	var node := Node3D.new()
	add_child(node)
	var star := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.16, 0.42, 0.03)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.7, 0.72, 0.78)
	steel.metallic = 0.9
	steel.roughness = 0.25
	steel.emission_enabled = true
	steel.emission = Color(col.r, col.g, col.b) * 0.5
	for i in 4:
		var blade := MeshInstance3D.new()
		blade.mesh = pm
		blade.material_override = steel
		blade.rotation.z = float(i) * PI * 0.5
		blade.position = Vector3(cos(float(i) * PI * 0.5 + PI * 0.5), sin(float(i) * PI * 0.5 + PI * 0.5), 0) * 0.12
		star.add_child(blade)
	node.add_child(star)
	var v := (target - from).normalized() * 14.0
	var pr := _new_proj("blade", from, v, 1.4, 0.4, 0.4, 1, team, node)
	pr["star"] = true
	Sfx.play("swing", -6.0, 1.9, 0.1)
	return pr


## Crimson petals rain from the sky over the arena; each landing spot glows first.
func petal_storm(e) -> void:
	var n := 7
	var x0: float = arena_x0 + 1.2 if arena_x0 > -INF else e.pos.x - 9.0
	var x1: float = arena_x1 - 1.2 if arena_x1 < INF else e.pos.x + 9.0
	var xs: Array = []
	xs.append(clampf(target_for(e).pos.x, x0, x1))
	for i in n - 1:
		xs.append(_rng.randf_range(x0, x1))
	for i in xs.size():
		var x: float = xs[i]
		var node := Node3D.new()
		add_child(node)
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.55, 0.4)
		mi.mesh = q
		var pm := _glow_mat(Color(1.0, 0.3, 0.38, 0.95))
		pm.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = pm
		node.add_child(mi)
		var gy: float = world.ground_below(x, 14.0)
		var pr := _new_proj("petal", Vector2(x, gy + 9.0), Vector2(0.0, -6.5), 4.0, 0.6, 0.5, 1, 1, node, 0.0)
		pr["warn"] = 0.6 + float(i) * 0.16
		pr["ground"] = gy
		pr["seed"] = _rng.randf() * TAU
		var disc := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.5
		cyl.bottom_radius = 0.5
		cyl.height = 0.02
		disc.mesh = cyl
		disc.material_override = _glow_mat(Color(1.0, 0.25, 0.35, 0.5))
		add_child(disc)
		disc.position = Vector3(x, gy + 0.03, 0)
		pr["disc"] = disc
	shake(0.3)


# ---------------------------------------------------------------- gold

func drop_coins(at: Vector2, n: int, value: int) -> void:
	if _coin_mesh == null:
		_coin_mesh = CylinderMesh.new()
		_coin_mesh.top_radius = 0.13
		_coin_mesh.bottom_radius = 0.13
		_coin_mesh.height = 0.035
		_coin_mesh.radial_segments = 14
		_coin_mat = StandardMaterial3D.new()
		_coin_mat.albedo_color = Color(1.0, 0.78, 0.25)
		_coin_mat.metallic = 0.9
		_coin_mat.roughness = 0.25
		_coin_mat.emission_enabled = true
		_coin_mat.emission = Color(1.0, 0.65, 0.15)
		_coin_mat.emission_energy_multiplier = 0.9
		_coin_mat.rim_enabled = true
		_coin_mat.rim = 0.8
	for i in n:
		var mi := MeshInstance3D.new()
		mi.mesh = _coin_mesh
		mi.material_override = _coin_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.rotation.x = PI * 0.5
		add_child(mi)
		var v := Vector2(_rng.randf_range(-3.5, 3.5), _rng.randf_range(6.0, 10.0))
		var c := {"p": at + Vector2(_rng.randf_range(-0.3, 0.3), 0.0), "v": v, "t": 0.0, "node": mi,
			"value": value, "spin": _rng.randf_range(5.0, 9.0), "pull": false}
		mi.position = Vector3(c["p"].x, c["p"].y, 0.15)
		if value > 1:
			mi.scale = Vector3.ONE * 1.35
		coins.append(c)


func _tick_coins(dt: float) -> void:
	if coins.is_empty():
		return
	var keep: Array = []
	var rng_m := Meta.magnet_range() if not coop else 2.2
	for c in coins:
		c["t"] += dt
		var p: Vector2 = c["p"]
		var v: Vector2 = c["v"]
		var mi: MeshInstance3D = c["node"]
		var who = _nearest_hero(p)
		var pc: Vector2 = who.center()
		var d := pc - p
		if who.alive and c["t"] > 0.35 and (c["pull"] or d.length() < rng_m):
			# drawn to the hero, faster and faster
			c["pull"] = true
			v = v.lerp(d.normalized() * (10.0 + c["t"] * 8.0), 1.0 - exp(-dt * 9.0))
		else:
			v.y -= 26.0 * dt
			v.x = move_toward(v.x, 0.0, 2.0 * dt)
			var gy: float = world.ground_below(p.x, p.y + 0.3)
			if p.y + v.y * dt < gy + 0.14 and v.y < 0.0:
				p.y = gy + 0.14
				v.y = -v.y * 0.45 if v.y < -2.0 else 0.0
				v.x *= 0.6
		p += v * dt
		c["p"] = p
		c["v"] = v
		mi.position = Vector3(p.x, p.y + (0.06 * sin(c["t"] * 4.0) if not c["pull"] else 0.0), 0.15)
		mi.rotation.y += dt * float(c["spin"])
		if who.alive and p.distance_to(pc) < 0.55:
			gold_run += int(c["value"])
			Meta.add_gold(int(c["value"]))
			hud.gold_ping(gold_run)
			fx.sparks(Vector3(p.x, p.y, 0.3), Color(1.0, 0.85, 0.35), 4)
			Sfx.play("coin", -9.0, 1.0 + minf(0.4, float(gold_run % 10) * 0.04), 0.05)
			mi.queue_free()
			continue
		if c["t"] > 14.0:
			mi.queue_free()
			continue
		mi.visible = c["t"] < 11.0 or int(c["t"] * 10.0) % 2 == 0
		keep.append(c)
	coins = keep


func _nearest_hero(p: Vector2):
	var best = players[0]
	var bd := INF
	for h in players:
		var d: float = h.center().distance_to(p) + (0.0 if h.alive else 1000.0)
		if d < bd:
			bd = d
			best = h
	return best


func _clear_projectiles(team: int = -1) -> void:
	var keep: Array = []
	for pr in projectiles:
		if team == -1 or pr["team"] == team:
			(pr["node"] as Node).queue_free()
			if pr.has("disc"):
				(pr["disc"] as Node).queue_free()
		else:
			keep.append(pr)
	projectiles = keep


# ---------------------------------------------------------------- arenas

func _close_gates(ids: Array, closed: bool) -> void:
	for gi in ids:
		world.set_gate(gi, closed)
		scenery.set_gate_visual(gi, closed)


func _tick_arenas(dt: float) -> void:
	for ar in arenas:
		var d: Dictionary = ar["def"]
		match ar["state"]:
			"wait":
				var who = null
				for h in players:
					if h.alive and h.pos.x > float(d["at"]) and h.pos.x < float(d["x1"]) - 0.5 and h.pos.y < float(d["y"]) + 5.0:
						who = h
						break
				if who != null:
					ar["who"] = who
					_gather(float(d["x0"]) + 1.0, float(d["x1"]) - 1.0, who)
					ar["state"] = "active"
					ar["wave"] = 0
					ar["t"] = 0.6
					arena_x0 = d["x0"]
					arena_x1 = d["x1"]
					_close_gates(ar["gates"], true)
					Sfx.play("gong", -2.0)
					Sfx.play("wood", -4.0, 0.8)
					shake(0.3)
					cinema.punch(0.25)
					hud.message("Kapılar kapandı!", 1.6)
			"active":
				var alive := 0
				for e in ar["alive"]:
					if is_instance_valid(e) and e.alive:
						alive += 1
				if alive == 0:
					ar["t"] -= dt
					if ar["t"] <= 0.0:
						var waves: Array = d["waves"]
						if ar["wave"] >= waves.size():
							ar["state"] = "done"
							arena_x0 = -INF
							arena_x1 = INF
							_close_gates(ar["gates"], false)
							Sfx.play("gong", -4.0, 1.2)
							hud.message("Yol açıldı", 1.6)
						else:
							_spawn_wave(ar, waves[ar["wave"]])
							ar["wave"] += 1
							ar["t"] = 1.0


func _spawn_wave(ar: Dictionary, kinds: Array) -> void:
	var d: Dictionary = ar["def"]
	var x0: float = d["x0"] + 2.0
	var x1: float = d["x1"] - 2.0
	var list: Array = []
	for i in kinds.size():
		var side := 1.0 if i % 2 == 0 else -1.0
		var cx: float = ar.get("who", players[0]).pos.x
		var x: float = cx + side * (4.5 + float(i / 2) * 2.0)
		if x > x1 or x < x0:
			x = cx - side * (4.5 + float(i / 2) * 2.0)
		x = clampf(x, x0, x1)
		var y: float = d["y"]
		var k := String(kinds[i])
		if k == "lantern":
			y += 3.6
		var e = spawn_enemy(k, Vector2(x, y), true)
		e.aggro = true
		list.append(e)
	ar["alive"] = list


func _reset_arenas() -> void:
	for ar in arenas:
		if ar["state"] == "active":
			for e in ar["alive"]:
				if is_instance_valid(e):
					enemies.erase(e)
					e.queue_free()
			ar["alive"] = []
			ar["state"] = "wait"
			_close_gates(ar["gates"], false)
	arena_x0 = -INF
	arena_x1 = INF


# ---------------------------------------------------------------- boss

func _tick_boss(dt: float) -> void:
	var bd: Dictionary = data.get("boss", {})
	if bd.is_empty():
		return
	match boss_state:
		"wait":
			var who = null
			for h in players:
				if h.alive and h.pos.x > float(bd["at"]):
					who = h
			if who != null:
				_gather(float(bd["x0"]) + 1.0, float(bd["x1"]) - 1.0, who)
				boss_state = "intro"
				_boss_timer = 0.0
				arena_x0 = bd["x0"]
				arena_x1 = bd["x1"]
				_close_gates(boss_gates, true)
				Sfx.music("")
				Sfx.play("gong", 0.0, 0.8)
				shake(0.3)
				boss = spawn_enemy(String(bd["kind"]), Vector2(float(bd["spawn_x"]), float(bd["y"]) + 9.0), false, {"hp": bd.get("hp", 60)})
				boss.facing = -1.0
				boss.vel = Vector2(0, -4.0)
				hud.boss = boss
		"intro":
			_boss_timer += dt
			if _boss_timer > 0.1 and boss.on_floor and boss.ai == "idle":
				shake(0.8)
				fx.dust(Vector3(boss.pos.x, boss.pos.y, 0), 26, 2.6)
				fx.ring(Vector3(boss.pos.x, boss.pos.y + 0.3, 0), Color(1.0, 0.7, 0.4), 6.0)
				Sfx.play("slam", 0.0, 0.7)
				Sfx.play("roar", -2.0, 1.0)
				Sfx.music("boss", 1.5)
				boss.start_intro()
				cinema.boss_intro(boss)
				hud.banner("", String(bd["title"]), String(bd["subtitle"]))
			if boss.ai == "chase":
				boss_state = "fight"
				cinema.release()
		"fight":
			pass
		"dead":
			_boss_timer += dt
			if _boss_timer > 2.6:
				boss_state = "done"
				arena_x0 = -INF
				arena_x1 = INF
				_close_gates(boss_gates, false)
				scenery.open_exit()
				Sfx.music(String(data.get("music", "forest")), 2.0)
				Sfx.play("gong", -2.0, 1.1)
				hud.message("Tapınağın kapısı açıldı", 2.6)


func boss_phase2(e) -> void:
	shake(0.6)
	fx.ring(Vector3(e.center().x, e.center().y, 0), Color(1.0, 0.25, 0.15), 7.0)
	fx.embers(Vector3(e.pos.x, e.pos.y, 0), Color(1.0, 0.35, 0.1), 20)
	Sfx.play("roar", 0.0, 0.85)
	Sfx.play("gong", -4.0, 0.7)
	hud.message(String(data.get("boss", {}).get("rage", "Usta öfkelendi!")), 1.8)
	_clear_projectiles(1)
	cinema.boss_rage(e)


func _reset_boss() -> void:
	if boss_state == "intro" or boss_state == "fight":
		if is_instance_valid(boss):
			enemies.erase(boss)
			boss.queue_free()
		boss = null
		hud.boss = null
		boss_state = "wait"
		_close_gates(boss_gates, false)
		arena_x0 = -INF
		arena_x1 = INF
		Sfx.music(String(data.get("music", "forest")))


# ---------------------------------------------------------------- events from fighters

func on_enemy_died(e) -> void:
	var c: Vector2 = e.center()
	fx.ink_death(Vector3(c.x, c.y, 0), 1.0 if not e.is_boss() else 2.2, Color(0.9, 0.25, 0.15))
	Sfx.play("enemy_die", -3.0, 1.0, 0.1)
	hitstop(0.09)
	shake(0.35)
	if e.is_boss():
		drop_coins(c, 30, 5)
		Meta.track("bosses")
		Meta.track("boss_" + String(e.kind))
		Meta.save()
	else:
		drop_coins(c, int(COIN_DROP.get(e.kind, 2)), 1)
		Meta.track("kills")
	if e.is_boss():
		boss_state = "dead"
		_boss_timer = 0.0
		_clear_projectiles(1)
		hitstop(0.12)
		shake(1.0)
		Sfx.play("gong", 0.0, 0.6)
		cinema.boss_death(e, player)


## Film grain and a soft vignette over the 3D view, under the HUD.
func _add_film_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/looks.gd").shader(load("res://scripts/looks.gd").FILM)
	r.material = m
	layer.add_child(r)


## Whether this enemy was the last one standing in the final wave of an arena.
func _last_of_fight(e) -> bool:
	for ar in arenas:
		if ar["state"] != "active" or not (ar["alive"] as Array).has(e):
			continue
		if int(ar["wave"]) < (ar["def"]["waves"] as Array).size():
			return false
		for o in ar["alive"]:
			if o != e and is_instance_valid(o) and o.alive:
				return false
		return true
	return false


func enemy_near(p: Vector2, r: float) -> bool:
	for e in enemies:
		if e.alive and e.ai != "spawn" and e.pos.distance_to(p) < r:
			return true
	return false


func _perfect_dodge(who = null) -> void:
	if who == null:
		who = player
	if who == player:
		Meta.track("dodges")
	if coop or cinema.dodge_cam(who):
		who.chi = mini(who.CHI_MAX, who.chi + 2)
		var c: Vector2 = who.center()
		fx.ring(Vector3(c.x, c.y, 0.3), Color(0.55, 0.8, 1.0), 2.6)
		fx.burst(Vector3(c.x, c.y, 0.3), Color(0.6, 0.85, 1.0), 14, 3.0)


func on_player_hurt(info: Dictionary, who = null) -> void:
	if who == null:
		who = player
	if who == player:
		hud.hurt()
		shake(0.5)
	hitstop(0.12)
	Sfx.play("hurt", -2.0, 1.0, 0.08)
	Sfx.play("hit_heavy", -4.0, 0.9)
	var c: Vector2 = who.center()
	fx.hit(Vector3(c.x, c.y, 0.3), float(info.get("dir", -who.facing)), true, Color(1.0, 0.4, 0.35))


func on_player_died(who = null) -> void:
	if who == null:
		who = player
	var c: Vector2 = who.center()
	fx.ink_death(Vector3(c.x, c.y, 0), 1.2, Color(0.85, 0.08, 0.08))
	if coop:
		_revive_t[players.find(who)] = 0.0
		var any := false
		for h in players:
			any = any or h.alive
		if any:
			hud.message("Yoldaşın düştü! Dayan, birazdan geri gelecek" if who != player else "Düştün! Yoldaşın dayanırsa geri döneceksin", 2.4)
			return
	deaths += 1
	_dead_t = 0.0
	Sfx.music("", 1.0)
	cinema.death_cam(player)


func player_hazard(who = null) -> void:
	if who == null:
		who = player
	if coop or who != player:
		# no fade with two heroes: straight back to the last safe ground
		if not who.alive:
			return
		who.hp -= 1
		var c2: Vector2 = who.center()
		fx.ink_death(Vector3(c2.x, c2.y, 0), 0.8, Color(0.85, 0.08, 0.08))
		Sfx.play("hurt", -2.0)
		if who.hp <= 0:
			who.hp = 0
			who.die({})
			return
		who.end_attack()
		who.pos = who.last_safe
		who.vel = Vector2.ZERO
		who.invuln = 1.0
		who.set_state("move")
		return
	if _hazard_t > 0.0 or not player.alive:
		return
	if auto_play:
		player.hp = player.max_hp
	player.hp -= 1
	hud.hurt()
	shake(0.45)
	Sfx.play("hurt", -2.0)
	Sfx.play("hit", -2.0, 0.8)
	var c: Vector2 = player.center()
	fx.ink_death(Vector3(c.x, c.y, 0), 0.8, Color(0.85, 0.08, 0.08))
	if player.hp <= 0:
		player.hp = 0
		player.die({})
		return
	player.end_attack()
	player.vel = Vector2.ZERO
	player.rig.set_visible_body(false)
	_hazard_t = 0.55


# ---------------------------------------------------------------- spinning blade traps

## A red spiked wheel on a track: "saws": [x, y, radius, dx, dy, period, phase] moves between
## (x, y) and (x + dx, y + dy) and back once per period.
var _saws: Array = []


func _build_saws() -> void:
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.62, 0.03, 0.04)
	red.roughness = 0.35
	red.metallic = 0.4
	red.emission_enabled = true
	red.emission = Color(0.55, 0.02, 0.02)
	red.emission_energy_multiplier = 0.6
	red.rim_enabled = true
	red.rim = 0.6
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.03, 0.03, 0.035)
	dark.roughness = 0.6
	for sd in data.get("saws", []):
		var r: float = sd[2]
		var root := Node3D.new()
		add_child(root)
		var wheel := Node3D.new()
		root.add_child(wheel)
		var disc := MeshInstance3D.new()
		var dm := CylinderMesh.new()
		dm.top_radius = r * 0.8
		dm.bottom_radius = r * 0.8
		dm.height = 0.07
		dm.radial_segments = 28
		disc.mesh = dm
		disc.material_override = red
		disc.rotation_degrees = Vector3(90, 0, 0)
		wheel.add_child(disc)
		var tooth := PrismMesh.new()
		tooth.size = Vector3(r * 0.32, r * 0.36, 0.06)
		var n := 12
		for i in n:
			var a := float(i) / float(n) * TAU
			var tm := MeshInstance3D.new()
			tm.mesh = tooth
			tm.material_override = red
			tm.position = Vector3(cos(a), sin(a), 0) * r * 0.86
			tm.rotation.z = a - PI * 0.5 - 0.35
			wheel.add_child(tm)
		var hub := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = r * 0.22
		hm.bottom_radius = r * 0.22
		hm.height = 0.14
		hm.radial_segments = 12
		hub.mesh = hm
		hub.material_override = dark
		hub.rotation_degrees = Vector3(90, 0, 0)
		wheel.add_child(hub)
		var a0 := Vector2(sd[0], sd[1])
		var d := Vector2(sd[3], sd[4])
		if d.length() > 0.01:
			# the slot it runs in
			var rail := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(d.length() + 0.2, 0.09, 0.05)
			rail.mesh = bm
			rail.material_override = dark
			rail.position = Vector3(a0.x + d.x * 0.5, a0.y + d.y * 0.5, -0.12)
			rail.rotation.z = d.angle()
			add_child(rail)
		_saws.append({"root": root, "wheel": wheel, "a": a0, "d": d, "r": r,
			"period": float(sd[5]), "phase": float(sd[6]) if sd.size() > 6 else 0.0, "p": a0})
	_tick_saws(0.0)


func _tick_saws(dt: float) -> void:
	for sw in _saws:
		var k := 0.0
		if float(sw["period"]) > 0.0:
			k = 0.5 - 0.5 * cos((time / float(sw["period"]) + float(sw["phase"])) * TAU)
		var p: Vector2 = sw["a"] + sw["d"] * k
		var v: Vector2 = p - sw["p"]
		sw["p"] = p
		(sw["root"] as Node3D).position = Vector3(p.x, p.y, 0.05)
		(sw["wheel"] as Node3D).rotation.z -= dt * (9.0 + v.length() * 20.0)
		if dt <= 0.0:
			continue
		for h in players:
			if not h.alive or (h == player and _hazard_t > 0.0):
				continue
			var hb: Rect2 = h.hurtbox()
			var q := Vector2(clampf(p.x, hb.position.x, hb.end.x), clampf(p.y, hb.position.y, hb.end.y))
			if q.distance_to(p) < float(sw["r"]) * 0.85:
				if h.take_hit(1, Vector2(signf(h.pos.x - p.x + 0.01) * 7.0, 8.0), {}):
					fx.sparks(Vector3(q.x, q.y, 0), Color(1.0, 0.5, 0.3), 14)
					Sfx.play("clash", -3.0, 0.8, 0.1)
					shake(0.35)


func _hazard_respawn() -> void:
	player.pos = player.last_safe
	player.vel = Vector2.ZERO
	player.invuln = 1.0
	player.set_state("move")
	player.rig.set_visible_body(true)
	player.rig.reset_scarf()
	fx.ring(Vector3(player.pos.x, player.pos.y + 0.8, 0), Color(1, 1, 1), 2.0)
	_cam_y_anchor = player.pos.y


func _respawn_after_death() -> void:
	_revive_t.clear()
	hud.ally_revive = -1.0
	cinema.stop()
	_reset_arenas()
	_reset_boss()
	_clear_projectiles()
	fx.clear_all()
	for i in players.size():
		players[i].spawn_at(respawn + Vector2(-1.2 * float(i), 0.0))
	_cam_pos = Vector2(player.pos.x + 2.0, player.pos.y + _cam_height())
	_cam_y_anchor = player.pos.y
	_hitstop = 0.0
	Sfx.music(String(data.get("music", "forest")))


# ---------------------------------------------------------------- shrines & exit

func _tick_shrines() -> void:
	var me = player
	for h in players:
		player = h
		_shrine_for()
	player = me


func _shrine_for() -> void:
	if not player.alive or not player.on_floor or _shrine_cd > 0.0:
		return
	for i in scenery.shrine_nodes.size():
		var s: Dictionary = scenery.shrine_nodes[i]
		if absf(player.pos.x - float(s["x"])) < 1.3 and absf(player.pos.y - float(s["y"])) < 0.5:
			var first := not bool(s["lit"])
			if first or player.hp < player.max_hp:
				_shrine_cd = 1.5
				if first:
					scenery.light_shrine(i)
					hud.message("Fener yandı: burada yeniden doğacaksın")
					Sfx.play("gong", -6.0, 1.3)
				for h in players:
					h.hp = h.max_hp
				respawn = Vector2(float(s["x"]), float(s["y"]))
				hud.flash_hp()
				Sfx.play("heal", -4.0, 1.2)
				fx.burst(Vector3(player.pos.x, player.pos.y + 1.0, 0), Color(1.0, 0.75, 0.4), 18, 3.0)


func _tick_exit() -> void:
	if boss_state != "done" or finished:
		return
	var ex: Array = data.get("exit", [])
	if ex.is_empty():
		return
	var out := false
	for h in players:
		out = out or (h.alive and h.pos.x > float(ex[0]) - 0.6)
	if out:
		finished = true
		for h in players:
			h.controls = false
		Game.stage_cleared(idx, time, deaths)
		Sfx.play("gong", 0.0, 1.0)
		_show_clear()


func _show_clear() -> void:
	var par := float(data.get("par", 9999.0))
	var got := 1 | (2 if deaths == 0 else 0) | (4 if time <= par else 0)
	var fresh: int = Meta.record_clear(idx, deaths, time, par)
	Meta.track("clears")
	if coop:
		Meta.track("coop_clears")
	if deaths == 0:
		Meta.track("flawless")
	var cleared := 0
	for i in StageData.STAGES.size():
		cleared += Meta.stars_mask(i) & 1
	Meta.set_stat_max("chapters", cleared)
	Meta.save()
	var n_new := (fresh & 1) + ((fresh >> 1) & 1) + ((fresh >> 2) & 1)
	_clear_layer = CanvasLayer.new()
	_clear_layer.layer = 20
	add_child(_clear_layer)
	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.01, 0.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_clear_layer.add_child(bg)
	var tw := create_tween()
	tw.tween_property(bg, "color:a", 0.74, 1.0)
	var res = ResultsScript.new()
	res.title_text = "BÖLÜM TAMAMLANDI" if idx + 1 < StageData.STAGES.size() else "DESTAN TAMAMLANDI"
	res.stage_name = String(data["num"]) + "  ·  " + String(data["name"])
	res.time = time
	res.deaths = deaths
	res.par = par
	res.got = got
	res.fresh = fresh
	res.gold_run = gold_run
	res.bonus = n_new * Meta.STAR_BONUS
	_clear_layer.add_child(res)
	var has_next := idx + 1 < StageData.STAGES.size()
	var m = MenuScript.new()
	m.set_anchors_preset(Control.PRESET_CENTER)
	m.anchor_top = 0.8
	m.anchor_bottom = 0.8
	m.font_size = 30
	m.line_h = 50.0
	if coop:
		m.set_items(["SONRAKİ BÖLÜM" if has_next else "TEKRAR OYNA", "LOBİYE DÖN"] if is_host else ["LOBİYE DÖN"])
		if not is_host:
			hud.message("Ev sahibi seçiyor...", 6.0)
	else:
		m.set_items(["SONRAKİ BÖLÜM" if has_next else "DESTAN HARİTASI", "TEKRAR OYNA", "DOJO"])
	m.visible = false
	_clear_layer.add_child(m)
	get_tree().create_timer(2.2, true, false, true).timeout.connect(func() -> void: m.visible = true)
	m.chosen.connect(_on_clear_choice.bind(has_next))


func _on_clear_choice(i: int, has_next: bool) -> void:
	if coop:
		if is_host and i == 0:
			_coop_next(idx + 1 if has_next else idx)
		else:
			_leave_room()
		return
	match i:
		0:
			if has_next:
				Game.main.start_stage(idx + 1)
			else:
				Game.main.show_map()
		1:
			Game.main.start_stage(idx)
		2:
			Game.main.show_dojo()


# ---------------------------------------------------------------- pause

func _build_pause() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 30
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_layer.visible = false
	add_child(_pause_layer)
	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.02, 0.7)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(bg)
	var t := Label.new()
	t.text = "DURAKLATILDI"
	t.add_theme_font_override("font", Game.font_title)
	t.add_theme_font_size_override("font_size", 50)
	t.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.set_anchors_preset(Control.PRESET_TOP_WIDE)
	t.anchor_top = 0.2
	t.anchor_bottom = 0.2
	_pause_layer.add_child(t)
	var help := Label.new()
	help.text = "Klavye: ok tuşları / WASD hareket · Z zıpla · X vur · C atıl · V chi (basılı tut: iyileş)\nYukarı+vur: yükselen avuç · havada aşağı+vur: dalış tekmesi (dikenlerden seker)"
	help.add_theme_font_override("font", Game.font_ui)
	help.add_theme_font_size_override("font_size", 17)
	help.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	help.anchor_top = 0.86
	help.anchor_bottom = 0.86
	_pause_layer.add_child(help)
	_pause_menu = MenuScript.new()
	_pause_menu.set_anchors_preset(Control.PRESET_CENTER)
	_pause_menu.anchor_top = 0.45
	_pause_menu.anchor_bottom = 0.45
	if coop:
		_pause_menu.set_items(["DEVAM", "ODADAN ÇIK"])
	elif survival:
		_pause_menu.set_items(["DEVAM", "BAŞTAN BAŞLA", "DESTAN HARİTASI", "ANA MENÜ"])
	else:
		_pause_menu.set_items(["DEVAM", "FENERDEN BAŞLA", "DESTAN HARİTASI", "ANA MENÜ"])
	_pause_layer.add_child(_pause_menu)
	_pause_menu.chosen.connect(_on_pause_choice)
	_pause_menu.back.connect(func() -> void:
		if get_tree().paused:
			toggle_pause())


func toggle_pause() -> void:
	if finished and not coop:
		return
	if coop:
		# the other phone keeps playing: the menu opens over the running game
		var shown := not _pause_layer.visible
		_pause_layer.visible = shown
		_pause_menu.sel = 0
		Sfx.play("ui_select", -8.0, 0.8 if shown else 1.0)
		return
	var p := not get_tree().paused
	get_tree().paused = p
	if p:
		AudioServer.playback_speed_scale = 1.0
	_pause_cd = 0.25
	_pause_layer.visible = p
	hud.visible = not p
	touch.visible = Game.touch_enabled and not p
	_pause_menu.sel = 0
	Sfx.duck(p)
	Sfx.play("ui_select", -8.0, 0.8 if p else 1.0)


func _on_pause_choice(i: int) -> void:
	if coop:
		if i == 0:
			toggle_pause()
		else:
			_leave_room()
		return
	if survival and i == 1:
		Game.main.start_survival(idx)
		return
	match i:
		0:
			toggle_pause()
		1:
			toggle_pause()
			if player.alive:
				Game.change(_respawn_after_death, 0.35, 0.5)
		2:
			Game.main.show_map()
		3:
			Game.main.show_title()




# ---------------------------------------------------------------- two heroes

const COOP_HP := 6
const REVIVE_T := 8.0
const SEND_WINDOW := 16
const CHECK_EVERY := 30

var _revive_t := {}
var _gone_t := -1.0
var _tick := 0
var _sent_upto := -1
var _local := {}
var _remote := {}
var _checks := {}
var _waiting := 0.0
var _desyncs := 0
var _next_sent := false


func _coop_look(i: int) -> Dictionary:
	if i == local_index:
		var mk: Dictionary = Meta.mask()
		return {"head": mk["col"], "eye": mk["eye"], "scarf": Meta.scarf_color()}
	if i == 0:
		return {"head": Color(0.03, 0.03, 0.038), "eye": Color(0.95, 0.97, 1.0), "scarf": Color(0.8, 0.06, 0.09)}
	return {"head": Color(0.03, 0.03, 0.038), "eye": Color(1.0, 0.85, 0.3), "scarf": Color(0.15, 0.45, 0.9)}


## The gates of an arena are about to close: the partner left behind is pulled in beside `who`,
## so nobody gets locked out of the fight.
func _gather(x0: float, x1: float, who) -> void:
	for h in players:
		if h == who or not h.alive:
			continue
		if h.pos.x >= x0 and h.pos.x <= x1:
			continue
		var c: Vector2 = h.center()
		fx.ink_death(Vector3(c.x, c.y, 0), 0.5, Color(0.5, 0.6, 0.9))
		h.end_attack()
		h.pos = Vector2(clampf(who.pos.x - who.facing * 1.0, x0, x1), who.pos.y + 0.4)
		h.vel = Vector2.ZERO
		h.last_safe = h.pos
		h.invuln = maxf(h.invuln, 0.8)
		h.set_state("move")
		fx.ring(Vector3(h.pos.x, h.pos.y + 0.8, 0.2), Color(0.55, 0.7, 1.0), 2.0)
		if h == player:
			hud.message("Yoldaşının yanına çekildin", 1.4)


func _tick_coop_revive(dt: float) -> void:
	for i in players.size():
		var h = players[i]
		if h.alive or not _revive_t.has(i):
			continue
		var other = players[1 - i]
		if not other.alive:
			continue  # both down: the stage starts over from the lantern
		_revive_t[i] = float(_revive_t[i]) + dt
		if not survival and float(_revive_t[i]) >= REVIVE_T:
			_revive(i)
	var ri := 1 - local_index
	if not survival and _revive_t.has(ri) and not players[ri].alive:
		hud.ally_revive = clampf(float(_revive_t[ri]) / REVIVE_T, 0.0, 1.0)
	else:
		hud.ally_revive = -1.0


## Brings a fallen hero back next to the one still standing.
func _revive(i: int) -> void:
	var h = players[i]
	var other = players[1 - i]
	_revive_t.erase(i)
	var at: Vector2 = other.last_safe if not other.on_floor else other.pos
	h.spawn_at(at + Vector2(0.0, 0.3))
	h.hp = int(ceil(h.max_hp * 0.5))
	h.invuln = 2.0
	fx.ring(Vector3(at.x, at.y + 0.8, 0.2), Color(1.0, 0.85, 0.5), 3.0)
	fx.burst(Vector3(at.x, at.y + 0.8, 0.2), Color(1.0, 0.9, 0.6), 18, 3.0)
	Sfx.play("chi", -2.0, 0.9)
	hud.message("Ayağa kalktın!" if h == player else "Yoldaşın geri döndü!", 1.6)


var coop_bot := false  # capture: the computer plays this phone's hero


func _my_bits() -> int:
	if _pause_layer.visible or finished:
		return 0
	if coop_bot:
		return _bot_bits()
	return PlayerScript.sample_bits()


## A plain sparring partner for tests: walk at the nearest foe (or right), slash, hop now and then.
func _bot_bits() -> int:
	var me = player
	var b := 0
	var foe = null
	var bd := INF
	for e in enemies:
		if e.alive and absf(e.pos.x - me.pos.x) < bd:
			bd = absf(e.pos.x - me.pos.x)
			foe = e
	var dx: float = (foe.pos.x - me.pos.x) if foe != null else 6.0
	if absf(dx) > 1.3:
		b |= 2 if dx > 0.0 else 1
	elif _sent_upto % 10 < 3:
		b |= 32
	if _sent_upto % 97 < 4:
		b |= 16
	return b


## Lockstep like the duel: each phone sends its controls a few steps ahead and the world only
## moves when both sides' controls for a step are in.
func _net_loop(dt: float) -> void:
	Net.poll()
	var steps := 0
	while steps < 4:
		while _sent_upto < _tick + net_delay:
			_sent_upto += 1
			_local[_sent_upto] = _my_bits()
		if not _remote.has(_tick):
			break
		var mine: int = _local[_tick]
		var theirs: int = _remote[_tick]
		players[0].net_in = mine if is_host else theirs
		players[1].net_in = theirs if is_host else mine
		_sim_step(dt)
		if is_host and _tick % CHECK_EVERY == 0:
			Net.send([Net.CHECK, epoch, _tick, _state_sig()], false)
		elif not is_host:
			_check(_tick)
		_local.erase(_tick - SEND_WINDOW - net_delay - 8)
		_remote.erase(_tick - 2)
		_tick += 1
		steps += 1
		if not _remote.has(_tick + net_delay):
			break
	_send_inputs()
	_waiting = _waiting + dt if steps == 0 else 0.0
	if _waiting > 10.0:
		_on_net_left("timeout")


func _send_inputs() -> void:
	var from := maxi(0, _sent_upto - SEND_WINDOW + 1)
	var bits := PackedByteArray()
	while from < _sent_upto and not _local.has(from):
		from += 1
	for t in range(from, _sent_upto + 1):
		bits.append(int(_local[t]))
	Net.send([Net.INPUT, epoch, _sent_upto, bits], false)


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
		Net.COOP:
			# the host picked what we play next
			if not is_host:
				Game.main.start_coop(Net.coop_opts(msg, false))
		Net.BYE:
			_on_net_left("bye")


func _on_net_left(_reason: String) -> void:
	if _gone_t >= 0.0:
		return
	hud.message("BAĞLANTI KOPTU: yoldaşın ayrıldı", 2.4)
	_gone_t = 0.0
	finished = true


func _state_sig() -> Array:
	var out: Array = []
	for p in players:
		out.append_array([p.pos.x, p.pos.y, p.vel.x, p.vel.y, p.hp, p.chi, p.facing, p.alive])
	out.append_array([wave, enemies.size()])
	for e in enemies:
		out.append_array([e.pos.x, e.pos.y, e.hp])
	return out


func _check(t: int) -> void:
	if not _checks.has(t):
		return
	var want: Array = _checks[t]
	_checks.erase(t)
	var have := _state_sig()
	var off := have.size() != want.size()
	if not off:
		for k in have.size():
			if typeof(have[k]) == TYPE_FLOAT:
				if absf(float(have[k]) - float(want[k])) > 0.001:
					off = true
			elif have[k] != want[k]:
				off = true
	if not off:
		return
	_desyncs += 1
	print("coop: snapped to the host's state at step %d (%d)" % [t, _desyncs])
	for i in 2:
		var p = players[i]
		var b := i * 8
		p.pos = Vector2(float(want[b]), float(want[b + 1]))
		p.vel = Vector2(float(want[b + 2]), float(want[b + 3]))
		p.hp = int(want[b + 4])
		p.chi = int(want[b + 5])
		p.facing = float(want[b + 6])
		p.alive = bool(want[b + 7])
	if int(want[17]) == enemies.size():
		for j in enemies.size():
			var e = enemies[j]
			var o := 18 + j * 3
			e.pos = Vector2(float(want[o]), float(want[o + 1]))
			e.hp = int(want[o + 2])


# ---------------------------------------------------------------- Hayatta Kalma

const SURV_POOL := [[1, "bandit"], [2, "lantern"], [3, "spear"], [4, "archer"], [5, "guard"], [6, "shade"], [8, "monk"]]
const SURV_BOSSES := ["tao", "lotus", "frost", "storm", "emperor"]
const WAVE_GAP := 2.6

var _wave_t := 1.5
var _wave_clear := true
var _wave_live: Array = []
var _surv_boss
var _surv_over := false


func _tick_survival(dt: float) -> void:
	if _surv_over:
		return
	if _surv_boss != null and is_instance_valid(_surv_boss) and _surv_boss.ai == "idle" and _surv_boss.on_floor:
		var b = _surv_boss
		_surv_boss = null
		shake(0.8)
		fx.dust(Vector3(b.pos.x, b.pos.y, 0), 26, 2.6)
		fx.ring(Vector3(b.pos.x, b.pos.y + 0.3, 0), Color(1.0, 0.7, 0.4), 6.0)
		Sfx.play("slam", 0.0, 0.7)
		Sfx.play("roar", -2.0, 1.0)
		Sfx.music("boss", 1.0)
		b.start_intro()
	var alive := 0
	for e in _wave_live:
		if is_instance_valid(e) and e.alive:
			alive += 1
	if alive > 0:
		return
	if not _wave_clear:
		_wave_clear = true
		_wave_t = WAVE_GAP
		_wave_won()
	_wave_t -= dt
	if _wave_t <= 0.0:
		_start_wave()


## A wave is down: everyone standing gets a mask back, a fallen partner stands up.
func _wave_won() -> void:
	if wave <= 0:
		return
	for i in players.size():
		var h = players[i]
		if h.alive:
			h.hp = mini(h.max_hp, h.hp + 1)
		elif coop:
			_revive(i)
	hud.flash_hp()
	Sfx.play("gong", -6.0, 1.3)
	hud.message("DALGA %d TEMİZ" % wave, 1.6)
	if wave % 5 == 0:
		Sfx.music(String(data.get("music", "forest")), 2.0)


func _start_wave() -> void:
	wave += 1
	hud.wave = wave
	_wave_clear = false
	_wave_live = []
	boss_state = "wait"
	Sfx.play("gong", -2.0, 0.9)
	shake(0.2)
	if wave % 5 == 0:
		var k: String = SURV_BOSSES[(wave / 5 - 1) % SURV_BOSSES.size()]
		var bx := 24.0 if player.pos.x < 15.0 else 6.0
		var b = spawn_enemy(k, Vector2(bx, 9.0), false, {"hp": 30 + wave * 3})
		b.facing = -1.0 if bx > 15.0 else 1.0
		b.vel = Vector2(0, -4.0)
		boss = b
		hud.boss = b
		_surv_boss = b
		_wave_live.append(b)
		hud.message("Bir usta geliyor!", 1.6)
		# a couple of helpers from the later waves on
		if wave < 10:
			return
	var pool: Array = []
	for pk in SURV_POOL:
		if wave >= int(pk[0]):
			pool.append(String(pk[1]))
	var n := mini(2 + wave / 2, 7) if wave % 5 != 0 else 2
	for i in n:
		var k2: String = pool[_rng.randi() % pool.size()]
		var side := i % 2
		var x := 2.5 + float(i / 2) * 1.5 if side == 0 else 27.5 - float(i / 2) * 1.5
		var y := 0.0
		if k2 == "lantern":
			y = 3.6
		elif k2 == "archer" and i % 3 == 2:
			# archers like the high ledges
			x = 6.5 if side == 0 else 23.5
			y = 2.6
		var e = spawn_enemy(k2, Vector2(x, y), true)
		e.aggro = true
		_wave_live.append(e)


func _survival_over() -> void:
	if _surv_over:
		return
	_surv_over = true
	finished = true
	var reached := maxi(0, wave - 1)
	var event := not coop and idx == Meta.week_theme(StageData.STAGES.size())
	var gold := reached * 8 * (Meta.EVENT_GOLD_K if event else 1)
	if gold > 0:
		Meta.add_gold(gold)
	var record := reached > best_wave
	Meta.set_stat_max("survival_best", reached)
	Meta.track("survival_runs")
	Meta.save()
	_clear_layer = CanvasLayer.new()
	_clear_layer.layer = 20
	add_child(_clear_layer)
	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.01, 0.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clear_layer.add_child(bg)
	create_tween().tween_property(bg, "color:a", 0.74, 1.0)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.anchor_top = 0.14
	box.anchor_bottom = 0.14
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_END
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_clear_layer.add_child(box)
	var lines := [["DÜŞTÜN", 64, Color(0.85, 0.12, 0.1), Game.font_title],
		["%d dalga dayandın" % reached, 36, Color(0.96, 0.93, 0.86), Game.font_title],
		[("YENİ REKOR!" if record else "en iyi: %d" % maxi(best_wave, reached)), 26, Color(1.0, 0.85, 0.45) if record else Color(0.8, 0.8, 0.8), Game.font_ui],
		["+%d altın%s" % [gold + gold_run, "  (haftalık etkinlik x%d)" % Meta.EVENT_GOLD_K if event else ""], 26, Color(1.0, 0.8, 0.3), Game.font_ui]]
	for ln in lines:
		var l := Label.new()
		l.text = String(ln[0])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", ln[3])
		l.add_theme_font_size_override("font_size", int(ln[1]))
		l.add_theme_color_override("font_color", ln[2])
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		box.add_child(l)
	# the weekly board, when the relay server is reachable
	if not coop and reached > 0 and Net.online_ready():
		_board_label = Label.new()
		_board_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_board_label.add_theme_font_override("font", Game.font_ui)
		_board_label.add_theme_font_size_override("font_size", 20)
		_board_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.8))
		_board_label.add_theme_constant_override("outline_size", 6)
		_board_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		_board_label.text = "Haftalık sıralamaya gönderiliyor…"
		box.add_child(_board_label)
		Net.online_info.connect(_on_online_info)
		Net.submit_score(reached, idx)
	var m = MenuScript.new()
	m.set_anchors_preset(Control.PRESET_CENTER)
	m.anchor_top = 0.8
	m.anchor_bottom = 0.8
	m.font_size = 30
	m.line_h = 48.0
	if coop:
		m.set_items(["TEKRAR", "LOBİYE DÖN"] if is_host else ["LOBİYE DÖN"])
	else:
		m.set_items(["TEKRAR", "DESTAN HARİTASI", "ANA MENÜ"])
	m.visible = false
	_clear_layer.add_child(m)
	get_tree().create_timer(1.6, true, false, true).timeout.connect(func() -> void: m.visible = true)
	m.chosen.connect(_on_over_choice)
	if coop and not is_host:
		hud.message("Ev sahibi seçiyor...", 6.0)


var _board_label: Label
var _rank := 0


func _on_online_info(d: Dictionary) -> void:
	if _board_label == null or not is_instance_valid(_board_label):
		return
	match String(d.get("op", "")):
		"rank":
			_rank = int(d.get("rank", 0))
			_board_label.text = "Haftalık sıralama: %d." % _rank
		"board":
			var top: Array = d.get("top", [])
			var lines: Array = []
			if _rank > 0:
				lines.append("Haftalık sıralama: %d." % _rank)
			for k in mini(3, top.size()):
				var e: Dictionary = top[k]
				lines.append("%d. %s  ·  %d dalga" % [k + 1, String(e.get("name", "?")), int(e.get("wave", 0))])
			_board_label.text = "\n".join(lines)


func _on_over_choice(i: int) -> void:
	if coop:
		if is_host and i == 0:
			_coop_next(idx)
		else:
			_leave_room()
		return
	match i:
		0:
			Game.main.start_survival(idx)
		1:
			Game.main.show_map()
		2:
			Game.main.show_title()


## Host: start the next game for both phones (the same mode, stage `i`).
func _coop_next(i: int) -> void:
	if _next_sent:
		return
	_next_sent = true
	var opts := {"mode": "survival" if survival else "story", "stage": i, "seed": randi() % 1000000 + 1,
		"delay": net_delay, "epoch": epoch + 1}
	Net.send(Net.coop_msg(opts))
	opts["host"] = true
	opts["look"] = looks
	Game.main.start_coop(opts)


func _leave_room() -> void:
	Net.send([Net.BYE])
	Net.stop()
	Game.main.show_lobby()

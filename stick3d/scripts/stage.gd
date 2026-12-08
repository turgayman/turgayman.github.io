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
const EnemyScript = preload("res://scripts/enemy.gd")
const MenuScript = preload("res://scripts/ui_menu.gd")
const StageData = preload("res://scripts/stage_data.gd")
const CinemaScript = preload("res://scripts/cinema.gd")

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
var deaths := 0
var finished := false
var auto_play := false  # capture mode: keeps the player from dying
var cinema_test := false  # capture mode with the cinematic moments on
var cinema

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


func setup(stage_index: int) -> void:
	idx = stage_index
	data = StageData.STAGES[idx]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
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

	player = PlayerScript.new()
	player.stage = self
	player.world = world
	add_child(player)
	var sp: Array = data["spawn"]
	respawn = Vector2(sp[0], sp[1])
	player.spawn_at(respawn)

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
	if auto_play and not cinema_test:
		cinema.enabled = false
	_build_pause()

	_cam_pos = Vector2(player.pos.x + 2.0, player.pos.y + _cam_height())
	_cam_y_anchor = player.pos.y
	_place_camera(0.0)
	Sfx.music(String(data.get("music", "forest")))
	Sfx.ambience("ambient_night")
	hud.banner(String(data["num"]), String(data["name"]), String(data.get("subtitle", "")))
	cinema.intro_cam(player)


func _exit_tree() -> void:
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
	if finished:
		return
	_pause_cd = maxf(0.0, _pause_cd - dt)
	if Input.is_action_just_pressed("pause") and not Game.is_changing() and _pause_cd <= 0.0:
		toggle_pause()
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
		player.tick(dt)
		if auto_play and player.hp < 2:
			player.hp = player.max_hp
		if player.alive and player.pos.y < -14.0:
			player_hazard()
	for e in enemies:
		e.tick(dt)
	_enemy_attack_fx()
	_tick_projectiles(dt)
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
		cinema.apply_camera(cam, CAM_FOV)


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
						_perfect_dodge()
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
	var dmg := int(a.get("dmg", 1))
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
		elif e.kind == "bandit" or e.kind == "guard":
			fx.boss_swipe_small(e)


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
	_new_proj("palm", Vector2(f.pos.x + dir * 0.7, f.pos.y + 0.95), Vector2(dir * 16.0, 0.0), 0.6, 1.1, 1.5, 2, 0, node, 0.17)
	Sfx.play("palm", -2.0)


func spawn_shockwave(e, dir: float) -> void:
	var node := Node3D.new()
	add_child(node)
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	var mi := MeshInstance3D.new()
	mi.mesh = s
	mi.material_override = _glow_mat(Color(1.0, 0.5, 0.15, 0.7))
	mi.scale = Vector3(0.5, 1.3, 0.9)
	mi.position = Vector3(0, 0.3, 0)
	node.add_child(mi)
	var gy: float = e.pos.y
	_new_proj("wave", Vector2(e.pos.x + dir * 1.2, gy), Vector2(dir * 9.5, 0.0), 2.0, 0.7, 0.85, 1, 1, node)


func drop_debris(e) -> void:
	var n := 3
	for i in n:
		var x: float = _rng.randf_range(arena_x0 + 1.5, arena_x1 - 1.5) if arena_x0 > -INF else e.pos.x + _rng.randf_range(-8, 8)
		if i == 0:
			x = clampf(player.pos.x + _rng.randf_range(-1.0, 1.0), arena_x0 + 1.0, arena_x1 - 1.0)
		var node := Node3D.new()
		add_child(node)
		var rock := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.8, 0.7, 0.8)
		rock.mesh = b
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(0.3, 0.28, 0.27)
		rm.roughness = 0.9
		rock.material_override = rm
		rock.rotation = Vector3(_rng.randf(), _rng.randf(), _rng.randf())
		rock.position = Vector3(0, 0.35, 0)
		node.add_child(rock)
		var gy: float = world.ground_below(x, 12.0)
		var pr := _new_proj("rock", Vector2(x, gy + 11.0), Vector2.ZERO, 4.0, 0.7, 0.7, 1, 1, node, 0.0)
		pr["warn"] = 0.75 + float(i) * 0.25
		pr["ground"] = gy
		# warning glow on the floor
		var disc := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.6
		cyl.bottom_radius = 0.6
		cyl.height = 0.02
		disc.mesh = cyl
		disc.material_override = _glow_mat(Color(1.0, 0.35, 0.1, 0.5))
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
			if pr["delay"] <= 0.0 and pr["kind"] == "palm" and player.alive:
				# launch from where the palm actually is now
				var dir: float = player.facing
				pr["p"] = Vector2(player.pos.x + dir * 0.7, player.pos.y + 0.95)
				pr["v"] = Vector2(dir * 16.0, 0.0)
				fx.ring(Vector3(pr["p"].x, pr["p"].y, 0.3), Color(0.6, 0.85, 1.0), 2.0)
				cinema.punch(0.55)
			node.visible = pr["delay"] <= 0.0
			keep.append(pr)
			continue
		if pr["kind"] == "rock" and pr["warn"] > 0.0:
			pr["warn"] -= dt
			var disc: MeshInstance3D = pr["disc"]
			disc.scale = Vector3.ONE * (0.6 + 0.4 * sin(time * 20.0) * 0.5 + 0.4)
			keep.append(pr)
			node.position = Vector3(pr["p"].x, pr["p"].y, 0)
			continue
		pr["t"] += dt
		if pr["kind"] == "rock":
			var rv: Vector2 = pr["v"]
			rv.y -= 30.0 * dt
			pr["v"] = rv
		var p: Vector2 = pr["p"] + pr["v"] * dt
		pr["p"] = p
		node.position = Vector3(p.x, p.y, 0)
		var done: bool = pr["t"] >= pr["life"]
		var box := Rect2(p.x - pr["w"] * 0.5, p.y - (pr["h"] * 0.5 if pr["kind"] == "palm" else 0.0), pr["w"], pr["h"])
		match pr["kind"]:
			"palm":
				fx.trail(Vector3(p.x - signf(pr["v"].x) * 0.3, p.y, 0.2), Color(0.55, 0.8, 1.0, 0.6), 0.35)
				if world.point_solid(p):
					done = true
					fx.burst(Vector3(p.x, p.y, 0.2), Color(0.6, 0.85, 1.0), 14, 4.0)
				for e in enemies:
					if e.alive and e.ai != "spawn" and not pr["hit"].has(e) and box.intersects(e.hurtbox()):
						pr["hit"].append(e)
						var info := {"atk": "palm", "dir": signf(pr["v"].x), "heavy": true}
						if e.take_hit(int(pr["dmg"]), Vector2(signf(pr["v"].x) * 9.0, 4.0), info):
							fx.hit(Vector3(e.center().x, e.center().y, 0.3), signf(pr["v"].x), true, Color(0.7, 0.9, 1.0))
							Sfx.play("hit_heavy", -2.0, 1.1, 0.1)
							hitstop(0.06)
							shake(0.25)
							if not e.alive and not e.is_boss():
								cinema.kill_cam(player, e, _last_of_fight(e), true)
			"wave":
				if int(pr["t"] * 30.0) % 2 == 0:
					fx.embers(Vector3(p.x, p.y + 0.1, 0), Color(1.0, 0.5, 0.15, 0.9), 1)
				if int(pr["t"] * 20.0) % 3 == 0:
					fx.dust(Vector3(p.x, p.y, 0), 1, 0.8)
				var ahead := Rect2(p.x - 0.2, p.y + 0.1, 0.4, 0.6)
				var gb: float = world.ground_below(p.x, p.y + 0.3)
				if not world.solids_in(ahead).is_empty() or gb < p.y - 0.6:
					done = true
				node.scale = Vector3.ONE * (1.0 - clampf((pr["t"] - pr["life"] + 0.3) / 0.3, 0.0, 1.0))
				if player.alive and _hazard_t <= 0.0 and box.intersects(player.hurtbox()):
					var d := signf(pr["v"].x)
					if player.dodging():
						if not pr.has("dodged"):
							pr["dodged"] = true
							_perfect_dodge()
					else:
						player.take_hit(1, Vector2(d * 6.0, 7.0), {"dir": d})
			"rock":
				var gy: float = pr["ground"]
				node.rotation.x += dt * 4.0
				if p.y <= gy + 0.35:
					done = true
					fx.dust(Vector3(p.x, gy, 0), 10, 1.5)
					fx.sparks(Vector3(p.x, gy + 0.3, 0), Color(0.9, 0.8, 0.6), 6)
					Sfx.play("wood", -6.0, 1.3, 0.15)
					shake(0.15)
				if player.alive and _hazard_t <= 0.0 and box.intersects(player.hurtbox()):
					if player.dodging():
						if not pr.has("dodged"):
							pr["dodged"] = true
							_perfect_dodge()
					else:
						player.take_hit(1, Vector2(signf(player.pos.x - p.x + 0.01) * 5.0, 6.0), {})
						done = true
		if done:
			node.queue_free()
			if pr.has("disc"):
				(pr["disc"] as Node).queue_free()
		else:
			keep.append(pr)
	projectiles = keep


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
				if player.alive and player.pos.x > float(d["at"]) and player.pos.x < float(d["x1"]) - 0.5 and player.pos.y < float(d["y"]) + 5.0:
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
		var x: float = player.pos.x + side * (4.5 + float(i / 2) * 2.0)
		if x > x1 or x < x0:
			x = player.pos.x - side * (4.5 + float(i / 2) * 2.0)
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
			if player.alive and player.pos.x > float(bd["at"]):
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
				Sfx.music("forest", 2.0)
				Sfx.play("gong", -2.0, 1.1)
				hud.message("Tapınağın kapısı açıldı", 2.6)


func boss_phase2(e) -> void:
	shake(0.6)
	fx.ring(Vector3(e.center().x, e.center().y, 0), Color(1.0, 0.25, 0.15), 7.0)
	fx.embers(Vector3(e.pos.x, e.pos.y, 0), Color(1.0, 0.35, 0.1), 20)
	Sfx.play("roar", 0.0, 0.85)
	Sfx.play("gong", -4.0, 0.7)
	hud.message("Tao öfkelendi!", 1.8)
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


func _perfect_dodge() -> void:
	if cinema.dodge_cam(player):
		player.chi = mini(player.CHI_MAX, player.chi + 2)
		var c: Vector2 = player.center()
		fx.ring(Vector3(c.x, c.y, 0.3), Color(0.55, 0.8, 1.0), 2.6)
		fx.burst(Vector3(c.x, c.y, 0.3), Color(0.6, 0.85, 1.0), 14, 3.0)


func on_player_hurt(info: Dictionary) -> void:
	hud.hurt()
	shake(0.5)
	hitstop(0.12)
	Sfx.play("hurt", -2.0, 1.0, 0.08)
	Sfx.play("hit_heavy", -4.0, 0.9)
	var c: Vector2 = player.center()
	fx.hit(Vector3(c.x, c.y, 0.3), float(info.get("dir", -player.facing)), true, Color(1.0, 0.4, 0.35))


func on_player_died() -> void:
	deaths += 1
	_dead_t = 0.0
	Sfx.music("", 1.0)
	cinema.death_cam(player)
	var c: Vector2 = player.center()
	fx.ink_death(Vector3(c.x, c.y, 0), 1.2, Color(0.85, 0.08, 0.08))


func player_hazard() -> void:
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
	cinema.stop()
	_reset_arenas()
	_reset_boss()
	_clear_projectiles()
	fx.clear_all()
	player.spawn_at(respawn)
	player.chi = 0
	_cam_pos = Vector2(player.pos.x + 2.0, player.pos.y + _cam_height())
	_cam_y_anchor = player.pos.y
	_hitstop = 0.0
	Sfx.music(String(data.get("music", "forest")))


# ---------------------------------------------------------------- shrines & exit

func _tick_shrines() -> void:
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
				player.hp = player.max_hp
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
	if player.alive and player.pos.x > float(ex[0]) - 0.6:
		finished = true
		player.controls = false
		Game.stage_cleared(idx, time, deaths)
		Sfx.play("gong", 0.0, 1.0)
		_show_clear()


func _show_clear() -> void:
	_clear_layer = CanvasLayer.new()
	_clear_layer.layer = 20
	add_child(_clear_layer)
	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.01, 0.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_clear_layer.add_child(bg)
	var tw := create_tween()
	tw.tween_property(bg, "color:a", 0.72, 1.0)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clear_layer.add_child(root)
	var lines := [
		["BÖLÜM TAMAMLANDI", 54, Game.font_title, Color(0.96, 0.92, 0.85), 0.3],
		[String(data["name"]), 26, Game.font_ui, Color(0.8, 0.15, 0.12), 0.38],
		["Süre  " + Game.fmt_time(time) + "      Ölüm  " + str(deaths), 26, Game.font_ui, Color(0.85, 0.85, 0.85), 0.48],
		["Yeni bölümler yakında...", 20, Game.font_ui, Color(0.6, 0.6, 0.6), 0.56],
	]
	for l in lines:
		var lb := Label.new()
		lb.text = l[0]
		lb.add_theme_font_override("font", l[2])
		lb.add_theme_font_size_override("font_size", l[1])
		lb.add_theme_color_override("font_color", l[3])
		lb.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		lb.add_theme_constant_override("outline_size", 8)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.set_anchors_preset(Control.PRESET_TOP_WIDE)
		lb.anchor_top = l[4]
		lb.anchor_bottom = l[4]
		lb.modulate.a = 0.0
		root.add_child(lb)
		create_tween().tween_property(lb, "modulate:a", 1.0, 0.8).set_delay(0.6)
	var m = MenuScript.new()
	m.set_anchors_preset(Control.PRESET_CENTER)
	m.anchor_top = 0.74
	m.anchor_bottom = 0.74
	m.set_items(["ANA MENÜ", "TEKRAR OYNA"])
	root.add_child(m)
	m.chosen.connect(func(i: int) -> void:
		if i == 0:
			Game.main.show_title()
		else:
			Game.main.start_stage(idx))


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
	_pause_menu.set_items(["DEVAM", "FENERDEN BAŞLA", "ANA MENÜ"])
	_pause_layer.add_child(_pause_menu)
	_pause_menu.chosen.connect(_on_pause_choice)
	_pause_menu.back.connect(func() -> void:
		if get_tree().paused:
			toggle_pause())


func toggle_pause() -> void:
	if finished:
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
	match i:
		0:
			toggle_pause()
		1:
			toggle_pause()
			if player.alive:
				Game.change(_respawn_after_death, 0.35, 0.5)
		2:
			Game.main.show_title()



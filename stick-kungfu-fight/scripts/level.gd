extends Node2D
## One side-scrolling stage: world, camera, enemy waves, boss fight, hit effects.

signal finished(result: String)

const PlayerScript = preload("res://scripts/player.gd")
const EnemyScript = preload("res://scripts/enemy.gd")
const ProjectileScript = preload("res://scripts/projectile.gd")
const FXScript = preload("res://scripts/fx.gd")
const LevelData = preload("res://scripts/level_data.gd")
const StageArtScript = preload("res://scripts/stage_art.gd")
const ParticlesScript = preload("res://scripts/particles.gd")
const PostScript = preload("res://scripts/post.gd")
const HUDScript = preload("res://scripts/hud.gd")
const TouchScript = preload("res://scripts/touch_controls.gd")
const CineScript = preload("res://scripts/cine.gd")

var stage := 1
## Debug / screenshot options
var start_at_boss := false
var god_mode := false
var data: Dictionary = {}
var style := "pixel"
const BASE_ZOOM := 1.35
const INK_COL := Color(0.08, 0.07, 0.07)
var ground_y := 200.0
var length := 1500.0

var world: Node2D
var camera: Camera2D
var art_back = null
var art_front = null
var art_ground = null
var fx = null
var fx_add = null
var post = null
var zoom_kick := 0.0
var zoom_extra := 0.0
var weather_t := 0.0
var lightning_cd := 4.0
var hud = null
var cine = null
var touch = null
var player = null
var enemies: Array = []
var boss = null

var waves: Array = []
var wave_index := 0
var wave_active := false
var wave_queue: Array = []
var wave_max_alive := 3
var spawn_cd := 0.0
var spawn_side := 1.0
var locked := false
var lock_center := 0.0
var boss_spawned := false

var phase := "intro"
var resume_phase := "play"
var phase_t := 0.0
var step := 0
var hitstop_left := 0.0
var slowmo_left := 0.0
var shake := 0.0
var cam_x := 0.0
var rng := RandomNumberGenerator.new()
var _last_us := 0
var bound_l := 0.0
var bound_r := 0.0


func _ready() -> void:
	data = LevelData.get_stage(stage)
	length = float(data["length"])
	waves = data["waves"]
	style = str(data.get("style", "pixel"))
	Engine.time_scale = 1.0
	rng.randomize()
	_build_world()
	_spawn_player()
	_build_ui()
	cam_x = _half_w()
	if start_at_boss:
		wave_index = waves.size()
		player.position.x = length - _half_w() * 1.2
		cam_x = length - _half_w()
	if god_mode:
		player.max_hp = 99999.0
		player.hp = 99999.0
	camera.position = Vector2(cam_x, _cam_y())
	player.controls_enabled = false
	cine.stage_card(stage, str(data["name"]))
	queue_redraw()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


## Half of the visible world width (at the base zoom).
func _half_w() -> float:
	return get_viewport_rect().size.x * 0.5 / BASE_ZOOM


func _cam_y() -> float:
	return ground_y - 97.0 / BASE_ZOOM


# ------------------------------------------------------------ building

func _build_world() -> void:
	var deco := str((data["theme"] as Dictionary)["deco"])
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -10
	add_child(bg_layer)
	art_back = StageArtScript.new()
	art_back.mode = "back"
	art_back.deco = deco
	art_back.level = self
	bg_layer.add_child(art_back)

	world = Node2D.new()
	add_child(world)
	art_ground = StageArtScript.new()
	art_ground.mode = "ground"
	art_ground.deco = deco
	art_ground.level = self
	world.add_child(art_ground)

	fx = ParticlesScript.new()
	world.add_child(fx)
	fx_add = ParticlesScript.new()
	fx_add.additive = true
	world.add_child(fx_add)

	var fg_layer := CanvasLayer.new()
	fg_layer.layer = 3
	add_child(fg_layer)
	art_front = StageArtScript.new()
	art_front.mode = "front"
	art_front.deco = deco
	art_front.level = self
	fg_layer.add_child(art_front)

	post = PostScript.new()
	post.style = style
	if deco == "docks" or deco == "palace":
		post.tint = Vector3(1.04, 0.92, 0.95)
	elif deco == "bamboo":
		post.tint = Vector3(0.88, 1.02, 0.98)
	add_child(post)

	camera = Camera2D.new()
	camera.zoom = Vector2(BASE_ZOOM, BASE_ZOOM)
	add_child(camera)
	camera.make_current()

	_add_static(Rect2(-400.0, ground_y, length + 800.0, 200.0), false)
	_add_static(Rect2(-40.0, ground_y - 600.0, 40.0, 600.0), false)
	_add_static(Rect2(length, ground_y - 600.0, 40.0, 600.0), false)
	for p in data["platforms"]:
		_add_static(Rect2(float(p[0]), ground_y - float(p[1]), float(p[2]), 6.0), true)
	# solid pillars (wall jump spots)
	for w in data.get("walls", []):
		_add_static(Rect2(float(w[0]), ground_y - float(w[1]), float(w[2]), float(w[1])), false)


func _add_static(r: Rect2, one_way: bool) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	cs.position = r.get_center()
	cs.one_way_collision = one_way
	cs.one_way_collision_margin = 4.0
	body.add_child(cs)
	world.add_child(body)


func _spawn_player() -> void:
	player = PlayerScript.new()
	player.level = self
	player.position = Vector2(60.0, ground_y - 1.0)
	world.add_child(player)
	player.died.connect(_on_player_died)


func _build_ui() -> void:
	cine = CineScript.new()
	cine.style = style
	cine.level = self
	add_child(cine)
	hud = HUDScript.new()
	hud.level = self
	add_child(hud)
	hud.quit_requested.connect(_on_quit)
	touch = TouchScript.new()
	add_child(touch)
	touch.visible = Game.use_touch()


# ------------------------------------------------------------ main loop

func _process(delta: float) -> void:
	enemies = enemies.filter(func(e) -> bool: return is_instance_valid(e))
	# real (unscaled) time, so hitstop / slow motion timers are not affected by time_scale
	var now := Time.get_ticks_usec()
	var real_dt := 0.0 if _last_us == 0 else minf(float(now - _last_us) / 1000000.0, 0.1)
	_last_us = now
	if hitstop_left > 0.0:
		hitstop_left -= real_dt
		if hitstop_left <= 0.0:
			Engine.time_scale = 0.3 if slowmo_left > 0.0 else 1.0
	if slowmo_left > 0.0:
		slowmo_left -= real_dt
		if slowmo_left <= 0.0 and hitstop_left <= 0.0:
			Engine.time_scale = 1.0
	phase_t += real_dt
	_update_phase()
	_update_camera(delta)
	_update_weather(delta)


func _physics_process(_delta: float) -> void:
	enemies = enemies.filter(func(e) -> bool: return is_instance_valid(e))
	var hw := _half_w()
	var left := 6.0
	var right := length - 6.0
	if locked:
		left = maxf(left, lock_center - hw + 6.0)
		right = minf(right, lock_center + hw - 6.0)
	bound_l = left
	bound_r = right
	if player != null and is_instance_valid(player):
		player.position.x = clampf(player.position.x, left, right)
	for e in enemies:
		if e.dead:
			continue
		e.position.x = clampf(e.position.x, left - 40.0, right + 40.0)
	_separate()


func _separate() -> void:
	var all: Array = []
	if player != null and is_instance_valid(player) and not player.is_down():
		all.append(player)
	for e in enemies:
		if not e.is_down():
			all.append(e)
	for i in all.size():
		for j in range(i + 1, all.size()):
			var a = all[i]
			var b = all[j]
			var dx: float = b.position.x - a.position.x
			var dy: float = absf(b.position.y - a.position.y)
			var min_d: float = 9.0 * (a.body_scale + b.body_scale)
			if absf(dx) < min_d and dy < 30.0:
				var push := (min_d - absf(dx)) * 0.25
				var s := signf(dx) if dx != 0.0 else 1.0
				a.position.x -= s * push
				b.position.x += s * push


func _set_phase(p: String) -> void:
	phase = p
	phase_t = 0.0
	step = 0


func _update_phase() -> void:
	match phase:
		"intro":
			if phase_t > 1.7:
				hud.show_message("FIGHT!", 0.8)
				Sfx.play("start")
				player.controls_enabled = true
				_set_phase("play")
		"play":
			_update_waves()
		"boss_intro":
			if phase_t > 2.9:
				boss.end_intro()
				player.controls_enabled = true
				hud.show_message("FIGHT!", 0.8)
				Sfx.play("start")
				_set_phase("boss")
		"boss":
			_update_spawns()
		"clear":
			if step == 0 and phase_t > 1.6:
				step = 1
				var bonus := int(player.hp) * 20 + 1000 * stage
				Game.score += bonus
				player.win_pose()
				hud.show_message("STAGE CLEAR!", 3.0, "BONUS +%d" % bonus, Color(0.4, 1.0, 0.5))
				Sfx.play("coin")
			elif step == 1 and phase_t > 4.6:
				step = 2
				finished.emit("clear")
		"dead":
			if phase_t > 2.2:
				if Game.lives > 1:
					Game.lives -= 1
					_respawn_player()
					_set_phase(resume_phase)
				else:
					Game.lives = 0
					hud.show_message("GAME OVER", 99.0, "", Color(1.0, 0.25, 0.2))
					_set_phase("over")
		"over":
			if step == 0 and phase_t > 3.0:
				step = 1
				finished.emit("gameover")


func _update_waves() -> void:
	if wave_active:
		_update_spawns()
		if wave_queue.is_empty() and _alive_enemies() == 0:
			wave_active = false
			locked = false
			wave_index += 1
			hud.show_go()
			Sfx.play("go")
		return
	if wave_index < waves.size():
		var w: Dictionary = waves[wave_index]
		if player.global_position.x >= float(w["x"]):
			_start_wave(w)
	elif not boss_spawned:
		var hw := _half_w()
		if cam_x >= length - hw - 4.0 and player.global_position.x > length - hw * 1.3:
			_start_boss()


func _start_wave(w: Dictionary) -> void:
	wave_active = true
	locked = true
	lock_center = cam_x
	wave_queue = (w["enemies"] as Array).duplicate()
	wave_max_alive = int(w.get("max", 3))
	spawn_cd = 0.3
	hud.hide_go()


func _update_spawns() -> void:
	spawn_cd -= get_process_delta_time()
	if spawn_cd <= 0.0 and not wave_queue.is_empty() and _alive_enemies() < wave_max_alive:
		var kind: String = wave_queue.pop_front()
		_spawn_enemy(kind)
		spawn_cd = 0.7


func _spawn_enemy(kind: String):
	var e = EnemyScript.new()
	e.level = self
	e.setup(LevelData.ENEMIES[kind])
	var hw := _half_w()
	var pos: Vector2
	if kind == "ninja" and rng.randf() < 0.6:
		pos = Vector2(clampf(cam_x + rng.randf_range(-hw * 0.7, hw * 0.7), 20.0, length - 20.0), ground_y - 230.0)
	else:
		if rng.randf() < 0.6:
			spawn_side = -spawn_side
		pos = Vector2(clampf(cam_x + spawn_side * (hw + 20.0), 10.0, length - 10.0), ground_y - 1.0)
	e.position = pos
	world.add_child(e)
	e.died.connect(_on_enemy_died)
	enemies.append(e)
	return e


func _alive_enemies() -> int:
	var n := 0
	for e in enemies:
		if is_instance_valid(e) and not e.dead:
			n += 1
	return n


func _start_boss() -> void:
	boss_spawned = true
	locked = true
	lock_center = length - _half_w()
	var cfg: Dictionary = data["boss"]
	boss = EnemyScript.new()
	boss.level = self
	boss.setup(cfg)
	boss.is_boss = true
	boss.boss_name = str(cfg["name"])
	boss.position = Vector2(length - 24.0, ground_y - 1.0)
	world.add_child(boss)
	boss.died.connect(_on_enemy_died)
	enemies.append(boss)
	boss.start_intro(-1.0)
	player.controls_enabled = false
	player.stop()
	hud.show_boss(boss)
	hud.hide_go()
	cine.boss_card(boss)
	Sfx.play("boss")
	shake = 3.0
	_set_phase("boss_intro")


func _respawn_player() -> void:
	player.revive()
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var dx: float = e.global_position.x - player.global_position.x
		if absf(dx) < 90.0:
			e.launch(Vector2((1.0 if dx >= 0.0 else -1.0) * 200.0, -160.0))
	hud.show_message("READY!", 1.0)


# ------------------------------------------------------------ callbacks

func _on_enemy_died(e) -> void:
	Game.score += int(e.score_value)
	spawn_fx("text", e.global_position + Vector2(0, -50), "+%d" % int(e.score_value))
	_death_burst(e)
	if e == boss:
		_on_boss_defeated()


func _on_boss_defeated() -> void:
	_set_phase("clear")
	slowmo_left = 1.5
	Engine.time_scale = 0.3
	cine.ko(boss)
	hud.msg_t = 0.0
	Sfx.play("ko")
	shake = 5.0
	post.do_invert(0.12)
	post.do_flash(0.8, Color(1, 1, 1))
	zoom_kick = 0.18
	wave_queue.clear()
	player.controls_enabled = false
	for e in enemies:
		if is_instance_valid(e) and not e.dead:
			e.kill()


func _on_player_died(_p) -> void:
	if phase == "clear" or phase == "over" or phase == "dead":
		return
	resume_phase = phase
	_set_phase("dead")
	slowmo_left = 0.8
	Engine.time_scale = 0.3
	hud.show_message("K.O.", 2.0, "", Color(1.0, 0.25, 0.2))
	Sfx.play("ko")
	shake = 4.0
	post.do_flash(0.5, Color(1.0, 0.2, 0.15))


func on_boss_rage(b) -> void:
	hud.show_message("RAGE MODE!", 1.0, "", Color(1.0, 0.2, 0.2))
	Sfx.play("boss")
	shake = 4.0
	post.do_flash(0.45, Color(1.0, 0.15, 0.1))
	post.do_aberration(1.0)
	zoom_kick = 0.12
	var c: Vector2 = b.global_position + Vector2(0, -30)
	match style:
		"ink":
			fx.burst("splash", c, 10, Vector2.UP, PI, Vector2(60, 200), Vector2(0.5, 0.9), Vector2(4, 9), Color(0.7, 0.05, 0.05), 300.0, 2.0)
		"neon", "shadow":
			fx_add.emit("ring", c, Vector2.ZERO, 0.6, 90.0, Color(1.0, 0.2, 0.3))
			fx_add.burst("ember", c, 40, Vector2.UP, PI, Vector2(60, 260), Vector2(0.5, 1.2), Vector2(1.5, 3.0), Color(1.0, 0.3, 0.2), -40.0, 1.5)
		_:
			fx.burst("square", c, 30, Vector2.UP, PI, Vector2(80, 260), Vector2(0.4, 0.9), Vector2(2, 4), Color(1.0, 0.25, 0.2), 400.0, 1.0)
	if b.summon:
		wave_queue.append_array(["ninja", "grunt", "brawler"])
		wave_max_alive = 3
		spawn_cd = 0.5


## Called by the player when a super move starts: freeze frame, dim the world and show the cut-in.
func on_super(f) -> void:
	cine.cut_in(f, "HUNDRED FISTS!")
	post.dim_target = 0.55
	post.do_flash(0.3, Color(1, 1, 1))
	hitstop(0.75)
	Sfx.play("boss")
	var c: Vector2 = f.global_position + Vector2(0, -30)
	match style:
		"ink":
			fx.emit("ring", c, Vector2.ZERO, 0.6, 60.0, INK_COL)
			fx.burst("splash", c, 8, Vector2.UP, PI, Vector2(40, 140), Vector2(0.5, 0.9), Vector2(3, 6), INK_COL, 200.0, 2.0)
		"neon", "shadow":
			fx_add.emit("ring", c, Vector2.ZERO, 0.7, 80.0, Color(0.4, 0.95, 1.0))
			fx_add.burst("streak", c, 30, Vector2.UP, PI, Vector2(150, 380), Vector2(0.3, 0.6), Vector2(6, 12), Color(0.4, 0.95, 1.0), 0.0, 3.0)
		_:
			fx.burst("star", c, 10, Vector2.UP, PI, Vector2(60, 200), Vector2(0.4, 0.8), Vector2(4, 7), Color(1.0, 0.9, 0.3), 0.0, 2.0)


func on_back() -> void:
	hud.toggle_pause()


func _on_quit() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	finished.emit("quit")


# ------------------------------------------------------------ combat services

## -1 / 1 when the fighter is pressed against the left / right edge of the playable area.
func bound_side(f) -> float:
	var x: float = f.position.x
	if x <= bound_l + 0.5:
		return -1.0
	if x >= bound_r - 0.5:
		return 1.0
	return 0.0


func get_targets_for_team(team: int) -> Array:
	if team == 0:
		return enemies.filter(func(e) -> bool: return is_instance_valid(e) and not e.dead)
	if player != null and is_instance_valid(player) and not player.dead:
		return [player]
	return []


func get_opponents(f) -> Array:
	return get_targets_for_team(f.team)


func can_enemy_attack(e) -> bool:
	if e.is_boss:
		return true
	var n := 0
	for o in enemies:
		if not o.dead and not o.is_boss and o.is_attacking():
			n += 1
	return n < 2


func on_hit(attacker, _target, a: Dictionary, res: int, pos: Vector2) -> void:
	var dir := 1.0
	var team := 0
	if attacker != null and is_instance_valid(attacker):
		team = attacker.team
		dir = attacker.facing
	if res == 3:
		_parry_fx(pos)
		Sfx.play("block")
		Sfx.play("hit_heavy")
		hitstop(0.14)
		slowmo_left = 0.4
		zoom_kick = maxf(zoom_kick, 0.09)
		post.do_flash(0.35, Color(1, 1, 1))
		hud.show_message("PARRY!", 0.7, "", Color(0.6, 0.95, 1.0))
		if attacker != null and is_instance_valid(attacker) and not a.get("projectile", false):
			attacker.parried(attacker.facing * -1.0)
		return
	if res == 0:
		_block_fx(pos, dir)
		Sfx.play("block")
		hitstop(0.03)
		return
	var dmg: float = a.get("dmg", 5.0)
	var heavy: bool = dmg >= 10.0 or bool(a.get("launch", false))
	_hit_fx(pos, dir, team, dmg, heavy)
	Sfx.play("hit_heavy" if dmg >= 10.0 else "hit")
	hitstop(0.03 + dmg * 0.005)
	if heavy:
		shake = maxf(shake, 3.0)
		zoom_kick = maxf(zoom_kick, 0.07)
		post.do_flash(0.22, Color(1, 1, 1) if style != "ink" else Color(0.95, 0.9, 0.8))


func _hit_fx(pos: Vector2, dir: float, team: int, dmg: float, heavy: bool) -> void:
	var fwd := Vector2(dir, 0.0)
	var n := int(6 + dmg * 0.8)
	match style:
		"shadow":
			# white slash line across the hit, dark void splatter, pale shards
			var ang := randf_range(-0.6, 0.6) + (0.0 if dir > 0.0 else PI)
			fx_add.emit_arc(pos, 18.0 + dmg, ang, dir, Color(1, 1, 1), 0.16, true)
			fx_add.emit("ring", pos, Vector2.ZERO, 0.25, 12.0 + dmg, Color(0.75, 0.9, 1.0, 0.8))
			fx_add.burst("streak", pos, n, fwd, 1.1, Vector2(180, 420), Vector2(0.12, 0.3), Vector2(6, 11), Color(0.9, 0.95, 1.0), 0.0, 6.0)
			fx.burst("blob", pos, n, fwd, 0.9, Vector2(60, 220), Vector2(0.3, 0.7), Vector2(1.0, 2.4), Color(0.02, 0.02, 0.04), 450.0, 2.0)
			if heavy:
				fx_add.burst("shard", pos, 8, fwd, 1.2, Vector2(120, 300), Vector2(0.3, 0.6), Vector2(2, 4), Color(1.0, 0.75, 0.4), 300.0, 1.0)
				post.do_aberration(0.5)
		"ink":
			fx.emit("splash", pos, Vector2.ZERO, 0.35, 5.0 + dmg * 0.4, INK_COL)
			fx.burst("blob", pos, n, fwd, 0.9, Vector2(80, 240), Vector2(0.3, 0.7), Vector2(1.0, 2.6), INK_COL, 500.0, 2.0)
			fx.burst("streak", pos, 4, fwd, 0.5, Vector2(220, 380), Vector2(0.12, 0.2), Vector2(8, 12), INK_COL, 0.0, 6.0)
			if heavy:
				fx.burst("blob", pos, 6, fwd, 0.7, Vector2(100, 260), Vector2(0.4, 0.8), Vector2(1.4, 3.0), Color(0.75, 0.08, 0.06), 500.0, 2.0)
				fx.emit("ring", pos, Vector2.ZERO, 0.3, 26.0, INK_COL)
		"neon":
			var col := Color(0.4, 0.95, 1.0) if team == 0 else Color(1.0, 0.3, 0.6)
			fx_add.emit("ring", pos, Vector2.ZERO, 0.28, 16.0 + dmg, col)
			fx_add.emit("star", pos, Vector2.ZERO, 0.16, 10.0 + dmg * 0.6, Color(1, 1, 1))
			fx_add.burst("streak", pos, n, fwd, 1.0, Vector2(160, 420), Vector2(0.15, 0.35), Vector2(6, 10), col, 0.0, 5.0)
			fx_add.burst("ember", pos, n / 2, fwd, 1.4, Vector2(40, 160), Vector2(0.4, 0.8), Vector2(1.0, 2.0), col, 120.0, 2.0)
			if heavy:
				post.do_aberration(0.8)
				fx_add.emit("ring", pos, Vector2.ZERO, 0.45, 40.0, Color(1, 1, 1, 0.8))
		_:
			fx.emit("star", pos, Vector2.ZERO, 0.14, 9.0 + dmg * 0.5, Color(1, 1, 1))
			fx.burst("square", pos, n, fwd + Vector2(0, -0.6), 0.9, Vector2(90, 260), Vector2(0.3, 0.6), Vector2(2, 3.5), Color(1.0, 0.85, 0.2), 600.0, 1.0)
			fx.burst("square", pos, n / 2, fwd, 1.2, Vector2(60, 200), Vector2(0.2, 0.4), Vector2(1.5, 2.5), Color(1, 1, 1), 400.0, 1.0)
			if heavy:
				fx.emit("ring", pos, Vector2.ZERO, 0.25, 22.0, Color(1.0, 0.9, 0.3))


func _parry_fx(pos: Vector2) -> void:
	var col := Color(0.6, 0.95, 1.0)
	if style == "ink":
		fx.emit("ring", pos, Vector2.ZERO, 0.4, 34.0, INK_COL)
		fx.burst("streak", pos, 12, Vector2.UP, PI, Vector2(150, 320), Vector2(0.15, 0.3), Vector2(6, 10), INK_COL, 0.0, 6.0)
		return
	fx_add.emit("ring", pos, Vector2.ZERO, 0.4, 36.0, col)
	fx_add.emit("ring", pos, Vector2.ZERO, 0.25, 18.0, Color(1, 1, 1))
	fx_add.emit("star", pos, Vector2.ZERO, 0.2, 16.0, Color(1, 1, 1))
	fx_add.burst("streak", pos, 16, Vector2.UP, PI, Vector2(180, 380), Vector2(0.15, 0.3), Vector2(6, 11), col, 0.0, 6.0)


func _block_fx(pos: Vector2, dir: float) -> void:
	match style:
		"ink":
			fx.emit("ring", pos, Vector2.ZERO, 0.25, 14.0, Color(0.35, 0.33, 0.3))
			fx.burst("streak", pos, 5, Vector2(-dir, -0.3), 0.8, Vector2(80, 180), Vector2(0.12, 0.2), Vector2(4, 6), Color(0.3, 0.28, 0.26), 0.0, 6.0)
		"neon", "shadow":
			fx_add.emit("ring", pos, Vector2.ZERO, 0.25, 14.0, Color(0.3, 0.5, 1.0))
			fx_add.burst("streak", pos, 6, Vector2(-dir, -0.3), 0.8, Vector2(100, 220), Vector2(0.12, 0.25), Vector2(4, 7), Color(0.4, 0.6, 1.0), 0.0, 6.0)
		_:
			fx.burst("square", pos, 6, Vector2(-dir, -0.6), 0.8, Vector2(60, 160), Vector2(0.15, 0.3), Vector2(1.5, 2.5), Color(0.85, 0.9, 1.0), 500.0, 1.0)


func _death_burst(e) -> void:
	var c: Vector2 = e.global_position + Vector2(0, -24.0 * float(e.body_scale))
	var big := 1.6 if e == boss else 1.0
	match style:
		"shadow":
			var col: Color = e.neon_color
			fx.burst("smoke", c, int(14 * big), Vector2.UP, PI, Vector2(20, 90), Vector2(0.7, 1.4), Vector2(4, 9), Color(0.01, 0.01, 0.03, 0.8), -30.0, 2.0)
			fx_add.burst("ember", c, int(24 * big), Vector2.UP, PI, Vector2(30, 140), Vector2(0.6, 1.5), Vector2(1, 2.2), col, -60.0, 1.0)
			fx_add.emit("ring", c, Vector2.ZERO, 0.45, 30.0 * big, Color(col, 0.7))
		"ink":
			fx.burst("smoke", c, int(10 * big), Vector2.UP, PI, Vector2(20, 80), Vector2(0.6, 1.2), Vector2(4, 9), Color(INK_COL, 0.6), -20.0, 2.0)
			fx.burst("blob", c, int(10 * big), Vector2.UP, PI, Vector2(60, 220), Vector2(0.4, 0.9), Vector2(1.2, 3.0), INK_COL, 500.0, 1.5)
		"neon":
			var col: Color = e.neon_color
			fx_add.emit("ring", c, Vector2.ZERO, 0.5, 34.0 * big, col)
			fx_add.burst("shard", c, int(16 * big), Vector2.UP, PI, Vector2(80, 300), Vector2(0.4, 0.9), Vector2(2, 4), col, 300.0, 1.0)
			fx_add.burst("ember", c, int(20 * big), Vector2.UP, PI, Vector2(30, 120), Vector2(0.6, 1.4), Vector2(1, 2), col, -30.0, 1.0)
		_:
			fx.burst("square", c, int(18 * big), Vector2.UP, PI, Vector2(80, 260), Vector2(0.4, 0.9), Vector2(2.5, 4.5), e.color, 600.0, 0.8)
			fx.burst("smoke", c, int(6 * big), Vector2.UP, PI, Vector2(20, 60), Vector2(0.4, 0.8), Vector2(3, 6), Color(1, 1, 1, 0.6), -20.0, 2.0)


## Shadow style: a pale crescent swing for every attack.
func slash_fx(f, a: Dictionary) -> void:
	var box: Rect2 = f.world_rect(a["box"])
	var c := box.get_center()
	var rot := 0.0 if f.facing > 0.0 else PI
	var nm := str(f.attack_name)
	if nm == "uppercut" or nm == "hundred_end":
		rot = -PI * 0.5 + (0.35 if f.facing > 0.0 else -0.35)
	elif nm == "pogo":
		rot = PI * 0.5
	elif nm == "sweep":
		rot += 0.5 if f.facing > 0.0 else -0.5
	var r := maxf(box.size.x, box.size.y) * 0.75 + 6.0
	var col := Color(0.92, 0.96, 1.0, 0.85) if f.team == 0 else Color(f.neon_color, 0.7)
	fx_add.emit_arc(c - Vector2.from_angle(rot) * r * 0.55, r, rot, f.facing, col, 0.14, a.get("launch", false))


func dust_fx(pos: Vector2, amount: float = 1.0) -> void:
	var n := int(5 * amount) + 2
	match style:
		"shadow":
			fx.burst("smoke", pos, n, Vector2.UP, 1.3, Vector2(20, 70), Vector2(0.35, 0.7), Vector2(2.5, 5.0), Color(0.55, 0.65, 0.75, 0.35), -10.0, 3.0)
		"ink":
			fx.burst("smoke", pos, n, Vector2.UP, 1.3, Vector2(20, 70), Vector2(0.3, 0.6), Vector2(2.5, 5.0), Color(0.25, 0.22, 0.2, 0.5), -10.0, 3.0)
		"neon":
			fx_add.burst("dot", pos, n, Vector2.UP, 1.3, Vector2(30, 90), Vector2(0.2, 0.45), Vector2(0.8, 1.6), Color(0.5, 0.8, 1.0, 0.8), 60.0, 3.0)
			fx_add.emit("ring", pos, Vector2.ZERO, 0.25, 10.0 * amount, Color(0.4, 0.7, 1.0, 0.6))
		_:
			fx.burst("square", pos, n, Vector2.UP, 1.3, Vector2(30, 90), Vector2(0.25, 0.5), Vector2(2, 3), Color(0.85, 0.75, 0.6), 200.0, 2.0)


func on_land_hard(f) -> void:
	dust_fx(f.global_position, 2.0)
	Sfx.play("thud")
	shake = maxf(shake, 1.5)


func spawn_projectile(f, a: Dictionary) -> void:
	var p = ProjectileScript.new()
	p.owner_f = f
	p.team = f.team
	p.dir = f.facing
	p.data = a
	p.level = self
	p.color = Color(0.35, 0.85, 1.0) if f.team == 0 else Color(1.0, 0.5, 0.15)
	p.radius = 5.0 * f.body_scale
	p.position = f.global_position + Vector2(f.facing * 16.0 * f.body_scale, -31.0 * f.body_scale)
	world.add_child(p)
	Sfx.play("chi")


func spawn_fx(kind: String, pos: Vector2, text: String = "", col: Color = Color(1, 0.9, 0.4), fx_size: float = 1.0) -> void:
	if kind == "dust":
		dust_fx(pos, fx_size)
		return
	if kind == "spark":
		_hit_fx(pos, 1.0, 0, 5.0 * fx_size, false)
		return
	if kind == "block":
		_block_fx(pos, 1.0)
		return
	var f = FXScript.new()
	f.kind = kind
	f.text = text
	f.color = col
	f.fx_size = fx_size
	f.position = pos
	world.add_child(f)


func hitstop(t: float) -> void:
	if hitstop_left > 0.0:
		hitstop_left = maxf(hitstop_left, t)
		return
	hitstop_left = t
	Engine.time_scale = 0.05


func _update_camera(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var target: float = player.global_position.x + player.facing * 24.0
	var ty := _cam_y()
	var want_extra := 0.0
	if locked:
		target = lock_center
	if phase == "boss_intro" and boss != null and is_instance_valid(boss):
		target = boss.global_position.x
		ty = boss.global_position.y - 40.0
		want_extra = 0.35
	var hw_now := get_viewport_rect().size.x * 0.5 / camera.zoom.x
	target = clampf(target, hw_now, maxf(hw_now, length - hw_now))
	var k := 1.0 - exp(-5.0 * delta)
	cam_x = lerpf(cam_x, target, k)
	zoom_extra = lerpf(zoom_extra, want_extra, 1.0 - exp(-3.0 * delta))
	zoom_kick = maxf(0.0, zoom_kick - delta * 0.5)
	camera.zoom = Vector2.ONE * (BASE_ZOOM + zoom_extra + zoom_kick)
	camera.position = Vector2(cam_x, lerpf(camera.position.y, ty, k))
	if shake > 0.0:
		camera.offset = Vector2(rng.randf_range(-shake, shake), rng.randf_range(-shake, shake))
		shake = maxf(0.0, shake - 12.0 * delta)
	else:
		camera.offset = Vector2.ZERO


func _update_weather(delta: float) -> void:
	weather_t += delta
	var deco := str((data["theme"] as Dictionary)["deco"])
	if deco == "city":
		lightning_cd -= delta
		if lightning_cd <= 0.0:
			lightning_cd = rng.randf_range(4.0, 9.0)
			art_back.lightning = 0.2
			art_front.lightning = 0.2
			post.do_flash(0.3, Color(0.7, 0.75, 1.0))
			Sfx.play("thud")
		# rain splashes on the rooftop
		if rng.randf() < 0.6:
			var x := camera.position.x + rng.randf_range(-_half_w(), _half_w())
			fx_add.burst("dot", Vector2(x, ground_y), 2, Vector2.UP, 0.8, Vector2(30, 70), Vector2(0.15, 0.3), Vector2(0.6, 1.0), Color(0.6, 0.8, 1.0, 0.6), 300.0)
	elif deco == "ruins":
		if rng.randf() < 0.3:
			var x3 := camera.position.x + rng.randf_range(-_half_w(), _half_w())
			fx_add.emit("dot", Vector2(x3, ground_y - rng.randf_range(10.0, 120.0)), Vector2(rng.randf_range(-6, 6), rng.randf_range(-14, -4)), rng.randf_range(1.5, 3.0), rng.randf_range(0.6, 1.1), Color(0.65, 0.85, 1.0, 0.7))
	elif deco == "palace":
		if rng.randf() < 0.25:
			var x2 := camera.position.x + rng.randf_range(-_half_w(), _half_w())
			fx_add.emit("ember", Vector2(x2, ground_y + 2.0), Vector2(rng.randf_range(-10, 10), rng.randf_range(-40, -20)), rng.randf_range(1.5, 3.0), rng.randf_range(0.8, 1.6), Color(1.0, 0.55, 0.15))

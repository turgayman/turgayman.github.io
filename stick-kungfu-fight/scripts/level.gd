extends Node2D
## One side-scrolling stage: world, camera, enemy waves, boss fight, hit effects.

signal finished(result: String)

const PlayerScript = preload("res://scripts/player.gd")
const EnemyScript = preload("res://scripts/enemy.gd")
const ProjectileScript = preload("res://scripts/projectile.gd")
const FXScript = preload("res://scripts/fx.gd")
const LevelData = preload("res://scripts/level_data.gd")
const BackgroundScript = preload("res://scripts/background.gd")
const HUDScript = preload("res://scripts/hud.gd")
const TouchScript = preload("res://scripts/touch_controls.gd")

var stage := 1
## Debug / screenshot options
var start_at_boss := false
var god_mode := false
var data: Dictionary = {}
var ground_y := 200.0
var length := 1500.0

var world: Node2D
var camera: Camera2D
var background = null
var hud = null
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


func _ready() -> void:
	data = LevelData.get_stage(stage)
	length = float(data["length"])
	waves = data["waves"]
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
	hud.show_message("STAGE %d" % stage, 1.6, str(data["name"]))
	queue_redraw()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _half_w() -> float:
	return get_viewport_rect().size.x * 0.5


func _cam_y() -> float:
	return ground_y - 100.0


# ------------------------------------------------------------ building

func _build_world() -> void:
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -10
	add_child(bg_layer)
	background = BackgroundScript.new()
	background.theme_data = data["theme"]
	background.level = self
	bg_layer.add_child(background)

	world = Node2D.new()
	add_child(world)

	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()

	_add_static(Rect2(-400.0, ground_y, length + 800.0, 200.0), false)
	_add_static(Rect2(-40.0, ground_y - 600.0, 40.0, 600.0), false)
	_add_static(Rect2(length, ground_y - 600.0, 40.0, 600.0), false)
	for p in data["platforms"]:
		_add_static(Rect2(float(p[0]), ground_y - float(p[1]), float(p[2]), 6.0), true)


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
	hud = HUDScript.new()
	hud.level = self
	add_child(hud)
	hud.quit_requested.connect(_on_quit)
	touch = TouchScript.new()
	add_child(touch)
	touch.visible = Game.use_touch()


func _draw() -> void:
	var th: Dictionary = data["theme"]
	var gc: Color = th["ground"]
	var gl: Color = th["ground_line"]
	var pc: Color = th["platform"]
	draw_rect(Rect2(-400.0, ground_y, length + 800.0, 200.0), gc)
	draw_rect(Rect2(-400.0, ground_y, length + 800.0, 3.0), gl)
	var x := -400.0
	while x < length + 400.0:
		draw_rect(Rect2(x, ground_y + 9.0, 14.0, 2.0), gc.darkened(0.2))
		draw_rect(Rect2(x + 16.0, ground_y + 20.0, 10.0, 2.0), gc.darkened(0.25))
		draw_rect(Rect2(x + 6.0, ground_y + 31.0, 18.0, 2.0), gc.darkened(0.3))
		x += 32.0
	for p in data["platforms"]:
		var px: float = p[0]
		var ph: float = p[1]
		var pw: float = p[2]
		var py := ground_y - ph
		draw_rect(Rect2(px + 4.0, py + 6.0, 3.0, ph - 6.0), pc.darkened(0.45))
		draw_rect(Rect2(px + pw - 7.0, py + 6.0, 3.0, ph - 6.0), pc.darkened(0.45))
		draw_rect(Rect2(px, py, pw, 6.0), pc)
		draw_rect(Rect2(px, py, pw, 2.0), pc.lightened(0.3))
	# arena gate at the end of the stage
	var gx := length - 20.0
	draw_rect(Rect2(gx - 4.0, ground_y - 90.0, 6.0, 90.0), pc.darkened(0.3))
	draw_rect(Rect2(gx - 30.0, ground_y - 94.0, 50.0, 6.0), pc)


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


func _physics_process(_delta: float) -> void:
	enemies = enemies.filter(func(e) -> bool: return is_instance_valid(e))
	var hw := _half_w()
	var left := 6.0
	var right := length - 6.0
	if locked:
		left = maxf(left, lock_center - hw + 6.0)
		right = minf(right, lock_center + hw - 6.0)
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
			if phase_t > 2.2:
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
	hud.show_message("BOSS", 2.0, boss.boss_name, Color(1.0, 0.35, 0.2))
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
	if e == boss:
		_on_boss_defeated()


func _on_boss_defeated() -> void:
	_set_phase("clear")
	slowmo_left = 1.5
	Engine.time_scale = 0.3
	hud.show_message("K.O.!", 1.6, "", Color(1.0, 0.85, 0.2))
	Sfx.play("ko")
	shake = 5.0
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


func on_boss_rage(b) -> void:
	hud.show_message("RAGE MODE!", 1.0, "", Color(1.0, 0.2, 0.2))
	Sfx.play("boss")
	shake = 4.0
	if b.summon:
		wave_queue.append_array(["ninja", "grunt", "brawler"])
		wave_max_alive = 3
		spawn_cd = 0.5


func on_back() -> void:
	hud.toggle_pause()


func _on_quit() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	finished.emit("quit")


# ------------------------------------------------------------ combat services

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
	if res == 0:
		spawn_fx("block", pos)
		Sfx.play("block")
		hitstop(0.03)
		return
	var dmg: float = a.get("dmg", 5.0)
	var team := 0
	if attacker != null and is_instance_valid(attacker):
		team = attacker.team
	var col := Color(1.0, 0.9, 0.4) if team == 0 else Color(1.0, 0.4, 0.3)
	spawn_fx("spark", pos, "", col, 0.7 + dmg * 0.05)
	Sfx.play("hit_heavy" if dmg >= 10.0 else "hit")
	hitstop(0.03 + dmg * 0.005)
	if a.get("launch", false):
		shake = maxf(shake, 3.0)


func on_land_hard(f) -> void:
	spawn_fx("dust", f.global_position)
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
	var fx = FXScript.new()
	fx.kind = kind
	fx.text = text
	fx.color = col
	fx.fx_size = fx_size
	fx.position = pos
	world.add_child(fx)


func hitstop(t: float) -> void:
	if hitstop_left > 0.0:
		hitstop_left = maxf(hitstop_left, t)
		return
	hitstop_left = t
	Engine.time_scale = 0.05


func _update_camera(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var hw := _half_w()
	var target: float = player.global_position.x + player.facing * 24.0
	if locked:
		target = lock_center
	target = clampf(target, hw, maxf(hw, length - hw))
	cam_x = lerpf(cam_x, target, 1.0 - exp(-5.0 * delta))
	camera.position = Vector2(cam_x, _cam_y())
	if shake > 0.0:
		camera.offset = Vector2(rng.randf_range(-shake, shake), rng.randf_range(-shake, shake))
		shake = maxf(0.0, shake - 12.0 * delta)
	else:
		camera.offset = Vector2.ZERO

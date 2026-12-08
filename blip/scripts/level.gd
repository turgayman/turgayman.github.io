extends Node2D
## One playable level: builds the grid and objects from levels.gd data, runs the fixed-step
## simulation, camera, deaths with instant respawn, the timer, and the clear sequence with a
## replay of every attempt.

const T := 64.0
const TL = preload("res://scripts/tiles.gd")
const Levels = preload("res://scripts/levels.gd")
const Ents = preload("res://scripts/entities.gd")
const PlayerScript = preload("res://scripts/player.gd")
const TerrainScript = preload("res://scripts/terrain.gd")
const BackgroundScript = preload("res://scripts/background.gd")
const FxScript = preload("res://scripts/fx.gd")
const DecalsScript = preload("res://scripts/decals.gd")
const HudScript = preload("res://scripts/hud.gd")
const TouchScript = preload("res://scripts/touch.gd")
const GhostsScript = preload("res://scripts/ghosts.gd")
const ResultsScript = preload("res://scripts/results.gd")
const PauseScript = preload("res://scripts/pause_menu.gd")
const BossesScript = preload("res://scripts/bosses.gd")
const Runs = preload("res://scripts/runs.gd")
const RunResultsScript = preload("res://scripts/run_results.gd")
const BossDefs = preload("res://scripts/boss_defs.gd")
const Extras = preload("res://scripts/extras.gd")

signal finished(action: String)

var world_index := 0
var level_index := 0
var level_id := ""
var data: Dictionary
var world: Dictionary
var terrain := "grass"
var gem_color := Color(0.4, 0.7, 1.0)

var w := 0
var h := 0
var width_px := 0.0
var height_px := 0.0
var grid := PackedByteArray()
var has_lava := false

var player
var fx
var decals
var hud
var touch
var ghosts
var camera: Camera2D
var bg
var bg_layer: CanvasLayer
var terrain_node

var objects: Array = []  # everything with reset()/tick()
var hazards: Array = []
var solids: Array = []  # objects with solid_rect()
var springs: Array = []
var platforms: Array = []
var fireballs: Array = []
var stars: Array = []
var checkpoints: Array = []
var coins: Array = []
var coins_got := 0
var _coin_combo := 0
var _coin_combo_t := 0.0
var _cp := -1  # index of the last flag touched, -1 = level start
var _cp_star := false  # bonus star was taken before reaching that flag
var _cp_toast := 0.0
var goal
var spawn_pos := Vector2.ZERO

var state := "play"  # play, dead, clear, results
var deaths := 0
var time := 0.0
var _timer_on := false
var _dead_t := 0.0
var _hitstop := 0.0
var _shake := 0.0
var _cam_pos := Vector2.ZERO
var _look_x := 0.0
var _attempts: Array = []  # [rec_pos, rec_frame, died]
var _star_this_life := false
var _clear_t := 0.0
var _paused := false
var _pause_menu
var _intro_t := 1.6
## Short tips for levels that teach a move, shown at the start and after a death.
const HINTS := {"1-6": "İPUCU: Duvara doğru basılı tut ve zıpla, duvara tırmanırsın!"}
var hint := ""
var hint_t := 0.0

var boss = null  # the boss of a boss level
var boss_intro := 0.0  # seconds of the boss's entrance left (Blip waits, camera on the boss)
var boss_win_t := 0.0  # "beaten!" banner
var boss_bar := 0.0  # shown health, eases toward the real one
var _boss_first := false
var _slow := 0.0  # slow-motion seconds left

var mode := "story"  # story, daily, endless, tower
var tower_floor := 0
## power-ups from gift boxes: a shield that takes one hit, a coin magnet, double gold
var power_shield := false
var power_magnet := 0.0
var power_x2 := 0.0
var _shield_inv := 0.0
var resume_cp := -1  # continue from this flag
var run_seed := 0
var storm = null  # the endless run's chaser
var start_x := 0.0
var best_x := 0.0


func setup(wi: int, li: int) -> void:
	world_index = wi
	level_index = li
	world = Levels.WORLDS[wi]
	data = world["levels"][li]
	level_id = "%d-%d" % [wi + 1, li + 1]
	hint = HINTS.get(level_id, "")
	terrain = world["terrain"]
	gem_color = world["gem_color"]


## The daily level or the endless run, built from pieces (see runs.gd).
func setup_run(m: String, seed: int) -> void:
	mode = m
	run_seed = seed
	world_index = Runs.daily_theme(seed) if m == "daily" else seed % Levels.WORLDS.size()
	level_index = 0
	world = Levels.WORLDS[world_index]
	data = Runs.build(m, seed)
	level_id = "GÜN" if m == "daily" else "∞"
	hint = ""
	terrain = world["terrain"]
	gem_color = world["gem_color"]


## A Boss Tower floor: the boss's arena in its home world's colours.
func setup_tower(fl: int) -> void:
	mode = "tower"
	tower_floor = fl
	var id: String = BossDefs.TOWER[fl]
	var d := BossDefs.get_def(id)
	world_index = int(d.get("world", 0))
	world = Levels.WORLDS[world_index]
	level_index = 0
	data = {"name": d.get("name", "BOSS"), "par": 40.0, "map": BossDefs.arena(BossDefs.arena_kind(id)), "boss": id,
		"ents": [], "cps": [], "coins": []}
	level_id = "KAT %d" % (fl + 1)
	hint = ""
	terrain = world["terrain"]
	gem_color = world["gem_color"]


func distance() -> int:
	return maxi(0, int((best_x - start_x) / T))


func _ready() -> void:
	_parse()
	bg_layer = CanvasLayer.new()
	bg_layer.layer = -10
	add_child(bg_layer)
	bg = BackgroundScript.new()
	bg.scene = world["bg"]
	bg.ground = world["ground"]
	bg.tint = world["tint"]
	bg.snow = world["terrain"] == "snow"
	bg.level_h = height_px
	bg_layer.add_child(bg)

	terrain_node = TerrainScript.new()
	terrain_node.level = self
	add_child(terrain_node)
	decals = DecalsScript.new()
	add_child(decals)

	_build_objects()
	Extras.populate(self)
	terrain_node.build()

	ghosts = GhostsScript.new()
	ghosts.level = self
	add_child(ghosts)

	player = PlayerScript.new()
	player.level = self
	add_child(player)

	fx = FxScript.new()
	fx.level = self
	fx.decals = decals
	add_child(fx)

	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()

	hud = HudScript.new()
	hud.level = self
	add_child(hud)
	touch = TouchScript.new()
	touch.level = self
	add_child(touch)

	if mode == "story":
		if resume_cp >= 0 and resume_cp < checkpoints.size():
			# "Devam Et": back at the flag where the player left off
			_cp = resume_cp
			for i in resume_cp + 1:
				checkpoints[i].active = true
			_respawn(true, false)
		else:
			_respawn(true)
		Game.set_resume(world_index, level_index, _cp)
	else:
		_respawn(true)
	_look_x = 0.0
	_cam_pos = _cam_target(true)
	camera.position = _cam_pos
	Sfx.music(world["music"])


# ------------------------------------------------------------------ building

func _parse() -> void:
	var rows: Array = data["map"]
	h = rows.size()
	w = 0
	for r in rows:
		w = maxi(w, String(r).length())
	width_px = w * T
	height_px = h * T
	grid.resize(w * h)
	grid.fill(TL.EMPTY)
	for y in h:
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			var k := TL.EMPTY
			match ch:
				"#": k = TL.SOLID
				"X": k = TL.METAL
				"=": k = TL.ICE
				"-": k = TL.ONEWAY
				"^": k = TL.SPIKE_U
				"v": k = TL.SPIKE_D
				">": k = TL.SPIKE_R
				"<": k = TL.SPIKE_L
				"L": k = TL.LAVA
			grid[y * w + x] = k
			if k == TL.LAVA:
				has_lava = true


func _cell_center(x: float, y: float) -> Vector2:
	return Vector2((x + 0.5) * T, (y + 0.5) * T)


func _add_obj(o: Node2D, pos: Vector2, d: Dictionary) -> void:
	add_child(o)
	o.setup(self, pos, d)
	objects.append(o)


func _build_objects() -> void:
	var rows: Array = data["map"]
	for y in h:
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			var c := _cell_center(x, y)
			match ch:
				"P":
					spawn_pos = Vector2(c.x, (y + 1) * T - PlayerScript.HH)
				"G":
					goal = Ents.Goal.new()
					_add_obj(goal, c, {"gem": world["gem"]})
				"B":
					boss = BossesScript.make(String(data.get("boss", "slime")))
					_add_obj(boss, Vector2(c.x, (y + 1) * T), {})
					hazards.append(boss)
				"*", "O":
					var s := Ents.Saw.new()
					_add_obj(s, c, {"r": 2 if ch == "O" else 1})
					hazards.append(s)
				"s":
					var st := Ents.Star.new()
					_add_obj(st, c, {})
					stars.append(st)
				"o":
					var sp := Ents.Spring.new()
					_add_obj(sp, c, {})
					springs.append(sp)
				"x":
					var cr := Ents.Crumble.new()
					_add_obj(cr, c, {})
					solids.append(cr)
				"i":
					var ic := Ents.Icicle.new()
					_add_obj(ic, c, {})
					hazards.append(ic)
	for e in data.get("ents", []):
		var d: Dictionary = e
		var pos := _cell_center(float(d.get("x", 0)), float(d.get("y", 0)))
		match String(d["t"]):
			"saw":
				var s2 := Ents.Saw.new()
				if d.has("path"):
					var rail := Ents.Rail.new()
					for p in d["path"]:
						rail.pts.append(_cell_center(float(p[0]), float(p[1])))
					rail.closed = bool(d.get("loop", false))
					rail.z_index = -1
					add_child(rail)
					pos = rail.pts[0]
				_add_obj(s2, pos, d)
				hazards.append(s2)
			"plat":
				var pl := Ents.Platform.new()
				_add_obj(pl, pos, d)
				platforms.append(pl)
			"cannon":
				var cn := Ents.Cannon.new()
				_add_obj(cn, pos, d)
				solids.append(cn)
			"rlava":
				var rl := Ents.RisingLava.new()
				_add_obj(rl, pos, d)
				hazards.append(rl)
	for cn2 in data.get("coins", []):
		var coin := Ents.Coin.new()
		add_child(coin)
		coin.setup(self, Vector2(float(cn2[0]) * T, float(cn2[1]) * T), {})
		coins.append(coin)
	if mode == "endless":
		storm = Runs.Storm.new()
		_add_obj(storm, spawn_pos, {})
		hazards.append(storm)
	start_x = spawn_pos.x
	best_x = start_x
	for c in data.get("cps", []):
		var cp := Ents.Checkpoint.new()
		add_child(cp)
		cp.setup(self, _cell_center(float(c[0]), float(c[1])), {})
		checkpoints.append(cp)


func has_object_near(x: int, y: int) -> bool:
	var rows: Array = data["map"]
	if y < 0 or y >= h:
		return true
	var row: String = rows[y]
	if x < row.length() and row[x] != " " and row[x] != ".":
		return true
	return false


# ------------------------------------------------------------------ queries

func cell(x: int, y: int) -> int:
	if y >= h and x >= 0 and x < w:
		# the ground (and lava) continues below the bottom edge so the camera can show it
		var b: int = grid[(h - 1) * w + x]
		if _is_block(b) or b == TL.LAVA:
			return b
		return TL.SOLID if b == TL.SPIKE_U else TL.EMPTY
	if x < 0 or x >= w or y >= h:
		return TL.SOLID if y < h else TL.EMPTY
	if y < 0:
		return TL.EMPTY
	return grid[y * w + x]


func _is_block(k: int) -> bool:
	return k == TL.SOLID or k == TL.METAL or k == TL.ICE


func point_solid(p: Vector2) -> bool:
	var cx := int(floorf(p.x / T))
	var cy := int(floorf(p.y / T))
	if cy < 0 and cx >= 0 and cx < w:
		return false
	if _is_block(cell(cx, cy)):
		return true
	for o in solids:
		var r: Rect2 = o.solid_rect()
		if r.size.x > 0.0 and r.has_point(p):
			return true
	return false


## Solid rects overlapping r: [{r: Rect2, o: object or null, ice: bool}]
func solids_in(r: Rect2) -> Array:
	var out: Array = []
	var x0 := int(floorf(r.position.x / T))
	var x1 := int(floorf((r.end.x - 0.001) / T))
	var y0 := int(floorf(r.position.y / T))
	var y1 := int(floorf((r.end.y - 0.001) / T))
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			var k := cell(cx, cy)
			if _is_block(k):
				out.append({"r": Rect2(cx * T, cy * T, T, T), "o": null, "ice": k == TL.ICE})
	for o in solids:
		var sr: Rect2 = o.solid_rect()
		if sr.size.x > 0.0 and sr.intersects(r):
			out.append({"r": sr, "o": o, "ice": false})
	return out


## One-way surface the falling rect just crossed. Returns {top, p} or null.
func oneway_hit(r: Rect2, old_bottom: float):
	var bottom := r.end.y
	var y0 := int(floorf((old_bottom - 0.5) / T))
	var y1 := int(floorf(bottom / T))
	var x0 := int(floorf(r.position.x / T))
	var x1 := int(floorf((r.end.x - 0.001) / T))
	for cy in range(maxi(y0, 0), y1 + 1):
		var top := cy * T
		if old_bottom <= top + 0.5 and bottom >= top:
			for cx in range(x0, x1 + 1):
				if cell(cx, cy) == TL.ONEWAY:
					return {"top": top, "p": null}
	for p in platforms:
		var pr: Rect2 = p.top_rect()
		if r.end.x > pr.position.x and r.position.x < pr.end.x:
			var ptop := pr.position.y
			var prev_top: float = ptop - p.delta.y
			if old_bottom <= maxf(ptop, prev_top) + 1.0 and bottom >= ptop:
				return {"top": ptop, "p": p}
	return null


func oneway_below(r: Rect2):
	return oneway_hit(Rect2(r.position, r.size + Vector2(0, 2)), r.end.y)


func level_solids_empty(r: Rect2) -> bool:
	return solids_in(r).is_empty()


func hazard_at(r: Rect2) -> bool:
	var x0 := int(floorf(r.position.x / T))
	var x1 := int(floorf((r.end.x - 0.001) / T))
	var y0 := int(floorf(r.position.y / T))
	var y1 := int(floorf((r.end.y - 0.001) / T))
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			var k := cell(cx, cy)
			if k < TL.SPIKE_U:
				continue
			var hb := Rect2()
			var o := Vector2(cx * T, cy * T)
			if k == TL.SPIKE_U:
				hb = Rect2(o + Vector2(10, 40), Vector2(44, 24))
			elif k == TL.SPIKE_D:
				hb = Rect2(o + Vector2(10, 0), Vector2(44, 24))
			elif k == TL.SPIKE_R:
				hb = Rect2(o + Vector2(0, 10), Vector2(24, 44))
			elif k == TL.SPIKE_L:
				hb = Rect2(o + Vector2(40, 10), Vector2(24, 44))
			elif k == TL.LAVA:
				var top: bool = cell(cx, cy - 1) != TL.LAVA
				hb = Rect2(o + Vector2(0, 22 if top else 0), Vector2(64, 42 if top else 64))
			if hb.intersects(r):
				return true
	for hz in hazards:
		if hz.hits(r):
			return true
	for f in fireballs:
		if f.hits(r):
			return true
	return false


func spring_at(r: Rect2, vy: float):
	if vy < -100.0:
		return null
	for s in springs:
		if s.trigger_rect().intersects(r) and r.end.y < s.position.y + 20.0:
			return s
	return null


func player_rect() -> Rect2:
	return player.rect()


func player_pos() -> Vector2:
	return player.position


func player_alive() -> bool:
	return player.alive and state == "play"


func player_overlaps(r: Rect2) -> bool:
	return player.alive and player.rect().intersects(r)


func is_paused() -> bool:
	return _paused


func timer_running() -> bool:
	return _timer_on


func on_screen(p: Vector2, margin: float) -> bool:
	var vs := get_viewport_rect().size
	var r := Rect2(_cam_pos - vs * 0.5, vs).grow(margin)
	return r.has_point(p)


func spawn_fireball(pos: Vector2, vel: Vector2) -> void:
	var f := Ents.Fireball.new()
	f.level = self
	f.position = pos
	f.vel = vel
	f.z_index = 4
	add_child(f)
	fireballs.append(f)


func coin_taken(pos: Vector2) -> void:
	coins_got += 1
	Meta.on_coin()
	if power_x2 > 0.0:
		coins_got += 1
		Meta.on_coin()
	# quick pickups climb in pitch, like a little tune
	_coin_combo = mini(_coin_combo + 1, 12)
	_coin_combo_t = 0.45
	Sfx.play("tick", -6.0, 1.3 + float(_coin_combo) * 0.06)
	fx.sparkle(pos, Color(1.0, 0.85, 0.3))
	fx.sparkle(pos + Vector2(randf_range(-10, 10), randf_range(-10, 10)), Color(1.0, 0.95, 0.6))
	hud.on_coin()


func give_power(pw: String) -> void:
	match pw:
		"shield":
			power_shield = true
		"magnet":
			power_magnet = 14.0
		"x2":
			power_x2 = 14.0
	hud.on_power(pw)
	fx.ring(player.position, Color(1, 1, 1), 110.0)


## The gift-box shield takes one hit: Blip blinks for a moment and keeps going.
func shield_saves() -> bool:
	if _shield_inv > 0.0:
		return true
	if not power_shield:
		return false
	power_shield = false
	_shield_inv = 1.2
	player.bounce(700.0)
	fx.ring(player.position, Color(0.5, 0.85, 1.0), 140.0)
	fx.puff(player.position, 14, Color(0.6, 0.9, 1.0, 0.9))
	Sfx.play("crumble", -2.0, 1.4)
	Sfx.play("switch", -4.0, 1.4)
	_shake = 10.0
	_hitstop = 0.06
	Game.vibrate(120, 0.8)
	hud.on_power("shield_lost")
	return true


func magnet_extra() -> float:
	return 280.0 if power_magnet > 0.0 else 0.0


func star_taken(pos: Vector2) -> void:
	_star_this_life = true
	Sfx.play("star", -2.0)
	fx.ring(pos, Color(1.0, 0.9, 0.3), 80.0)
	for i in 10:
		fx.sparkle(pos + Vector2(randf_range(-26, 26), randf_range(-26, 26)), Color(1.0, 0.85, 0.2))
	hud.flash_star()
	Game.vibrate(40, 0.5)


# ------------------------------------------------------------------ loop

func _physics_process(dt: float) -> void:
	if _paused:
		return
	if _intro_t > 0.0:
		_intro_t -= dt
	elif hint_t > 0.0:
		hint_t -= dt
	if Input.is_action_just_pressed("pause") and state == "play" and not Game.is_changing():
		open_pause()
		return
	if _hitstop > 0.0:
		_hitstop -= dt
		return
	boss_win_t = maxf(0.0, boss_win_t - dt)
	if boss != null:
		boss_bar = move_toward(boss_bar, boss.health_frac(), dt * 0.8)
	if _slow > 0.0:
		_slow -= dt
		dt *= 0.3
	match state:
		"play":
			if Input.is_action_just_pressed("restart"):
				if mode != "story":
					restart_from_menu()
					return
				_respawn(false, true)
				return
			if boss_intro > 0.0:
				boss_intro -= dt
				player.frozen = boss_intro > 0.0
			elif not _timer_on and player.any_input():
				_timer_on = true
			if _timer_on:
				time += dt
			_tick_world(dt)
			player.tick(dt)
			if player.alive:
				best_x = maxf(best_x, player.position.x)
			_check_flags()
			if state == "play" and goal != null and player.alive and goal.trigger_rect().intersects(player.rect()):
				_on_clear()
		"dead":
			_tick_world(dt)
			_dead_t -= dt
			if _dead_t <= 0.0:
				if mode == "endless":
					_show_run_results(false)
				else:
					_respawn(false, false)
		"clear":
			_clear_t += dt
			_tick_world(dt * 0.25)
			if _clear_t > 1.2:
				_show_results()
		"results":
			_tick_world(dt)
	_update_camera(dt)


func _tick_world(dt: float) -> void:
	_cp_toast = maxf(0.0, _cp_toast - dt)
	power_magnet = maxf(0.0, power_magnet - dt)
	power_x2 = maxf(0.0, power_x2 - dt)
	_shield_inv = maxf(0.0, _shield_inv - dt)
	_coin_combo_t -= dt
	if _coin_combo_t <= 0.0:
		_coin_combo = 0
	for c in checkpoints:
		c.tick(dt)
	for cn in coins:
		cn.tick(dt)
	for p in platforms:
		p.tick(dt)
	for o in objects:
		if not (o in platforms):
			o.tick(dt)
	var i := 0
	while i < fireballs.size():
		var f = fireballs[i]
		f.tick(dt)
		if f.dead:
			f.queue_free()
			fireballs.remove_at(i)
		else:
			i += 1


func player_died() -> void:
	if state != "play":
		return
	state = "dead"
	deaths += 1
	Game.add_death()
	player.alive = false
	player.queue_redraw()
	_attempts.append([player.rec_pos, player.rec_frame, true])
	fx.death_effect(Game.death_fx(), player.position, player.vel)
	Meta.on_death()
	fx.corpse(player.position, Game.tex("chars/character_%s_hit" % player.skin()), player.facing)
	Sfx.play("death", -1.0, 1.0, 0.08)
	Sfx.play("splat", -3.0, 0.9, 0.1)
	_hitstop = 0.05
	_shake = 14.0
	_dead_t = 0.75
	hud.on_death()
	Game.vibrate(90, 0.6)


## full: back to the level start (first spawn, restart key, pause menu). Otherwise (after a
## death) Blip comes back at the last flag, the clock keeps running and a star taken before
## that flag stays taken.
func _respawn(first: bool, full: bool = true) -> void:
	if not first and state == "play" and player.alive:
		# manual restart: keep the attempt for the replay too
		_attempts.append([player.rec_pos, player.rec_frame, true])
	state = "play"
	if full or _cp < 0:
		# no flag yet: same as before, the level starts over
		_cp = -1
		_cp_star = false
		for c in checkpoints:
			c.reset()
		time = 0.0
		_timer_on = false
		_star_this_life = false
		if not first:
			power_shield = false
			power_magnet = 0.0
			power_x2 = 0.0
	else:
		_star_this_life = _cp_star
	for o in objects:
		o.reset()
	if _star_this_life:
		for st in stars:
			st.taken = true
			st.visible = false
	for f in fireballs:
		f.queue_free()
	fireballs.clear()
	if hint != "":
		hint_t = 6.0 if first else 3.5
	if boss != null:
		_boss_respawn(first, full)
	var at := spawn_pos
	if _cp >= 0:
		at = checkpoints[_cp].spawn_point()
	player.spawn(at)
	if not first:
		Sfx.play("portal", -12.0, 1.6)
	fx.ring(at, Color(1, 1, 1, 0.9), 70.0)
	fx.puff(at, 8, Color(1, 1, 1, 0.8))


func _boss_respawn(first: bool, full: bool) -> void:
	if first:
		_intro_t = 0.0
		boss_intro = boss.intro_len()
		boss_bar = 1.0
		player.frozen = true
		Sfx.play("cannon", -4.0, 0.5)
	elif full:
		if boss.defeated and goal != null:
			objects.erase(goal)
			goal.queue_free()
			goal = null
		boss.full_reset()
		boss_win_t = 0.0
		_slow = 0.0


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## Blip landed a hit on the boss: a short freeze, slow motion and a lot of noise.
func boss_hit(b, at: Vector2) -> void:
	_hitstop = 0.07
	_slow = 0.5
	_shake = 18.0
	fx.ring(at, Color(1, 1, 1), 150.0)
	fx.ring(at, Color(1.0, 0.85, 0.3), 100.0)
	for i in 14:
		fx.sparkle(at + Vector2(randf_range(-70, 70), randf_range(-40, 40)), Color(1.0, 0.9, 0.4))
	fx.puff(at, 10, Color(1, 1, 1, 0.9))
	Sfx.play("splat", 0.0, 0.7)
	Sfx.play("switch", -2.0, 0.8)
	if b.hp > 0:
		Sfx.play("star", -6.0, 0.7)
	Game.vibrate(250, 1.0)


## The boss is down: the crystal falls into the middle of the arena.
func boss_defeated(b) -> void:
	Meta.inc("bosses", 1)
	Meta.mission_event("boss", 1)
	Meta.season_xp(30)
	_slow = 1.0
	_shake = 24.0
	boss_win_t = 3.0
	Sfx.play("world_clear", -2.0)
	Game.vibrate(400, 1.0)
	call_deferred("_spawn_boss_goal", Vector2(width_px * 0.5, float(b.ground()) - 100.0))


func _spawn_boss_goal(p: Vector2) -> void:
	if goal != null or state != "play":
		return
	goal = Ents.Goal.new()
	_add_obj(goal, p, {"gem": world["gem"]})
	fx.ring(p, Color(1, 1, 1), 200.0)
	fx.ring(p, gem_color, 140.0)
	for i in 30:
		fx.sparkle(p + Vector2(randf_range(-90, 90), randf_range(-90, 90)), gem_color)
	Sfx.play("crystal", -2.0, 1.2)


func _check_flags() -> void:
	if not player.alive:
		return
	var r: Rect2 = player.rect()
	for i in checkpoints.size():
		var c = checkpoints[i]
		if not c.trigger_rect().intersects(r):
			continue
		if i == _cp:
			# came back through the current flag with the star: keep it from now on
			_cp_star = _cp_star or _star_this_life
			continue
		if c.active:
			continue  # an older flag, walking back past it does not move the respawn point
		_cp = i
		_cp_star = _star_this_life
		c.activate()
		if mode == "story":
			Game.set_resume(world_index, level_index, _cp)
		Meta.on_flag()
		_cp_toast = 1.6
		Game.vibrate(40, 0.4)
		Sfx.play("unlock", -6.0, 1.2)
		fx.ring(c.home, Color(0.45, 0.95, 0.55), 90.0)
		for k in 8:
			fx.sparkle(c.home + Vector2(randf_range(-30, 30), randf_range(-50, 10)), Color(0.6, 1.0, 0.6))


func checkpoint_toast() -> float:
	return _cp_toast


func _on_clear() -> void:
	state = "clear"
	_clear_t = 0.0
	player.frozen = true
	_attempts.append([player.rec_pos, player.rec_frame, false])
	goal.visible = false
	Sfx.play("crystal", 0.0)
	fx.ring(goal.position, Color(1, 1, 1), 160.0)
	fx.ring(goal.position, gem_color, 110.0)
	for i in 24:
		fx.sparkle(goal.position + Vector2(randf_range(-60, 60), randf_range(-60, 60)), gem_color)
	# party: confetti from the crystal and both bottom corners, crystals raining down
	var vs := get_viewport_rect().size
	var view := Rect2(_cam_pos - vs * 0.5, vs)
	fx.confetti(goal.position, 50)
	fx.confetti(Vector2(view.position.x, view.end.y), 34, -PI * 0.42, -PI * 0.22, 900.0, 1500.0)
	fx.confetti(view.end, 34, -PI * 0.78, -PI * 0.58, 900.0, 1500.0)
	fx.crystal_rain(view, gem_color, 22)
	Sfx.play("star", -8.0, 1.3)
	_shake = 8.0
	Game.vibrate(200, 0.5)


func _show_results() -> void:
	if mode != "story":
		_show_run_results(true)
		return
	state = "results"
	var stars_before := Game.total_stars()
	var res: Dictionary = Game.record_clear(world_index, level_index, time, deaths, _star_this_life)
	var nx := next_level()
	if nx.x >= 0:
		Game.set_resume(nx.x, nx.y, -1)
	res["unlocks"] = Meta.star_unlocks(stars_before, Game.total_stars())
	res["unlock_ids"] = Meta.star_unlock_ids(stars_before, Game.total_stars())
	var rk := Game.rank(time, float(data.get("par", 10.0)))
	res["boss"] = boss != null and bool(res.get("first", false))
	res["gold"] = Game.level_payout(coins_got, res, rk, deaths)
	var mres: Dictionary = Meta.on_level_clear(coins_got, _star_this_life, rk, deaths, bool(res.get("first", false)),
		world_index, level_index)
	res["chest"] = bool(mres.get("chest", false))
	Sfx.play("clear", -2.0)
	Sfx.duck(true)
	player.visible = false
	ghosts.start(_attempts)
	hud.visible = false
	touch.visible = false
	var r = ResultsScript.new()
	r.level = self
	r.info = {"time": time, "deaths": deaths, "star": _star_this_life, "par": float(data.get("par", 10.0)),
		"res": res, "best": float(Game.level_record(world_index, level_index).get("time", time)),
		"has_star": not stars.is_empty(), "attempts": _attempts.size()}
	add_child(r)


func next_level() -> Vector2i:
	var lv: Array = world["levels"]
	if level_index + 1 < lv.size():
		return Vector2i(world_index, level_index + 1)
	if world_index + 1 < Levels.WORLDS.size():
		return Vector2i(world_index + 1, 0)
	return Vector2i(-1, -1)


func open_pause() -> void:
	if _paused:
		return
	_paused = true
	Sfx.play("pause", -4.0)
	Sfx.duck(true)
	_pause_menu = PauseScript.new()
	_pause_menu.level = self
	add_child(_pause_menu)


func close_pause() -> void:
	_paused = false
	Sfx.duck(false)
	if _pause_menu:
		_pause_menu.queue_free()
		_pause_menu = null


func restart_from_menu() -> void:
	close_pause()
	if mode == "tower":
		Game.main.play_tower(tower_floor)
		return
	if mode != "story":
		Game.main.play_run(mode, run_seed if mode == "daily" else -1)
		return
	_respawn(false, true)


func _show_run_results(cleared: bool) -> void:
	state = "results"
	Sfx.duck(true)
	hud.visible = false
	touch.visible = false
	if cleared:
		Sfx.play("clear", -2.0)
	var r = RunResultsScript.new()
	r.level = self
	r.cleared = cleared
	add_child(r)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if state == "play" and Game.capture_dir == "":
			open_pause()


# ------------------------------------------------------------------ camera

func _cam_target(_snap: bool) -> Vector2:
	var vs := get_viewport_rect().size
	var p: Vector2 = player.position if state != "results" else _cam_pos
	var look := Vector2(_look_x, clampf(player.vel.y * 0.08, -40.0, 90.0))
	var t := p + look + Vector2(0, -30)
	var half := vs * 0.5
	var minx := half.x
	var maxx := width_px - half.x
	var miny := half.y - 128.0
	# extra ground below the level keeps the player above the thumbs on phones
	var maxy := height_px - half.y + (200.0 if Game.touch_enabled else 70.0)
	if maxx < minx:
		t.x = width_px * 0.5
	else:
		t.x = clampf(t.x, minx, maxx)
	if maxy < miny:
		t.y = maxy
	else:
		t.y = clampf(t.y, miny, maxy)
	if boss != null:
		# the whole arena height stays in view; during the entrance the camera looks at the boss
		t.y = float(boss.ground()) - half.y + (200.0 if Game.touch_enabled else 120.0)
		t.y = maxf(miny, minf(t.y, p.y + half.y - 150.0))  # Blip high up on a wall: look up
		if boss_intro > 0.0 and maxx >= minx:
			t.x = clampf(boss.home.x, minx, maxx)
	return t


func _update_camera(dt: float) -> void:
	# the look-ahead eases over slowly, so turning around does not swing the whole view
	var want := clampf(player.vel.x * 0.2, -110.0, 110.0)
	_look_x = move_toward(_look_x, want, dt * 260.0)
	if state != "results":
		var tgt := _cam_target(false)
		var k := 1.0 - exp(-dt * 7.0)
		_cam_pos = _cam_pos.lerp(tgt, k)
	var off := Vector2.ZERO
	if _shake > 0.0:
		off = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
		_shake = maxf(0.0, _shake - dt * 60.0)
	camera.position = (_cam_pos + off).round()
	bg.cam = _cam_pos

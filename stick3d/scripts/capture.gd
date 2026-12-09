extends Node
## Screenshot tour for CI (run with -- --capture=DIR): title, settings, then a walk through
## stage I (start, attacks, ravine, both arenas, shrine, wall climb, boss intro, phase 2, death of
## the boss, the clear card) and the pause menu. Errors show up in the log next to the shots.

const TitleScript = preload("res://scripts/title.gd")
const StageScript = preload("res://scripts/stage.gd")

var _n := 0
var st


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(Game.capture_dir)
	for a in OS.get_cmdline_user_args():
		if a == "--only=cinema":
			_cinema_tour.call_deferred()
			return
		if a == "--only=title":
			_title_tour.call_deferred()
			return
		if a == "--only=fight":
			_fight_tour.call_deferred()
			return
		if a == "--only=look":
			_look_tour.call_deferred()
			return
		if a == "--only=moves":
			_moves_tour.call_deferred()
			return
		if a == "--only=poses":
			_pose_sheet.call_deferred()
			return
		if a == "--only=lobby":
			_lobby_shot.call_deferred()
			return
		if a == "--only=duel":
			_duel_tour.call_deferred("watch")
			return
		if a == "--only=nethost":
			_duel_tour.call_deferred("host")
			return
		if a.begins_with("--only=netjoin="):
			_duel_tour.call_deferred("join", a.substr(15))
			return
		if a == "--only=clips":
			_pose_sheet.call_deferred("clips")
			return
		if a == "--only=hero":
			_hero_tour.call_deferred()
			return
		if a == "--only=ninja":
			_pose_sheet.call_deferred("ninja")
			return
		if a == "--only=saws":
			_saw_tour.call_deferred()
			return
		if a == "--only=stage2":
			_stage2_tour.call_deferred()
			return
		if a.begins_with("--only=chapter"):
			_chapter_tour.call_deferred(int(a.substr(14)))
			return
		if a == "--only=look2":
			_look2_tour.call_deferred()
			return
		if a == "--only=roster":
			_roster_tour.call_deferred()
			return
		if a == "--only=foes":
			_foes_tour.call_deferred()
			return
		if a == "--only=ninjamoves":
			_dojo_moves_tour.call_deferred()
			return
		if a.begins_with("--only=survival"):
			_survival_tour.call_deferred(int(a.substr(15)))
			return
		if a.begins_with("--only=coophost"):
			_coop_tour.call_deferred("host", a.substr(15))
			return
		if a == "--only=onlinequick":
			_coop_tour.call_deferred("online", "")
			return
		if a.begins_with("--only=onlinecode="):
			_coop_tour.call_deferred("code", a.substr(18))
			return
		if a.begins_with("--only=onlinejoin="):
			_coop_tour.call_deferred("codejoin", a.substr(18))
			return
		if a.begins_with("--only=coopjoin="):
			_coop_tour.call_deferred("join", a.substr(16))
			return
		if a == "--only=meta":
			_meta_tour.call_deferred()
			return
	_run.call_deferred()


func _wait(sec: float) -> void:
	var t := 0.0
	# counts game time in physics steps, so the tour is the same however slow the CI renderer is
	while t < sec:
		await get_tree().physics_frame
		t += 1.0 / float(Engine.physics_ticks_per_second)


func _shot(label: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_n += 1
	var p := "%s/%03d_%s.png" % [Game.capture_dir, _n, label]
	img.save_png(p)
	print("shot ", p, "  fps=", Engine.get_frames_per_second())


func _tap(action: String, hold: float = 0.06) -> void:
	Input.action_press(action)
	await _wait(hold)
	Input.action_release(action)


func _hold(action: String, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _tp(x: float, y: float) -> void:
	st.player.pos = Vector2(x, y)
	st.player.vel = Vector2.ZERO
	st.player.last_safe = st.player.pos
	st._cam_pos = Vector2(x + 1.5, y + st._cam_height())
	st._cam_y_anchor = y


func _run() -> void:
	var main = Game.main
	var title = TitleScript.new()
	main.set_screen_now(title)
	await _wait(2.2)
	await _shot("title")
	# clean backdrop for the store feature graphic: no menu, no logo
	title._ui.visible = false
	await _wait(0.1)
	await _shot("feature_bg")
	await _store_shots()

	st = StageScript.new()
	st.setup(0)
	st.auto_play = true
	main.set_screen_now(st)
	await _wait(1.6)
	await _shot("stage_banner")
	# run right and do the three-hit combo
	_hold("right", true)
	await _wait(0.5)
	await _shot("run")
	_hold("right", false)
	await _wait(0.2)
	await _tap("attack")
	await _wait(0.06)
	await _shot("jab")
	await _wait(0.12)
	await _tap("attack")
	await _wait(0.14)
	await _tap("attack")
	await _wait(0.1)
	await _shot("kick")
	# jump + double jump flip
	await _tap("jump", 0.2)
	await _wait(0.25)
	await _tap("jump", 0.1)
	await _wait(0.12)
	await _shot("double_jump")
	await _wait(0.8)
	# first bandit
	_tp(20.0, 0.0)
	await _wait(1.2)
	await _shot("bandit")
	for i in 6:
		await _tap("attack")
		await _wait(0.2)
	await _shot("bandit_fight")
	# dash
	_hold("right", true)
	await _tap("dash")
	await _wait(0.06)
	await _shot("dash")
	_hold("right", false)
	# the ravine on the bamboo platforms
	_tp(36.2, 0.5)
	await _wait(1.2)
	await _shot("ravine")
	_tp(41.5, 1.5)
	await _wait(1.0)
	await _tap("jump", 0.18)
	await _wait(0.3)
	_hold("down", true)
	await _tap("attack")
	await _wait(0.1)
	await _shot("pogo")
	_hold("down", false)
	await _wait(1.0)
	# arena 1
	_tp(64.0, 0.0)
	await _wait(0.5)
	_hold("right", true)
	await _wait(0.4)
	_hold("right", false)
	await _wait(1.6)
	await _shot("arena1_gates")
	for i in 10:
		await _tap("attack")
		await _wait(0.16)
	await _shot("arena1_fight")
	await _hold_up_attack()
	await _shot("up_strike")
	# chi palm
	st.player.chi = 9
	await _tap("chi", 0.05)
	await _wait(0.3)
	await _shot("palm_wave")
	await _wait(1.0)
	# meditation heal
	st.player.chi = 9
	st.player.hp = 2
	_hold("chi", true)
	await _wait(0.6)
	await _shot("heal")
	await _wait(0.6)
	_hold("chi", false)
	st._reset_arenas()
	# shrine two, the wall climb and arena 2
	_tp(104.0, 4.0)
	await _wait(1.4)
	await _shot("shrine2")
	_tp(116.6, 6.6)
	await _wait(1.0)
	await _shot("wall_climb")
	_tp(127.0, 8.0)
	await _wait(1.2)
	await _shot("lantern")
	_tp(139.0, 4.0)
	_hold("right", true)
	await _wait(0.3)
	_hold("right", false)
	await _wait(2.0)
	await _shot("arena2")
	st._reset_arenas()
	# boss
	_tp(166.0, 1.0)
	_hold("right", true)
	await _wait(0.4)
	_hold("right", false)
	await _wait(1.0)
	await _shot("boss_drop")
	await _wait(1.4)
	await _shot("boss_banner")
	await _wait(2.0)
	for i in 12:
		await _tap("attack")
		await _wait(0.18)
	await _shot("boss_fight")
	await _wait(1.0)
	await _shot("boss_fight2")
	if st.boss != null and is_instance_valid(st.boss):
		st.boss.hp = st.boss.max_hp / 2 + 1
		_tp(st.boss.pos.x - 1.6, st.boss.pos.y)
		st.player.facing = 1.0
		for i in 4:
			await _tap("attack")
			await _wait(0.16)
		await _wait(1.0)
		await _shot("boss_phase2")
		await _wait(2.5)
		await _shot("boss_phase2_b")
		st.boss.hp = 1
		_tp(st.boss.pos.x - 1.4 * st.boss.facing, st.boss.pos.y)
		for i in 6:
			st.player.facing = signf(st.boss.pos.x - st.player.pos.x)
			await _tap("attack")
			await _wait(0.16)
		await _wait(0.6)
		await _shot("boss_defeated")
		await _wait(3.0)
		await _shot("exit_open")
	print("boss_state=", st.boss_state)
	_tp(200.5, 1.0)
	_hold("right", true)
	await _wait(1.0)
	_hold("right", false)
	await _wait(1.6)
	await _shot("stage_clear")

	# pause menu on a fresh stage
	st = StageScript.new()
	st.setup(0)
	main.set_screen_now(st)
	await _wait(1.0)
	st.toggle_pause()
	await _wait(0.4)
	await _shot("pause")
	print("capture done")
	get_tree().quit()


## Clean moments for the Play Store listing: no damage taken, strikes caught while active.
func _store_shots() -> void:
	var main = Game.main
	st = StageScript.new()
	st.setup(0)
	st.auto_play = true
	main.set_screen_now(st)
	await _wait(4.5)  # let the stage banner fade
	var keep_steps := Engine.max_physics_steps_per_frame
	Engine.max_physics_steps_per_frame = 3
	# 1: the combo against the first bandit
	_tp(21.6, 0.0)
	st.player.invuln = 999.0
	st.player.facing = 1.0
	await _wait(1.2)
	st.player.facing = 1.0
	st.player._begin_attack("kick")
	await _wait(0.13)
	await _shot("store_1_kick")
	await _wait(0.6)
	st.player.facing = 1.0
	st.player._begin_attack("jab")
	await _wait(0.08)
	await _shot("store_2_jab")
	# 2: leaping across the thorn ravine towards a lantern spirit
	_tp(40.8, 1.5)
	st.player.invuln = 999.0
	st.player.facing = 1.0
	await _wait(1.0)
	st.player.vel = Vector2(5.0, 12.0)
	await _wait(0.3)
	st.player._begin_attack("air")
	await _wait(0.08)
	await _shot("store_3_ravine")
	# 3: arena: palm wave through the bandits
	_tp(64.0, 0.0)
	await _wait(0.3)
	_hold("right", true)
	await _wait(0.35)
	_hold("right", false)
	st.player.invuln = 999.0
	await _wait(2.4)
	var near = null
	for e in st.enemies:
		if e.alive and (near == null or absf(e.pos.x - st.player.pos.x) < absf(near.pos.x - st.player.pos.x)):
			near = e
	if near != null:
		st.player.facing = signf(near.pos.x - st.player.pos.x)
	st.player.chi = 9
	await _tap("chi", 0.03)
	await _wait(0.3)
	await _shot("store_4_palm")
	st._reset_arenas()
	# 4: the boss
	print("store boss: alive=", st.player.alive, " pos=", st.player.pos, " state=", st.boss_state)
	st.player.hp = st.player.max_hp
	_tp(166.0, 1.0)
	_hold("right", true)
	await _wait(0.4)
	_hold("right", false)
	st.player.invuln = 999.0
	var waited := 0.0
	while st.boss_state != "fight" and waited < 10.0:
		await _wait(0.25)
		waited += 0.25
		if st.boss_state == "wait" and waited > 1.0:
			_tp(169.5, 1.0)
	print("store boss: state=", st.boss_state, " waited=", waited, " pos=", st.player.pos)
	await _wait(0.6)
	if st.boss != null and is_instance_valid(st.boss):
		var b = st.boss
		_tp(b.pos.x - 2.6, b.pos.y)
		st.player.invuln = 999.0
		st.player.facing = 1.0
		await _wait(0.05)
		st.player._begin_attack("kick")
		await _wait(0.13)
		await _shot("store_5_boss")
		b.hp = b.max_hp / 2 + 1
		_tp(b.pos.x - 1.5 * b.facing, b.pos.y)
		st.player.facing = signf(b.pos.x - st.player.pos.x)
		st.player._begin_attack("kick")
		await _wait(1.3)
		await _shot("store_6_boss_rage")
	Engine.max_physics_steps_per_frame = keep_steps


func _hold_up_attack() -> void:
	_hold("up", true)
	await _tap("attack")
	await _wait(0.08)
	_hold("up", false)


# ---------------------------------------------------------------- cinematic moments

func _title_tour() -> void:
	var t = TitleScript.new()
	Game.main.set_screen_now(t)
	await _wait(0.6)
	await _shot("title_reveal")
	await _wait(2.6)
	await _shot("title")
	await _wait(4.0)
	await _shot("title_kata")
	t._on_menu(0)
	await _wait(0.35)
	await _shot("title_start")
	await _wait(1.0)
	get_tree().quit()


## Combos on a bandit: hit reactions, a launch, the knockdown and getting up.
func _fight_tour() -> void:
	_cine_stage()
	st.auto_play = false
	st.cinema.enabled = false
	await _wait(3.2)
	var b = _near_enemy()
	if b == null:
		get_tree().quit()
		return
	b.hp = 99
	st.player.max_hp = 99
	st.player.hp = 99
	st.player.invuln = 0.0
	_tp(b.pos.x - 1.2, b.pos.y)
	st.player.facing = 1.0
	await _wait(0.2)
	for i in 3:
		await _tap("attack")
		await _wait(0.12)
		await _shot("fight_combo_%d" % i)
		await _wait(0.1)
	await _wait(0.6)
	_tp(b.pos.x - 1.0, b.pos.y)
	st.player.facing = signf(b.pos.x - st.player.pos.x)
	b.end_attack()
	b._go("idle")
	b.cd = 3.0
	b.take_hit(1, Vector2(1.5 * st.player.facing, 9.0), {"atk": "up", "dir": st.player.facing})
	for i in 6:
		await _wait(0.15)
		await _shot("fight_launch_%d" % i)
	await _wait(1.0)
	b.hp = 1
	_tp(b.pos.x - 1.2 * st.player.facing, b.pos.y)
	await _tap("attack")
	for i in 4:
		await _wait(0.15)
		await _shot("fight_kill_%d" % i)
	await _wait(1.0)
	get_tree().quit()


## A few places of stage I, for judging the look quickly.
func _look_tour() -> void:
	_cine_stage()
	st.cinema.enabled = false
	await _wait(3.2)
	st.player.invuln = 999.0
	await _shot("look_start")
	for p in [[22.0, 0.0, "bamboo"], [43.0, 1.5, "ravine"], [72.0, 0.0, "arena"], [124.0, 4.0, "wall"], [160.0, 1.0, "boss_gate"]]:
		_tp(p[0], p[1])
		await _wait(1.0)
		await _shot("look_" + String(p[2]))
	get_tree().quit()


## Jumps, flips and leaps in play, for checking motion in the film.
func _moves_tour() -> void:
	_cine_stage()
	st.auto_play = false
	st.cinema.enabled = false
	await _wait(3.5)
	st.player.invuln = 0.0
	_tp(4.0, 0.0)
	await _wait(0.6)
	await _tap("jump", 0.25)
	await _wait(0.3)
	await _shot("mv_jump_up")
	await _wait(0.25)
	await _shot("mv_jump_down")
	await _wait(0.8)
	await _tap("jump", 0.2)
	await _wait(0.25)
	await _tap("jump", 0.1)
	for i in 4:
		await _wait(0.1)
		await _shot("mv_flip_%d" % i)
	await _wait(0.8)
	_hold("right", true)
	await _wait(0.7)
	await _tap("jump", 0.25)
	await _wait(0.2)
	await _shot("mv_leap_a")
	await _wait(0.3)
	await _shot("mv_leap_b")
	await _wait(0.6)
	_hold("right", false)
	await _wait(0.8)
	await _shot("mv_idle")
	st.cinema.enabled = true
	st.cinema.force = true
	await _tap("jump", 0.2)
	await _wait(0.2)
	await _tap("jump", 0.1)
	for i in 5:
		await _wait(0.12)
		await _shot("mv_tornado_%d" % i)
	await _wait(1.5)
	get_tree().quit()


## Close-ups of the hero's every move, the camera pulled in.
func _hero_tour() -> void:
	_cine_stage()
	st.auto_play = true
	st.cinema.enabled = false
	st.cam_zoom = 0.62
	await _wait(3.2)
	_tp(2.0, 0.0)
	await _wait(1.2)
	await _hshot("h_idle_a")
	await _wait(0.5)
	await _hshot("h_idle_b")
	_hold("right", true)
	for i in 4:
		await _wait(0.07 if i > 0 else 0.45)
		await _hshot("h_run_%d" % i)
	_hold("right", false)
	_hold("left", true)
	await _wait(0.08)
	await _hshot("h_skid")
	_hold("left", false)
	await _wait(0.8)
	_tp(3.0, 0.0)
	await _wait(0.5)
	await _tap("jump", 0.25)
	await _wait(0.12)
	await _hshot("h_jump_rise")
	await _wait(0.25)
	await _hshot("h_jump_top")
	await _wait(0.2)
	await _hshot("h_jump_fall")
	await _wait(0.8)
	_tp(3.0, 0.0)
	await _wait(0.4)
	await _tap("jump", 0.2)
	await _wait(0.2)
	await _tap("jump", 0.1)
	for i in 4:
		await _wait(0.09)
		await _hshot("h_flip_%d" % i)
	await _wait(0.9)
	_tp(17.0, 0.0)
	await _wait(0.8)
	for nm in ["a", "b", "c"]:
		await _tap("attack")
		await _wait(0.07)
		await _hshot("h_slash_%s_hit" % nm)
		await _wait(0.12)
		await _hshot("h_slash_%s_follow" % nm)
		await _wait(0.06)
	await _wait(0.8)
	await _tap("dash")
	await _wait(0.06)
	await _hshot("h_dash")
	await _wait(0.8)
	await _tap("jump", 0.2)
	await _wait(0.2)
	await _tap("attack")
	await _wait(0.07)
	await _hshot("h_air_slash")
	await _wait(1.0)
	get_tree().quit()


func _hshot(label: String) -> void:
	var c: Vector2 = st.player.center()
	var sp: Vector2 = st.cam.unproject_position(Vector3(c.x, c.y, 0))
	await _shot(label)
	print("HPOS %s %d %d  clip=%s t=%.2f state=%s floor=%s vy=%.1f" % [label, int(sp.x), int(sp.y), st.player.rig.clip,
		st.player.rig.clip_t, st.player.state, str(st.player.on_floor), st.player.vel.y])


func _lobby_shot() -> void:
	var l = load("res://scripts/lobby.gd").new()
	Game.main.set_screen_now(l)
	await _wait(0.5)
	await _shot("lobby")
	l._host()
	await _wait(0.5)
	await _shot("lobby_host")
	Net.remote_look = {"name": "Misafir"}
	l._show_pick()
	await _wait(0.3)
	await _shot("lobby_pick")
	l._coop_mode = "story"
	l._show_chapters()
	await _wait(0.3)
	await _shot("lobby_chapters")
	Net.stop()
	l._show_online()
	await _wait(0.3)
	await _shot("lobby_online")
	l._code = "KRTA"
	l._state = "code_host"
	await _wait(0.3)
	await _shot("lobby_code")
	get_tree().quit()


## Duel tours. watch: the computer against itself. host / join: two copies of the game on one
## machine linked over the loopback, both steered by the computer, to check the lockstep.
func _duel_tour(kind: String, ip: String = "") -> void:
	if kind == "watch":
		Game.main.set_screen_now(Game.main.make_duel({"mode": "watch", "seed": 5, "arena": 0}))
		for i in 14:
			await _wait(2.0)
			await _shot("duel_%02d" % i)
		get_tree().quit()
		return
	if kind == "host":
		Net.host()
	else:
		Net.join(ip)
	var t := 0.0
	var started := false
	var opts := {}
	var on_msg := func(msg: Array) -> void:
		if int(msg[0]) == Net.HELLO and Net.role == "host":
			Net.remote_look = msg[2]
			opts.merge({"mode": "net", "host": true, "seed": 77, "delay": 3, "arena": 1, "epoch": 1, "look": [Net.remote_look_mine(), msg[2]]})
			Net.send([Net.START, 1, 77, 3, 1, Net.remote_look_mine()])
		elif int(msg[0]) == Net.START and Net.role == "client":
			opts.merge({"mode": "net", "host": false, "seed": int(msg[2]), "delay": int(msg[3]), "arena": int(msg[4]), "epoch": 1, "look": [msg[5], Net.remote_look_mine()]})
	Net.got.connect(on_msg)
	while opts.is_empty() and t < 20.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	Net.got.disconnect(on_msg)
	if opts.is_empty():
		print("net tour: no link")
		get_tree().quit()
		return
	var d = Game.main.make_duel(opts)
	d.bot_controls = true
	Game.main.set_screen_now(d)
	for i in 8:
		await _wait(3.0)
		await _shot("net_%s_%02d" % [kind, i])
		print("net tour %s: step %d  hp %d/%d  wins %s  desyncs %d" % [kind, d._tick, d.fighters[0].hp, d.fighters[1].hp, str(d.wins), d._desyncs])
	Net.stop()
	get_tree().quit()


func _pose_sheet(mode: String = "poses") -> void:
	var g = load("res://scripts/posegallery.gd").new()
	g.mode = mode
	Game.main.set_screen_now(g)
	await _wait(0.2)
	if mode == "clips" or mode == "ninja":
		# close-ups, a row at a time, from the game camera's height and a little to the side
		var names: Array = g.NINJA_ROWS if mode == "ninja" else g.CLIP_ROWS
		var only_row := OS.get_environment("ROWS")
		for ri in names.size():
			if only_row != "" and not (String(names[ri]) in only_row.split(",")):
				continue
			g.cam.projection = Camera3D.PROJECTION_PERSPECTIVE
			g.cam.fov = 30.0
			g.cam.position = Vector3(6.9, -ri * 2.6 + 0.2, 13.0)
			g.cam.rotation_degrees = Vector3(-4.0, 0.0, 0.0)
			await _wait(0.05)
			await _shot("clip_" + String(names[ri]))
		get_tree().quit()
		return
	await _shot("poses_side")
	for c in g.get_children():
		if c is Node3D and c.has_method("snap_pose"):
			c.rotation.y = deg_to_rad(-40.0)
	await _wait(0.1)
	await _shot("poses_34")
	get_tree().quit()


func _cine_stage() -> void:
	st = StageScript.new()
	st.setup(0)
	st.auto_play = true
	st.cinema_test = true
	Game.main.set_screen_now(st)


func _near_enemy():
	var near = null
	for e in st.enemies:
		if e.alive and e.ai != "spawn" and (near == null or absf(e.pos.x - st.player.pos.x) < absf(near.pos.x - st.player.pos.x)):
			near = e
	return near


## Every cinematic moment once, for screenshots and the preview film.
func _cinema_tour() -> void:
	_cine_stage()
	st.cinema.force = true
	# the opening shot
	await _wait(0.5)
	await _shot("cine_intro_a")
	await _wait(1.0)
	await _shot("cine_intro_b")
	await _wait(2.6)
	# a flip next to the first bandit
	_tp(17.5, 0.0)
	st.player.invuln = 999.0
	st.player.facing = 1.0
	await _wait(0.6)
	_hold("right", true)
	await _tap("jump", 0.2)
	await _wait(0.2)
	await _tap("jump", 0.1)
	_hold("right", false)
	await _wait(0.35)
	await _shot("cine_flip_a")
	await _wait(0.4)
	await _shot("cine_flip_b")
	await _wait(1.6)
	# a finishing kick on the bandit
	var b = _near_enemy()
	if b != null:
		_tp(b.pos.x - 1.3, b.pos.y)
		st.player.facing = 1.0
		st.player.invuln = 999.0
		await _wait(0.3)
		b.hp = 1
		st.player.facing = signf(b.pos.x - st.player.pos.x)
		st.player._begin_attack("kick")
		await _wait(0.3)
		await _shot("cine_kill_a")
		await _wait(0.4)
		await _shot("cine_kill_b")
		await _wait(1.6)
	# a long drop: three-point landing
	st.player.invuln = 0.0  # no blinking for this shot
	_tp(24.0, 9.0)
	var fall := 0.0
	while not st.player._land_hero and fall < 2.5:
		await _wait(0.05)
		fall += 0.05
	print("hero landing: ", st.player._land_hero, " after ", fall)
	await _wait(0.12)
	await _shot("cine_hero_land")
	await _wait(1.0)
	# arena: the last enemy of the last wave
	_tp(64.0, 0.0)
	st.player.invuln = 999.0
	_hold("right", true)
	await _wait(0.35)
	_hold("right", false)
	var guard := 0
	while guard < 60:
		guard += 1
		await _wait(0.3)
		var ar: Dictionary = st.arenas[0]
		if ar["state"] == "done":
			break
		var alive: Array = []
		for e in ar["alive"]:
			if is_instance_valid(e) and e.alive and e.ai != "spawn":
				alive.append(e)
		if alive.is_empty():
			continue
		var last := int(ar["wave"]) >= (ar["def"]["waves"] as Array).size()
		if last and alive.size() == 1:
			var e1 = alive[0]
			_tp(e1.pos.x - 1.3, e1.pos.y)
			st.player.invuln = 999.0
			await _wait(0.15)
			e1.hp = 1
			st.player.facing = signf(e1.pos.x - st.player.pos.x)
			st.player._begin_attack("kick")
			await _wait(0.25)
			await _shot("cine_last_a")
			await _wait(0.5)
			await _shot("cine_last_b")
			await _wait(2.0)
			break
		for i in alive.size() - (1 if last else 0):
			alive[i].take_hit(99, Vector2(3, 3), {"dir": 1.0})
	# a perfect dodge
	st._reset_arenas()
	_tp(70.0, 0.0)
	st.player.facing = 1.0
	await _wait(0.3)
	_hold("right", true)
	await _tap("dash")
	st._perfect_dodge()
	_hold("right", false)
	await _wait(0.25)
	await _shot("cine_dodge")
	await _wait(1.8)
	# meditation
	st.player.chi = 9
	st.player.hp = 2
	_hold("chi", true)
	await _wait(0.8)
	await _shot("cine_heal")
	await _wait(0.4)
	_hold("chi", false)
	await _wait(1.0)
	# the boss
	st.player.hp = st.player.max_hp
	_tp(166.0, 1.0)
	_hold("right", true)
	await _wait(0.4)
	_hold("right", false)
	st.player.invuln = 999.0
	var waited := 0.0
	var shot_drop := false
	while st.boss_state != "fight" and waited < 12.0:
		await _wait(0.1)
		waited += 0.1
		if st.boss_state == "wait" and waited > 1.0:
			_tp(169.5, 1.0)
		if st.boss_state == "intro" and st.cinema.active() and not shot_drop:
			shot_drop = true
			await _wait(0.3)
			await _shot("cine_boss_intro")
	await _wait(0.8)
	if st.boss != null and is_instance_valid(st.boss):
		var bo = st.boss
		bo.hp = bo.max_hp / 2 + 1
		_tp(bo.pos.x - 1.5 * bo.facing, bo.pos.y)
		st.player.facing = signf(bo.pos.x - st.player.pos.x)
		st.player._begin_attack("kick")
		await _wait(0.5)
		await _shot("cine_boss_rage")
		await _wait(2.5)
		bo.hp = 1
		_tp(bo.pos.x - 1.4 * bo.facing, bo.pos.y)
		st.player.facing = signf(bo.pos.x - st.player.pos.x)
		st.player._begin_attack("kick")
		await _wait(0.12)
		if bo.alive:
			# the boss may have jumped away: land the blow for the tour
			st._player_hits(bo, bo.center())
		await _wait(0.3)
		await _shot("cine_boss_death_a")
		await _wait(1.2)
		await _shot("cine_boss_death_b")
		await _wait(3.0)
	# and a fall in battle
	st.auto_play = false
	st.player.invuln = 0.0
	st.player.hp = 1
	st.player.take_hit(1, Vector2(-5, 6), {"dir": -1.0})
	await _wait(0.8)
	await _shot("cine_death")
	await _wait(1.0)
	print("capture done")
	get_tree().quit()


# ---------------------------------------------------------------- chapter II and the saga screens

## Chapter II: the maple temple, spearmen and archers, both arenas and every move of the Lotus.
func _saw_tour() -> void:
	st = StageScript.new()
	st.setup(0)
	st.auto_play = true
	Game.main.set_screen_now(st)
	await _wait(1.0)
	_tp(36.3, 0.5)
	await _wait(0.9)
	await _shot("saw_ravine_a")
	await _wait(0.6)
	await _shot("saw_ravine_b")
	_tp(105.0, 4.0)
	await _wait(1.0)
	await _shot("saw_ground")
	print("hp after saws ", st.player.hp)
	get_tree().quit()


func _stage2_tour() -> void:
	st = StageScript.new()
	st.setup(1)
	st.auto_play = true
	Game.main.set_screen_now(st)
	await _wait(1.8)
	await _shot("s2_banner")
	await _wait(1.6)
	await _shot("s2_start")
	_tp(19.0, 0.0)
	await _wait(1.0)
	await _shot("s2_spear_idle")
	await _wait(1.2)
	await _shot("s2_spear_attack")
	for i in 8:
		await _tap("attack")
		await _wait(0.18)
	await _wait(0.4)
	await _shot("s2_coins")
	await _wait(1.2)
	await _shot("s2_coins_collected")
	print("gold_run=", st.gold_run, " gold=", Meta.gold())
	_tp(38.0, 2.4)
	await _wait(1.0)
	await _shot("s2_steps")
	_tp(83.0, 5.6)
	await _wait(1.0)
	await _shot("s2_leaf_bridge")
	_tp(110.0, 3.6)
	await _wait(1.6)
	await _shot("s2_archer")
	await _wait(0.8)
	await _shot("s2_arrow")
	# arena 1 with its archer and spearman
	_tp(50.0, 3.6)
	await _wait(2.0)
	await _shot("s2_arena1")
	await _wait(2.0)
	await _shot("s2_arena1_b")
	st._reset_arenas()
	_tp(140.0, 6.4)
	await _wait(1.0)
	await _shot("s2_cliff")
	_tp(152.0, 9.0)
	await _wait(2.5)
	await _shot("s2_arena2")
	st._reset_arenas()
	# the Crimson Lotus
	_tp(196.0, 1.0)
	_hold("right", true)
	await _wait(0.5)
	_hold("right", false)
	await _wait(1.2)
	await _shot("lotus_drop")
	await _wait(1.2)
	await _shot("lotus_banner")
	await _wait(2.4)
	var b = st.boss
	if b != null and is_instance_valid(b):
		for mv in ["dash", "fan", "dive", "combo"]:
			_tp(b.pos.x - 5.0 * b.facing, b.pos.y)
			b.cd = 99.0
			b._go("chase")
			await _wait(0.3)
			b.move_plan = mv
			b._combo_left = 3
			b._dash_left = 0
			b._fired = false
			b._go("wind")
			b.rig.glow(1.0)
			await _wait(0.4)
			await _shot("lotus_%s_wind" % mv)
			await _wait(0.35)
			await _shot("lotus_%s" % mv)
			await _wait(0.4)
			await _shot("lotus_%s_b" % mv)
			await _wait(1.2)
		b.cd = 0.5
		b.hp = b.max_hp / 2 + 1
		_tp(b.pos.x - 1.6 * b.facing, b.pos.y)
		st.player.facing = signf(b.pos.x - st.player.pos.x)
		for i in 3:
			await _tap("attack")
			await _wait(0.16)
		await _wait(0.8)
		await _shot("lotus_rage")
		await _wait(1.0)
		await _shot("lotus_petals")
		await _wait(3.0)
		await _shot("lotus_phase2")
		b.hp = 1
		_tp(b.pos.x - 1.4 * b.facing, b.pos.y)
		for i in 6:
			st.player.facing = signf(b.pos.x - st.player.pos.x)
			await _tap("attack")
			await _wait(0.16)
		await _wait(0.8)
		await _shot("lotus_defeated")
		await _wait(3.2)
		await _shot("lotus_coins")
	print("boss_state=", st.boss_state, " gold=", Meta.gold())
	_tp(227.0, 1.0)
	_hold("right", true)
	await _wait(1.0)
	_hold("right", false)
	await _wait(1.2)
	await _shot("s2_clear_a")
	await _wait(2.0)
	await _shot("s2_clear")
	print("capture done")
	get_tree().quit()


## Chapters III to V: the way through, the new foes in action and every move of the boss.
const BOSS_MOVES := {"frost": ["spikes", "icicles", "slide", "palm"], "storm": ["bolts", "spin", "thrust", "leap"],
	"emperor": ["combo", "crescent", "blink", "clones"]}


func _chapter_tour(idx: int) -> void:
	st = StageScript.new()
	st.setup(idx)
	st.auto_play = true
	Game.main.set_screen_now(st)
	var d: Dictionary = st.data
	var tag := "c%d" % (idx + 1)
	await _wait(1.8)
	await _shot(tag + "_banner")
	await _wait(1.4)
	await _shot(tag + "_start")
	# the placed foes, each met face to face for a moment
	for ed in d["enemies"]:
		if String(ed[0]) in ["shade", "monk"]:
			_tp(float(ed[1]) - 4.0, float(ed[2]))
			st.player.facing = 1.0
			await _wait(1.3)
			await _shot("%s_%s_%d" % [tag, ed[0], int(ed[1])])
			await _wait(0.5)
			await _shot("%s_%s_%d_b" % [tag, ed[0], int(ed[1])])
	for x in [40.0, 82.0, 100.0, 140.0, 170.0]:
		var gy: float = st.world.ground_below(x, 20.0)
		_tp(x, gy)
		await _wait(0.8)
		await _shot("%s_x%d" % [tag, int(x)])
	st._reset_arenas()
	var ar: Dictionary = d["arenas"][0]
	_tp(float(ar["at"]) + 1.0, float(ar["y"]))
	await _wait(2.4)
	await _shot(tag + "_arena1")
	await _wait(1.0)
	await _shot(tag + "_arena1_b")
	st._reset_arenas()
	var bd: Dictionary = d["boss"]
	_tp(float(bd["at"]) - 2.0, float(bd["y"]))
	_hold("right", true)
	await _wait(0.5)
	_hold("right", false)
	await _wait(1.2)
	await _shot(tag + "_boss_drop")
	await _wait(1.4)
	await _shot(tag + "_boss_banner")
	await _wait(2.2)
	var b = st.boss
	if b != null and is_instance_valid(b):
		st.player.hp = 99
		for pass_i in 2:
			for mv in BOSS_MOVES.get(b.kind, []):
				_tp(clampf(b.pos.x - 4.0 * b.facing, st.arena_x0 + 1.0, st.arena_x1 - 1.0), b.pos.y)
				b.cd = 99.0
				b._go("chase")
				await _wait(0.3)
				b._plan(st.player, 3.0)
				b.move_plan = mv
				b._fired = false
				b._go("wind")
				b.rig.glow(1.0)
				await _wait(0.35)
				await _shot("%s_%s_wind%s" % [tag, mv, "_p2" if pass_i == 1 else ""])
				await _wait(0.35)
				await _shot("%s_%s%s" % [tag, mv, "_p2" if pass_i == 1 else ""])
				await _wait(0.45)
				await _shot("%s_%s_b%s" % [tag, mv, "_p2" if pass_i == 1 else ""])
				await _wait(1.3)
				st.player.hp = 99
			if pass_i == 0:
				b.cd = 0.5
				b.hp = b.max_hp / 2 + 1
				_tp(b.pos.x - 1.6 * b.facing, b.pos.y)
				st.player.facing = signf(b.pos.x - st.player.pos.x)
				for i in 3:
					await _tap("attack")
					await _wait(0.16)
				await _wait(0.7)
				await _shot(tag + "_rage")
				await _wait(1.0)
				await _shot(tag + "_rage_b")
				await _wait(2.0)
		b.hp = 1
		b._show(true)
		b._go("chase")
		_tp(b.pos.x - 1.4 * b.facing, b.pos.y)
		for i in 6:
			st.player.facing = signf(b.pos.x - st.player.pos.x)
			await _tap("attack")
			await _wait(0.16)
		await _wait(0.8)
		await _shot(tag + "_defeated")
		await _wait(3.2)
		await _shot(tag + "_coins")
	print("boss_state=", st.boss_state, " hp=", st.player.hp)
	var ex: Array = d["exit"]
	_tp(float(ex[0]) - 2.0, float(ex[1]))
	_hold("right", true)
	await _wait(1.0)
	_hold("right", false)
	await _wait(3.0)
	await _shot(tag + "_clear")
	print("capture done")
	get_tree().quit()


## The moves learnt in the Dojo: wall run, Eagle Dive and air shuriken.
func _dojo_moves_tour() -> void:
	for id in ["star", "wallrun", "dive"]:
		Meta._s("dojo", id, 1)
	st = StageScript.new()
	st.setup(0)
	st.auto_play = true
	Game.main.set_screen_now(st)
	await _wait(2.0)
	# wall run up the lone wall
	_tp(115.5, 4.0)
	await _wait(0.4)
	_hold("right", true)
	await _tap("jump", 0.12)
	for i in 6:
		await _wait(0.08)
		await _shot("mv_wallrun_%d" % i)
	_hold("right", false)
	print("wallrun y=", st.player.pos.y, " running=", st.player.wallrunning)
	# eagle dive onto a bandit
	_tp(18.0, 0.0)
	await _wait(0.3)
	await _tap("jump", 0.2)
	await _wait(0.3)
	_hold("down", true)
	await _tap("dash")
	_hold("down", false)
	for i in 4:
		await _wait(0.07)
		await _shot("mv_dive_%d" % i)
	await _wait(0.4)
	await _shot("mv_dive_land")
	# shuriken from the air
	st._reset_arenas()
	_tp(62.0, 0.0)
	st.player.chi = 9
	await _wait(1.6)
	await _tap("jump", 0.2)
	await _wait(0.15)
	await _tap("chi", 0.05)
	for i in 4:
		await _wait(0.07)
		await _shot("mv_star_%d" % i)
	print("chi after stars=", st.player.chi, " stat=", Meta.stat("stars_thrown"))
	print("capture done")
	get_tree().quit()


## The title with its daily scroll, the Saga Map and the Dojo.
func _meta_tour() -> void:
	Meta.add_gold(800)
	var t = TitleScript.new()
	Game.main.set_screen_now(t)
	await _wait(2.6)
	await _shot("meta_title")
	t._open_daily()
	await _wait(0.6)
	await _shot("meta_daily")
	t._on_daily(0)
	await _wait(0.6)
	await _shot("meta_daily_claimed")
	t._close_daily()
	Game.main.set_screen_now(load("res://scripts/map.gd").new())
	await _wait(1.0)
	await _shot("meta_map")
	var m = Game.main.screen
	m._select(1)
	await _wait(0.5)
	await _shot("meta_map_2")
	m._select(3)
	await _wait(0.5)
	await _shot("meta_map_soon")
	var d = load("res://scripts/dojo.gd").new()
	Game.main.set_screen_now(d)
	await _wait(1.0)
	await _shot("meta_dojo")
	d._act()
	await _wait(0.4)
	await _shot("meta_dojo_bought")
	d._set_tab(1)
	d._set_sel(2)
	await _wait(0.6)
	await _shot("meta_dojo_scarf")
	d._set_tab(2)
	d._set_sel(1)
	await _wait(0.6)
	await _shot("meta_dojo_mask")
	d._set_tab(0)
	d._set_sel(5)
	await _wait(0.5)
	await _shot("meta_dojo_moves")
	# the Way: belt, quests, achievements
	Meta.track("kills", 130)
	Meta.track("dodges", 7)
	Meta.track("boss_tao")
	var w = load("res://scripts/path.gd").new()
	Game.main.set_screen_now(w)
	await _wait(0.8)
	await _shot("meta_path")
	w._claim(0)
	await _wait(0.3)
	await _shot("meta_path_claim")
	for i in 3:
		w._claim(3 + i)
	await _wait(0.2)
	await _shot("meta_path_belt")
	w._set_sel(12)
	await _wait(0.6)
	await _shot("meta_path_scrolled")
	print("rank=", Meta.rank_points(), " belt=", Meta.belt()["name"])
	print("capture done")
	get_tree().quit()


## Close looks at the new foes: the archer's draw and arrow, an arrow cut from the air,
## the spear's sweep, the Lotus's fan of blades, and the results card.
func _foes_tour() -> void:
	st = StageScript.new()
	st.setup(1)
	st.auto_play = true
	Game.main.set_screen_now(st)
	st.cinema.enabled = false
	await _wait(1.0)
	for e in st.enemies:
		e.queue_free()
	st.enemies.clear()
	_tp(8.0, 0.0)
	st.player.invuln = 999.0
	var ar = st.spawn_enemy("archer", Vector2(15.0, 0.0), false)
	ar.aggro = true
	await _wait(1.2)
	for i in 6:
		await _wait(0.15)
		await _shot("foe_archer_%d" % i)
	# an arrow struck from the air
	ar.cd = 0.0
	await _wait(0.85)
	st.player.facing = 1.0
	await _tap("attack")
	await _wait(0.05)
	await _shot("foe_arrow_cut")
	print("projectiles=", st.projectiles.size())
	ar.queue_free()
	st.enemies.erase(ar)
	var sp = st.spawn_enemy("spear", Vector2(11.0, 0.0), false)
	sp.aggro = true
	sp.cd = 0.0
	sp.move_plan = "sweep"
	sp._go("wind")
	for i in 5:
		await _wait(0.16)
		await _shot("foe_sweep_%d" % i)
	sp.queue_free()
	st.enemies.erase(sp)
	# the Lotus, fought in the open for the shots
	st.arena_x0 = 0.0
	st.arena_x1 = 26.0
	var b = st.spawn_enemy("lotus", Vector2(14.0, 0.0), false, {"hp": 70})
	b.aggro = true
	b._go("chase")
	b.cd = 99.0
	await _wait(0.5)
	for mv in ["fan", "dash", "dive"]:
		_tp(8.0, 0.0)
		b.pos.x = 15.0
		b.facing = -1.0
		b.move_plan = mv
		b._fired = false
		b._dash_left = 0
		b._go("wind")
		for i in 7:
			await _wait(0.12)
			await _shot("foe_lotus_%s_%d" % [mv, i])
		await _wait(1.2)
		b.cd = 99.0
		b._go("chase")
	b.phase2 = true
	b._fired = false
	b._go("roar")
	for i in 5:
		await _wait(0.3)
		await _shot("foe_petals_%d" % i)
	st.time = 200.0
	st.deaths = 0
	st.gold_run = 57
	st.finished = true
	st._show_clear()
	await _wait(1.2)
	await _shot("foe_clear_a")
	await _wait(2.2)
	await _shot("foe_clear_b")
	await _wait(1.5)
	await _shot("foe_clear_c")
	print("capture done")
	get_tree().quit()


## The tall rock faces of both chapters.
func _look2_tour() -> void:
	for spec in [[1, 140.0, 3.6, "s2_cliff"], [1, 172.0, 9.0, "s2_cliff_top"], [0, 116.6, 6.6, "s1_wall"]]:
		st = StageScript.new()
		st.setup(int(spec[0]))
		st.auto_play = true
		Game.main.set_screen_now(st)
		st.cinema.enabled = false
		await _wait(0.3)
		st.player.invuln = 0.0
		_tp(float(spec[1]), float(spec[2]))
		await _wait(1.2)
		await _shot("look2_" + String(spec[3]))
	get_tree().quit()


## Hayatta Kalma alone: a few waves cleared by force, a boss wave, then the fall.
func _survival_tour(idx: int) -> void:
	st = StageScript.new()
	st.setup(idx, {"survival": true})
	st.auto_play = true
	Game.main.set_screen_now(st)
	await _wait(1.8)
	await _shot("sv_banner")
	for w in 7:
		if w == 3:
			st.wave = 4  # straight on to the first master
		await _wait(2.6)
		await _shot("sv_w%d" % st.wave)
		await _wait(1.6 if st.wave % 5 != 0 else 4.0)
		await _shot("sv_w%d_b" % st.wave)
		print("survival tour: wave %d, %d foes, hp %d" % [st.wave, st._wave_live.size(), st.player.hp])
		for e in st._wave_live:
			if is_instance_valid(e) and e.alive:
				e.take_hit(999, Vector2(3, 4), {"dir": 1.0})
	await _wait(1.0)
	st.auto_play = false
	st.player.invuln = 0.0
	st.player.hp = 1
	st.player_hazard(st.player)
	await _wait(4.0)
	await _shot("sv_dead")
	await _wait(3.0)
	await _shot("sv_over")
	print("survival tour: over at wave %d, best %d" % [st.wave, Meta.stat("survival_best")])
	get_tree().quit()


## Two copies of the game linked over the loopback: host picks co-op ("story" or "survival"),
## both heroes are steered by the computer; checks that the two worlds stay in step.
func _coop_tour(kind: String, arg: String) -> void:
	var mode := "story"
	if kind == "host":
		if arg.begins_with("survival"):
			mode = "survival"
		Net.host()
	elif kind == "online":
		print("online: quick ", Net.online_quick())
	elif kind == "code":
		# open a room and leave its code in a file for the other copy
		Net.room_code.connect(func(c: String) -> void:
			print("online: room ", c)
			var f := FileAccess.open(arg, FileAccess.WRITE)
			f.store_string(c))
		print("online: host ", Net.online_host())
	elif kind == "codejoin":
		var code := ""
		var w := 0.0
		while code == "" and w < 15.0:
			await _wait(0.5)
			w += 0.5
			if FileAccess.file_exists(arg):
				code = FileAccess.get_file_as_string(arg).strip_edges()
		print("online: join ", code, " ", Net.online_join(code))
	else:
		Net.join(arg)
	var t := 0.0
	var opts := {}
	var on_msg := func(msg: Array) -> void:
		if int(msg[0]) == Net.HELLO and Net.role == "host":
			Net.remote_look = msg[2]
			var o := {"mode": mode, "stage": 1, "seed": 4242, "delay": Net.suggest_delay(), "epoch": 1}
			Net.send(Net.coop_msg(o))
			o["host"] = true
			o["look"] = [Net.remote_look_mine(), msg[2]]
			opts.merge(o)
		elif int(msg[0]) == Net.COOP and Net.role == "client":
			opts.merge(Net.coop_opts(msg, false))
	Net.got.connect(on_msg)
	while opts.is_empty() and t < 30.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	Net.got.disconnect(on_msg)
	if opts.is_empty():
		print("coop tour: no link")
		get_tree().quit()
		return
	var s = StageScript.new()
	s.setup(int(opts["stage"]), {"coop": true, "survival": String(opts["mode"]) == "survival", "host": bool(opts["host"]),
		"seed": int(opts["seed"]), "delay": int(opts["delay"]), "epoch": 1, "look": opts["look"]})
	s.coop_bot = true
	Game.main.set_screen_now(s)
	print("coop tour %s: role %s online %s delay %d rtt %.3f" % [kind, Net.role, str(Net.online), int(opts["delay"]), Net.rtt])
	for i in 8:
		await _wait(3.0)
		await _shot("coop_%s_%02d" % [kind, i])
		var h0 = s.players[0]
		var h1 = s.players[1]
		print("coop tour %s: step %d  p0 (%.2f,%.2f) hp %d  p1 (%.2f,%.2f) hp %d  foes %d  wave %d  desyncs %d" % [kind, s._tick,
			h0.pos.x, h0.pos.y, h0.hp, h1.pos.x, h1.pos.y, h1.hp, s.enemies.size(), s.wave, s._desyncs])
	Net.stop()
	get_tree().quit()


## Close-ups of every fighter's outfit, a row at a time, side-on and from three quarters.
func _roster_tour() -> void:
	var g = load("res://scripts/posegallery.gd").new()
	g.mode = "roster"
	Game.main.set_screen_now(g)
	await _wait(0.3)
	g.cam.fov = 34.0
	for ri in 2:
		for half in 2:
			g.cam.position = Vector3(2.3 + half * 6.9, -ri * 4.0 + 1.1, 7.4)
			g.cam.rotation_degrees = Vector3(-4.0, 0.0, 0.0)
			for c in g.get_children():
				if c is Node3D and c.has_method("snap_pose"):
					c.rotation.y = 0.0
			await _wait(0.1)
			await _shot("roster_%d_%d_side" % [ri, half])
			for c in g.get_children():
				if c is Node3D and c.has_method("snap_pose"):
					c.rotation.y = deg_to_rad(-40.0)
			await _wait(0.1)
			await _shot("roster_%d_%d_34" % [ri, half])
	get_tree().quit()

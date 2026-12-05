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

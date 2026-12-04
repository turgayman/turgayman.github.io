extends Node
## Automated screenshot tour, used by CI so the visuals can be checked without a person.
## Started with:  godot -- --capture=/output/dir
## Visits the title screen, every stage (with auto-play) and every boss fight.

const LevelScript = preload("res://scripts/level.gd")

var out_dir := ""
var main_node = null
var level = null
var autoplay := false
var _tick := 0.0
var _pattern := ["punch", "punch", "punch", "kick", "kick", "special", "punch", "kick"]
var _pi := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.touch_mode = 2
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _wait_phase(ph: String, limit: float) -> void:
	var t := 0.0
	while t < limit and level != null and is_instance_valid(level) and str(level.phase) != ph:
		await _wait(0.1)
		t += 0.1


func _shot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(file_name + ".png"))
	print("captured ", file_name)


func _run() -> void:
	await _wait(1.5)
	await _shot("00_title")
	for stage in range(1, 7):
		_start(stage, false)
		await _wait(0.9)
		await _shot("s%d_a_intro" % stage)
		autoplay = true
		await _wait(4.1)
		await _shot("s%d_b_walk" % stage)
		await _wait(2.5)
		await _shot("s%d_c_fight" % stage)
		await _wait(1.3)
		await _shot("s%d_d_fight" % stage)
		autoplay = false
		_start(stage, true)
		await _wait(1.8)
		Input.action_press("right")
		await _wait_phase("boss_intro", 10.0)
		Input.action_release("right")
		await _wait(0.9)
		await _shot("s%d_e_boss_intro" % stage)
		await _wait_phase("boss", 6.0)
		autoplay = true
		await _wait(1.5)
		await _shot("s%d_f_boss_fight" % stage)
		# super move cut-in
		autoplay = false
		_release_all()
		level.player.energy = 100.0
		level.player.start_attack("hundred")
		await _wait(0.35)
		await _shot("s%d_g_super" % stage)
		await _wait(1.6)
		# boss K.O.
		if level.boss != null and is_instance_valid(level.boss):
			level.boss.kill()
		await _wait(0.25)
		await _shot("s%d_h_ko" % stage)
	_release_all()
	get_tree().quit()


func _start(stage: int, at_boss: bool) -> void:
	_release_all()
	Game.new_game()
	Game.current_stage = stage
	var l = LevelScript.new()
	l.stage = stage
	l.start_at_boss = at_boss
	l.god_mode = true
	main_node._swap(l)
	level = l


func _release_all() -> void:
	for a in ["left", "right", "punch", "kick", "special", "jump", "block", "down", "up"]:
		Input.action_release(a)


func _process(delta: float) -> void:
	if not autoplay or level == null or not is_instance_valid(level):
		return
	_tick += delta
	var p = level.player
	if p == null:
		return
	var near := false
	for e in level.enemies:
		if is_instance_valid(e) and not e.dead and absf(e.global_position.x - p.global_position.x) < 140.0:
			near = true
			var dx: float = e.global_position.x - p.global_position.x
			if absf(dx) > 26.0:
				Input.action_press("right" if dx > 0.0 else "left")
				Input.action_release("left" if dx > 0.0 else "right")
			else:
				Input.action_release("left")
				Input.action_release("right")
				p.facing = signf(dx) if dx != 0.0 else p.facing
			break
	if not near:
		Input.action_press("right")
		Input.action_release("left")
	if _tick > 0.12:
		_tick = 0.0
		for a in ["punch", "kick", "special"]:
			Input.action_release(a)
		if near:
			Input.action_press(_pattern[_pi % _pattern.size()])
			_pi += 1

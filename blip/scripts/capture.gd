extends Node
## Screenshot tour for CI (run with -- --capture=DIR): menus, every level, a death, the clear
## card with the replay, pause and story screens. Logs problems to stdout.

const LevelScript = preload("res://scripts/level.gd")
const TitleScript = preload("res://scripts/title.gd")
const SelectScript = preload("res://scripts/select.gd")
const StoryScript = preload("res://scripts/story.gd")
const Levels = preload("res://scripts/levels.gd")

var _n := 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(Game.capture_dir)
	_run.call_deferred()


func _wait(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await get_tree().process_frame
		t += get_process_delta_time()


func _shot(label: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_n += 1
	var p := "%s/%03d_%s.png" % [Game.capture_dir, _n, label]
	img.save_png(p)
	print("shot ", p)


func _press(action: String, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


## `-- --capture=DIR --only=NAME` runs just one part (for quick local checks).
func _only() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			return a.substr(7)
	return ""


func _run() -> void:
	var main = Game.main
	var only := _only()
	if only != "":
		await call("_only_" + only)
		print("capture done")
		get_tree().quit()
		return
	main.set_screen_now(TitleScript.new())
	await _wait(1.6)
	await _shot("title")

	var sel = SelectScript.new()
	sel.world = 0
	main.set_screen_now(sel)
	await _wait(1.0)
	await _shot("select_w1")

	# every level: the start, then running right for a moment
	for wi in Levels.WORLDS.size():
		var lv: Array = Levels.WORLDS[wi]["levels"]
		for li in lv.size():
			var l = LevelScript.new()
			l.setup(wi, li)
			main.set_screen_now(l)
			await _wait(0.5)
			await _shot("L%d-%d_intro" % [wi + 1, li + 1])
			await _wait(1.2)
			_press("right", true)
			await _wait(0.35)
			_press("jump", true)
			await _wait(0.25)
			await _shot("L%d-%d_run" % [wi + 1, li + 1])
			_press("jump", false)
			_press("right", false)

	# death splat and goo stains
	var d = LevelScript.new()
	d.setup(0, 1)
	main.set_screen_now(d)
	await _wait(1.8)
	for i in 3:
		while d.state != "play":
			await _wait(0.05)
		d.player.position = Vector2(13.5 * 64.0, 10.0 * 64.0)
		d.player.vel = Vector2(300, 200)
		await _wait(0.5)
	while d.state != "play":
		await _wait(0.05)
	d.player.position = Vector2(12.6 * 64.0, 9.6 * 64.0)
	d.player.vel = Vector2(200, 300)
	await _wait(0.2)
	await _shot("death")
	await _wait(0.8)
	await _shot("respawn_stains")

	# checkpoint: stand on the second flag, then die on the next spikes and come back at the flag
	if d.checkpoints.size() > 0:
		var cp = d.checkpoints[d.checkpoints.size() - 1]
		while d.state != "play":
			await get_tree().physics_frame
		d.player.position = cp.spawn_point()
		d.player.vel = Vector2.ZERO
		for i in 20:
			await get_tree().physics_frame
		await _shot("checkpoint")
		print("checkpoint index=", d._cp, " active=", cp.active)
		d.player.position = cp.spawn_point() + Vector2(190, -40)
		d.player.vel = Vector2(0, 300)
		var n := 0
		while d.state == "play" and n < 600:
			await get_tree().physics_frame
			n += 1
		while d.state != "play":
			await get_tree().physics_frame
		for i in 30:
			await get_tree().physics_frame
		await _shot("respawn_at_flag")
		print("respawned at ", d.player.position, " flag ", cp.spawn_point(), " deaths=", d.deaths)
	else:
		print("ERROR no checkpoints in 1-2")

	# clear: walk into the goal after a couple of attempts
	d.player.position = d.goal.home + Vector2(-80, 0)
	_press("right", true)
	await _wait(0.6)
	_press("right", false)
	await _wait(2.0)
	await _shot("results")
	await _wait(1.5)
	await _shot("results_replay")

	# pause and settings, with touch controls shown
	Game.touch_enabled = true
	var p = LevelScript.new()
	p.setup(0, 1)
	main.set_screen_now(p)
	await _wait(1.6)
	_press("right", true)
	await _wait(0.9)
	_press("right", false)
	await _wait(0.3)
	await _shot("touch_controls")
	p.open_pause()
	await _wait(0.5)
	await _shot("pause")
	p.close_pause()
	Game.touch_enabled = false

	var t2 = TitleScript.new()
	main.set_screen_now(t2)
	await _wait(0.8)
	await _shot("title_menu")
	await _only_shop()
	await _only_menus()

	var s = StoryScript.new()
	s.kind = "world_clear"
	s.world = 0
	main.set_screen_now(s)
	await _wait(1.0)
	await _shot("world_clear")
	var e = StoryScript.new()
	e.kind = "ending"
	e.world = 3
	main.set_screen_now(e)
	await _wait(1.0)
	await _shot("ending")
	print("capture done")
	get_tree().quit()


# ------------------------------------------------------------------ single parts

func _only_hats() -> void:
	var Cos = load("res://scripts/cosmetics.gd")
	var Cat = load("res://scripts/catalog.gd")
	var n := Node2D.new()
	var hats: Array = Cat.items_in("hat")
	var frames := ["idle", "jump", "duck", "walk_a"]
	n.draw.connect(func():
		n.draw_rect(Rect2(0, 0, 1280, 720), Color(0.8, 0.9, 1.0))
		for i in hats.size():
			var x := 70.0 + float(i % 6) * 210.0
			var y := 170.0 + float(i / 6) * 330.0
			for k in 2:
				var fr: String = frames[(i + k) % frames.size()]
				Cos.draw_blip(n, Vector2(x + k * 90.0, y), ["green", "pink", "yellow", "purple", "beige"][i % 5], hats[i]["id"], fr, 0.9, 1.0 if k == 0 else -1.0)
			n.draw_string(Game.font_ui, Vector2(x - 40, y + 40), hats[i]["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.BLACK))
	Game.main.set_screen_now(n)
	await _wait(0.3)
	await _shot("hats")


func _only_shop() -> void:
	Game.add_gold(1500 - Game.gold())
	var t2 = TitleScript.new()
	Game.main.set_screen_now(t2)
	await _wait(0.3)
	var sh = load("res://scripts/shop.gd").new()
	t2.add_child(sh)
	await _wait(0.6)
	await _shot("shop_skin")
	sh._set_tab("hat")
	sh._sel["hat"] = "hat_crown"
	sh._refresh()
	await _wait(0.4)
	await _shot("shop_hat")
	sh._do_action()
	await _wait(0.3)
	await _shot("shop_bought")
	sh._set_tab("trail")
	sh._pick("trail_fire")
	await _wait(1.0)
	await _shot("shop_trail")
	sh._set_tab("death")
	sh._pick("death_confetti")
	await _wait(1.45)
	await _shot("shop_death")


func _only_menus() -> void:
	Game.add_gold(3000 - Game.gold())
	var t2 = TitleScript.new()
	Game.main.set_screen_now(t2)
	Meta._toast("Rozet: Alışverişçi")
	await _wait(0.8)
	await _shot("hub")
	for nm in ["daily", "missions", "badges", "ship"]:
		var o = load("res://scripts/%s.gd" % nm).new()
		t2.add_child(o)
		await _wait(0.5)
		await _shot(nm)
		if nm == "daily":
			o._claim()
			await _wait(0.4)
			await _shot("daily_claimed")
		if nm == "ship":
			for p in ["hull", "cockpit", "antenna", "wings", "garden", "engine", "hull", "wings", "garden"]:
				Meta.ship_upgrade(p)
			o._build()
			await _wait(0.6)
			await _shot("ship_upgraded")
		o.close()
		await _wait(0.1)
	Meta.add_chest(2)
	var c = load("res://scripts/chest.gd").new()
	t2.add_child(c)
	await _wait(0.4)
	await _shot("chest")
	c._open()
	await _wait(0.5)
	await _shot("chest_shake")
	await _wait(1.0)
	await _shot("chest_open")
	c.close()
	var w = load("res://scripts/wheel.gd").new()
	t2.add_child(w)
	await _wait(0.4)
	await _shot("wheel")
	w._spin()
	await _wait(1.0)
	await _shot("wheel_spin")
	await _wait(4.0)
	await _shot("wheel_done")


func _only_play() -> void:
	for id in ["hat_wizard", "trail_fire", "death_stars"]:
		Meta._grant(id)
		Meta.equip(id)
	Meta._sp("ship", "antenna", 2)
	var d = LevelScript.new()
	d.setup(0, 1)
	Game.main.set_screen_now(d)
	await _wait(1.6)
	_press("right", true)
	await _wait(0.6)
	_press("jump", true)
	await _wait(0.3)
	await _shot("play_hat_trail")
	_press("jump", false)
	_press("right", false)
	while d.state != "play":
		await _wait(0.05)
	d.player.position = Vector2(12.6 * 64.0, 9.6 * 64.0)
	d.player.vel = Vector2(200, 300)
	await _wait(0.25)
	await _shot("play_death_stars")
	print("coins got ", d.coins_got, " stats coins ", Meta.stat("coins"), " deaths ", Meta.stat("deaths"))
	await _wait(2.5)
	await _shot("play_toast")


func _only_results() -> void:
	var d = LevelScript.new()
	d.setup(0, 7)
	Game.main.set_screen_now(d)
	await _wait(1.6)
	d.player.position = d.goal.home + Vector2(-80, 0)
	_press("right", true)
	await _wait(0.6)
	_press("right", false)
	await _wait(3.5)
	await _shot("results_chest")

extends Node
## Screenshot tour for CI (run with -- --capture=DIR): menus, every level, a death, the clear
## card with the replay, pause and story screens. Logs problems to stdout.

const LevelScript = preload("res://scripts/level.gd")
const TitleScript = preload("res://scripts/title.gd")
const SelectScript = preload("res://scripts/select.gd")
const StoryScript = preload("res://scripts/story.gd")
const Levels = preload("res://scripts/levels.gd")
const BossDefs = preload("res://scripts/boss_defs.gd")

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
	await _wait(0.6)
	await _shot("clear_party")
	await _wait(1.6)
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
	await _only_boss()
	await _only_unlock()

	var s = StoryScript.new()
	s.kind = "world_clear"
	s.world = 0
	main.set_screen_now(s)
	await _wait(1.15)
	await _shot("world_clear_drop")
	await _wait(0.9)
	await _shot("world_clear")
	var e = StoryScript.new()
	e.kind = "ending"
	e.world = 3
	main.set_screen_now(e)
	await _wait(2.0)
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
	d.setup(0, Game.normal_slot(0, 7))
	Game.main.set_screen_now(d)
	await _wait(1.6)
	d.player.position = d.goal.home + Vector2(-80, 0)
	_press("right", true)
	await _wait(0.6)
	_press("right", false)
	await _wait(3.5)
	await _shot("results_chest")


func _only_w16() -> void:
	var d = LevelScript.new()
	d.setup(0, 5)
	Game.main.set_screen_now(d)
	await _wait(1.6)
	print("spawn ", d.player.position, " cps ", d.checkpoints.size())
	var cp = d.checkpoints[0]
	print("flag home ", cp.home, " spawn ", cp.spawn_point())
	d.player.position = cp.spawn_point()
	d.player.vel = Vector2.ZERO
	for i in 30:
		await get_tree().physics_frame
	print("after flag: cp=", d._cp, " pos ", d.player.position, " state ", d.state)
	await _shot("w16_flag")
	# walk off the wall to the right (spikes) and to the left
	for side in ["right", "left", "right"]:
		_press(side, true)
		for i in 60:
			await get_tree().physics_frame
		_press(side, false)
		var n := 0
		while n < 400:
			await get_tree().physics_frame
			n += 1
			if n % 40 == 0:
				print(side, " n=", n, " state=", d.state, " pos=", d.player.position, " alive=", d.player.alive, " vis=", d.player.visible, " deaths=", d.deaths)
		await _shot("w16_after_" + side)


## Random play on one level; reports when Blip ends up inside a solid block.
func _only_fuzz() -> void:
	var wi := 0
	var li := 5
	var ticks := 200000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lv="):
			var p := a.substr(5).split("-")
			wi = int(p[0]) - 1
			li = int(p[1]) - 1
		if a.begins_with("--ticks="):
			ticks = int(a.substr(8))
	get_tree().root.content_scale_size = Vector2i(1560, 720)
	get_tree().root.size = Vector2i(1560, 720)
	var d = LevelScript.new()
	var run := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--run="):
			run = a.substr(6)
	if run != "":
		d.setup_run(run, int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 20261207)
	else:
		d.setup(wi, li)
	Game.main.set_screen_now(d)
	for i in 200:
		await get_tree().physics_frame
	print("viewport ", d.get_viewport_rect().size, " w ", d.data["map"][0].length())
	var rng := RandomNumberGenerator.new()
	rng.seed = int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 7
	var hold := 0
	var dir := ""
	var jump_t := 0
	var hist: Array = []
	var found := 0
	var clears := 0
	var grace := 150
	for k in ticks:
		if hold <= 0:
			if dir != "":
				_press(dir, false)
			dir = ["left", "right", "right", ""][rng.randi() % 4]
			if dir != "":
				_press(dir, true)
			hold = rng.randi_range(5, 90)
		hold -= 1
		if jump_t > 0:
			jump_t -= 1
			if jump_t == 0:
				_press("jump", false)
		elif rng.randf() < 0.04:
			_press("jump", true)
			jump_t = rng.randi_range(2, 30)
		# boss bot: whenever the boss can be hit, drop Blip onto it (tests the whole fight flow)
		if d.boss != null and OS.get_environment("BOSSBOT") != "" and d.state == "play" and d.player.alive \
				and d.boss.vulnerable() and d.boss.inv <= 0.0 and rng.randf() < 0.02:
			var sr: Rect2 = d.boss.stomp_rect()
			d.player.position = Vector2(sr.get_center().x, sr.position.y - 40.0)
			d.player.vel = Vector2(0, 300)
			grace = 150
		await get_tree().physics_frame
		if d.state == "results" or d.state == "clear":
			clears += 1
			d = LevelScript.new()
			d.setup(wi, li)
			Game.main.set_screen_now(d)
			for i in 30:
				await get_tree().physics_frame
			continue
		hist.append([d.player.position, dir, jump_t > 0, d.player.vel, d.player.wall_dir, d.player.on_floor])
		if hist.size() > 40:
			hist.pop_front()
		var pp: Vector2 = d.player.position
		var cam: Vector2 = d.camera.position
		var hv: Vector2 = d.get_viewport_rect().size * 0.5
		var off_view := absf(pp.x - cam.x) > hv.x + 10.0 or absf(pp.y - cam.y) > hv.y + 10.0
		if d.state == "play" and d.player.alive and d.player.facing == 0.0:
			print("FACING0 tick=", k, " pos=", pp)
			found += 1
		var bad: bool = is_nan(pp.x) or is_nan(pp.y) or pp.x < 0.0 or pp.x > d.width_px or off_view
		if run == "" and wi == 0 and li == 5 and d.state == "play" and d.player.alive and k % 600 == 0 and rng.randf() < 0.5:
			d.player.position = Vector2(rng.randf_range(8.2, 10.8), rng.randf_range(5.0, 18.5)) * 64.0
			d.player.vel = Vector2.ZERO
			grace = 150
		grace -= 1
		if d.state != "play":
			grace = 150
		if d.state == "play" and d.player.alive and bad and grace <= 0:
			print("OFFVIEW tick=", k, " pos=", pp, " cam=", cam)
			for h in hist.slice(hist.size() - 8):
				print("   ", h)
			found += 1
			if found >= 5:
				break
			d.player.position = d.spawn_pos
			continue
		if d.state == "play" and d.player.alive and not d.level_solids_empty(d.player.rect().grow(-2.0)):
			found += 1
			print("STUCK tick=", k, " pos=", d.player.position)
			for h in hist.slice(hist.size() - 14):
				print("   ", h)
			if found >= 3:
				break
			d.player.position = d.spawn_pos
	print("fuzz done ticks=", ticks, " found=", found, " clears=", clears, " deaths=", d.deaths,
		(" boss_hp=%d state=%s" % [d.boss.hp, d.boss.state]) if d.boss != null else "")


## Holds toward the wall and taps jump, the way a phone player would climb 1-6.
func _only_climb() -> void:
	var d = LevelScript.new()
	d.setup(0, 5)
	Game.main.set_screen_now(d)
	await _wait(1.0)
	Game.touch_enabled = true
	await _wait(1.2)
	await _shot("climb_hint")
	d.player.position = Vector2(10.5 * 64.0, 19.5 * 64.0 - 10.0)
	_press("right", true)
	var top := 9999.0
	for i in 600:
		if i % 30 == 0:
			_press("jump", true)
		if i % 30 == 18:
			_press("jump", false)
		await get_tree().physics_frame
		top = minf(top, d.player.position.y)
		if i == 150:
			await _shot("climb_mid")
		if d.state == "clear" or d.state == "results":
			print("CLEARED at tick ", i)
			break
	_press("right", false)
	print("climb top y=", top, " (cells ", top / 64.0, ") pos=", d.player.position, " deaths=", d.deaths, " cp=", d._cp, " state=", d.state)
	await _shot("climb_end")


## Each boss: entrance, the fight, a hit, and the win.
func _only_boss() -> void:
	var which := [0, 1, 2, 3]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--w="):
			which = [int(a.substr(4)) - 1]
	for wi in which:
		await _boss_tour(wi)


func _boss_tour(wi: int) -> void:
	var lv: Array = Levels.WORLDS[wi]["levels"]
	var d = LevelScript.new()
	d.setup(wi, lv.size() - 1)
	Game.main.set_screen_now(d)
	await _wait(1.3)
	await _shot("boss%d_intro" % (wi + 1))
	await _wait(2.0)
	await _shot("boss%d_fight_a" % (wi + 1))
	_press("right", true)
	await _wait(0.6)
	_press("right", false)
	await _wait(0.9)
	await _shot("boss%d_fight_b" % (wi + 1))
	# wait until it can be hit, then land on it
	var t := 0.0
	while not d.boss.vulnerable() and t < 14.0:
		d.player.position = Vector2(120.0, d.boss.ground() - 420.0)  # parked out of reach
		d.player.vel = Vector2.ZERO
		d.player.frozen = true
		await get_tree().physics_frame
		t += 1.0 / 120.0
	print("boss ", wi + 1, " vulnerable after ", t, "s state=", d.boss.state)
	await _shot("boss%d_tired" % (wi + 1))
	var hits := 0
	for k in 40:
		if d.boss.defeated:
			break
		t = 0.0
		while (not d.boss.vulnerable() or d.boss.inv > 0.0) and t < 14.0:
			if d.player.alive:
				d.player.position = Vector2(120.0, d.boss.ground() - 420.0)
				d.player.vel = Vector2.ZERO
				d.player.frozen = true
			await get_tree().physics_frame
			t += 1.0 / 120.0
		var sr: Rect2 = d.boss.stomp_rect()
		d.player.frozen = false
		d.player.position = Vector2(sr.get_center().x, sr.position.y - 30.0)
		d.player.vel = Vector2(0, 400)
		var dd: int = d.deaths
		for i in 12:
			await get_tree().physics_frame
		hits += 1
		print("  stomp ", hits, " hp=", d.boss.hp, " state=", d.boss.state, " died=", d.deaths > dd, " ppos=", d.player.position, " bpos=", d.boss.pos)
		if hits == 1:
			await _wait(0.1)
			await _shot("boss%d_hit" % (wi + 1))
	d.player.frozen = false
	print("boss ", wi + 1, " defeated=", d.boss.defeated, " after ", hits, " stomps, deaths=", d.deaths)
	await _wait(0.8)
	await _shot("boss%d_win" % (wi + 1))
	await _wait(2.5)
	if d.goal != null:
		d.player.position = d.goal.position
		await _wait(2.5)
		await _shot("boss%d_results" % (wi + 1))
	print("boss ", wi + 1, " final state=", d.state)


func _only_party() -> void:
	var d = LevelScript.new()
	d.setup(0, 0)
	Game.main.set_screen_now(d)
	await _wait(1.8)
	d.player.position = d.goal.home + Vector2(-80, 0)
	_press("right", true)
	await _wait(0.6)
	_press("right", false)
	await _wait(0.5)
	await _shot("clear_party")
	await _wait(0.6)
	await _shot("clear_party2")
	var s = StoryScript.new()
	s.kind = "world_clear"
	s.world = 1
	Game.main.set_screen_now(s)
	await _wait(1.15)
	await _shot("world_clear_drop")
	await _wait(0.9)
	await _shot("world_clear")


func _only_unlock() -> void:
	var t = TitleScript.new()
	Game.main.set_screen_now(t)
	await _wait(0.8)
	for id in ["pink", "trail_sparkle"]:
		var u = preload("res://scripts/unlock.gd").new()
		u.item_id = id
		t.add_child(u)
		await _wait(0.5)
		await _shot("unlock_" + id)
		u.close()
		await _wait(0.2)


func _only_runs() -> void:
	Game.add_gold(1500 - Game.gold())
	var sel = SelectScript.new()
	sel.world = 1
	Game.main.set_screen_now(sel)
	await _wait(1.0)
	await _shot("select_w2")
	var t2 = TitleScript.new()
	Game.main.set_screen_now(t2)
	await _wait(0.8)
	await _shot("title_runs")
	# season road and weekly event, with some progress
	Meta.season_xp(560)
	Meta._weekly_event(String(Meta.weekly()["kind"]), int(Meta.weekly()["n"]) / 2)
	var o = load("res://scripts/season.gd").new()
	t2.add_child(o)
	await _wait(0.6)
	await _shot("season")
	o._claim_week(o._ev.get_child(0).find_children("*", "Button", true, false)[0])
	await _wait(0.6)
	await _shot("season_week_claimed")
	o.close()
	await _wait(0.2)
	# the daily level
	var d = LevelScript.new()
	d.setup_run("daily", 20261207)
	Game.main.set_screen_now(d)
	await _wait(1.0)
	await _shot("daily_intro")
	await _wait(1.0)
	_press("right", true)
	await _wait(1.2)
	_press("right", false)
	await _shot("daily_play")
	d.time = 31.4
	d._show_run_results(true)
	await _wait(1.2)
	await _shot("daily_results")
	# the endless run with the storm close behind
	var e = LevelScript.new()
	e.setup_run("endless", 4242)
	Game.main.set_screen_now(e)
	await _wait(1.8)
	_press("right", true)
	await _wait(0.4)
	_press("right", false)
	e.player.position.x += 64.0 * 20.0
	e.best_x = e.player.position.x
	await _wait(0.1)
	e.storm.x = e.player.position.x - 420.0
	await _wait(0.4)
	await _shot("endless_storm")
	e._show_run_results(false)
	await _wait(1.2)
	await _shot("endless_results")


func _only_monsters() -> void:
	var G = load("res://scripts/monster_gallery.gd")
	for k in ["idle", "roar", "tired", "walk", "ball"]:
		var g = G.new()
		g.pose_kind = k
		Game.main.set_screen_now(g)
		await _wait(0.4)
		await _shot("monsters_" + k)


## Monster bosses: --b=id,id (default: all campaign ones). Intro, attacks, the hits, the win.
func _only_mboss() -> void:
	var ids: Array = []
	var shots := 6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--b="):
			ids = Array(a.substr(4).split(","))
		if a.begins_with("--n="):
			shots = int(a.substr(4))
	for wi in Levels.WORLDS.size():
		var lv: Array = Levels.WORLDS[wi]["levels"]
		for li in lv.size():
			var bid := String((lv[li] as Dictionary).get("boss", ""))
			if bid == "" or (not ids.is_empty() and not ids.has(bid)):
				continue
			if ids.is_empty() and BossDefs.get_def(bid).has("classic"):
				continue
			await _mboss_tour(wi, li, bid, shots)
	# tower-only bosses (`--b=` with ids that have no campaign level)
	for id in ids:
		var fl: int = BossDefs.TOWER.find(id)
		if fl >= 16:
			await _mboss_tour(-1, fl, String(id), shots)


func _mboss_tour(wi: int, li: int, bid: String, nshots: int) -> void:
	var d = LevelScript.new()
	if wi < 0:
		d.setup_tower(li)
	else:
		d.setup(wi, li)
	Game.main.set_screen_now(d)
	await _wait(1.0)
	await _shot("%s_intro" % bid)
	await _wait(2.2)
	for i in nshots:
		d.player.position = Vector2(150.0 if d.boss.pos.x > 700.0 else 1250.0, d.boss.ground() - 420.0)
		d.player.vel = Vector2.ZERO
		d.player.frozen = true
		await _wait(0.75)
		await _shot("%s_fight%d_%s" % [bid, i, d.boss.state + "-" + d.boss.cur])
	var t := 0.0
	var hits := 0
	for k in 40:
		if d.boss.defeated:
			break
		t = 0.0
		while (not d.boss.vulnerable() or d.boss.inv > 0.0) and t < 16.0:
			if d.player.alive:
				d.player.position = Vector2(150.0 if d.boss.pos.x > 700.0 else 1250.0, d.boss.ground() - 420.0)
				d.player.vel = Vector2.ZERO
				d.player.frozen = true
			await get_tree().physics_frame
			t += 1.0 / 120.0
		if hits == 0:
			await _shot("%s_tired" % bid)
		var sr: Rect2 = d.boss.stomp_rect()
		d.player.frozen = false
		d.player.position = Vector2(sr.get_center().x, sr.position.y - 30.0)
		d.player.vel = Vector2(0, 400)
		for i in 12:
			await get_tree().physics_frame
		hits += 1
		print("  ", bid, " stomp ", hits, " hp=", d.boss.hp, " state=", d.boss.state, " waited=", snappedf(t, 0.1), " head_h=", int(d.boss.ground() - sr.position.y))
		if hits == 1:
			await _wait(0.1)
			await _shot("%s_hit" % bid)
		if d.boss.hp * 2 <= d.boss.max_hp and d.boss.enraged and hits < 99:
			pass
	d.player.frozen = false
	print("BOSS ", bid, " defeated=", d.boss.defeated, " stomps=", hits, " deaths=", d.deaths)
	await _wait(0.9)
	await _shot("%s_win" % bid)


func _only_hub() -> void:
	Game.main.set_screen_now(TitleScript.new())
	await _wait(1.5)
	await _shot("hub_title")
	for w in [0, 2]:
		var sel = SelectScript.new()
		sel.world = w
		Game.main.set_screen_now(sel)
		await _wait(1.0)
		await _shot("hub_select_w%d" % (w + 1))
	Game.main.set_screen_now(load("res://scripts/tower.gd").new())
	await _wait(1.0)
	await _shot("hub_tower")
	var lv = LevelScript.new()
	lv.setup_tower(31)
	Game.main.set_screen_now(lv)
	await _wait(1.2)
	await _shot("hub_tower_kaos_intro")
	await _wait(3.5)
	await _shot("hub_tower_kaos")


func _only_extras() -> void:
	const Ex = preload("res://scripts/extras.gd")
	for wl in [[0, 5], [1, 2], [2, 9], [3, 13]]:
		var d = LevelScript.new()
		d.setup(wl[0], wl[1])
		Game.main.set_screen_now(d)
		await _wait(0.8)
		var gift = null
		var walker = null
		var gems := 0
		for o in d.objects:
			if o is Ex.Gift and gift == null:
				gift = o
			if o is Ex.Walker and walker == null:
				walker = o
			if o is Ex.Gem:
				gems += 1
		print("extras ", d.level_id, " gift=", gift != null, " walker=", walker != null, " gems=", gems, " walkers=", d.hazards.filter(func(h): return h is Ex.Walker).size())
		if walker != null:
			d.player.position = walker.position + Vector2(-260, -40)
			d.player.frozen = true
			await _wait(0.6)
			await _shot("ex_%s_walker" % d.level_id)
			d.player.frozen = false
			d.player.position = walker.position + Vector2(0, -90)
			d.player.vel = Vector2(0, 300)
			await _wait(0.15)
			await _shot("ex_%s_stomp" % d.level_id)
		if gift != null:
			d.player.position = gift.home + Vector2(-200, 0)
			d.player.frozen = true
			await _wait(0.5)
			await _shot("ex_%s_gift" % d.level_id)
			d.player.position = gift.home
			d.player.frozen = false
			await _wait(0.35)
			await _shot("ex_%s_gift_open" % d.level_id)


## `--only=human`: plays with the phone controls like a person would. The left thumb rests near
## the middle of the move zone and trembles; the right thumb taps jump at walls, gaps and spikes.
## Prints how often Blip turned on its own and how much the camera lurched.
func _only_human() -> void:
	Game.touch_enabled = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for slot in [0, 1, 2, 4]:
		var d = LevelScript.new()
		d.setup(0, slot)
		Game.main.set_screen_now(d)
		await _wait(1.6)
		var split: float = d.touch._split()
		var base := split + 14.0
		var noise := 0.0
		_touch(0, true, Vector2(base, 600))
		var jump_t := 0.0
		var flips := 0
		var tdir_changes := 0
		var last_sign := 0.0
		var last_tdir := 0
		var lurch := 0
		var prev_cam: float = d.camera.position.x
		var prev_dcam := 0.0
		var best := 0.0
		var stuck_t := 0.0
		var last_best := 0.0
		var frames := 0
		var shot_done := false
		while frames < 120 * 22 and d.state != "results" and d.state != "clear":
			frames += 1
			noise = clampf(noise + rng.randf_range(-3.0, 3.0), -18.0, 18.0)
			_touch(0, true, Vector2(base + noise, 600 + noise * 0.3), true)
			var pl = d.player
			if pl.alive and d.state == "play":
				var pos: Vector2 = pl.position
				var ahead_wall: bool = d.point_solid(pos + Vector2(46, 0)) or d.point_solid(pos + Vector2(46, -30))
				var no_floor: bool = pl.on_floor and not d.point_solid(pos + Vector2(52, 40)) and d.oneway_below(Rect2(pos + Vector2(40, 20), Vector2(20, 20))) == null
				var spike: bool = d.hazard_at(Rect2(pos + Vector2(30, -10), Vector2(70, 40)))
				if jump_t <= 0.0 and (pl.on_floor or pl.wall_dir != 0) and (ahead_wall or no_floor or spike or stuck_t > 0.6):
					jump_t = rng.randf_range(0.22, 0.4)
					_touch(1, true, Vector2(1100 + rng.randf_range(-40, 40), 560))
					stuck_t = 0.0
				if pos.x > best + 4.0:
					best = pos.x
					stuck_t = 0.0
				else:
					stuck_t += 1.0 / 120.0
				var sg: float = signf(pl.vel.x) if absf(pl.vel.x) > 120.0 else 0.0
				if sg != 0.0 and last_sign != 0.0 and sg != last_sign:
					flips += 1
				if sg != 0.0:
					last_sign = sg
			if jump_t > 0.0:
				jump_t -= 1.0 / 120.0
				if jump_t <= 0.0:
					_touch(1, false, Vector2(1100, 560))
			if d.touch._dir != last_tdir:
				if last_tdir != 0:
					tdir_changes += 1
				last_tdir = d.touch._dir
			var cx: float = d.camera.position.x
			var dcam: float = cx - prev_cam
			if absf(dcam - prev_dcam) > 3.0:
				lurch += 1
			prev_dcam = dcam
			prev_cam = cx
			if frames == 120 * 6 and not shot_done:
				shot_done = true
				await _shot("human_%d" % slot)
			await get_tree().physics_frame
		_touch(0, false, Vector2(base, 600))
		_touch(1, false, Vector2(1100, 560))
		print("HUMAN slot=", slot, " state=", d.state, " time=", snappedf(frames / 120.0, 0.01), " deaths=", d.deaths,
			" progress=", int(best), "/", int(d.width_px), " self_turns=", flips, " touch_dir_changes=", tdir_changes,
			" cam_lurch=", lurch)
		await _wait(0.3)


func _touch(idx: int, pressed: bool, at: Vector2, drag := false) -> void:
	var e: InputEvent
	if drag:
		var dr := InputEventScreenDrag.new()
		dr.index = idx
		dr.position = at
		e = dr
	else:
		var t := InputEventScreenTouch.new()
		t.index = idx
		t.pressed = pressed
		t.position = at
		e = t
	Input.parse_input_event(e)

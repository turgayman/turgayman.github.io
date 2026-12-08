extends RefCounted
## Level objects. Each one has reset() (back to its start state, called on every respawn) and
## tick(dt). Hazards answer hits(rect). Solid things answer solid_rect(). Positions are in pixels.

const T := 64.0
const Geom = preload("res://scripts/geom.gd")


## Spinning saw blade. Static, on a path (ping-pong or loop) or orbiting a pivot on a chain.
class Saw extends Node2D:
	var level
	var radius := 26.0
	var big := false
	var path: PackedVector2Array = PackedVector2Array()
	var loop := false
	var speed := 120.0
	var pivot := Vector2.ZERO
	var orbit := 0.0
	var ang_speed := 0.0
	var phase := 0.0
	var t := 0.0
	var spin := 0.0
	var _len := 0.0
	var _tex_a: Texture2D
	var _tex_b: Texture2D

	func setup(lv, pos: Vector2, d: Dictionary) -> void:
		level = lv
		big = int(d.get("r", 1)) >= 2
		radius = 54.0 if big else 25.0
		position = pos
		speed = float(d.get("speed", 3.0)) * T
		loop = bool(d.get("loop", false))
		phase = float(d.get("phase", 0.0))
		if d.has("path"):
			path = PackedVector2Array()
			for p in d["path"]:
				path.append(Vector2((float(p[0]) + 0.5) * T, (float(p[1]) + 0.5) * T))
			if loop:
				path.append(path[0])
			_len = 0.0
			for i in range(1, path.size()):
				_len += path[i].distance_to(path[i - 1])
		if d.has("orbit"):
			pivot = Vector2((float(d["cx"]) + 0.5) * T, (float(d["cy"]) + 0.5) * T)
			orbit = float(d["orbit"]) * T
			ang_speed = float(d.get("aspeed", 1.6))
		_tex_a = Game.tex("enemies/saw_a")
		_tex_b = Game.tex("enemies/saw_b")
		z_index = 2
		reset()

	func reset() -> void:
		t = 0.0
		_place()

	func tick(dt: float) -> void:
		t += dt
		spin += dt * (9.0 if not big else 6.0)
		_place()
		queue_redraw()

	func _place() -> void:
		if orbit > 0.0:
			var a := phase * TAU + t * ang_speed
			position = pivot + Vector2(cos(a), sin(a)) * orbit
		elif path.size() >= 2 and _len > 0.0:
			var d := phase * _len + t * speed
			if loop:
				d = fposmod(d, _len)
			else:
				d = pingpong(d, _len)
			for i in range(1, path.size()):
				var seg := path[i].distance_to(path[i - 1])
				if d <= seg or i == path.size() - 1:
					position = path[i - 1].lerp(path[i], clampf(d / maxf(seg, 0.001), 0.0, 1.0))
					break
				d -= seg

	func hits(r: Rect2) -> bool:
		return Geom.circle_hits_rect(global_position, radius - 4.0, r)

	func _draw() -> void:
		if orbit > 0.0:
			var to_p := pivot - position
			var n := int(orbit / 22.0)
			for i in n + 1:
				var p := to_p * (float(i) / float(maxi(n, 1)))
				draw_circle(p, 6.0, Color(0.2, 0.2, 0.26))
				draw_circle(p, 4.0, Color(0.62, 0.64, 0.7))
			draw_circle(to_p, 11.0, Color(0.2, 0.2, 0.26))
			draw_circle(to_p, 8.0, Color(0.75, 0.77, 0.82))
		var s := (radius + 8.0) * 2.0
		draw_set_transform(Vector2.ZERO, spin, Vector2.ONE)
		var tx := _tex_a if int(t * 20.0) % 2 == 0 else _tex_b
		draw_texture_rect(tx, Rect2(-s * 0.5, -s * 0.5, s, s), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A path for moving saws, drawn as a dotted rail behind them.
class Rail extends Node2D:
	var pts: PackedVector2Array
	var closed := false

	func _draw() -> void:
		var n := pts.size()
		if n < 2:
			return
		var segs := n if closed else n - 1
		for i in segs:
			var a := pts[i]
			var b := pts[(i + 1) % n]
			draw_line(a, b, Color(0.16, 0.16, 0.22, 0.55), 8.0, true)
			draw_line(a, b, Color(0.95, 0.95, 1.0, 0.35), 3.0, true)
		for p in pts:
			draw_circle(p, 7.0, Color(0.16, 0.16, 0.22, 0.6))
			draw_circle(p, 4.0, Color(0.95, 0.95, 1.0, 0.5))


## Spring pad: launches the player high.
class Spring extends Node2D:
	var level
	var t_out := 0.0
	var power := 1560.0

	func setup(lv, pos: Vector2, d: Dictionary) -> void:
		level = lv
		position = pos
		power = float(d.get("power", 1560.0))
		z_index = 1

	func reset() -> void:
		t_out = 0.0
		queue_redraw()

	func tick(dt: float) -> void:
		if t_out > 0.0:
			t_out -= dt
			if t_out <= 0.0:
				queue_redraw()

	func trigger_rect() -> Rect2:
		return Rect2(position + Vector2(-26, 2), Vector2(52, 30))

	func fire() -> void:
		t_out = 0.25
		queue_redraw()

	func _draw() -> void:
		var tx := Game.tex("tiles/spring_out" if t_out > 0.0 else "tiles/spring")
		draw_texture_rect(tx, Rect2(-32, -32, 64, 64), false)


## Wooden block that breaks shortly after the player lands on it, then comes back.
class Crumble extends Node2D:
	var level
	var state := 0  # 0 solid, 1 shaking, 2 gone
	var timer := 0.0
	var _shake := Vector2.ZERO

	func setup(lv, pos: Vector2, _d: Dictionary) -> void:
		level = lv
		position = pos
		z_index = 0

	func reset() -> void:
		state = 0
		timer = 0.0
		visible = true
		modulate = Color(1, 1, 1, 1)
		queue_redraw()

	func solid_rect() -> Rect2:
		if state == 2:
			return Rect2()
		return Rect2(position - Vector2(32, 32), Vector2(64, 64))

	func touch() -> void:
		if state == 0:
			state = 1
			timer = 0.42
			Sfx.play("tick", -6.0, 1.3, 0.1)

	func tick(dt: float) -> void:
		match state:
			1:
				timer -= dt
				_shake = Vector2(randf_range(-3, 3), randf_range(-2, 2))
				queue_redraw()
				if timer <= 0.0:
					state = 2
					timer = 2.6
					Sfx.play("crumble", -4.0, 1.0, 0.1)
					level.fx.debris(position, Game.tex("tiles/block_planks"), 6)
					queue_redraw()
			2:
				timer -= dt
				if timer <= 0.0 and not level.player_overlaps(Rect2(position - Vector2(32, 32), Vector2(64, 64))):
					state = 0
					_shake = Vector2.ZERO
					level.fx.puff(position, 6, Color(1, 1, 1, 0.8))
					queue_redraw()

	func _draw() -> void:
		if state == 2:
			draw_texture_rect(Game.tex("tiles/block_planks"), Rect2(-32, -32, 64, 64), false, Color(1, 1, 1, 0.12))
			return
		var tint := Color(1, 1, 1)
		if state == 1:
			tint = Color(1, 0.85, 0.75)
		draw_texture_rect(Game.tex("tiles/block_planks"), Rect2(Vector2(-32, -32) + _shake, Vector2(64, 64)), false, tint)


## Moving one-way platform (cloud) that carries the player.
class Platform extends Node2D:
	var level
	var w := 3
	var path: PackedVector2Array
	var speed := 120.0
	var phase := 0.0
	var t := 0.0
	var delta := Vector2.ZERO
	var _len := 0.0
	var terrain := "grass"

	func setup(lv, _pos: Vector2, d: Dictionary) -> void:
		level = lv
		w = int(d.get("w", 3))
		speed = float(d.get("speed", 2.0)) * T
		phase = float(d.get("phase", 0.0))
		terrain = lv.terrain
		path = PackedVector2Array()
		for p in d["path"]:
			path.append(Vector2(float(p[0]) * T, float(p[1]) * T))
		for i in range(1, path.size()):
			_len += path[i].distance_to(path[i - 1])
		z_index = 0
		reset()

	func reset() -> void:
		t = 0.0
		position = _at(0.0)
		delta = Vector2.ZERO

	func _at(time: float) -> Vector2:
		if _len <= 0.0:
			return path[0]
		var d := pingpong(phase * _len + time * speed, _len)
		for i in range(1, path.size()):
			var seg := path[i].distance_to(path[i - 1])
			if d <= seg or i == path.size() - 1:
				return path[i - 1].lerp(path[i], clampf(d / maxf(seg, 0.001), 0.0, 1.0))
			d -= seg
		return path[0]

	func tick(dt: float) -> void:
		t += dt
		var np := _at(t)
		delta = np - position
		position = np

	func top_rect() -> Rect2:
		return Rect2(position, Vector2(w * T, 20))

	func _draw() -> void:
		for i in w:
			var n := "middle"
			if w == 1:
				n = ""
			elif i == 0:
				n = "left"
			elif i == w - 1:
				n = "right"
			var key := "tiles/terrain_%s_cloud" % terrain + ("_" + n if n != "" else "")
			draw_texture_rect(Game.tex(key), Rect2(i * T, 0, T, T), false)


## Wall cannon shooting fireballs on a fixed beat.
class Cannon extends Node2D:
	var level
	var dir := Vector2.LEFT
	var period := 1.8
	var offset := 0.0
	var shot_speed := 300.0
	var t := 0.0
	var _flash := 0.0

	func setup(lv, pos: Vector2, d: Dictionary) -> void:
		level = lv
		position = pos
		var ds: String = d.get("dir", "l")
		dir = {"l": Vector2.LEFT, "r": Vector2.RIGHT, "u": Vector2.UP, "d": Vector2.DOWN}[ds]
		period = float(d.get("period", 1.8))
		offset = float(d.get("offset", 0.0))
		shot_speed = float(d.get("speed", 4.8)) * T
		z_index = 1

	func reset() -> void:
		t = offset * period

	func solid_rect() -> Rect2:
		return Rect2(position - Vector2(32, 32), Vector2(64, 64))

	func tick(dt: float) -> void:
		var before := t
		t += dt
		if floorf(t / period) > floorf(before / period):
			level.spawn_fireball(position + dir * 30.0, dir * shot_speed)
			_flash = 0.15
			if level.on_screen(position, 120.0):
				Sfx.play("cannon", -14.0, 1.4, 0.1)
		if _flash > 0.0:
			_flash -= dt
		queue_redraw()

	func _draw() -> void:
		draw_texture_rect(Game.tex("tiles/block_strong_danger"), Rect2(-32, -32, 64, 64), false)
		var mouth := dir * 30.0
		var perp := Vector2(-dir.y, dir.x)
		var k := clampf(_flash / 0.15, 0.0, 1.0)
		draw_colored_polygon(PackedVector2Array([mouth + perp * 18.0 - dir * 10.0, mouth + perp * 18.0 + dir * 6.0,
			mouth - perp * 18.0 + dir * 6.0, mouth - perp * 18.0 - dir * 10.0]), Color(0.2, 0.2, 0.26))
		draw_circle(mouth + dir * 2.0, 10.0, Color(0.1, 0.08, 0.1).lerp(Color(1.0, 0.75, 0.2), k))


class Fireball extends Node2D:
	var level
	var vel := Vector2.ZERO
	var t := 0.0
	var dead := false

	func tick(dt: float) -> void:
		t += dt
		position += vel * dt
		rotation = vel.angle()
		if level.point_solid(position + vel.normalized() * 10.0) or t > 12.0:
			dead = true
			level.fx.puff(position, 5, Color(1.0, 0.6, 0.2, 0.9))
		if int(t * 60.0) % 3 == 0:
			level.fx.ember(position - vel.normalized() * 12.0)
		queue_redraw()

	func hits(r: Rect2) -> bool:
		return Geom.circle_hits_rect(position, 15.0, r)

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 24.0, Color(1.0, 0.55, 0.15, 0.18))
		var s := 1.0 + sin(t * 30.0) * 0.08
		draw_set_transform(Vector2.ZERO, PI, Vector2(s, 1.0 / s))
		draw_texture_rect(Game.tex("tiles/fireball"), Rect2(-32, -32, 64, 64), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Icicle hanging from the ceiling: drops when the player walks underneath.
class Icicle extends Node2D:
	var level
	var home := Vector2.ZERO
	var state := 0  # 0 hang, 1 shake, 2 fall, 3 gone
	var timer := 0.0
	var vy := 0.0

	func setup(lv, pos: Vector2, _d: Dictionary) -> void:
		level = lv
		home = pos
		z_index = 1
		reset()

	func reset() -> void:
		position = home
		state = 0
		vy = 0.0
		visible = true
		queue_redraw()

	func tick(dt: float) -> void:
		match state:
			0:
				var p: Vector2 = level.player_pos()
				if level.player_alive() and absf(p.x - position.x) < 72.0 and p.y > position.y and p.y - position.y < 640.0:
					state = 1
					timer = 0.28
					Sfx.play("tick", -8.0, 1.8, 0.1)
			1:
				timer -= dt
				position = home + Vector2(randf_range(-2.5, 2.5), 0)
				if timer <= 0.0:
					state = 2
					position = home
			2:
				vy = minf(vy + 2600.0 * dt, 1300.0)
				position.y += vy * dt
				if level.point_solid(position + Vector2(0, 30)):
					state = 3
					visible = false
					level.fx.shatter(position + Vector2(0, 20), Color(0.8, 0.93, 1.0))
					Sfx.play("crumble", -8.0, 1.6, 0.1)
		queue_redraw()

	func hits(r: Rect2) -> bool:
		if state == 3:
			return false
		return Rect2(position + Vector2(-14, -28), Vector2(28, 56)).intersects(r)

	func _draw() -> void:
		var top := Vector2(0, -32)
		var body := PackedVector2Array([top + Vector2(-20, 0), top + Vector2(20, 0), Vector2(0, 34)])
		draw_colored_polygon(PackedVector2Array([top + Vector2(-24, -3), top + Vector2(24, -3), Vector2(0, 39)]), Color(0.18, 0.2, 0.28))
		draw_colored_polygon(body, Color(0.78, 0.92, 1.0))
		draw_colored_polygon(PackedVector2Array([top + Vector2(-12, 0), top + Vector2(-2, 0), Vector2(-3, 18)]), Color(1, 1, 1, 0.8))


## Bonus star: only counts when the level is finished in the same life.
class Star extends Node2D:
	var level
	var home := Vector2.ZERO
	var t := 0.0
	var taken := false

	func setup(lv, pos: Vector2, _d: Dictionary) -> void:
		level = lv
		home = pos
		z_index = 3
		reset()

	func reset() -> void:
		taken = false
		visible = true
		position = home

	func tick(dt: float) -> void:
		t += dt
		if taken:
			return
		position = home + Vector2(0, sin(t * 3.0) * 5.0)
		if level.player_alive() and level.player_rect().grow(6.0).has_point(position):
			taken = true
			visible = false
			level.star_taken(position)
		queue_redraw()

	func _draw() -> void:
		var glow := 0.25 + 0.1 * sin(t * 5.0)
		draw_circle(Vector2.ZERO, 30.0, Color(1.0, 0.9, 0.3, glow * 0.5))
		draw_circle(Vector2.ZERO, 20.0, Color(1.0, 0.95, 0.5, glow))
		var s := 1.0 + 0.08 * sin(t * 6.0)
		draw_set_transform(Vector2.ZERO, sin(t * 2.0) * 0.2, Vector2(s, s))
		draw_texture_rect(Game.tex("tiles/star"), Rect2(-32, -32, 64, 64), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The energy crystal at the end of every level.
class Goal extends Node2D:
	var level
	var home := Vector2.ZERO
	var t := 0.0
	var gem := "gem_blue"

	func setup(lv, pos: Vector2, d: Dictionary) -> void:
		level = lv
		home = pos
		gem = d.get("gem", "gem_blue")
		z_index = 3
		position = home

	func reset() -> void:
		visible = true

	func tick(dt: float) -> void:
		t += dt
		position = home + Vector2(0, sin(t * 2.4) * 7.0)
		if int(t * 60.0) % 9 == 0 and visible:
			level.fx.sparkle(position + Vector2(randf_range(-30, 30), randf_range(-30, 30)), level.gem_color)
		queue_redraw()

	func trigger_rect() -> Rect2:
		return Rect2(home - Vector2(30, 34), Vector2(60, 68))

	func _draw() -> void:
		var c: Color = level.gem_color
		for i in 3:
			var r := 46.0 - float(i) * 12.0 + sin(t * 4.0 + float(i)) * 3.0
			draw_circle(Vector2.ZERO, r, Color(c, 0.10 + 0.06 * float(i)))
		# rotating light rays
		for i in 6:
			var a := t * 0.8 + float(i) * TAU / 6.0
			var p1 := Vector2(cos(a - 0.12), sin(a - 0.12)) * 70.0
			var p2 := Vector2(cos(a + 0.12), sin(a + 0.12)) * 70.0
			draw_colored_polygon(PackedVector2Array([Vector2.ZERO, p1, p2]), Color(1, 1, 1, 0.07))
		var sx := 1.25 * (0.85 + 0.15 * absf(cos(t * 1.6)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(sx, 1.25))
		draw_texture_rect(Game.tex("tiles/" + gem), Rect2(-32, -32, 64, 64), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Lava that rises over time (chase levels).
class RisingLava extends Node2D:
	var level
	var start_y := 0.0
	var speed := 40.0
	var delay := 1.0
	var max_y := 0.0
	var t := 0.0
	var surface := 0.0
	var width := 0.0

	func setup(lv, _pos: Vector2, d: Dictionary) -> void:
		level = lv
		start_y = float(d["y"]) * T
		speed = float(d.get("speed", 0.8)) * T
		delay = float(d.get("delay", 1.2))
		max_y = float(d.get("stop", -100.0)) * T
		width = lv.width_px
		z_index = 6
		reset()

	func reset() -> void:
		t = 0.0
		surface = start_y
		queue_redraw()

	func tick(dt: float) -> void:
		t += dt
		if level.timer_running():
			if t > delay:
				surface = maxf(start_y - (t - delay) * speed, max_y)
		else:
			t = 0.0
		queue_redraw()

	func hits(r: Rect2) -> bool:
		return r.end.y > surface + 14.0

	func _draw() -> void:
		var bottom: float = level.height_px + 400.0
		var x0 := -64.0
		var top := surface
		draw_rect(Rect2(x0, top + 30.0, width + 128.0, bottom - top), Color(0.9, 0.36, 0.12))
		var n := int((width + 128.0) / 64.0) + 1
		var off := fposmod(t * 30.0, 64.0)
		for i in n + 1:
			draw_texture_rect(Game.tex("tiles/lava_top"), Rect2(x0 + float(i) * 64.0 - off, top, 64, 64), false)
		draw_rect(Rect2(x0, top - 90.0, width + 128.0, 90.0), Color(1.0, 0.45, 0.1, 0.08))


## Checkpoint flag: red until Blip runs past it, then it waves green and Blip comes back here
## after a death (a manual restart goes back to the start of the level).
class Checkpoint extends Node2D:
	var level
	var home := Vector2.ZERO
	var active := false
	var t := 0.0
	var pop := 0.0

	func setup(lv, pos: Vector2, _d: Dictionary) -> void:
		level = lv
		home = pos
		position = pos
		z_index = 2

	func reset() -> void:
		active = false
		pop = 0.0
		queue_redraw()

	func spawn_point() -> Vector2:
		return Vector2(home.x, home.y + T * 0.5 - 22.0)

	func trigger_rect() -> Rect2:
		return Rect2(home.x - 36.0, home.y - 96.0, 72.0, 128.0)

	func activate() -> void:
		active = true
		pop = 1.0
		queue_redraw()

	func tick(dt: float) -> void:
		t += dt
		pop = maxf(0.0, pop - dt * 2.5)
		queue_redraw()

	func _draw() -> void:
		var s := 1.0 + pop * 0.35
		draw_set_transform(Vector2(0, 32), 0.0, Vector2(s, s))
		if active:
			var f := "tiles/flag_green_a" if int(t * 6.0) % 2 == 0 else "tiles/flag_green_b"
			draw_texture_rect(Game.tex(f), Rect2(-32, -64, 64, 64), false)
		else:
			draw_texture_rect(Game.tex("tiles/flag_red_a"), Rect2(-32, -64, 64, 64), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)



## Gold coin laid along a good route. Once taken it stays taken for this visit to the level,
## even after a death, and is paid out when the level is cleared.
class Coin extends Node2D:
	var level
	var home := Vector2.ZERO
	var taken := false
	var t := 0.0
	var reach := 0.0

	func setup(lv, pos: Vector2, _d: Dictionary) -> void:
		level = lv
		reach = Meta.magnet_reach()
		home = pos
		position = pos
		t = pos.x * 0.004
		z_index = 3

	func tick(dt: float) -> void:
		if taken:
			return
		t += dt
		position = home + Vector2(0, sin(t * 3.2) * 3.0)
		var pr: Rect2 = level.player_rect()
		var rr: float = reach + level.magnet_extra()
		if rr > 0.0 and level.player_alive():
			# ship antenna / gift magnet: coins near Blip fly to it
			var to: Vector2 = pr.get_center() - home
			if to.length() < 40.0 + rr:
				home += to * minf(1.0, dt * 9.0)
				position = home
		if level.player_alive() and pr.grow(10.0).has_point(position):
			taken = true
			visible = false
			level.coin_taken(position)
			return
		queue_redraw()

	func _draw() -> void:
		# a real spinning gold coin (12 rendered frames) with a soft glow and a glint now and then
		var f := int(floor(t * 10.0)) % 12
		draw_circle(Vector2.ZERO, 30.0, Color(1.0, 0.85, 0.3, 0.13))
		draw_texture_rect(Game.tex("coin/spin_%02d" % f), Rect2(-25, -25, 50, 50), false)
		var g := fmod(t * 0.7, 3.0)
		if g < 0.35:
			var k := sin(g / 0.35 * PI)
			var c := Vector2(-8, -9)
			draw_line(c - Vector2(11, 0) * k, c + Vector2(11, 0) * k, Color(1, 1, 0.9, k), 3.0, true)
			draw_line(c - Vector2(0, 11) * k, c + Vector2(0, 11) * k, Color(1, 1, 0.9, k), 3.0, true)

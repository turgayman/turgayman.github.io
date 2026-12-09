extends RefCounted
## More on the road: gift boxes (a shower of gold and a power-up), big gems worth five coins and
## little enemies walking up and down the floors (jump on them for gold, touch them from the side
## and it is over). They are placed by populate() along the path the coins mark, which is a
## path the solver found, so they never block the way.

const T := 64.0
const TL = preload("res://scripts/tiles.gd")

const WALKERS := ["slime_normal", "ladybug", "snail", "slime_fire"]  # per world
const GEMS := ["gem_blue", "gem_yellow", "gem_green", "gem_red"]


## Adds the extras to a freshly built level (story, daily or endless; not boss arenas).
static func populate(lv) -> void:
	if lv.boss != null:
		return
	var cs: Array = lv.data.get("coins", [])
	if cs.size() < 6:
		return
	var seed_s := "%s-%d-%d" % [lv.level_id, lv.world_index, lv.run_seed]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_s)
	var by_x := cs.duplicate()
	by_x.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var used := {}
	# a gift box about half way, gems at a quarter and near the end
	var picks := [[0.52, "gift"], [0.26, "gem"], [0.8, "gem"]]
	if by_x.size() > 30:
		picks.append([0.92, "gift"])
	for pk in picks:
		var i := clampi(int(float(by_x.size()) * float(pk[0])), 1, by_x.size() - 2)
		while used.has(i) and i < by_x.size() - 1:
			i += 1
		used[i] = true
		var c: Array = by_x[i]
		var pos := Vector2(float(c[0]) * T, float(c[1]) * T)
		_remove_coin(lv, pos)
		if pk[1] == "gift":
			var g := Gift.new()
			lv.add_child(g)
			g.setup(lv, pos, {})
			lv.objects.append(g)
		else:
			var gm := Gem.new()
			lv.add_child(gm)
			# never the colour of this level's goal crystal, so a bonus gem is not mistaken for the goal
			var goal_gem: String = lv.goal.gem if lv.goal != null else ""
			var pick: Array = GEMS.filter(func(g): return g != goal_gem and g != "gem_blue")
			gm.setup(lv, pos, {"tex": pick[lv.world_index % pick.size()]})
			lv.objects.append(gm)
	# walkers on long flat floors the path runs over
	if lv.mode == "story" and lv.world_index == 0 and lv.level_index < 2:
		return
	var want := clampi(int(lv.w / 16), 1, 4)
	var segs := _floor_segments(lv, by_x)
	_shuffle(segs, rng)
	var n := 0
	for s in segs:
		if n >= want:
			break
		var wk := Walker.new()
		lv.add_child(wk)
		wk.setup(lv, Vector2((float(s[0]) + float(s[1]) + 1.0) * 0.5 * T, float(s[2]) * T),
			{"x0": float(s[0]) * T + 26.0, "x1": (float(s[1]) + 1.0) * T - 26.0, "kind": WALKERS[lv.world_index % WALKERS.size()],
			"dir": -1.0 if rng.randf() < 0.5 else 1.0})
		lv.objects.append(wk)
		lv.hazards.append(wk)
		n += 1


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


static func _remove_coin(lv, pos: Vector2) -> void:
	for c in lv.coins:
		if c.home.distance_to(pos) < 4.0:
			lv.coins.erase(c)
			c.queue_free()
			return


static func _solid(k: int) -> bool:
	return k == TL.SOLID or k == TL.METAL or k == TL.ICE


## Runs of floor at least 5 tiles long with two clear tiles above, that coins pass over (so the
## path goes there), away from the start, the flags and the crystal. [x0, x1, top_row]
static func _tall_wall(lv, x: int, y: int) -> bool:
	if x < 0 or x >= lv.w:
		return false
	return _solid(lv.cell(x, y - 1)) and _solid(lv.cell(x, y - 2)) and _solid(lv.cell(x, y - 3))


static func _floor_segments(lv, coins: Array) -> Array:
	var out: Array = []
	var avoid: Array = [lv.spawn_pos]
	for cp in lv.checkpoints:
		avoid.append(cp.home)
	if lv.goal != null:
		avoid.append(lv.goal.position)
	for y in range(2, lv.h):
		var x := 0
		while x < lv.w:
			var ok: bool = _solid(lv.cell(x, y)) and lv.cell(x, y - 1) == TL.EMPTY and lv.cell(x, y - 2) == TL.EMPTY
			if not ok:
				x += 1
				continue
			var x0 := x
			while x < lv.w and _solid(lv.cell(x, y)) and lv.cell(x, y - 1) == TL.EMPTY and lv.cell(x, y - 2) == TL.EMPTY:
				x += 1
			var x1 := x - 1
			# keep away from the foot of a tall wall: that is where Blip stops to climb
			if _tall_wall(lv, x1 + 1, y):
				x1 -= 4
			if _tall_wall(lv, x0 - 1, y):
				x0 += 4
			if x1 - x0 < 3:
				continue
			# cut out the start, the flags and the crystal (2 tiles each side)
			var parts: Array = [[x0, x1]]
			for av: Vector2 in avoid:
				if absf(av.y - float(y) * T) > 3.0 * T:
					continue
				var ax := int(floorf(av.x / T))
				var keep: Array = []
				for pr in parts:
					if ax + 2 < int(pr[0]) or ax - 2 > int(pr[1]):
						keep.append(pr)
						continue
					if ax - 3 >= int(pr[0]):
						keep.append([int(pr[0]), ax - 3])
					if ax + 3 <= int(pr[1]):
						keep.append([ax + 3, int(pr[1])])
				parts = keep
			for pr in parts:
				var a0: int = pr[0]
				var a1: int = pr[1]
				if a1 - a0 + 1 < 4:
					continue
				var on_path := false
				for c in coins:
					var cx := float(c[0])
					var cy := float(c[1])
					if cx >= float(a0) and cx <= float(a1) + 1.0 and cy < float(y) and cy > float(y) - 3.5:
						on_path = true
						break
				if on_path:
					out.append([a0, a1, y])
	return out


# ====================================================================== walker

## Walks up and down its floor. Jump on it: it is squashed, Blip bounces and gets 3 coins.
class Walker extends Node2D:
	var level
	var home := Vector2.ZERO
	var x0 := 0.0
	var x1 := 0.0
	var dir := 1.0
	var kind := "slime_normal"
	var dead := false
	var dead_t := 0.0
	var t := 0.0
	var start_dir := 1.0

	func setup(lv, pos: Vector2, d: Dictionary) -> void:
		level = lv
		home = pos
		x0 = float(d.get("x0", pos.x - 100.0))
		x1 = float(d.get("x1", pos.x + 100.0))
		kind = String(d.get("kind", "slime_normal"))
		start_dir = float(d.get("dir", 1.0))
		z_index = 3
		reset()

	func reset() -> void:
		position = home
		dir = start_dir
		dead = false
		dead_t = 0.0
		visible = true

	func speed() -> float:
		return 55.0 if kind == "snail" else 85.0

	func tick(dt: float) -> void:
		t += dt
		if dead:
			dead_t += dt
			visible = dead_t < 0.6
			queue_redraw()
			return
		position.x += dir * speed() * dt
		if position.x > x1:
			position.x = x1
			dir = -1.0
		elif position.x < x0:
			position.x = x0
			dir = 1.0
		queue_redraw()

	func body() -> Rect2:
		return Rect2(position.x - 24.0, position.y - 36.0, 48.0, 36.0)

	func hits(r: Rect2) -> bool:
		if dead:
			return false
		var b := body()
		if not b.intersects(r):
			return false
		var pl = level.player
		if pl.vel.y > 0.0 and r.end.y < b.position.y + 22.0:
			_squash()
			pl.bounce(820.0)
			return false
		return true

	func _squash() -> void:
		dead = true
		dead_t = 0.0
		Sfx.play("splat", -3.0, 1.3)
		Game.vibrate(30, 0.4)
		level.fx.puff(position + Vector2(0, -16), 10, Color(1, 1, 1, 0.9))
		level.shake(5.0)
		for i in 3:
			level.coin_taken(position + Vector2(randf_range(-20, 20), -40.0 - float(i) * 14.0))
		Meta.inc("stomps", 1)
		Meta.mission_event("stomp", 1)

	func _draw() -> void:
		var tex: Texture2D
		if dead:
			var flat := kind + "_flat"
			tex = Game.tex("enemies/" + (flat if ResourceLoader.exists("res://assets/enemies/%s.png" % flat) else kind + "_rest"))
			draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.1, 0.5))
			draw_texture_rect(tex, Rect2(-32, -64, 64, 64), false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		var f := "a" if int(t * 6.0) % 2 == 0 else "b"
		tex = Game.tex("enemies/%s_walk_%s" % [kind, f])
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-dir, 1.0))
		draw_texture_rect(tex, Rect2(-32, -62, 64, 64), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ====================================================================== gem

## A big gem: five coins at once.
class Gem extends Node2D:
	var level
	var home := Vector2.ZERO
	var taken := false
	var t := 0.0
	var tex := "gem_blue"

	func setup(lv, pos: Vector2, d: Dictionary) -> void:
		level = lv
		home = pos
		position = pos
		tex = String(d.get("tex", "gem_blue"))
		t = pos.x * 0.01
		z_index = 3

	func reset() -> void:
		pass  # like coins: once taken, it stays taken

	func tick(dt: float) -> void:
		if taken:
			return
		t += dt
		position = home + Vector2(0, sin(t * 2.6) * 5.0)
		if level.player_alive() and level.player_rect().grow(12.0).has_point(position):
			taken = true
			visible = false
			for i in 5:
				level.coin_taken(position + Vector2(randf_range(-18, 18), randf_range(-18, 18)))
			level.fx.ring(position, Color(1, 1, 1), 90.0)
			level.fx.ring(position, level.gem_color, 60.0)
			Sfx.play("star", -6.0, 1.5)
			level.hud.float_gold(position, 5)
			Meta.mission_event("gem", 1)
			return
		queue_redraw()

	func _draw() -> void:
		var g := 0.35 + 0.15 * sin(t * 5.0)
		draw_circle(Vector2.ZERO, 36.0, Color(level.gem_color, g * 0.35))
		var s := 1.0 + 0.06 * sin(t * 4.0)
		draw_set_transform(Vector2.ZERO, sin(t * 1.5) * 0.12, Vector2(s, s))
		draw_texture_rect(Game.tex("tiles/" + tex), Rect2(-30, -30, 60, 60), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var k := fmod(t * 0.8, 2.5)
		if k < 0.3:
			var a := sin(k / 0.3 * PI)
			var c := Vector2(10, -12)
			draw_line(c - Vector2(12, 0) * a, c + Vector2(12, 0) * a, Color(1, 1, 1, a), 3.0, true)
			draw_line(c - Vector2(0, 12) * a, c + Vector2(0, 12) * a, Color(1, 1, 1, a), 3.0, true)


# ====================================================================== gift

## A wrapped present. Touch it: it bursts open with 10 coins and a power-up for this level
## (shield, magnet or double gold).
class Gift extends Node2D:
	const POWERS := ["shield", "magnet", "x2"]
	var level
	var home := Vector2.ZERO
	var taken := false
	var t := 0.0
	var col := Color(0.95, 0.35, 0.4)

	func setup(lv, pos: Vector2, _d: Dictionary) -> void:
		level = lv
		home = pos
		position = pos
		z_index = 3
		col = [Color(0.95, 0.35, 0.4), Color(0.4, 0.62, 0.98), Color(0.62, 0.45, 0.92)][int(absf(pos.x)) % 3]

	func reset() -> void:
		pass

	func tick(dt: float) -> void:
		if taken:
			return
		t += dt
		position = home + Vector2(0, sin(t * 2.2) * 4.0)
		if level.player_alive() and level.player_rect().grow(14.0).has_point(position):
			_open()
			return
		queue_redraw()

	func _open() -> void:
		taken = true
		visible = false
		var p := position
		for i in 10:
			level.coin_taken(p + Vector2(randf_range(-24, 24), randf_range(-24, 24)))
		level.fx.confetti(p, 30)
		level.fx.ring(p, Color(1, 1, 1), 120.0)
		level.fx.ring(p, col, 80.0)
		level.shake(6.0)
		Sfx.play("unlock", -2.0, 1.1)
		Sfx.play("crystal", -8.0, 1.6)
		Game.vibrate(60, 0.5)
		var pw: String = POWERS[(int(absf(home.x)) / 64 + level.world_index) % POWERS.size()]
		level.give_power(pw)
		level.hud.float_gold(p, 10)
		Meta.inc("gifts", 1)
		Meta.mission_event("gift", 1)

	func _draw() -> void:
		var wob := sin(t * 7.0) * 0.06 if fmod(t, 2.4) < 0.5 else 0.0
		draw_circle(Vector2.ZERO, 40.0, Color(1.0, 0.9, 0.5, 0.18 + 0.08 * sin(t * 4.0)))
		draw_set_transform(Vector2.ZERO, wob, Vector2.ONE)
		var ink := Color(0.16, 0.16, 0.23)
		var box := Rect2(-24, -16, 48, 38)
		draw_rect(box.grow(4.0), ink)
		draw_rect(box, col)
		draw_rect(Rect2(-24, 6, 48, 16), col.darkened(0.15))
		var lid := Rect2(-28, -26, 56, 14)
		draw_rect(lid.grow(4.0), ink)
		draw_rect(lid, col.lightened(0.12))
		# ribbon and bow
		var rib := Color(1.0, 0.86, 0.3)
		draw_rect(Rect2(-6, -26, 12, 48), rib)
		for s: float in [-1.0, 1.0]:
			var pts := PackedVector2Array([Vector2(0, -27), Vector2(s * 20, -44), Vector2(s * 24, -30)])
			draw_colored_polygon(pts, rib)
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), ink, 3.5, true)
		draw_circle(Vector2(0, -28), 6.0, ink)
		draw_circle(Vector2(0, -28), 4.0, rib)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_string(Game.font_title, Vector2(-30, 12), "?", HORIZONTAL_ALIGNMENT_CENTER, 60, 26, Color(1, 1, 1, 0.9))

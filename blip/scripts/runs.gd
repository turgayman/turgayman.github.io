extends RefCounted
## Levels built from the checked pieces in chunks.gd: the daily level (the same for everyone on a
## given day) and the endless run (harder the further you go, with a storm chasing you).

const Chunks = preload("res://scripts/chunks.gd")
const Levels = preload("res://scripts/levels.gd")

const DAILY_PIECES := 8
const ENDLESS_PIECES := 70
const MONTHS := ["Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran", "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"]


static func today_seed() -> int:
	var d := Time.get_date_dict_from_system()
	return int(d["year"]) * 10000 + int(d["month"]) * 100 + int(d["day"])


static func today_name() -> String:
	var d := Time.get_date_dict_from_system()
	return "%d %s" % [int(d["day"]), MONTHS[int(d["month"]) - 1]]


static func daily_theme(seed: int) -> int:
	return seed % Levels.WORLDS.size()


static func _tier(mode: String, i: int, rng: RandomNumberGenerator) -> int:
	if mode == "daily":
		if i < 2:
			return 1
		return 3 if rng.randf() < 0.3 else 2
	# endless: easy start, then more and more hard pieces
	if i < 4:
		return 1
	var hard := clampf(float(i - 8) / 40.0, 0.0, 0.6)
	var mid := clampf(float(i) / 12.0, 0.3, 0.8)
	var r := rng.randf()
	if r < hard:
		return 3
	if r < hard + mid * (1.0 - hard):
		return 2
	return 1


static func _pick(tier: int, last: int, rng: RandomNumberGenerator) -> int:
	var pool: Array = []
	for i in Chunks.PIECES.size():
		if int(Chunks.PIECES[i]["tier"]) == tier and i != last:
			pool.append(i)
	if pool.is_empty():
		return rng.randi() % Chunks.PIECES.size()
	return int(pool[rng.randi() % pool.size()])


static func _shift_ent(e: Dictionary, ox: int) -> Dictionary:
	var d: Dictionary = e.duplicate(true)
	if d.has("path"):
		var pts: Array = []
		for p in d["path"]:
			pts.append([float(p[0]) + ox, float(p[1])])
		d["path"] = pts
	if d.has("cx"):
		d["cx"] = float(d["cx"]) + ox
	if d.has("x"):
		d["x"] = int(d["x"]) + ox
	return d


## A level dictionary in the same shape as the ones in levels.gd.
static func build(mode: String, seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var n := DAILY_PIECES if mode == "daily" else ENDLESS_PIECES
	var rows: Array = []
	for y in 14:
		rows.append(("." if y < 10 else "#").repeat(6))
	var ents: Array = []
	var coins: Array = []
	var cps: Array = []
	var ox := 6
	var last := -1
	var tsum := 0.0
	for i in n:
		var idx := _pick(_tier(mode, i, rng), last, rng)
		last = idx
		var p: Dictionary = Chunks.PIECES[idx]
		var m: Array = p["map"]
		for y in 14:
			rows[y] += String(m[y])
		for e in p["ents"]:
			ents.append(_shift_ent(e, ox))
		for c in p["coins"]:
			coins.append([float(c[0]) + ox, float(c[1])])
		if mode == "daily" and i > 0 and i % 2 == 0:
			cps.append([ox, 9])
		tsum += float(p["time"])
		ox += int(p["w"])
	var tail := 9 if mode == "daily" else 12
	for y in 14:
		rows[y] += ("." if y < 10 else "#").repeat(tail)
	var r0: String = rows[9]
	rows[9] = r0.substr(0, 2) + "P" + r0.substr(3)
	var gx := ox + tail - 4
	var rg: String = rows[9]
	rows[9] = rg.substr(0, gx) + "G" + rg.substr(gx + 1)
	var nm := "Günün Bölümü" if mode == "daily" else "Sonsuz Koşu"
	return {"name": nm, "par": snappedf(tsum * 1.5 + 4.0, 0.5), "map": rows, "ents": ents, "coins": coins, "cps": cps}


# ---------------------------------------------------------------- the storm of the endless run

## A wall of storm cloud that rolls in from the left and keeps speeding up. It never falls more
## than a little over a screen behind, so stopping is never safe for long.
class Storm extends Node2D:
	var level
	var x := 0.0
	var t := 0.0
	var _flash := 0.0

	func setup(lv, pos: Vector2, _d: Dictionary) -> void:
		level = lv
		z_index = 6
		x = pos.x - 900.0

	func reset() -> void:
		x = level.spawn_pos.x - 900.0
		t = 0.0

	func speed() -> float:
		return minf(470.0, 200.0 + t * 2.4)

	func tick(dt: float) -> void:
		if not level.timer_running() or not level.player_alive():
			queue_redraw()
			return
		t += dt
		x += speed() * dt
		x = maxf(x, level.player_pos().x - 1100.0)
		_flash = maxf(0.0, _flash - dt * 3.0)
		if randf() < dt * 0.4:
			_flash = 1.0
			if level.on_screen(Vector2(x, level.player_pos().y), 200.0):
				Sfx.play("cannon", -14.0, 0.5)
		queue_redraw()

	func hits(r: Rect2) -> bool:
		return r.position.x < x - 20.0

	func gap() -> float:
		return level.player_pos().x - x

	func _draw() -> void:
		var top := -200.0
		var bot: float = level.height_px + 300.0
		var body := Color(0.32, 0.24, 0.45)
		draw_rect(Rect2(x - 3000.0, top, 3000.0, bot - top), body)
		# bubbly front edge
		var k := 0
		var y := top
		while y < bot:
			var r := 46.0 + 14.0 * sin(t * 3.0 + float(k) * 1.7)
			draw_circle(Vector2(x - 10.0 + sin(t * 4.0 + float(k)) * 8.0, y), r, body)
			draw_circle(Vector2(x - 30.0 + sin(t * 4.0 + float(k)) * 8.0, y + 20.0), r * 0.7, body.lightened(0.12))
			y += 70.0
			k += 1
		# angry eyes at Blip's height
		var ey: float = level.player_pos().y - 30.0
		for s in [-1.0, 1.0]:
			var e := Vector2(x - 70.0 + s * 34.0, ey)
			draw_circle(e, 20.0, Color(1, 1, 0.85))
			draw_circle(e + Vector2(7, 2), 9.0, Color(0.16, 0.16, 0.23))
			draw_line(e + Vector2(-22, -30 - s * 6.0), e + Vector2(20, -18 + s * 6.0), Color(0.16, 0.16, 0.23), 7.0, true)
		# lightning
		if _flash > 0.0:
			var pts := PackedVector2Array()
			var lx := x - 40.0
			var ly: float = level.player_pos().y - 420.0
			for i in 7:
				pts.append(Vector2(lx + (30.0 if i % 2 == 0 else -20.0), ly + float(i) * 70.0))
			draw_polyline(pts, Color(1.0, 0.95, 0.5, _flash), 8.0, true)

extends Node2D
## Particle effects drawn in one node: dust puffs, sparkles, embers, debris, and the goo
## splatter that sticks to the level when Blip dies (kept as decals on a separate layer).

const GOO := Color(0.38, 0.85, 0.62)
const GOO_DARK := Color(0.16, 0.45, 0.36)

var level
var decals: Node2D
var _p: Array = []  # particles: Dictionary
var _decal_data: Array = []


func _ready() -> void:
	z_index = 7


func clear_all() -> void:
	_p.clear()
	queue_redraw()


func _add(d: Dictionary) -> void:
	if _p.size() > 700:
		_p.pop_front()
	d["age"] = 0.0
	_p.append(d)


# ------------------------------------------------------------- emitters

func dust(pos: Vector2, v: Vector2, size: float = 1.0) -> void:
	_add({"k": "dust", "p": pos, "v": v + Vector2(randf_range(-20, 20), randf_range(-15, 5)),
		"life": randf_range(0.28, 0.42), "r": randf_range(7.0, 11.0) * size, "c": Color(1, 1, 1, 0.85)})


func jump_puff(pos: Vector2) -> void:
	for s in [-1.0, 1.0]:
		for i in 3:
			dust(pos + Vector2(s * 6.0, 0), Vector2(s * randf_range(60, 140), randf_range(-30, -5)), 0.8)


func land_puff(pos: Vector2, k: float) -> void:
	var n := 3 + int(k * 5.0)
	for s in [-1.0, 1.0]:
		for i in n:
			dust(pos + Vector2(s * 8.0, 0), Vector2(s * randf_range(80, 220) * (0.6 + k), randf_range(-40, -5)), 0.7 + k * 0.5)


func wall_puff(pos: Vector2, dir: int) -> void:
	for i in 6:
		dust(pos, Vector2(-float(dir) * randf_range(60, 180), randf_range(-120, 60)), 0.8)


func puff(pos: Vector2, n: int, c: Color) -> void:
	for i in n:
		var a := randf() * TAU
		_add({"k": "dust", "p": pos, "v": Vector2(cos(a), sin(a)) * randf_range(60, 200), "life": randf_range(0.3, 0.5),
			"r": randf_range(6.0, 12.0), "c": c})


func ring(pos: Vector2, c: Color, r_end: float = 90.0) -> void:
	_add({"k": "ring", "p": pos, "v": Vector2.ZERO, "life": 0.4, "r": r_end, "c": c})


func sparkle(pos: Vector2, c: Color) -> void:
	_add({"k": "spark", "p": pos, "v": Vector2(0, -20), "life": randf_range(0.5, 0.9), "r": randf_range(5.0, 9.0), "c": c})


func ember(pos: Vector2) -> void:
	_add({"k": "dot", "p": pos, "v": Vector2(randf_range(-30, 30), randf_range(-80, -20)), "life": 0.35,
		"r": randf_range(3.0, 5.0), "c": Color(1.0, randf_range(0.5, 0.8), 0.2), "g": -100.0})


func debris(pos: Vector2, tex: Texture2D, n: int) -> void:
	for i in n:
		var src := Rect2(randi_range(0, 2) * 21, randi_range(0, 2) * 21, 21, 21)
		_add({"k": "chunk", "p": pos + Vector2(randf_range(-20, 20), randf_range(-20, 20)),
			"v": Vector2(randf_range(-220, 220), randf_range(-420, -120)), "life": 1.0, "r": 0.0,
			"rot": randf() * TAU, "w": randf_range(-10, 10), "tex": tex, "src": src, "g": 2400.0, "c": Color.WHITE})


func shatter(pos: Vector2, c: Color) -> void:
	for i in 10:
		_add({"k": "shard", "p": pos, "v": Vector2(randf_range(-260, 260), randf_range(-420, -80)), "life": 0.7,
			"r": randf_range(5.0, 9.0), "rot": randf() * TAU, "w": randf_range(-14, 14), "g": 2400.0, "c": c})


## Death splatter: goo drops fly out and stick where they land.
func splat(pos: Vector2, v: Vector2) -> void:
	for i in 34:
		var a := randf() * TAU
		var sp := randf_range(250, 900)
		var dv := Vector2(cos(a), sin(a)) * sp + v * 0.35 + Vector2(0, -200)
		_add({"k": "goo", "p": pos + Vector2(randf_range(-8, 8), randf_range(-8, 8)), "v": dv, "life": 1.6,
			"r": randf_range(4.0, 10.0), "c": GOO, "g": 2200.0})
	for i in 8:
		puff(pos, 1, Color(GOO.lightened(0.4), 0.9))
	ring(pos, Color(1, 1, 1, 0.9), 110.0)


## Blip's body pops up, spins and falls off screen, so a death is impossible to miss.
func corpse(pos: Vector2, tex: Texture2D, facing: float) -> void:
	_add({"k": "corpse", "p": pos, "v": Vector2(-facing * 160.0, -950.0), "life": 1.3, "r": 0.0,
		"rot": 0.0, "w": -facing * 9.0, "tex": tex, "g": 2600.0, "c": Color.WHITE, "f": facing})
	_add({"k": "flash", "p": pos, "v": Vector2.ZERO, "life": 0.22, "r": 70.0, "c": Color(1, 1, 1)})


func _stick(pos: Vector2, r: float) -> void:
	if decals == null:
		return
	decals.add_blob(pos, r)


# ------------------------------------------------------------- update / draw

func _process(dt: float) -> void:
	if level != null and level.is_paused():
		return
	var i := 0
	while i < _p.size():
		var d: Dictionary = _p[i]
		d["age"] += dt
		if d["age"] >= d["life"]:
			_p.remove_at(i)
			continue
		var g: float = d.get("g", 0.0)
		var v: Vector2 = d["v"]
		v.y += g * dt
		if d["k"] == "dust":
			v *= exp(-dt * 6.0)
		var np: Vector2 = d["p"] + v * dt
		if d["k"] == "goo" and level != null and level.point_solid(np):
			_stick(d["p"], d["r"])
			_p.remove_at(i)
			continue
		d["p"] = np
		d["v"] = v
		if d.has("rot"):
			d["rot"] += float(d["w"]) * dt
		i += 1
	queue_redraw()


func _draw() -> void:
	for d in _p:
		var k: float = d["age"] / d["life"]
		var c: Color = d["c"]
		var p: Vector2 = d["p"]
		match d["k"]:
			"dust":
				var r: float = d["r"] * (0.6 + k * 0.8)
				draw_circle(p, r, Color(c, c.a * (1.0 - k)))
			"ring":
				var rr: float = d["r"] * (0.2 + 0.8 * (1.0 - (1.0 - k) * (1.0 - k)))
				draw_arc(p, rr, 0.0, TAU, 40, Color(c, c.a * (1.0 - k)), 6.0 * (1.0 - k) + 1.0, true)
			"spark":
				var s: float = d["r"] * sin(k * PI)
				if s < 0.6:
					continue
				var col := Color(c.lightened(0.5), 1.0 - k * 0.5)
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 1.6), p + Vector2(s * 0.35, 0), p + Vector2(0, s * 1.6), p + Vector2(-s * 0.35, 0)]), col)
				draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 1.6, 0), p + Vector2(0, s * 0.35), p + Vector2(s * 1.6, 0), p + Vector2(0, -s * 0.35)]), col)
			"dot":
				draw_circle(p, d["r"] * (1.0 - k), Color(c, 1.0 - k * 0.6))
			"goo":
				var gr: float = d["r"]
				draw_circle(p, gr + 2.0, GOO_DARK)
				draw_circle(p, gr, c)
				draw_circle(p + Vector2(-gr * 0.3, -gr * 0.3), gr * 0.35, Color(1, 1, 1, 0.5))
			"corpse":
				var cf: float = d["f"]
				draw_set_transform(p, d["rot"], Vector2(0.62 * cf, 0.62))
				var blink := 0.55 if int(d["age"] * 20.0) % 2 == 0 and d["age"] < 0.2 else 1.0
				draw_texture(d["tex"], Vector2(-64, -80), Color(1, blink, blink, 1.0 - k * k * 0.3))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"flash":
				draw_circle(p, d["r"] * (0.6 + k * 0.6), Color(1, 1, 1, 0.85 * (1.0 - k)))
			"chunk":
				draw_set_transform(p, d["rot"], Vector2.ONE)
				draw_texture_rect_region(d["tex"], Rect2(-10, -10, 20, 20), d["src"], Color(1, 1, 1, 1.0 - k * k))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"shard":
				var sr: float = d["r"]
				draw_set_transform(p, d["rot"], Vector2.ONE)
				draw_colored_polygon(PackedVector2Array([Vector2(0, -sr), Vector2(sr * 0.6, sr), Vector2(-sr * 0.6, sr)]), Color(c, 1.0 - k))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

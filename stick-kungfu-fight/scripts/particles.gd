extends Node2D
## Lightweight particle system drawn in one node. Set additive = true for glowing particles.
## Kinds: streak, dot, square, ring, blob, smoke, leaf, ember, shard, star, splash

const MAX_PARTS := 700

var additive := false
var parts: Array = []


func _ready() -> void:
	z_index = 20
	if additive:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m


func emit(kind: String, pos: Vector2, vel: Vector2, life: float, size: float, col: Color,
		grav: float = 0.0, drag: float = 0.0, spin: float = 0.0) -> void:
	if parts.size() >= MAX_PARTS:
		return
	parts.append({"k": kind, "p": pos, "v": vel, "life": life, "max": life, "s": size, "c": col,
		"g": grav, "d": drag, "r": randf() * TAU, "w": spin})


## Crescent slash arc: its bulge points towards angle rot, centered at pos.
func emit_arc(pos: Vector2, radius: float, rot: float, _facing: float, col: Color, life: float, thick: bool = false) -> void:
	if parts.size() >= MAX_PARTS:
		return
	parts.append({"k": "arc", "p": pos, "v": Vector2.ZERO, "life": life, "max": life, "s": radius, "c": col,
		"g": 0.0, "d": 0.0, "r": rot, "w": 0.0, "t": thick})


## Emits n particles in a cone around dir (radians spread), speed range, life range, size range.
func burst(kind: String, pos: Vector2, n: int, dir: Vector2, spread: float, spd: Vector2, life: Vector2,
		size: Vector2, col: Color, grav: float = 0.0, drag: float = 0.0) -> void:
	var base := dir.angle()
	for i in n:
		var a := base + randf_range(-spread, spread)
		var v := Vector2.from_angle(a) * randf_range(spd.x, spd.y)
		emit(kind, pos, v, randf_range(life.x, life.y), randf_range(size.x, size.y), col, grav, drag,
			randf_range(-8.0, 8.0))


func _process(delta: float) -> void:
	var i := parts.size() - 1
	while i >= 0:
		var q: Dictionary = parts[i]
		var life: float = q["life"] - delta
		if life <= 0.0:
			parts.remove_at(i)
		else:
			q["life"] = life
			var v: Vector2 = q["v"]
			var drag: float = q["d"]
			v.y += float(q["g"]) * delta
			if drag > 0.0:
				v *= maxf(0.0, 1.0 - drag * delta)
			q["v"] = v
			q["p"] = (q["p"] as Vector2) + v * delta
			q["r"] = float(q["r"]) + float(q["w"]) * delta
		i -= 1
	queue_redraw()


func _draw() -> void:
	for q in parts:
		var k: float = float(q["life"]) / float(q["max"])
		var p: Vector2 = q["p"]
		var s: float = q["s"]
		var c: Color = q["c"]
		var v: Vector2 = q["v"]
		match str(q["k"]):
			"streak":
				var ln := s * (0.4 + k) + v.length() * 0.03
				var d := v.normalized() if v.length() > 0.01 else Vector2.RIGHT
				draw_line(p, p - d * ln, Color(c, c.a * k), maxf(0.6, s * 0.22 * k + 0.4))
			"dot":
				draw_circle(p, s * (0.3 + 0.7 * k), Color(c, c.a * k))
			"square":
				var sz := maxf(1.0, s * (0.4 + 0.6 * k))
				draw_rect(Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(c, c.a * minf(1.0, k * 2.0)))
			"ring":
				draw_arc(p, s * (1.0 - k * k) + 1.0, 0.0, TAU, 28, Color(c, c.a * k), maxf(0.8, 3.0 * k))
			"blob":
				draw_circle(p, s * (0.5 + 0.5 * k), Color(c, c.a * minf(1.0, k * 1.6)))
			"smoke":
				draw_circle(p, s * (1.6 - 0.8 * k), Color(c, c.a * k * 0.5))
			"leaf":
				draw_set_transform(p, float(q["r"]), Vector2(1.0, 0.42))
				draw_circle(Vector2.ZERO, s, Color(c, c.a * minf(1.0, k * 3.0)))
				draw_set_transform(Vector2.ZERO)
			"ember":
				var f := 0.6 + 0.4 * sin(float(q["r"]) * 6.0)
				draw_circle(p, s * (0.5 + 0.5 * k), Color(c, c.a * k * f))
			"shard":
				draw_set_transform(p, float(q["r"]), Vector2.ONE)
				draw_colored_polygon(PackedVector2Array([Vector2(-s, -s * 0.3), Vector2(s, 0.0), Vector2(-s, s * 0.3)]), Color(c, c.a * k))
				draw_set_transform(Vector2.ZERO)
			"star":
				var r := s * (0.6 + 0.8 * (1.0 - k))
				var pts := PackedVector2Array()
				for j in 8:
					var ang := float(q["r"]) + TAU * float(j) / 8.0
					pts.append(p + Vector2.from_angle(ang) * (r if j % 2 == 0 else r * 0.28))
				draw_colored_polygon(pts, Color(c, c.a * k))
			"arc":
				var rr2 := s * (1.0 + (1.0 - k) * 0.35)
				var th := rr2 * (0.34 if bool(q.get("t", false)) else 0.22) * (0.4 + 0.6 * k)
				var rot := float(q["r"])
				var outer := PackedVector2Array()
				var inner := PackedVector2Array()
				var segs := 14
				for j in segs + 1:
					var tt := float(j) / float(segs)
					var ang3 := rot + lerpf(-1.25, 1.25, tt)
					var dv := Vector2.from_angle(ang3)
					outer.append(p + dv * rr2)
					inner.append(p + dv * (rr2 - th * sin(PI * tt)))
				inner.reverse()
				var poly := outer + inner
				draw_colored_polygon(poly, Color(c, c.a * minf(1.0, k * 1.8)))
			"splash":
				# irregular ink splash: several circles
				var rr := s * (0.7 + 0.3 * (1.0 - k))
				for j in 6:
					var ang2 := float(q["r"]) + float(j) * 1.1
					draw_circle(p + Vector2.from_angle(ang2) * rr * 0.6, rr * (0.35 + 0.1 * float(j % 3)), Color(c, c.a * minf(1.0, k * 2.0)))
				draw_circle(p, rr * 0.55, Color(c, c.a * minf(1.0, k * 2.0)))

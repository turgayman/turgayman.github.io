extends Node2D
## Procedural stage art. One script, three modes:
##   "back"   - background, screen space (inside a CanvasLayer behind the world)
##   "front"  - foreground silhouettes and weather, screen space (CanvasLayer above the world)
##   "ground" - ground and platforms, world space (child of the world)
## Glowing parts are drawn by an additive child node.

const Style = preload("res://scripts/style.gd")

var mode := "back"
var deco := "bamboo"
var level = null
var time := 0.0
var lightning := 0.0
var add_node: Node2D

const INK := Color(0.08, 0.07, 0.07)


func _ready() -> void:
	add_node = Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add_node.material = m
	add_child(add_node)
	add_node.draw.connect(_draw_add)
	if mode == "ground":
		z_index = -5


func _process(delta: float) -> void:
	time += delta
	if lightning > 0.0:
		lightning -= delta
	queue_redraw()
	add_node.queue_redraw()


# ------------------------------------------------------------------ helpers

func _h(i: int, s: int) -> float:
	var v := sin(float(i) * 12.9898 + float(s) * 78.233) * 43758.5453
	return v - floorf(v)


func _n1(x: float, s: int) -> float:
	var i := int(floorf(x))
	var f := x - floorf(x)
	f = f * f * (3.0 - 2.0 * f)
	return lerpf(_h(i, s), _h(i + 1, s), f)


func _vs() -> Vector2:
	return get_viewport_rect().size


func _cam() -> Vector2:
	if level == null or level.camera == null:
		return Vector2.ZERO
	return level.camera.get_screen_center_position()


func _zoom() -> float:
	if level == null or level.camera == null:
		return 1.0
	return level.camera.zoom.x


## Screen y of the ground line.
func _gy() -> float:
	var vs := _vs()
	return vs.y * 0.5 + (float(level.ground_y) - _cam().y) * _zoom()


func _sx(world_x: float, factor: float) -> float:
	return (world_x - _cam().x * factor) + _vs().x * 0.5


func _range(factor: float, spacing: float) -> Vector2i:
	var c := _cam().x * factor
	var hw := _vs().x * 0.5
	return Vector2i(int(floorf((c - hw) / spacing)) - 2, int(ceilf((c + hw) / spacing)) + 2)


func _grad(top: Color, bot: Color, y0: float, y1: float, bands: int = 48) -> void:
	var w := _vs().x
	for b in bands:
		var a := y0 + (y1 - y0) * float(b) / float(bands)
		var c := y0 + (y1 - y0) * float(b + 1) / float(bands)
		draw_rect(Rect2(0.0, a, w, c - a + 1.0), top.lerp(bot, float(b) / float(bands - 1)))


func _ridge(factor: float, base_y: float, height: float, col: Color, s: int, freq: float, sharp: bool = false) -> void:
	var vs := _vs()
	var pts := PackedVector2Array()
	var step := 6.0
	var x := -step
	var off := _cam().x * factor
	while x <= vs.x + step:
		var wx := (x + off) * freq
		var n := _n1(wx, s) * 0.65 + _n1(wx * 2.7, s + 9) * 0.35
		if sharp:
			n = pow(n, 1.6) * 1.3
		pts.append(Vector2(x, base_y - n * height))
		x += step
	pts.append(Vector2(vs.x + step, base_y + 2.0))
	pts.append(Vector2(-step, base_y + 2.0))
	draw_colored_polygon(pts, col)


func _fog(y0: float, y1: float, col: Color) -> void:
	var w := _vs().x
	var bands := 14
	for b in bands:
		var k := float(b) / float(bands - 1)
		var a := y0 + (y1 - y0) * float(b) / float(bands)
		draw_rect(Rect2(0.0, a, w, (y1 - y0) / float(bands) + 1.0), Color(col, col.a * k))


func _brush(a: Vector2, b: Vector2, wa: float, wb: float, col: Color) -> void:
	Style.brush(self, a, b, wa, wb, col)


# ------------------------------------------------------------------ dispatch

func _shadow_mode() -> bool:
	return level != null and str(level.style) == "shadow" and deco != "ruins"


func _draw() -> void:
	if level == null:
		return
	if _shadow_mode():
		match mode:
			"back":
				_sh_back()
			"front":
				_sh_front()
			"ground":
				_sh_ground()
		return
	match mode:
		"back":
			match deco:
				"bamboo":
					_bamboo_back()
				"temple":
					_temple_back()
				"docks":
					_docks_back()
				"city":
					_city_back()
				"palace":
					_palace_back()
				"ruins":
					_ruins_back()
		"front":
			match deco:
				"bamboo":
					_bamboo_front()
				"temple":
					_temple_front()
				"docks":
					_docks_front()
				"city":
					_city_front()
				"palace":
					_palace_front()
				"ruins":
					_ruins_front()
		"ground":
			_ground()


func _draw_add() -> void:
	if level == null:
		return
	if _shadow_mode():
		match mode:
			"back":
				_sh_back_add()
			"front":
				_sh_front_add()
			"ground":
				_sh_ground_add()
		return
	if mode == "back":
		match deco:
			"city":
				_city_back_add()
			"palace":
				_palace_back_add()
			"docks":
				_docks_back_add()
			"ruins":
				_ruins_back_add()
	elif mode == "front":
		match deco:
			"ruins":
				_ruins_front_add()
			"palace":
				_palace_front_add()
			"city":
				_city_front_add()
	elif mode == "ground":
		_ground_add()


# ================================================================== INK: BAMBOO FOREST

func _paper(top: Color, bot: Color) -> void:
	_grad(top, bot, 0.0, _vs().y)


func _ink_sun(pos: Vector2, r: float, col: Color) -> void:
	draw_circle(pos, r, col)
	for i in 14:
		var a := float(i) * TAU / 14.0 + 0.3
		draw_circle(pos + Vector2.from_angle(a) * r * 0.92, r * (0.12 + _h(i, 4) * 0.1), col)


func _bamboo_stalk(x: float, top: float, bottom: float, w: float, col: Color, seed_i: int, leaves: bool) -> void:
	var lean := (_h(seed_i, 3) - 0.5) * 10.0
	var a := Vector2(x + lean, top)
	var b := Vector2(x, bottom)
	_brush(b, a, w, w * 0.8, col)
	var paper := Color(0.93, 0.89, 0.8, col.a)
	var seg := 20.0 + _h(seed_i, 5) * 10.0
	var y := bottom - seg
	while y > top + 6.0:
		var k := (bottom - y) / (bottom - top)
		var px := lerpf(b.x, a.x, k)
		draw_rect(Rect2(px - w * 0.6, y, w * 1.2, 1.2), paper)
		if leaves and _h(int(y) + seed_i * 31, 6) > 0.72:
			var dir := -1.0 if _h(int(y) + seed_i, 8) > 0.5 else 1.0
			var sway := sin(time * 1.3 + float(seed_i)) * 1.5
			for j in 3:
				var ang := deg_to_rad(10.0 + float(j) * 22.0)
				var tip := Vector2(px, y) + Vector2(dir * cos(ang) * (16.0 + float(j) * 3.0) + sway, sin(ang) * 9.0)
				_brush(Vector2(px, y), tip, w * 0.9, 0.3, col)
		y -= seg


func _birds(gy: float) -> void:
	for f in 2:
		var bx := fmod(time * (10.0 + float(f) * 4.0) + float(f) * 260.0, _vs().x + 160.0) - 80.0
		var by := gy * (0.22 + float(f) * 0.12)
		for i in 5:
			var p := Vector2(bx - float(i) * 9.0 - float(i % 2) * 4.0, by + float(i) * 3.0 * (1.0 if i % 2 == 0 else 0.6))
			var flap := sin(time * 8.0 + float(i)) * 2.0
			_brush(p + Vector2(-4.0, -flap), p, 1.2, 0.6, Color(INK, 0.7))
			_brush(p, p + Vector2(4.0, -flap), 0.6, 1.2, Color(INK, 0.7))


func _bamboo_back() -> void:
	var vs := _vs()
	var gy := _gy()
	_paper(Color(0.96, 0.93, 0.85), Color(0.9, 0.84, 0.72))
	_ink_sun(Vector2(vs.x * 0.73 - _cam().x * 0.01, gy * 0.3), 30.0, Color(0.78, 0.13, 0.08))
	_ridge(0.04, gy - 20.0, 120.0, Color(INK, 0.09), 1, 0.006)
	_fog(gy - 90.0, gy - 10.0, Color(0.94, 0.9, 0.82, 0.8))
	_ridge(0.1, gy - 5.0, 90.0, Color(INK, 0.16), 2, 0.009)
	_fog(gy - 60.0, gy, Color(0.94, 0.9, 0.82, 0.75))
	_birds(gy)
	var r := _range(0.32, 18.0)
	for i in range(r.x, r.y):
		if _h(i, 10) < 0.35:
			continue
		var x := _sx(float(i) * 18.0 + _h(i, 11) * 8.0, 0.32)
		_bamboo_stalk(x, -10.0, gy, 2.2, Color(INK, 0.22), i, true)
	_fog(gy - 50.0, gy, Color(0.93, 0.88, 0.78, 0.6))
	var r2 := _range(0.6, 40.0)
	for i in range(r2.x, r2.y):
		if _h(i, 20) < 0.4:
			continue
		var x2 := _sx(float(i) * 40.0 + _h(i, 21) * 14.0, 0.6)
		_bamboo_stalk(x2, -10.0, gy + 2.0, 3.8, Color(INK, 0.55), i + 500, true)


func _bamboo_front() -> void:
	var vs := _vs()
	var r := _range(1.4, 260.0)
	for i in range(r.x, r.y):
		if _h(i, 40) < 0.55:
			continue
		var x := _sx(float(i) * 260.0 + _h(i, 41) * 60.0, 1.4)
		_bamboo_stalk(x, -20.0, vs.y + 10.0, 10.0, Color(INK, 0.92), i + 900, true)
	# grass silhouettes along the bottom edge
	var r2 := _range(1.25, 14.0)
	for i in range(r2.x, r2.y):
		var x2 := _sx(float(i) * 14.0, 1.25)
		var hh := 6.0 + _h(i, 44) * 12.0
		_brush(Vector2(x2, vs.y + 2.0), Vector2(x2 + (_h(i, 45) - 0.5) * 8.0, vs.y - hh), 2.2, 0.2, Color(INK, 0.85))
	# falling leaves
	for i in 16:
		var spd := 14.0 + _h(i, 50) * 16.0
		var y := fmod(time * spd + _h(i, 51) * vs.y, vs.y + 20.0) - 10.0
		var x3 := fmod(_h(i, 52) * vs.x + sin(time * 0.8 + float(i)) * 20.0 - _cam().x * 0.9, vs.x + 20.0)
		if x3 < -10.0:
			x3 += vs.x + 20.0
		var ang := time * 2.0 + float(i)
		var d := Vector2.from_angle(ang) * 4.0
		_brush(Vector2(x3, y) - d, Vector2(x3, y) + d, 0.4, 2.2, Color(INK, 0.6))


# ================================================================== INK: MOUNTAIN TEMPLE

func _cloud_band(y: float, factor: float, col: Color, s: int) -> void:
	var r := _range(factor, 30.0)
	for i in range(r.x, r.y):
		var x := _sx(float(i) * 30.0 + time * 4.0, factor)
		var rr := 14.0 + _h(i, s) * 16.0
		draw_circle(Vector2(x, y + _h(i, s + 1) * 8.0), rr, col)


func _pagoda(x: float, base: float, sc: float, col: Color) -> void:
	for t in 4:
		var w := (46.0 - float(t) * 9.0) * sc
		var y := base - (14.0 + float(t) * 20.0) * sc
		draw_rect(Rect2(x - w * 0.3, y, w * 0.6, 14.0 * sc), col)
		draw_colored_polygon(PackedVector2Array([Vector2(x - w * 0.75, y + 2.0 * sc), Vector2(x - w * 0.45, y - 5.0 * sc),
			Vector2(x + w * 0.45, y - 5.0 * sc), Vector2(x + w * 0.75, y + 2.0 * sc), Vector2(x, y - 1.0 * sc)]), col)
	draw_line(Vector2(x, base - 94.0 * sc), Vector2(x, base - 108.0 * sc), col, 1.5 * sc)


func _temple_back() -> void:
	var vs := _vs()
	var gy := _gy()
	_paper(Color(0.95, 0.94, 0.9), Color(0.88, 0.86, 0.8))
	_ink_sun(Vector2(vs.x * 0.25 - _cam().x * 0.01, gy * 0.26), 20.0, Color(0.8, 0.2, 0.15, 0.85))
	_ridge(0.03, gy - 30.0, 170.0, Color(INK, 0.10), 3, 0.008, true)
	_cloud_band(gy - 95.0, 0.05, Color(0.95, 0.94, 0.9, 0.9), 60)
	_ridge(0.08, gy - 10.0, 130.0, Color(INK, 0.2), 4, 0.011, true)
	# pagodas on the ridges
	var r := _range(0.08, 240.0)
	for i in range(r.x, r.y):
		if _h(i, 61) < 0.45:
			continue
		var x := _sx(float(i) * 240.0, 0.08)
		_pagoda(x, gy - 40.0 - _h(i, 62) * 30.0, 0.5, Color(INK, 0.35))
	_cloud_band(gy - 45.0, 0.12, Color(0.95, 0.94, 0.9, 0.85), 63)
	_fog(gy - 60.0, gy, Color(0.93, 0.92, 0.87, 0.85))
	# torii gates and stone lanterns
	var r2 := _range(0.55, 300.0)
	for i in range(r2.x, r2.y):
		var x2 := _sx(float(i) * 300.0 + 80.0, 0.55)
		if _h(i, 64) > 0.5:
			var red := Color(0.75, 0.12, 0.08, 0.85)
			_brush(Vector2(x2 - 22.0, gy), Vector2(x2 - 20.0, gy - 58.0), 4.0, 3.0, red)
			_brush(Vector2(x2 + 22.0, gy), Vector2(x2 + 20.0, gy - 58.0), 4.0, 3.0, red)
			_brush(Vector2(x2 - 34.0, gy - 60.0), Vector2(x2 + 34.0, gy - 60.0), 5.0, 5.0, Color(INK, 0.85))
			_brush(Vector2(x2 - 26.0, gy - 50.0), Vector2(x2 + 26.0, gy - 50.0), 3.0, 3.0, red)
		else:
			_pagoda(x2, gy, 0.9, Color(INK, 0.6))
	# drifting mist
	for i in 3:
		var mx := fmod(time * (6.0 + float(i) * 3.0) + float(i) * 200.0, vs.x + 300.0) - 150.0
		draw_set_transform(Vector2(mx, gy - 14.0 - float(i) * 10.0), 0.0, Vector2(4.0, 0.6))
		draw_circle(Vector2.ZERO, 30.0, Color(0.96, 0.95, 0.92, 0.45))
		draw_set_transform(Vector2.ZERO)


func _temple_front() -> void:
	var vs := _vs()
	# cherry branch in the top corner, parallax
	var r := _range(1.3, 520.0)
	for i in range(r.x, r.y):
		if _h(i, 70) < 0.4:
			continue
		var x := _sx(float(i) * 520.0, 1.3)
		var p0 := Vector2(x - 120.0, -10.0)
		var p1 := Vector2(x - 40.0, 18.0)
		var p2 := Vector2(x + 30.0, 30.0)
		var p3 := Vector2(x + 90.0, 26.0)
		_brush(p0, p1, 9.0, 6.0, Color(INK, 0.95))
		_brush(p1, p2, 6.0, 3.5, Color(INK, 0.95))
		_brush(p2, p3, 3.5, 1.0, Color(INK, 0.95))
		_brush(p1, p1 + Vector2(20.0, 30.0), 3.0, 0.8, Color(INK, 0.95))
		for j in 26:
			var t := _h(j + i * 50, 71)
			var bp := p1.lerp(p3, t) + Vector2((_h(j, 72) - 0.5) * 30.0, (_h(j, 73) - 0.5) * 24.0)
			draw_circle(bp, 2.5 + _h(j, 74) * 2.0, Color(0.95, 0.55, 0.65, 0.85))
	# falling petals
	for i in 22:
		var spd := 12.0 + _h(i, 75) * 14.0
		var y := fmod(time * spd + _h(i, 76) * vs.y, vs.y + 20.0) - 10.0
		var x2 := fmod(_h(i, 77) * vs.x + sin(time * 1.1 + float(i)) * 24.0 - _cam().x * 0.8 + time * 8.0, vs.x + 20.0)
		if x2 < -10.0:
			x2 += vs.x + 20.0
		draw_set_transform(Vector2(x2, y), time * 2.0 + float(i), Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, 2.2, Color(0.96, 0.58, 0.68, 0.9))
		draw_set_transform(Vector2.ZERO)
	# rocks along the bottom
	var r2 := _range(1.25, 90.0)
	for i in range(r2.x, r2.y):
		if _h(i, 78) < 0.5:
			continue
		var x3 := _sx(float(i) * 90.0, 1.25)
		draw_set_transform(Vector2(x3, vs.y + 4.0), 0.0, Vector2(1.6, 0.8))
		draw_circle(Vector2.ZERO, 10.0 + _h(i, 79) * 8.0, Color(INK, 0.9))
		draw_set_transform(Vector2.ZERO)


# ================================================================== PIXEL: RIVER DOCKS

func _docks_back() -> void:
	var vs := _vs()
	var gy := _gy()
	var horizon := gy - 46.0
	_grad(Color(0.16, 0.08, 0.32), Color(0.92, 0.38, 0.36), 0.0, horizon * 0.7, 20)
	_grad(Color(0.92, 0.38, 0.36), Color(1.0, 0.78, 0.38), horizon * 0.7, horizon, 12)
	var sun := Vector2(vs.x * 0.62 - _cam().x * 0.015, horizon)
	draw_circle(sun, 44.0, Color(1.0, 0.86, 0.35))
	draw_circle(sun, 34.0, Color(1.0, 0.95, 0.6))
	for k in 5:
		draw_rect(Rect2(sun.x - 46.0, sun.y - 6.0 - float(k) * 7.0, 92.0, 1.5 + float(k) * 0.6), Color(1.0, 0.6, 0.38))
	# clouds
	for i in 6:
		var cx := fmod(_h(i, 80) * vs.x * 2.0 + time * (3.0 + float(i)) - _cam().x * 0.03, vs.x + 160.0) - 80.0
		var cy := 20.0 + _h(i, 81) * horizon * 0.5
		var cw := 50.0 + _h(i, 82) * 60.0
		draw_rect(Rect2(cx, cy, cw, 6.0), Color(0.55, 0.25, 0.45))
		draw_rect(Rect2(cx + cw * 0.2, cy - 5.0, cw * 0.5, 6.0), Color(0.55, 0.25, 0.45))
		draw_rect(Rect2(cx + 4.0, cy + 6.0, cw - 8.0, 2.0), Color(0.4, 0.16, 0.38))
	# far island silhouettes
	_ridge(0.06, horizon + 1.0, 18.0, Color(0.3, 0.12, 0.35), 5, 0.02)
	# sea
	_grad(Color(0.25, 0.22, 0.5), Color(0.1, 0.12, 0.3), horizon, gy + 2.0, 10)
	for i in 40:
		var wy := horizon + 3.0 + _h(i, 83) * (gy - horizon - 4.0)
		var wx := fmod(_h(i, 84) * vs.x + time * 6.0 * (0.5 + _h(i, 85)), vs.x + 30.0) - 15.0
		draw_rect(Rect2(wx, wy, 6.0 + _h(i, 86) * 10.0, 1.0), Color(0.5, 0.5, 0.85, 0.7))
	# sun reflection
	for k in 9:
		var ry := horizon + 3.0 + float(k) * 4.5
		var rw := 40.0 - float(k) * 3.0 + sin(time * 4.0 + float(k)) * 4.0
		draw_rect(Rect2(sun.x - rw * 0.5, ry, rw, 1.5), Color(1.0, 0.85, 0.45, 0.85))
	# ships and cranes
	var r := _range(0.4, 170.0)
	for i in range(r.x, r.y):
		var x := _sx(float(i) * 170.0, 0.4)
		var bob := sin(time * 1.4 + float(i)) * 1.5
		if _h(i, 87) > 0.45:
			var hy := gy - 10.0 + bob
			draw_colored_polygon(PackedVector2Array([Vector2(x - 34.0, hy - 8.0), Vector2(x + 38.0, hy - 8.0),
				Vector2(x + 28.0, hy + 4.0), Vector2(x - 26.0, hy + 4.0)]), Color(0.25, 0.1, 0.18))
			draw_rect(Rect2(x - 1.0, hy - 70.0, 2.5, 62.0), Color(0.25, 0.1, 0.18))
			draw_colored_polygon(PackedVector2Array([Vector2(x + 2.0, hy - 66.0), Vector2(x + 30.0, hy - 16.0), Vector2(x + 2.0, hy - 16.0)]), Color(0.98, 0.86, 0.7))
			draw_colored_polygon(PackedVector2Array([Vector2(x - 2.0, hy - 58.0), Vector2(x - 24.0, hy - 16.0), Vector2(x - 2.0, hy - 16.0)]), Color(0.9, 0.72, 0.6))
			draw_rect(Rect2(x, hy - 76.0, 9.0, 5.0), Color(0.85, 0.2, 0.2))
		else:
			draw_rect(Rect2(x - 3.0, gy - 90.0, 6.0, 90.0), Color(0.3, 0.12, 0.3))
			draw_rect(Rect2(x - 40.0, gy - 92.0, 70.0, 5.0), Color(0.3, 0.12, 0.3))
			draw_line(Vector2(x - 30.0, gy - 88.0), Vector2(x - 30.0, gy - 60.0 + bob * 3.0), Color(0.3, 0.12, 0.3), 1.0)
	# lantern strings
	var r2 := _range(0.7, 120.0)
	for i in range(r2.x, r2.y):
		var x0 := _sx(float(i) * 120.0, 0.7)
		var x1 := x0 + 120.0
		var prev := Vector2(x0, gy - 70.0)
		for j in range(1, 13):
			var t := float(j) / 12.0
			var p := Vector2(lerpf(x0, x1, t), gy - 70.0 + sin(t * PI) * 14.0)
			draw_line(prev, p, Color(0.2, 0.08, 0.15), 1.0)
			if j % 3 == 0:
				draw_rect(Rect2(p.x - 2.5, p.y, 5.0, 6.0), Color(1.0, 0.45, 0.25))
			prev = p
		draw_rect(Rect2(x0 - 2.0, gy - 74.0, 4.0, 74.0), Color(0.22, 0.09, 0.14))
	# seagulls
	for i in 4:
		var bx := fmod(time * (16.0 + float(i) * 5.0) + float(i) * 150.0, vs.x + 80.0) - 40.0
		var by := 40.0 + float(i) * 14.0 + sin(time + float(i)) * 6.0
		var fl := 2.0 if fmod(time * 6.0 + float(i), 1.0) > 0.5 else -1.0
		draw_line(Vector2(bx - 5.0, by - fl), Vector2(bx, by), Color(1, 1, 1), 1.5)
		draw_line(Vector2(bx, by), Vector2(bx + 5.0, by - fl), Color(1, 1, 1), 1.5)


func _docks_back_add() -> void:
	var gy := _gy()
	var r2 := _range(0.7, 120.0)
	for i in range(r2.x, r2.y):
		var x0 := _sx(float(i) * 120.0, 0.7)
		for j in [3, 6, 9, 12]:
			var t := float(j) / 12.0
			var p := Vector2(lerpf(x0, x0 + 120.0, t), gy - 70.0 + sin(t * PI) * 14.0 + 3.0)
			add_node.draw_circle(p, 7.0, Color(1.0, 0.5, 0.2, 0.25))


func _docks_front() -> void:
	var vs := _vs()
	var r := _range(1.35, 150.0)
	for i in range(r.x, r.y):
		var x := _sx(float(i) * 150.0, 1.35)
		draw_rect(Rect2(x - 7.0, vs.y - 26.0, 14.0, 30.0), Color(0.18, 0.08, 0.1))
		draw_rect(Rect2(x - 8.0, vs.y - 28.0, 16.0, 4.0), Color(0.3, 0.14, 0.12))
		if _h(i, 88) > 0.6:
			draw_rect(Rect2(x + 30.0, vs.y - 22.0, 26.0, 24.0), Color(0.35, 0.18, 0.1))
			draw_rect(Rect2(x + 30.0, vs.y - 22.0, 26.0, 3.0), Color(0.5, 0.28, 0.14))
			draw_line(Vector2(x + 30.0, vs.y - 22.0), Vector2(x + 56.0, vs.y + 2.0), Color(0.25, 0.12, 0.08), 2.0)


# ================================================================== NEON: CITY ROOFTOPS

const SIGNS = ["DOJO", "NOODLE", "24H", "KUNG FU", "HOTEL", "BAR", "TEA"]
const NEON_COLS = [Color(1.0, 0.2, 0.7), Color(0.2, 0.9, 1.0), Color(1.0, 0.85, 0.2), Color(0.6, 0.3, 1.0), Color(0.2, 1.0, 0.5)]


func _city_back() -> void:
	var vs := _vs()
	var gy := _gy()
	_grad(Color(0.02, 0.01, 0.06), Color(0.16, 0.03, 0.2), 0.0, gy)
	for i in 70:
		var sx := _h(i, 90) * vs.x
		var sy := _h(i, 91) * gy * 0.55
		if fmod(time * 0.7 + _h(i, 92) * 5.0, 5.0) > 0.3:
			draw_rect(Rect2(sx, sy, 1.0, 1.0), Color(1, 1, 1, 0.5 + _h(i, 93) * 0.5))
	draw_circle(Vector2(vs.x * 0.7 - _cam().x * 0.01, gy * 0.3), 30.0, Color(0.08, 0.02, 0.1))
	if lightning > 0.0:
		_bolt()
	# far skyline
	var r := _range(0.08, 26.0)
	for i in range(r.x, r.y):
		var x := _sx(float(i) * 26.0, 0.08)
		var hh := 40.0 + _h(i, 94) * 90.0
		draw_rect(Rect2(x, gy - 30.0 - hh, 24.0, hh + 30.0), Color(0.05, 0.03, 0.12))
	_fog(gy - 90.0, gy - 20.0, Color(0.35, 0.05, 0.4, 0.35))
	# mid buildings
	var r2 := _range(0.3, 60.0)
	for i in range(r2.x, r2.y):
		var x2 := _sx(float(i) * 60.0, 0.3)
		var h2 := 70.0 + _h(i, 95) * 110.0
		var w2 := 46.0 + _h(i, 96) * 12.0
		draw_rect(Rect2(x2, gy - h2, w2, h2), Color(0.04, 0.02, 0.08))
		for wy in range(int(gy - h2 + 8.0), int(gy - 10.0), 9):
			for c in 5:
				if _h(i * 131 + wy * 7 + c, 97) > 0.7:
					draw_rect(Rect2(x2 + 5.0 + float(c) * 8.0, float(wy), 4.0, 3.0), Color(0.9, 0.7, 0.4, 0.25))
	_fog(gy - 40.0, gy, Color(0.4, 0.05, 0.45, 0.4))
	# near buildings with signs
	var r3 := _range(0.55, 150.0)
	for i in range(r3.x, r3.y):
		var x3 := _sx(float(i) * 150.0, 0.55)
		var h3 := 110.0 + _h(i, 98) * 60.0
		draw_rect(Rect2(x3, gy - h3, 92.0, h3), Color(0.03, 0.01, 0.06))
		draw_rect(Rect2(x3 + 92.0, gy - h3 + 8.0, 10.0, h3 - 8.0), Color(0.02, 0.0, 0.04))


func _bolt() -> void:
	var vs := _vs()
	var x := vs.x * (0.2 + _h(int(time * 3.0), 99) * 0.6)
	var pts := PackedVector2Array([Vector2(x, 0.0)])
	var y := 0.0
	var i := 0
	while y < _gy() * 0.7:
		y += 12.0
		x += (_h(i + int(time * 10.0), 100) - 0.5) * 22.0
		pts.append(Vector2(x, y))
		i += 1
	draw_polyline(pts, Color(0.8, 0.85, 1.0, 0.4), 6.0)
	draw_polyline(pts, Color(1, 1, 1), 1.6)


func _neon_text(pos: Vector2, text: String, size: int, col: Color, flick: float) -> void:
	var f := ThemeDB.fallback_font
	var c := Color(col, col.a * flick)
	add_node.draw_string(f, pos + Vector2(-1, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(c, 0.3 * flick))
	add_node.draw_string(f, pos + Vector2(1, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(c, 0.3 * flick))
	add_node.draw_string(f, pos + Vector2(0, -1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(c, 0.3 * flick))
	add_node.draw_string(f, pos + Vector2(0, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(c, 0.3 * flick))
	add_node.draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


func _city_back_add() -> void:
	var vs := _vs()
	var gy := _gy()
	var moon := Vector2(vs.x * 0.7 - _cam().x * 0.01, gy * 0.3)
	add_node.draw_arc(moon, 30.0, 0.0, TAU, 48, Color(1.0, 0.2, 0.7, 0.2), 8.0)
	add_node.draw_arc(moon, 30.0, 0.0, TAU, 48, Color(1.0, 0.3, 0.8, 0.9), 2.0)
	# rooftop neon edges on mid buildings
	var r2 := _range(0.3, 60.0)
	for i in range(r2.x, r2.y):
		if _h(i, 101) < 0.5:
			continue
		var x2 := _sx(float(i) * 60.0, 0.3)
		var h2 := 70.0 + _h(i, 95) * 110.0
		var w2 := 46.0 + _h(i, 96) * 12.0
		var c: Color = NEON_COLS[i % NEON_COLS.size()]
		add_node.draw_line(Vector2(x2, gy - h2), Vector2(x2 + w2, gy - h2), Color(c, 0.35), 2.0)
	# signs on near buildings
	var r3 := _range(0.55, 150.0)
	for i in range(r3.x, r3.y):
		var x3 := _sx(float(i) * 150.0, 0.55)
		var h3 := 110.0 + _h(i, 98) * 60.0
		var c3: Color = NEON_COLS[(i + 2) % NEON_COLS.size()]
		var flick := 1.0
		if _h(i, 102) > 0.7 and fmod(time * 3.0 + _h(i, 103) * 7.0, 4.0) < 0.25:
			flick = 0.2
		var sign_text: String = SIGNS[absi(i) % SIGNS.size()]
		var sy := gy - h3 + 26.0 + _h(i, 104) * 30.0
		add_node.draw_rect(Rect2(x3 + 8.0, sy - 16.0, 76.0, 24.0), Color(c3, 0.06 * flick))
		add_node.draw_rect(Rect2(x3 + 8.0, sy - 16.0, 76.0, 24.0), Color(c3, 0.6 * flick), false, 1.5)
		_neon_text(Vector2(x3 + 14.0, sy), sign_text, 14, c3, flick)
		# vertical strip lights
		var c4: Color = NEON_COLS[(i + 4) % NEON_COLS.size()]
		add_node.draw_line(Vector2(x3 + 2.0, gy - h3 + 4.0), Vector2(x3 + 2.0, gy), Color(c4, 0.5), 1.5)
	# searchlights
	for k in 2:
		var bx := vs.x * (0.25 + 0.5 * float(k)) - _cam().x * 0.2
		bx = fposmod(bx, vs.x + 200.0) - 100.0
		var ang := -PI * 0.5 + sin(time * 0.5 + float(k) * 2.0) * 0.5
		var tip := Vector2(bx, gy) + Vector2.from_angle(ang) * 320.0
		var side := Vector2.from_angle(ang + PI * 0.5) * 34.0
		add_node.draw_colored_polygon(PackedVector2Array([Vector2(bx - 2.0, gy), tip - side, tip + side, Vector2(bx + 2.0, gy)]),
			Color(0.5, 0.6, 1.0, 0.06))
	if lightning > 0.0:
		add_node.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.4, 0.4, 0.6, 0.25 * lightning / 0.15))


func _city_front() -> void:
	var vs := _vs()
	var r := _range(1.35, 200.0)
	for i in range(r.x, r.y):
		var x := _sx(float(i) * 200.0, 1.35)
		if _h(i, 105) > 0.5:
			draw_rect(Rect2(x, vs.y - 22.0, 34.0, 26.0), Color(0.02, 0.01, 0.04))
			draw_rect(Rect2(x + 4.0, vs.y - 18.0, 26.0, 2.0), Color(0.08, 0.06, 0.12))
			draw_rect(Rect2(x + 4.0, vs.y - 13.0, 26.0, 2.0), Color(0.08, 0.06, 0.12))
		else:
			draw_line(Vector2(x + 10.0, vs.y + 4.0), Vector2(x + 10.0, vs.y - 60.0), Color(0.02, 0.01, 0.04), 3.0)
			draw_line(Vector2(x, vs.y - 50.0), Vector2(x + 20.0, vs.y - 50.0), Color(0.02, 0.01, 0.04), 2.0)
	# rain
	for i in 110:
		var spd := 320.0 + _h(i, 106) * 160.0
		var y := fmod(time * spd + _h(i, 107) * vs.y, vs.y + 30.0) - 15.0
		var x2 := fmod(_h(i, 108) * (vs.x + 60.0) - y * 0.25 - _cam().x * 0.6, vs.x + 60.0)
		if x2 < 0.0:
			x2 += vs.x + 60.0
		draw_line(Vector2(x2, y), Vector2(x2 - 3.0, y + 11.0), Color(0.6, 0.75, 1.0, 0.28), 1.0)


func _city_front_add() -> void:
	var vs := _vs()
	add_node.draw_rect(Rect2(0.0, vs.y - 30.0, vs.x, 30.0), Color(0.3, 0.05, 0.35, 0.12))


# ================================================================== NEON: DRAGON PALACE

func _dragon_points() -> PackedVector2Array:
	var vs := _vs()
	var gy := _gy()
	var pts := PackedVector2Array()
	# starts already on screen, then loops slowly from left to right
	var head_x := fmod(time * 16.0 + vs.x * 0.75, vs.x + 640.0)
	for i in 46:
		var fi := float(i)
		var x := head_x - fi * 13.0
		var y := gy * 0.42 + sin(time * 0.9 - fi * 0.28) * 26.0 + sin(fi * 0.11) * 18.0
		pts.append(Vector2(x, y))
	return pts


func _palace_roof(x: float, base: float, w: float, col: Color) -> void:
	draw_rect(Rect2(x - w * 0.36, base - 34.0, w * 0.72, 34.0), col)
	draw_colored_polygon(PackedVector2Array([Vector2(x - w * 0.62, base - 30.0), Vector2(x - w * 0.42, base - 50.0),
		Vector2(x + w * 0.42, base - 50.0), Vector2(x + w * 0.62, base - 30.0), Vector2(x, base - 40.0)]), col)
	draw_rect(Rect2(x - w * 0.24, base - 70.0, w * 0.48, 20.0), col)
	draw_colored_polygon(PackedVector2Array([Vector2(x - w * 0.42, base - 66.0), Vector2(x - w * 0.28, base - 82.0),
		Vector2(x + w * 0.28, base - 82.0), Vector2(x + w * 0.42, base - 66.0), Vector2(x, base - 74.0)]), col)


func _palace_back() -> void:
	var vs := _vs()
	var gy := _gy()
	_grad(Color(0.05, 0.0, 0.02), Color(0.3, 0.03, 0.04), 0.0, gy)
	var moon := Vector2(vs.x * 0.3 - _cam().x * 0.01, gy * 0.32)
	draw_circle(moon, 40.0, Color(0.55, 0.06, 0.05))
	draw_circle(moon, 34.0, Color(0.75, 0.12, 0.08))
	# dragon body (dark) - glow drawn in additive pass
	var pts := _dragon_points()
	draw_polyline(pts, Color(0.12, 0.01, 0.02), 14.0, true)
	_ridge(0.05, gy - 10.0, 60.0, Color(0.1, 0.0, 0.02), 6, 0.01)
	_fog(gy - 80.0, gy, Color(0.5, 0.05, 0.05, 0.3))
	var r := _range(0.35, 220.0)
	for i in range(r.x, r.y):
		var x := _sx(float(i) * 220.0, 0.35)
		_palace_roof(x, gy, 130.0, Color(0.07, 0.0, 0.02))
	_fog(gy - 30.0, gy, Color(0.6, 0.08, 0.05, 0.3))


func _palace_back_add() -> void:
	var vs := _vs()
	var gy := _gy()
	var moon := Vector2(vs.x * 0.3 - _cam().x * 0.01, gy * 0.32)
	add_node.draw_circle(moon, 60.0, Color(1.0, 0.2, 0.1, 0.08))
	var pts := _dragon_points()
	var gold := Color(1.0, 0.75, 0.25)
	add_node.draw_polyline(pts, Color(gold, 0.1), 24.0, true)
	add_node.draw_polyline(pts, Color(1.0, 0.35, 0.1, 0.18), 12.0, true)
	add_node.draw_polyline(pts, Color(gold, 0.85), 2.2, true)
	for i in range(2, pts.size() - 2, 3):
		var d := (pts[i - 1] - pts[i + 1]).normalized()
		var n := Vector2(-d.y, d.x)
		add_node.draw_line(pts[i] + n * 6.0, pts[i] + n * 12.0 + d * 3.0, Color(gold, 0.6), 1.5)
	var head := pts[0]
	add_node.draw_circle(head + Vector2(6.0, -3.0), 3.0, Color(1.0, 0.9, 0.3))
	add_node.draw_circle(head + Vector2(6.0, -3.0), 9.0, Color(1.0, 0.5, 0.1, 0.25))
	add_node.draw_line(head + Vector2(8.0, 2.0), head + Vector2(26.0, 8.0 + sin(time * 3.0) * 4.0), Color(gold, 0.6), 1.2)
	add_node.draw_line(head + Vector2(8.0, -6.0), head + Vector2(24.0, -14.0 + sin(time * 3.0 + 1.0) * 4.0), Color(gold, 0.6), 1.2)
	var r := _range(0.35, 220.0)
	for i in range(r.x, r.y):
		var x := _sx(float(i) * 220.0, 0.35)
		var w := 130.0
		var eave := PackedVector2Array([Vector2(x - w * 0.62, gy - 30.0), Vector2(x - w * 0.42, gy - 50.0),
			Vector2(x + w * 0.42, gy - 50.0), Vector2(x + w * 0.62, gy - 30.0)])
		add_node.draw_polyline(eave, Color(gold, 0.55), 1.5)
		add_node.draw_polyline(PackedVector2Array([Vector2(x - w * 0.42, gy - 66.0), Vector2(x - w * 0.28, gy - 82.0),
			Vector2(x + w * 0.28, gy - 82.0), Vector2(x + w * 0.42, gy - 66.0)]), Color(gold, 0.55), 1.5)
		for k in 3:
			var lx := x - 40.0 + float(k) * 40.0
			var sw := sin(time * 2.0 + float(i + k)) * 2.0
			var lp := Vector2(lx + sw, gy - 22.0)
			add_node.draw_circle(lp, 9.0, Color(1.0, 0.25, 0.1, 0.18))
			add_node.draw_circle(lp, 3.5, Color(1.0, 0.4, 0.15, 0.9))


func _palace_front() -> void:
	var vs := _vs()
	var r := _range(1.4, 240.0)
	for i in range(r.x, r.y):
		var x := _sx(float(i) * 240.0, 1.4)
		var sw := sin(time * 1.5 + float(i)) * 4.0
		draw_line(Vector2(x, -5.0), Vector2(x + sw, 22.0), Color(0.05, 0.0, 0.01), 1.5)
		draw_set_transform(Vector2(x + sw, 34.0), 0.0, Vector2(0.8, 1.0))
		draw_circle(Vector2.ZERO, 13.0, Color(0.35, 0.03, 0.03))
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(x + sw - 6.0, 20.0, 12.0, 3.0), Color(0.15, 0.02, 0.02))
		draw_rect(Rect2(x + sw - 6.0, 46.0, 12.0, 3.0), Color(0.15, 0.02, 0.02))
	draw_rect(Rect2(0.0, vs.y - 8.0, vs.x, 8.0), Color(0.04, 0.0, 0.01, 0.8))


func _palace_front_add() -> void:
	var vs := _vs()
	var r := _range(1.4, 240.0)
	for i in range(r.x, r.y):
		var x := _sx(float(i) * 240.0, 1.4)
		var sw := sin(time * 1.5 + float(i)) * 4.0
		add_node.draw_circle(Vector2(x + sw, 34.0), 22.0, Color(1.0, 0.3, 0.1, 0.12))
		add_node.draw_circle(Vector2(x + sw, 34.0), 8.0, Color(1.0, 0.45, 0.15, 0.35))
	# rising embers
	for i in 40:
		var spd := 18.0 + _h(i, 110) * 30.0
		var y := vs.y - fmod(time * spd + _h(i, 111) * vs.y, vs.y + 20.0)
		var x2 := fmod(_h(i, 112) * vs.x + sin(time + float(i)) * 12.0 - _cam().x * 0.7, vs.x)
		if x2 < 0.0:
			x2 += vs.x
		var fl := 0.5 + 0.5 * sin(time * 8.0 + float(i))
		add_node.draw_circle(Vector2(x2, y), 1.2 + _h(i, 113), Color(1.0, 0.55, 0.15, 0.4 + 0.5 * fl))


# ================================================================== GROUND (world space)

func _visible_x() -> Vector2:
	var c := _cam()
	var hw := _vs().x * 0.5 / _zoom() + 40.0
	return Vector2(c.x - hw, c.x + hw)


func _ground() -> void:
	var gy: float = level.ground_y
	var vx := _visible_x()
	var x0 := floorf(vx.x / 16.0) * 16.0
	var platforms: Array = level.data["platforms"]
	match deco:
		"bamboo", "temple":
			draw_rect(Rect2(vx.x, gy, vx.y - vx.x, 160.0), Color(0.86, 0.8, 0.68))
			var x := x0
			while x < vx.y:
				var i := int(x / 16.0)
				var w := 2.6 + _n1(x * 0.05, 7) * 3.5
				_brush(Vector2(x, gy + 0.5), Vector2(x + 16.5, gy + 0.5), w, 2.6 + _n1((x + 16.0) * 0.05, 7) * 3.5, Color(INK, 0.92))
				if _h(i, 120) > 0.8:
					for j in 3:
						_brush(Vector2(x + float(j) * 2.0, gy), Vector2(x + float(j) * 3.0 - 2.0, gy - 5.0 - float(j) * 2.0), 1.2, 0.2, Color(INK, 0.8))
				if _h(i, 121) > 0.85:
					draw_circle(Vector2(x + 8.0, gy + 10.0 + _h(i, 122) * 30.0), 2.0 + _h(i, 123) * 3.0, Color(INK, 0.25))
				draw_rect(Rect2(x, gy + 14.0 + _h(i, 124) * 30.0, 6.0 + _h(i, 125) * 10.0, 1.0), Color(INK, 0.15))
				x += 16.0
			for p in platforms:
				var px: float = p[0]
				var ph: float = p[1]
				var pw: float = p[2]
				var py := gy - ph
				_brush(Vector2(px + 5.0, py + 2.0), Vector2(px + 5.0, gy), 3.0, 2.4, Color(INK, 0.85))
				_brush(Vector2(px + pw - 5.0, py + 2.0), Vector2(px + pw - 5.0, gy), 3.0, 2.4, Color(INK, 0.85))
				_brush(Vector2(px - 2.0, py + 1.0), Vector2(px + pw + 2.0, py + 1.0), 5.5, 4.5, Color(INK, 0.95))
				if deco == "temple":
					_brush(Vector2(px + 2.0, py + 4.0), Vector2(px + pw - 2.0, py + 4.0), 1.5, 1.5, Color(0.75, 0.12, 0.08, 0.9))
		"docks":
			draw_rect(Rect2(vx.x, gy, vx.y - vx.x, 160.0), Color(0.42, 0.25, 0.14))
			draw_rect(Rect2(vx.x, gy, vx.y - vx.x, 3.0), Color(0.68, 0.45, 0.25))
			var x2 := floorf(vx.x / 28.0) * 28.0
			while x2 < vx.y:
				var i2 := int(x2 / 28.0)
				draw_rect(Rect2(x2, gy + 3.0, 1.5, 157.0), Color(0.25, 0.13, 0.07))
				draw_rect(Rect2(x2 + 3.0, gy + 6.0, 2.0, 2.0), Color(0.75, 0.6, 0.4))
				draw_rect(Rect2(x2 + 6.0 + _h(i2, 126) * 12.0, gy + 12.0 + _h(i2, 127) * 8.0, 10.0, 1.0), Color(0.32, 0.18, 0.1))
				draw_rect(Rect2(x2 + 2.0, gy + 26.0 + _h(i2, 128) * 8.0, 14.0, 1.0), Color(0.32, 0.18, 0.1))
				x2 += 28.0
			for p in platforms:
				var px2: float = p[0]
				var ph2: float = p[1]
				var pw2: float = p[2]
				var py2 := gy - ph2
				draw_rect(Rect2(px2 + 3.0, py2, pw2 - 6.0, ph2), Color(0.5, 0.3, 0.15))
				draw_rect(Rect2(px2 + 3.0, py2, pw2 - 6.0, ph2), Color(0.25, 0.12, 0.06), false, 2.0)
				draw_line(Vector2(px2 + 3.0, py2), Vector2(px2 + pw2 - 3.0, gy), Color(0.3, 0.16, 0.08), 2.0)
				draw_line(Vector2(px2 + pw2 - 3.0, py2), Vector2(px2 + 3.0, gy), Color(0.3, 0.16, 0.08), 2.0)
				draw_rect(Rect2(px2, py2 - 2.0, pw2, 5.0), Color(0.72, 0.48, 0.26))
		"ruins":
			_ruins_ground()
		"city", "palace":
			var base := Color(0.05, 0.03, 0.09) if deco == "city" else Color(0.1, 0.01, 0.02)
			draw_rect(Rect2(vx.x, gy, vx.y - vx.x, 160.0), base)
			for p in platforms:
				var px3: float = p[0]
				var ph3: float = p[1]
				var pw3: float = p[2]
				var py3 := gy - ph3
				draw_rect(Rect2(px3, py3, pw3, 6.0), base.lightened(0.08))
				draw_rect(Rect2(px3 + 4.0, py3 + 6.0, 3.0, ph3 - 6.0), base.lightened(0.04))
				draw_rect(Rect2(px3 + pw3 - 7.0, py3 + 6.0, 3.0, ph3 - 6.0), base.lightened(0.04))


func _ground_add() -> void:
	if deco == "ruins":
		_ruins_ground_add()
		return
	if deco != "city" and deco != "palace":
		return
	var gy: float = level.ground_y
	var vx := _visible_x()
	var c := Color(1.0, 0.25, 0.85) if deco == "city" else Color(1.0, 0.7, 0.2)
	var c2 := Color(0.2, 0.85, 1.0) if deco == "city" else Color(1.0, 0.3, 0.12)
	add_node.draw_line(Vector2(vx.x, gy), Vector2(vx.y, gy), Color(c, 0.25), 6.0)
	add_node.draw_line(Vector2(vx.x, gy), Vector2(vx.y, gy), Color(c, 0.95), 1.5)
	# perspective grid floor
	var cx := _cam().x
	for k in range(1, 8):
		var t := float(k) / 7.0
		var y := gy + 4.0 + t * t * 80.0
		add_node.draw_line(Vector2(vx.x, y), Vector2(vx.y, y), Color(c2, 0.28 * (1.0 - t * 0.6)), 1.0)
	var sx := floorf(vx.x / 40.0) * 40.0 - 200.0
	while sx < vx.y + 200.0:
		var bottom := Vector2(cx + (sx - cx) * 2.6, gy + 90.0)
		add_node.draw_line(Vector2(sx, gy + 2.0), bottom, Color(c2, 0.2), 1.0)
		sx += 40.0
	var platforms: Array = level.data["platforms"]
	for p in platforms:
		var px: float = p[0]
		var ph: float = p[1]
		var pw: float = p[2]
		add_node.draw_line(Vector2(px, gy - ph), Vector2(px + pw, gy - ph), Color(c, 0.3), 5.0)
		add_node.draw_line(Vector2(px, gy - ph), Vector2(px + pw, gy - ph), Color(c, 0.95), 1.4)



# ================================================================== SHADOW: MOONLIT RUINS

const R_FAR := Color(0.2, 0.26, 0.33)
const R_MID := Color(0.11, 0.15, 0.2)
const R_NEAR := Color(0.05, 0.065, 0.09)


func _ruins_back() -> void:
	var vs := _vs()
	var gy := _gy()
	_grad(Color(0.015, 0.02, 0.045), Color(0.2, 0.27, 0.34), 0.0, gy * 0.82)
	_grad(Color(0.2, 0.27, 0.34), Color(0.13, 0.18, 0.24), gy * 0.82, gy + 2.0, 12)
	var moon := Vector2(vs.x * 0.68 - _cam().x * 0.01, gy * 0.27)
	draw_circle(moon, 30.0, Color(0.62, 0.68, 0.73))
	draw_circle(moon + Vector2(-8.0, -5.0), 6.0, Color(0.54, 0.6, 0.66))
	draw_circle(moon + Vector2(9.0, 7.0), 4.0, Color(0.56, 0.62, 0.68))
	draw_circle(moon + Vector2(3.0, -12.0), 3.0, Color(0.55, 0.61, 0.67))
	# far spires
	var r := _range(0.08, 70.0)
	for i in range(r.x, r.y):
		var x := _sx(float(i) * 70.0, 0.08)
		var h := 40.0 + _h(i, 200) * 70.0
		var w := 10.0 + _h(i, 201) * 14.0
		draw_rect(Rect2(x - w * 0.5, gy - 30.0 - h, w, h + 30.0), R_FAR)
		draw_colored_polygon(PackedVector2Array([Vector2(x - w * 0.6, gy - 30.0 - h), Vector2(x, gy - 30.0 - h - 18.0 - _h(i, 202) * 20.0),
			Vector2(x + w * 0.6, gy - 30.0 - h)]), R_FAR)
		if _h(i, 203) > 0.5:
			draw_rect(Rect2(x - 1.5, gy - 20.0 - h, 3.0, 5.0), Color(0.55, 0.7, 0.8, 0.5))
	_ridge(0.1, gy - 18.0, 30.0, R_FAR, 21, 0.012)
	_fog(gy - 90.0, gy, Color(0.3, 0.38, 0.46, 0.45))
	# mid: ruined arches
	var r2 := _range(0.22, 150.0)
	for i in range(r2.x, r2.y):
		var x2 := _sx(float(i) * 150.0, 0.22)
		var ah := 60.0 + _h(i, 210) * 40.0
		var aw := 34.0 + _h(i, 211) * 20.0
		var c := R_MID
		draw_rect(Rect2(x2 - aw - 6.0, gy - ah, 12.0, ah), c)
		if _h(i, 212) > 0.3:
			draw_rect(Rect2(x2 + aw - 6.0, gy - ah * (0.55 + _h(i, 213) * 0.45), 12.0, ah), c)
			draw_arc(Vector2(x2, gy - ah), aw, PI, TAU if _h(i, 214) > 0.4 else PI * 1.55, 20, c, 9.0)
		draw_rect(Rect2(x2 - aw - 9.0, gy - ah - 4.0, 18.0, 5.0), c)
	_fog(gy - 60.0, gy, Color(0.22, 0.29, 0.36, 0.5))
	# near: big broken columns and hanging chains
	var r3 := _range(0.45, 230.0)
	for i in range(r3.x, r3.y):
		var x3 := _sx(float(i) * 230.0 + 60.0, 0.45)
		var ch := 90.0 + _h(i, 220) * 60.0
		draw_rect(Rect2(x3 - 11.0, gy - ch, 22.0, ch), R_NEAR)
		draw_rect(Rect2(x3 - 15.0, gy - 10.0, 30.0, 10.0), R_NEAR)
		var top := PackedVector2Array([Vector2(x3 - 11.0, gy - ch), Vector2(x3 - 4.0, gy - ch - 8.0 - _h(i, 221) * 10.0),
			Vector2(x3 + 3.0, gy - ch - 2.0), Vector2(x3 + 11.0, gy - ch - 6.0), Vector2(x3 + 11.0, gy - ch + 1.0)])
		draw_colored_polygon(top, R_NEAR)
		draw_line(Vector2(x3 - 10.0, gy - ch + 4.0), Vector2(x3 - 10.0, gy - 12.0), Color(0.3, 0.38, 0.47, 0.35), 1.0)
		if _h(i, 222) > 0.45:
			var cx := x3 + 50.0 + _h(i, 223) * 40.0
			var ln := 50.0 + _h(i, 224) * 70.0
			var sway := sin(time * 0.8 + float(i)) * 3.0
			var k := 0.0
			while k < ln:
				var pp := Vector2(cx + sway * (k / ln), k)
				draw_set_transform(pp, 0.0 if int(k / 5.0) % 2 == 0 else PI * 0.5, Vector2(1.0, 0.6))
				draw_arc(Vector2.ZERO, 2.6, 0.0, TAU, 8, R_NEAR, 1.4)
				draw_set_transform(Vector2.ZERO)
				k += 5.0
	_fog(gy - 26.0, gy + 2.0, Color(0.32, 0.4, 0.5, 0.35))


func _ruins_back_add() -> void:
	var vs := _vs()
	var gy := _gy()
	var moon := Vector2(vs.x * 0.68 - _cam().x * 0.01, gy * 0.27)
	for k in 5:
		add_node.draw_circle(moon, 36.0 + float(k) * 16.0, Color(0.5, 0.65, 0.8, 0.035))
	# light shafts
	for k in 4:
		var bx := fposmod(float(k) * 170.0 - _cam().x * 0.3, vs.x + 240.0) - 120.0
		var flick := 0.6 + 0.4 * sin(time * 0.5 + float(k) * 1.7)
		var poly := PackedVector2Array([Vector2(bx, 0.0), Vector2(bx + 26.0, 0.0), Vector2(bx + 120.0, gy), Vector2(bx + 56.0, gy)])
		add_node.draw_colored_polygon(poly, Color(0.55, 0.7, 0.85, 0.05 * flick))
		var poly2 := PackedVector2Array([Vector2(bx + 6.0, 0.0), Vector2(bx + 16.0, 0.0), Vector2(bx + 98.0, gy), Vector2(bx + 74.0, gy)])
		add_node.draw_colored_polygon(poly2, Color(0.6, 0.75, 0.9, 0.05 * flick))
	# drifting motes
	for i in 46:
		var y := vs.y - fposmod(time * (6.0 + _h(i, 230) * 10.0) + _h(i, 231) * vs.y, vs.y + 10.0)
		var x := fposmod(_h(i, 232) * vs.x + sin(time * 0.6 + float(i)) * 14.0 - _cam().x * 0.5, vs.x)
		var tw := 0.5 + 0.5 * sin(time * 2.0 + float(i) * 1.3)
		add_node.draw_circle(Vector2(x, y), 0.9 + _h(i, 233) * 0.9, Color(0.7, 0.85, 1.0, 0.45 * tw))


func _ruins_front() -> void:
	var vs := _vs()
	# hanging roots from the top edge
	var r := _range(1.15, 140.0)
	for i in range(r.x, r.y):
		var x := _sx(float(i) * 140.0, 1.15)
		var ln := 20.0 + _h(i, 240) * 60.0
		var pts := PackedVector2Array()
		for k in 8:
			var kk := float(k) / 7.0
			pts.append(Vector2(x + sin(time * 0.9 + float(i) + kk * 2.0) * 4.0 * kk + kk * 6.0, -2.0 + kk * ln))
		Style.ribbon(self, pts, 5.0, 0.8, Color(0.01, 0.01, 0.02, 0.92))
		if _h(i, 241) > 0.5:
			var pts2 := PackedVector2Array()
			for k in 6:
				var kk2 := float(k) / 5.0
				pts2.append(Vector2(x + 14.0 + sin(time * 1.1 + float(i)) * 3.0 * kk2, -2.0 + kk2 * ln * 0.6))
			Style.ribbon(self, pts2, 3.0, 0.6, Color(0.01, 0.01, 0.02, 0.9))
	# big dark foreground column now and then
	var r2 := _range(1.35, 520.0)
	for i in range(r2.x, r2.y):
		if _h(i, 245) < 0.45:
			continue
		var x2 := _sx(float(i) * 520.0 + 200.0, 1.35)
		draw_rect(Rect2(x2 - 20.0, -10.0, 40.0, vs.y + 20.0), Color(0.0, 0.0, 0.01, 0.9))
		draw_rect(Rect2(x2 - 26.0, vs.y - 30.0, 52.0, 30.0), Color(0.0, 0.0, 0.01, 0.92))
	# brambles along the bottom edge
	var r3 := _range(1.25, 36.0)
	for i in range(r3.x, r3.y):
		var x3 := _sx(float(i) * 36.0, 1.25)
		var h := 8.0 + _h(i, 250) * 16.0
		draw_colored_polygon(PackedVector2Array([Vector2(x3 - 10.0, vs.y + 2.0), Vector2(x3 - 2.0 + sin(time + float(i)) * 1.5, vs.y - h),
			Vector2(x3 + 3.0, vs.y - h * 0.4), Vector2(x3 + 8.0, vs.y - h * 0.8), Vector2(x3 + 12.0, vs.y + 2.0)]), Color(0.0, 0.0, 0.01, 0.95))
	_fog(vs.y - 34.0, vs.y, Color(0.2, 0.26, 0.33, 0.35))


func _ruins_front_add() -> void:
	var vs := _vs()
	for i in 10:
		var y := vs.y - fposmod(time * (9.0 + _h(i, 260) * 8.0) + _h(i, 261) * vs.y, vs.y + 20.0)
		var x := fposmod(_h(i, 262) * vs.x + sin(time * 0.7 + float(i)) * 22.0 - _cam().x * 1.2, vs.x + 20.0) - 10.0
		var c := Color(0.4, 0.85, 1.0) if i % 3 != 0 else Color(1.0, 0.7, 0.35)
		var tw := 0.5 + 0.5 * sin(time * 3.0 + float(i))
		add_node.draw_circle(Vector2(x, y), 4.5, Color(c, 0.07 * tw))
		add_node.draw_circle(Vector2(x, y), 1.4, Color(c, 0.7 * tw))


func _ruins_ground() -> void:
	var gy: float = level.ground_y
	var vx := _visible_x()
	draw_rect(Rect2(vx.x, gy, vx.y - vx.x, 160.0), Color(0.035, 0.04, 0.06))
	draw_rect(Rect2(vx.x, gy, vx.y - vx.x, 5.0), Color(0.07, 0.085, 0.11))
	var x := floorf(vx.x / 24.0) * 24.0
	while x < vx.y:
		var i := int(x / 24.0)
		var jx := x + _h(i, 270) * 6.0
		draw_line(Vector2(jx, gy + 5.0), Vector2(jx, gy + 16.0), Color(0.0, 0.0, 0.02), 1.0)
		draw_line(Vector2(jx + 10.0, gy + 16.0), Vector2(jx + 10.0, gy + 30.0), Color(0.0, 0.0, 0.02), 1.0)
		draw_line(Vector2(x, gy + 16.0), Vector2(x + 24.0, gy + 16.0), Color(0.0, 0.0, 0.02, 0.8), 1.0)
		# grass and thorn tufts
		if _h(i, 271) > 0.55:
			for j in 4:
				var bx := x + 4.0 + float(j) * 3.0
				var bh := 3.0 + _h(i * 7 + j, 272) * 7.0
				draw_line(Vector2(bx, gy + 1.0), Vector2(bx + sin(time * 1.5 + float(i + j)) * 1.5, gy - bh), Color(0.02, 0.025, 0.04), 1.4)
		if _h(i, 273) > 0.93:
			draw_circle(Vector2(x + 12.0, gy - 2.0), 3.0, Color(0.02, 0.025, 0.04))
		x += 24.0
	draw_line(Vector2(vx.x, gy + 0.5), Vector2(vx.y, gy + 0.5), Color(0.42, 0.52, 0.62, 0.8), 1.0)
	var platforms: Array = level.data["platforms"]
	for p in platforms:
		var px: float = p[0]
		var ph: float = p[1]
		var pw: float = p[2]
		var py := gy - ph
		draw_rect(Rect2(px, py, pw, 8.0), Color(0.06, 0.07, 0.1))
		draw_rect(Rect2(px + 3.0, py + 8.0, pw - 6.0, 3.0), Color(0.04, 0.05, 0.07))
		draw_line(Vector2(px, py + 0.5), Vector2(px + pw, py + 0.5), Color(0.5, 0.6, 0.72, 0.9), 1.0)
		for k in int(pw / 9.0):
			var mx := px + 4.0 + float(k) * 9.0 + _h(k + int(px), 280) * 4.0
			var ml := 4.0 + _h(k + int(px), 281) * 12.0
			draw_line(Vector2(mx, py + 10.0), Vector2(mx + sin(time + float(k)) * 1.2, py + 10.0 + ml), Color(0.03, 0.04, 0.06), 1.2)
	for w in level.data.get("walls", []):
		var wx: float = w[0]
		var wh: float = w[1]
		var ww: float = w[2]
		var top := gy - wh
		draw_rect(Rect2(wx, top, ww, wh), Color(0.05, 0.06, 0.085))
		draw_rect(Rect2(wx - 3.0, top - 6.0, ww + 6.0, 7.0), Color(0.07, 0.08, 0.11))
		draw_line(Vector2(wx + 0.5, top), Vector2(wx + 0.5, gy), Color(0.45, 0.55, 0.68, 0.7), 1.0)
		draw_line(Vector2(wx - 3.0, top - 5.5), Vector2(wx + ww + 3.0, top - 5.5), Color(0.5, 0.6, 0.72, 0.9), 1.0)
		var cy := top + 10.0
		while cy < gy - 6.0:
			draw_line(Vector2(wx + 2.0, cy), Vector2(wx + ww - 2.0, cy), Color(0.0, 0.0, 0.02, 0.7), 1.0)
			cy += 14.0
		draw_line(Vector2(wx + ww * 0.6, top + 20.0), Vector2(wx + ww * 0.4, top + 40.0), Color(0.0, 0.0, 0.02), 1.0)


func _ruins_ground_add() -> void:
	var gy: float = level.ground_y
	var vx := _visible_x()
	add_node.draw_line(Vector2(vx.x, gy), Vector2(vx.y, gy), Color(0.45, 0.65, 0.85, 0.12), 5.0)
	var platforms: Array = level.data["platforms"]
	for p in platforms:
		var px: float = p[0]
		var ph: float = p[1]
		var pw: float = p[2]
		add_node.draw_line(Vector2(px, gy - ph), Vector2(px + pw, gy - ph), Color(0.5, 0.7, 0.9, 0.18), 4.0)


# ================================================================== SHADOW VERSIONS OF STAGES 1-5
## Same layered recipe as the ruins (sky, moon, far / mid / near silhouettes, fog, light shafts, motes),
## with a palette and silhouettes per stage.

const SH_PAL := {
	"bamboo": {"top": Color(0.01, 0.03, 0.03), "hor": Color(0.12, 0.24, 0.22), "far": Color(0.12, 0.22, 0.2),
		"mid": Color(0.055, 0.11, 0.1), "near": Color(0.02, 0.04, 0.035), "fog": Color(0.2, 0.32, 0.3, 0.4),
		"light": Color(0.6, 0.9, 0.75), "moon": Color(0.55, 0.65, 0.58), "mote": Color(0.75, 1.0, 0.45),
		"floor": Color(0.025, 0.04, 0.035), "rim": Color(0.45, 0.65, 0.55)},
	"docks": {"top": Color(0.04, 0.02, 0.07), "hor": Color(0.42, 0.2, 0.18), "far": Color(0.24, 0.13, 0.17),
		"mid": Color(0.1, 0.06, 0.09), "near": Color(0.03, 0.02, 0.035), "fog": Color(0.4, 0.22, 0.22, 0.35),
		"light": Color(1.0, 0.7, 0.45), "moon": Color(0.85, 0.45, 0.3), "mote": Color(1.0, 0.65, 0.3),
		"floor": Color(0.045, 0.03, 0.035), "rim": Color(0.85, 0.55, 0.4)},
	"temple": {"top": Color(0.02, 0.025, 0.05), "hor": Color(0.28, 0.32, 0.4), "far": Color(0.3, 0.34, 0.42),
		"mid": Color(0.14, 0.16, 0.22), "near": Color(0.045, 0.05, 0.075), "fog": Color(0.5, 0.55, 0.62, 0.4),
		"light": Color(0.75, 0.85, 1.0), "moon": Color(0.68, 0.72, 0.78), "mote": Color(0.9, 0.95, 1.0),
		"floor": Color(0.05, 0.055, 0.075), "rim": Color(0.75, 0.82, 0.92)},
	"city": {"top": Color(0.02, 0.015, 0.05), "hor": Color(0.2, 0.13, 0.28), "far": Color(0.17, 0.12, 0.25),
		"mid": Color(0.08, 0.06, 0.13), "near": Color(0.02, 0.015, 0.04), "fog": Color(0.3, 0.22, 0.4, 0.35),
		"light": Color(0.7, 0.6, 1.0), "moon": Color(0.0, 0.0, 0.0, 0.0), "mote": Color(1.0, 0.85, 0.5),
		"floor": Color(0.03, 0.025, 0.05), "rim": Color(0.6, 0.5, 0.85)},
	"palace": {"top": Color(0.03, 0.0, 0.01), "hor": Color(0.35, 0.06, 0.05), "far": Color(0.25, 0.05, 0.05),
		"mid": Color(0.12, 0.02, 0.03), "near": Color(0.03, 0.005, 0.01), "fog": Color(0.45, 0.08, 0.06, 0.35),
		"light": Color(1.0, 0.5, 0.3), "moon": Color(0.7, 0.16, 0.1), "mote": Color(1.0, 0.55, 0.2),
		"floor": Color(0.045, 0.01, 0.015), "rim": Color(0.9, 0.5, 0.3)},
}


func _pal(key: String) -> Color:
	var d: Dictionary = SH_PAL.get(deco, SH_PAL["temple"])
	return d[key]


func _sh_moon_pos() -> Vector2:
	var vs := _vs()
	var gy := _gy()
	if deco == "docks":
		return Vector2(vs.x * 0.55 - _cam().x * 0.01, gy * 0.72)
	return Vector2(vs.x * 0.7 - _cam().x * 0.01, gy * 0.26)


func _sh_back() -> void:
	var vs := _vs()
	var gy := _gy()
	_grad(_pal("top"), _pal("hor"), 0.0, gy * 0.82)
	_grad(_pal("hor"), _pal("hor").darkened(0.3), gy * 0.82, gy + 2.0, 12)
	var mc := _pal("moon")
	var moon := _sh_moon_pos()
	if mc.a > 0.0:
		var mr := 46.0 if deco == "docks" else 28.0
		draw_circle(moon, mr, mc)
		if deco != "docks":
			draw_circle(moon + Vector2(-7.0, -5.0), 5.0, mc.darkened(0.12))
			draw_circle(moon + Vector2(8.0, 7.0), 3.5, mc.darkened(0.1))
	var far := _pal("far")
	var mid := _pal("mid")
	var near := _pal("near")
	match deco:
		"bamboo":
			_ridge(0.06, gy - 40.0, 60.0, far, 31, 0.008)
			_fog(gy - 100.0, gy, _pal("fog"))
			_sh_stalks(0.25, 26.0, mid, 1.6, 300)
			_fog(gy - 60.0, gy, Color(_pal("fog"), 0.3))
			_sh_stalks(0.55, 60.0, near, 3.6, 320)
		"docks":
			# sea with the sun's reflection
			var sea_y := gy - 46.0
			draw_rect(Rect2(0, sea_y, vs.x, gy - sea_y), _pal("hor").darkened(0.55))
			for k in 9:
				var yy := sea_y + 3.0 + float(k) * 4.6
				var w := 70.0 - float(k) * 5.0 + sin(time * 1.5 + float(k)) * 6.0
				draw_rect(Rect2(moon.x - w * 0.5, yy, w, 1.4), Color(mc, 0.55 - float(k) * 0.05))
			var r := _range(0.12, 260.0)
			for i in range(r.x, r.y):
				var x := _sx(float(i) * 260.0, 0.12)
				_sh_ship(x, sea_y + 2.0, 0.6 + _h(i, 300) * 0.3, far, i)
			var r2 := _range(0.3, 340.0)
			for i in range(r2.x, r2.y):
				var x2 := _sx(float(i) * 340.0 + 120.0, 0.3)
				if _h(i, 301) > 0.5:
					_sh_ship(x2, gy - 6.0, 1.3, mid, i + 50)
				else:
					# harbour crane
					draw_rect(Rect2(x2 - 3.0, gy - 120.0, 6.0, 120.0), mid)
					draw_line(Vector2(x2, gy - 116.0), Vector2(x2 + 70.0, gy - 100.0), mid, 4.0)
					draw_line(Vector2(x2 + 60.0, gy - 102.0), Vector2(x2 + 60.0, gy - 60.0 + sin(time) * 3.0), mid, 1.0)
			_fog(gy - 40.0, gy, _pal("fog"))
		"temple":
			_ridge(0.04, gy - 50.0, 110.0, far, 41, 0.006, true)
			_cloud_band(gy - 80.0, 0.08, Color(_pal("fog"), 0.25), 42)
			_fog(gy - 110.0, gy, _pal("fog"))
			var r3 := _range(0.22, 230.0)
			for i in range(r3.x, r3.y):
				var x3 := _sx(float(i) * 230.0, 0.22)
				_pagoda(x3, gy, 1.2 + _h(i, 310) * 0.5, mid)
			_fog(gy - 50.0, gy, Color(_pal("fog"), 0.3))
			var r4 := _range(0.5, 380.0)
			for i in range(r4.x, r4.y):
				var x4 := _sx(float(i) * 380.0 + 90.0, 0.5)
				_sh_torii(x4, gy, near)
		"city":
			var r5 := _range(0.1, 46.0)
			for i in range(r5.x, r5.y):
				var x5 := _sx(float(i) * 46.0, 0.1)
				var h5 := 40.0 + _h(i, 320) * 80.0
				draw_rect(Rect2(x5, gy - 20.0 - h5, 40.0, h5 + 20.0), far)
			_fog(gy - 90.0, gy, _pal("fog"))
			var r6 := _range(0.3, 80.0)
			for i in range(r6.x, r6.y):
				var x6 := _sx(float(i) * 80.0, 0.3)
				var h6 := 70.0 + _h(i, 321) * 110.0
				draw_rect(Rect2(x6, gy - h6, 66.0, h6), mid)
				if _h(i, 322) > 0.5:
					draw_rect(Rect2(x6 + 20.0, gy - h6 - 16.0, 16.0, 16.0), mid)
					draw_line(Vector2(x6 + 22.0, gy - h6 - 16.0), Vector2(x6 + 22.0, gy - h6 - 40.0), mid, 1.5)
			_fog(gy - 50.0, gy, Color(_pal("fog"), 0.3))
		"palace":
			var dpts := _dragon_points()
			draw_polyline(dpts, Color(0.06, 0.0, 0.01), 14.0, true)
			_ridge(0.05, gy - 10.0, 60.0, far, 6, 0.01)
			_fog(gy - 80.0, gy, _pal("fog"))
			var r7 := _range(0.3, 220.0)
			for i in range(r7.x, r7.y):
				_palace_roof(_sx(float(i) * 220.0, 0.3), gy, 140.0, mid)
			_fog(gy - 30.0, gy, Color(_pal("fog"), 0.3))
	_fog(gy - 24.0, gy + 2.0, Color(_pal("fog"), 0.3))


func _sh_stalks(factor: float, spacing: float, col: Color, w: float, seed_i: int) -> void:
	var gy := _gy()
	var r := _range(factor, spacing)
	for i in range(r.x, r.y):
		var x := _sx(float(i) * spacing + _h(i, seed_i) * spacing * 0.6, factor)
		var lean := (_h(i, seed_i + 1) - 0.5) * 14.0
		draw_line(Vector2(x, gy + 2.0), Vector2(x + lean, -10.0), col, w)
		var y := gy - 20.0 - _h(i, seed_i + 2) * 20.0
		while y > 0.0:
			var k := (gy - y) / (gy + 10.0)
			var px := x + lean * k
			draw_line(Vector2(px - w, y), Vector2(px + w, y), col, 1.2)
			if _h(int(y) + i * 13, seed_i + 3) > 0.7:
				var d := -1.0 if _h(int(y) + i, seed_i + 4) > 0.5 else 1.0
				var sway := sin(time * 1.2 + float(i)) * 2.0
				Style.brush(self, Vector2(px, y), Vector2(px + d * (10.0 + w * 3.0), y + 4.0 + sway), w * 1.4, 0.3, col)
			y -= 22.0 + _h(int(y), seed_i + 5) * 10.0


func _sh_ship(x: float, base: float, sc: float, col: Color, i: int) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x - 40.0 * sc, base - 10.0 * sc), Vector2(x + 44.0 * sc, base - 12.0 * sc),
		Vector2(x + 34.0 * sc, base), Vector2(x - 32.0 * sc, base)]), col)
	draw_line(Vector2(x, base - 10.0 * sc), Vector2(x, base - 70.0 * sc), col, 2.0 * sc)
	draw_colored_polygon(PackedVector2Array([Vector2(x + 2.0 * sc, base - 66.0 * sc), Vector2(x + 30.0 * sc, base - 18.0 * sc),
		Vector2(x + 2.0 * sc, base - 16.0 * sc)]), col)
	if _h(i, 305) > 0.4:
		draw_line(Vector2(x - 22.0 * sc, base - 10.0 * sc), Vector2(x - 22.0 * sc, base - 48.0 * sc), col, 1.6 * sc)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 24.0 * sc, base - 46.0 * sc), Vector2(x - 44.0 * sc, base - 16.0 * sc),
			Vector2(x - 24.0 * sc, base - 14.0 * sc)]), col)


func _sh_torii(x: float, base: float, col: Color) -> void:
	draw_rect(Rect2(x - 30.0, base - 70.0, 6.0, 70.0), col)
	draw_rect(Rect2(x + 24.0, base - 70.0, 6.0, 70.0), col)
	draw_colored_polygon(PackedVector2Array([Vector2(x - 44.0, base - 80.0), Vector2(x + 44.0, base - 80.0),
		Vector2(x + 38.0, base - 72.0), Vector2(x - 38.0, base - 72.0)]), col)
	draw_rect(Rect2(x - 34.0, base - 62.0, 68.0, 4.0), col)


func _sh_back_add() -> void:
	var vs := _vs()
	var gy := _gy()
	var mc := _pal("moon")
	var moon := _sh_moon_pos()
	var lc := _pal("light")
	if mc.a > 0.0:
		for k in 5:
			add_node.draw_circle(moon, 34.0 + float(k) * 16.0 + (18.0 if deco == "docks" else 0.0), Color(mc.lightened(0.2), 0.035))
	for k in 4:
		var bx := fposmod(float(k) * 170.0 - _cam().x * 0.3, vs.x + 240.0) - 120.0
		var flick := 0.6 + 0.4 * sin(time * 0.5 + float(k) * 1.7)
		add_node.draw_colored_polygon(PackedVector2Array([Vector2(bx, 0.0), Vector2(bx + 26.0, 0.0), Vector2(bx + 120.0, gy), Vector2(bx + 56.0, gy)]), Color(lc, 0.045 * flick))
	match deco:
		"docks":
			var r := _range(0.3, 340.0)
			for i in range(r.x, r.y):
				var x := _sx(float(i) * 340.0 + 120.0, 0.3)
				for j in 4:
					var lp := Vector2(x - 40.0 + float(j) * 26.0, gy - 30.0 - sin(float(j) * 0.9) * 6.0)
					add_node.draw_circle(lp, 6.0, Color(1.0, 0.6, 0.25, 0.12))
					add_node.draw_circle(lp, 1.6, Color(1.0, 0.8, 0.5, 0.9))
		"city":
			var r2 := _range(0.3, 80.0)
			for i in range(r2.x, r2.y):
				var x2 := _sx(float(i) * 80.0, 0.3)
				var h2 := 70.0 + _h(i, 321) * 110.0
				var wy := gy - h2 + 8.0
				while wy < gy - 8.0:
					for wx in 4:
						if _h(i * 31 + int(wy) + wx, 323) > 0.78:
							add_node.draw_rect(Rect2(x2 + 6.0 + float(wx) * 15.0, wy, 5.0, 4.0), Color(1.0, 0.82, 0.5, 0.55))
					wy += 11.0
			if lightning > 0.0:
				add_node.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.5, 0.5, 0.7, 0.3 * lightning / 0.15))
		"palace":
			var dpts := _dragon_points()
			add_node.draw_polyline(dpts, Color(1.0, 0.45, 0.15, 0.08), 18.0, true)
			add_node.draw_polyline(dpts, Color(1.0, 0.55, 0.25, 0.55), 1.4, true)
			var head := dpts[0]
			add_node.draw_circle(head + Vector2(6.0, -3.0), 2.5, Color(1.0, 0.8, 0.3))
	var mo := _pal("mote")
	for i in 36:
		var y := vs.y - fposmod(time * (6.0 + _h(i, 330) * 10.0) + _h(i, 331) * vs.y, vs.y + 10.0)
		var x3 := fposmod(_h(i, 332) * vs.x + sin(time * 0.6 + float(i)) * 14.0 - _cam().x * 0.5, vs.x)
		var tw := 0.5 + 0.5 * sin(time * 2.0 + float(i) * 1.3)
		add_node.draw_circle(Vector2(x3, y), 0.9 + _h(i, 333) * 0.9, Color(mo, 0.45 * tw))


func _sh_front() -> void:
	var vs := _vs()
	var blk := Color(0.0, 0.0, 0.01, 0.93)
	match deco:
		"bamboo":
			var r := _range(1.3, 260.0)
			for i in range(r.x, r.y):
				if _h(i, 340) < 0.4:
					continue
				var x := _sx(float(i) * 260.0, 1.3)
				draw_line(Vector2(x, vs.y + 5.0), Vector2(x + 6.0, -5.0), blk, 12.0)
				for k in 3:
					var ly := 30.0 + float(k) * 60.0 + _h(i + k, 341) * 20.0
					Style.brush(self, Vector2(x + 3.0, ly), Vector2(x + 34.0, ly + 10.0 + sin(time + float(k)) * 3.0), 6.0, 0.5, blk)
		"docks":
			var r2 := _range(1.3, 300.0)
			for i in range(r2.x, r2.y):
				var x2 := _sx(float(i) * 300.0, 1.3)
				draw_rect(Rect2(x2 - 12.0, vs.y - 70.0, 24.0, 80.0), blk)
				var pts := PackedVector2Array()
				for k in 9:
					var kk := float(k) / 8.0
					pts.append(Vector2(x2 + kk * 300.0 * 1.0, vs.y - 64.0 + sin(kk * PI) * 22.0))
				draw_polyline(pts, blk, 2.0)
		"temple":
			var bx := -_cam().x * 0.02
			var pts2 := PackedVector2Array([Vector2(bx - 10.0, 20.0), Vector2(bx + 80.0, 30.0), Vector2(bx + 150.0, 18.0)])
			Style.ribbon(self, pts2, 9.0, 2.0, blk)
			Style.brush(self, Vector2(bx + 60.0, 28.0), Vector2(bx + 100.0, 58.0), 4.0, 1.0, blk)
			Style.brush(self, Vector2(bx + 110.0, 24.0), Vector2(bx + 135.0, 46.0), 3.0, 0.8, blk)
			for i in 70:
				var y := fposmod(time * (14.0 + _h(i, 345) * 12.0) + _h(i, 346) * vs.y, vs.y + 10.0) - 5.0
				var x3 := fposmod(_h(i, 347) * vs.x + sin(time * 0.7 + float(i)) * 16.0 - _cam().x * 0.8, vs.x)
				draw_circle(Vector2(x3, y), 0.8 + _h(i, 348) * 1.0, Color(0.9, 0.93, 1.0, 0.7))
		"city":
			for i in 90:
				var spd := 380.0 + _h(i, 350) * 160.0
				var y2 := fposmod(time * spd + _h(i, 351) * vs.y, vs.y + 30.0) - 15.0
				var x4 := fposmod(_h(i, 352) * (vs.x + 60.0) - y2 * 0.2 - _cam().x * 0.7, vs.x + 60.0) - 30.0
				draw_line(Vector2(x4, y2), Vector2(x4 - 3.0, y2 + 12.0), Color(0.7, 0.75, 0.95, 0.3), 1.0)
			var r3 := _range(1.3, 420.0)
			for i in range(r3.x, r3.y):
				var x5 := _sx(float(i) * 420.0 + 100.0, 1.3)
				draw_rect(Rect2(x5 - 8.0, -10.0, 16.0, vs.y + 20.0), blk)
				draw_rect(Rect2(x5 - 12.0, 40.0 + _h(i, 353) * 80.0, 24.0, 8.0), blk)
		"palace":
			var r4 := _range(1.2, 200.0)
			for i in range(r4.x, r4.y):
				var x6 := _sx(float(i) * 200.0 + 60.0, 1.2)
				var ln := 20.0 + _h(i, 360) * 40.0
				var sw := sin(time * 1.2 + float(i)) * 3.0
				draw_line(Vector2(x6, -2.0), Vector2(x6 + sw, ln), blk, 1.5)
				draw_set_transform(Vector2(x6 + sw, ln + 9.0), 0.0, Vector2(0.8, 1.0))
				draw_circle(Vector2.ZERO, 9.0, blk)
				draw_set_transform(Vector2.ZERO)
	var r9 := _range(1.25, 36.0)
	for i in range(r9.x, r9.y):
		var x9 := _sx(float(i) * 36.0, 1.25)
		var h9 := 6.0 + _h(i, 370) * 12.0
		draw_colored_polygon(PackedVector2Array([Vector2(x9 - 10.0, vs.y + 2.0), Vector2(x9 - 2.0 + sin(time + float(i)) * 1.5, vs.y - h9),
			Vector2(x9 + 3.0, vs.y - h9 * 0.4), Vector2(x9 + 8.0, vs.y - h9 * 0.8), Vector2(x9 + 12.0, vs.y + 2.0)]), blk)
	_fog(vs.y - 34.0, vs.y, Color(_pal("fog"), 0.3))


func _sh_front_add() -> void:
	var vs := _vs()
	if deco == "palace":
		var r := _range(1.2, 200.0)
		for i in range(r.x, r.y):
			var x := _sx(float(i) * 200.0 + 60.0, 1.2)
			var ln := 20.0 + _h(i, 360) * 40.0
			var sw := sin(time * 1.2 + float(i)) * 3.0
			add_node.draw_circle(Vector2(x + sw, ln + 9.0), 16.0, Color(1.0, 0.4, 0.15, 0.1))
			add_node.draw_circle(Vector2(x + sw, ln + 9.0), 4.0, Color(1.0, 0.6, 0.3, 0.5))
	var mo := _pal("mote")
	for i in 8:
		var y := vs.y - fposmod(time * (9.0 + _h(i, 380) * 8.0) + _h(i, 381) * vs.y, vs.y + 20.0)
		var x2 := fposmod(_h(i, 382) * vs.x + sin(time * 0.7 + float(i)) * 22.0 - _cam().x * 1.2, vs.x + 20.0) - 10.0
		var tw := 0.5 + 0.5 * sin(time * 3.0 + float(i))
		add_node.draw_circle(Vector2(x2, y), 4.5, Color(mo, 0.07 * tw))
		add_node.draw_circle(Vector2(x2, y), 1.3, Color(mo, 0.7 * tw))


func _sh_ground() -> void:
	var gy: float = level.ground_y
	var vx := _visible_x()
	var fl := _pal("floor")
	var rim := _pal("rim")
	draw_rect(Rect2(vx.x, gy, vx.y - vx.x, 160.0), fl)
	draw_rect(Rect2(vx.x, gy, vx.y - vx.x, 5.0), fl.lightened(0.05))
	var step := 28.0 if deco == "docks" else 24.0
	var x := floorf(vx.x / step) * step
	while x < vx.y:
		var i := int(x / step)
		if deco == "docks":
			draw_line(Vector2(x, gy + 2.0), Vector2(x, gy + 40.0), Color(0.0, 0.0, 0.0, 0.6), 1.0)
		else:
			var jx := x + _h(i, 390) * 6.0
			draw_line(Vector2(jx, gy + 5.0), Vector2(jx, gy + 16.0), Color(0.0, 0.0, 0.0, 0.6), 1.0)
			draw_line(Vector2(x, gy + 16.0), Vector2(x + step, gy + 16.0), Color(0.0, 0.0, 0.0, 0.45), 1.0)
		if deco == "bamboo" and _h(i, 391) > 0.4:
			for j in 4:
				var bx := x + 4.0 + float(j) * 3.0
				draw_line(Vector2(bx, gy + 1.0), Vector2(bx + sin(time * 1.5 + float(i + j)) * 1.5, gy - 3.0 - _h(i * 7 + j, 392) * 7.0), fl.darkened(0.5), 1.4)
		x += step
	var top_rim := rim
	if deco == "temple":
		draw_rect(Rect2(vx.x, gy - 1.0, vx.y - vx.x, 2.0), Color(0.85, 0.9, 0.98, 0.55))
	draw_line(Vector2(vx.x, gy + 0.5), Vector2(vx.y, gy + 0.5), Color(top_rim, 0.8), 1.0)
	var platforms: Array = level.data["platforms"]
	for p in platforms:
		var px: float = p[0]
		var ph: float = p[1]
		var pw: float = p[2]
		var py := gy - ph
		draw_rect(Rect2(px, py, pw, 8.0), fl.lightened(0.04))
		draw_rect(Rect2(px + 4.0, py + 8.0, 3.0, ph - 8.0), fl.lightened(0.02))
		draw_rect(Rect2(px + pw - 7.0, py + 8.0, 3.0, ph - 8.0), fl.lightened(0.02))
		draw_line(Vector2(px, py + 0.5), Vector2(px + pw, py + 0.5), Color(rim, 0.9), 1.0)


func _sh_ground_add() -> void:
	var gy: float = level.ground_y
	var vx := _visible_x()
	var rim := _pal("rim")
	add_node.draw_line(Vector2(vx.x, gy), Vector2(vx.y, gy), Color(rim, 0.1), 5.0)
	if deco == "city":
		# wet rooftop: faint reflections of the window lights
		for i in 20:
			var x := vx.x + _h(i, 395) * (vx.y - vx.x)
			add_node.draw_rect(Rect2(x, gy + 6.0 + _h(i, 396) * 20.0, 10.0 + _h(i, 397) * 16.0, 1.0), Color(1.0, 0.8, 0.5, 0.12))
	var platforms: Array = level.data["platforms"]
	for p in platforms:
		var px: float = p[0]
		var ph: float = p[1]
		var pw: float = p[2]
		add_node.draw_line(Vector2(px, gy - ph), Vector2(px + pw, gy - ph), Color(rim, 0.16), 4.0)

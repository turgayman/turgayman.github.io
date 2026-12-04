extends Node2D
## Procedural parallax background, drawn in screen space inside a CanvasLayer.

var theme_data: Dictionary = {}
var level = null
var time := 0.0


func _process(delta: float) -> void:
	time += delta
	queue_redraw()


func _h(i: int, s: int) -> float:
	var v := sin(float(i) * 12.9898 + float(s) * 78.233) * 43758.5453
	return v - floor(v)


func _draw() -> void:
	if level == null or level.camera == null:
		return
	var vs := get_viewport_rect().size
	var cam: Vector2 = level.camera.get_screen_center_position()
	var gy: float = vs.y * 0.5 + (level.ground_y - cam.y)
	var top: Color = theme_data["sky_top"]
	var bot: Color = theme_data["sky_bottom"]
	var bands := 14
	for b in bands:
		var y0 := gy * float(b) / float(bands)
		var y1 := gy * float(b + 1) / float(bands)
		draw_rect(Rect2(0.0, y0, vs.x, y1 - y0 + 1.0), top.lerp(bot, float(b) / float(bands - 1)))
	draw_rect(Rect2(0.0, gy, vs.x, vs.y - gy), theme_data["mid"])
	if theme_data.get("stars", false):
		for i in 50:
			var sx := _h(i, 1) * vs.x
			var sy := _h(i, 2) * gy * 0.6
			if fmod(time + _h(i, 3) * 3.0, 3.0) > 0.25:
				draw_rect(Rect2(sx, sy, 1.0, 1.0), Color(1, 1, 1, 0.8))
	# sun / moon with retro stripes
	var sun_pos := Vector2(vs.x * 0.72 - cam.x * 0.02, gy * 0.38)
	var sc: Color = theme_data["sun"]
	draw_circle(sun_pos, 26.0, Color(sc, 0.2))
	draw_circle(sun_pos, 19.0, sc)
	var stripe := top.lerp(bot, 0.55)
	for k in 4:
		draw_rect(Rect2(sun_pos.x - 20.0, sun_pos.y + 3.0 + float(k) * 4.5, 40.0, 1.0 + float(k) * 0.5), stripe)
	_draw_far(vs, cam.x, gy)
	_draw_mid(vs, cam.x, gy)


func _range(vs: Vector2, cam_x: float, factor: float, spacing: float) -> Vector2i:
	var center := cam_x * factor
	var a := int(floor((center - vs.x * 0.5) / spacing)) - 2
	var b := int(ceil((center + vs.x * 0.5) / spacing)) + 2
	return Vector2i(a, b)


func _sx(world_x: float, cam_x: float, factor: float, vs: Vector2) -> float:
	return world_x - cam_x * factor + vs.x * 0.5


func _draw_far(vs: Vector2, cam_x: float, gy: float) -> void:
	var col: Color = theme_data["far"]
	var factor := 0.15
	if theme_data["deco"] == "city":
		var sp := 40.0
		var r := _range(vs, cam_x, factor, sp)
		for i in range(r.x, r.y):
			var h := 40.0 + _h(i, 5) * 70.0
			var x := _sx(float(i) * sp, cam_x, factor, vs)
			draw_rect(Rect2(x, gy - h, sp - 4.0, h), col)
		return
	var spacing := 30.0
	var rr := _range(vs, cam_x, factor, spacing)
	for i in range(rr.x, rr.y):
		var h0 := 35.0 + _h(i, 7) * 45.0 + sin(float(i) * 0.5) * 15.0
		var h1 := 35.0 + _h(i + 1, 7) * 45.0 + sin(float(i + 1) * 0.5) * 15.0
		var x0 := _sx(float(i) * spacing, cam_x, factor, vs)
		var x1 := x0 + spacing
		draw_colored_polygon(PackedVector2Array([Vector2(x0, gy - h0), Vector2(x1, gy - h1),
			Vector2(x1, gy), Vector2(x0, gy)]), col)


func _draw_mid(vs: Vector2, cam_x: float, gy: float) -> void:
	var col: Color = theme_data["mid"]
	var factor := 0.45
	match str(theme_data["deco"]):
		"bamboo":
			var sp := 22.0
			var r := _range(vs, cam_x, factor, sp)
			for i in range(r.x, r.y):
				var x := _sx(float(i) * sp + _h(i, 11) * 8.0, cam_x, factor, vs)
				var h := 120.0 + _h(i, 12) * 110.0
				var w := 3.0 + _h(i, 13) * 2.0
				var top := gy - h
				draw_rect(Rect2(x, top, w, h), col)
				var y := top + 12.0
				while y < gy:
					draw_rect(Rect2(x - 1.0, y, w + 2.0, 1.5), col.lightened(0.15))
					y += 18.0
				var sway := sin(time * 1.5 + float(i)) * 2.0
				draw_line(Vector2(x + w * 0.5, top + 6.0), Vector2(x + 12.0 + sway, top + 12.0), col, 2.0)
				draw_line(Vector2(x + w * 0.5, top + 14.0), Vector2(x - 10.0 + sway, top + 20.0), col, 2.0)
		"docks":
			var sp := 90.0
			var r := _range(vs, cam_x, factor, sp)
			draw_rect(Rect2(0.0, gy - 12.0, vs.x, 12.0), Color(col, 1.0).lightened(0.08))
			for i in range(r.x, r.y):
				var x := _sx(float(i) * sp, cam_x, factor, vs)
				draw_rect(Rect2(x, gy - 34.0, 5.0, 34.0), col)
				if _h(i, 21) > 0.4:
					var bob := sin(time * 1.2 + float(i)) * 1.5
					var hx := x + 30.0
					var hy := gy - 14.0 + bob
					draw_colored_polygon(PackedVector2Array([Vector2(hx - 24.0, hy), Vector2(hx + 24.0, hy),
						Vector2(hx + 16.0, hy + 8.0), Vector2(hx - 16.0, hy + 8.0)]), col)
					draw_line(Vector2(hx, hy), Vector2(hx, hy - 60.0), col, 2.0)
					draw_colored_polygon(PackedVector2Array([Vector2(hx + 2.0, hy - 58.0), Vector2(hx + 22.0, hy - 12.0),
						Vector2(hx + 2.0, hy - 12.0)]), col.lightened(0.1))
		"pagoda":
			var sp := 200.0
			var r := _range(vs, cam_x, factor, sp)
			for i in range(r.x, r.y):
				if _h(i, 31) < 0.3:
					continue
				var x := _sx(float(i) * sp + _h(i, 32) * 60.0, cam_x, factor, vs)
				for t in 3:
					var w := 54.0 - float(t) * 13.0
					var y := gy - 26.0 - float(t) * 28.0
					draw_rect(Rect2(x - w * 0.35, y, w * 0.7, 26.0), col)
					draw_colored_polygon(PackedVector2Array([Vector2(x - w * 0.65, y + 2.0), Vector2(x + w * 0.65, y + 2.0),
						Vector2(x + w * 0.4, y - 8.0), Vector2(x - w * 0.4, y - 8.0)]), col.darkened(0.3))
				draw_line(Vector2(x, gy - 110.0), Vector2(x, gy - 126.0), col, 2.0)
		"city":
			var sp := 46.0
			var r := _range(vs, cam_x, factor, sp)
			var lit: Color = theme_data["ground_line"]
			for i in range(r.x, r.y):
				var x := _sx(float(i) * sp, cam_x, factor, vs)
				var h := 50.0 + _h(i, 41) * 100.0
				var w := 34.0 + _h(i, 42) * 10.0
				draw_rect(Rect2(x, gy - h, w, h), col)
				var wy := gy - h + 6.0
				var row := 0
				while wy < gy - 8.0:
					for c in 4:
						if _h(i * 97 + row * 7 + c, 43) > 0.62:
							draw_rect(Rect2(x + 4.0 + float(c) * 8.0, wy, 4.0, 4.0), Color(lit, 0.7))
					wy += 10.0
					row += 1
		"palace":
			var sp := 160.0
			var r := _range(vs, cam_x, factor, sp)
			var gold: Color = theme_data["ground_line"]
			for i in range(r.x, r.y):
				var x := _sx(float(i) * sp, cam_x, factor, vs)
				draw_rect(Rect2(x - 40.0, gy - 70.0, 6.0, 70.0), col.lightened(0.15))
				draw_rect(Rect2(x + 34.0, gy - 70.0, 6.0, 70.0), col.lightened(0.15))
				draw_colored_polygon(PackedVector2Array([Vector2(x - 60.0, gy - 68.0), Vector2(x + 60.0, gy - 68.0),
					Vector2(x + 40.0, gy - 88.0), Vector2(x - 40.0, gy - 88.0)]), col)
				draw_rect(Rect2(x - 60.0, gy - 69.0, 120.0, 2.0), Color(gold, 0.6))
				var swing := sin(time * 2.0 + float(i)) * 3.0
				draw_line(Vector2(x, gy - 68.0), Vector2(x + swing, gy - 54.0), col, 1.0)
				draw_circle(Vector2(x + swing, gy - 50.0), 4.0, Color(1.0, 0.45, 0.15, 0.9))

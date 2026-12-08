extends RefCounted
## Drawing helpers shared by the bosses.

const INK := Color(0.16, 0.16, 0.23)


static func outline_poly(ci: CanvasItem, pts: PackedVector2Array, fill: Color, w: float = 6.0) -> void:
	ci.draw_colored_polygon(pts, fill)
	var loop := pts.duplicate()
	loop.append(pts[0])
	ci.draw_polyline(loop, INK, w, true)


static func star_poly(c: Vector2, r: float, rot: float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 10:
		var a := rot - PI * 0.5 + PI * float(k) / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * 0.45))
	return pts


static func crown(ci: CanvasItem, base: Vector2, w: float, col: Color = Color(1.0, 0.8, 0.22)) -> void:
	var h := w * 0.62
	var pts := PackedVector2Array([base + Vector2(-w * 0.5, 0), base + Vector2(-w * 0.58, -h), base + Vector2(-w * 0.26, -h * 0.5),
		base + Vector2(0, -h * 1.15), base + Vector2(w * 0.26, -h * 0.5), base + Vector2(w * 0.58, -h), base + Vector2(w * 0.5, 0)])
	outline_poly(ci, pts, col, 5.0)
	ci.draw_circle(base + Vector2(0, -h * 0.3), w * 0.09, Color(0.95, 0.3, 0.35))
	ci.draw_circle(base + Vector2(-w * 0.3, -h * 0.22), w * 0.06, Color(0.36, 0.66, 0.96))
	ci.draw_circle(base + Vector2(w * 0.3, -h * 0.22), w * 0.06, Color(0.36, 0.86, 0.5))


## Two cartoon eyes looking at `look` (a direction). mood: "ok", "angry", "dizzy".
static func eyes(ci: CanvasItem, c: Vector2, gap: float, r: float, look: Vector2, mood: String, t: float) -> void:
	for s: float in [-1.0, 1.0]:
		var e := c + Vector2(s * gap, 0)
		ci.draw_circle(e, r + 4.0, INK)
		ci.draw_circle(e, r, Color.WHITE)
		if mood == "dizzy":
			var pts := PackedVector2Array()
			for k in 18:
				var a := float(k) * 0.7 + t * 9.0 * s
				pts.append(e + Vector2(cos(a), sin(a)) * (r * 0.75 * float(k) / 18.0))
			ci.draw_polyline(pts, INK, 3.0, true)
		else:
			ci.draw_circle(e + look.limit_length(1.0) * r * 0.42, r * 0.5, INK)
			ci.draw_circle(e + look.limit_length(1.0) * r * 0.42 + Vector2(-r * 0.15, -r * 0.18), r * 0.16, Color.WHITE)
		if mood == "angry":
			ci.draw_line(e + Vector2(-s * r * 1.1, -r * 1.25), e + Vector2(s * r * 0.9, -r * 0.7), INK, 7.0, true)


## Two curved horns on a head, `w` apart.
static func horns(ci: CanvasItem, base: Vector2, w: float, col: Color) -> void:
	for s: float in [-1.0, 1.0]:
		var b := base + Vector2(s * w * 0.5, 0)
		var h := w * 0.55
		var pts := PackedVector2Array([b + Vector2(-s * w * 0.12, 6), b + Vector2(s * w * 0.1, -h * 0.55),
			b + Vector2(s * w * 0.32, -h), b + Vector2(s * w * 0.12, -h * 0.4), b + Vector2(s * w * 0.12, 6)])
		outline_poly(ci, pts, col, 5.0)

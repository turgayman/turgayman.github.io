extends RefCounted
## Shared drawing helpers for the HUD, cinematic cards and the title screen, in the three art styles.

const Style = preload("res://scripts/style.gd")

const INK := Color(0.08, 0.07, 0.07)
const PAPER := Color(0.95, 0.91, 0.82)
const SEAL := Color(0.78, 0.1, 0.07)
const SILVER := Color(0.78, 0.86, 0.95)


## Text with a style-specific outline / glow. align: 0 left, 1 center, 2 right (inside width).
static func text(ci: CanvasItem, font: Font, pos: Vector2, s: String, size: int, col: Color, style: String,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, glow: Color = Color(0, 0, 0, 0)) -> void:
	match style:
		"shadow":
			var g2 := glow if glow.a > 0.0 else Color(0.55, 0.75, 1.0)
			ci.draw_string_outline(font, pos, s, align, width, size, maxi(6, int(size / 2.5)), Color(g2, col.a * 0.07))
			ci.draw_string_outline(font, pos, s, align, width, size, maxi(2, int(size / 6.0)), Color(0.0, 0.0, 0.03, col.a * 0.85))
			ci.draw_string(font, pos, s, align, width, size, col)
		"ink":
			var oc := PAPER
			if col.get_luminance() > 0.6:
				oc = INK
			ci.draw_string_outline(font, pos, s, align, width, size, maxi(3, int(size / 4.0)), Color(oc, col.a * 0.9))
			ci.draw_string(font, pos, s, align, width, size, col)
		"neon":
			var g := glow if glow.a > 0.0 else col
			ci.draw_string_outline(font, pos, s, align, width, size, maxi(6, int(size / 2.5)), Color(g, col.a * 0.10))
			ci.draw_string_outline(font, pos, s, align, width, size, maxi(3, int(size / 5.0)), Color(g, col.a * 0.35))
			ci.draw_string_outline(font, pos, s, align, width, size, 1, Color(0, 0, 0, col.a * 0.6))
			ci.draw_string(font, pos, s, align, width, size, col.lerp(Color(1, 1, 1), 0.35))
		_:
			ci.draw_string(font, pos + Vector2(1, 2), s, align, width, size, Color(0, 0, 0, col.a * 0.6))
			ci.draw_string_outline(font, pos, s, align, width, size, maxi(2, int(size / 5.0)), Color(0, 0, 0, col.a))
			ci.draw_string(font, pos, s, align, width, size, col)


## A fighter head (portrait / lives icon).
static func head(ci: CanvasItem, pos: Vector2, r: float, style: String, body: Color, accent: Color, facing: float, t: float,
		eye: Color = Color(0.85, 0.95, 1.0)) -> void:
	match style:
		"shadow":
			ci.draw_colored_polygon(PackedVector2Array([pos + Vector2(-facing * r * 0.6, -r * 0.7), pos + Vector2(-facing * r * 1.8, -r * 1.2),
				pos + Vector2(-facing * r * 0.8, r * 0.3)]), body)
			ci.draw_circle(pos, r, body)
			ci.draw_arc(pos, r, -PI * 0.85, -PI * 0.15, 10, Color(SILVER, 0.6), maxf(0.8, r * 0.1))
			for k in 2:
				var e := pos + Vector2(facing * r * (0.28 + 0.42 * float(k)), -r * 0.05)
				ci.draw_circle(e, r * 0.42, Color(eye, 0.15))
				ci.draw_circle(e, r * 0.18, eye.lerp(Color(1, 1, 1), 0.5))
		"ink":
			ci.draw_circle(pos, r * 1.35, Color(body, 0.12))
			ci.draw_circle(pos, r, body)
			if accent.a > 0.0:
				Style.brush(ci, pos + Vector2(-r, -r * 0.28), pos + Vector2(r, -r * 0.28), r * 0.38, r * 0.38, accent)
				Style.brush(ci, pos + Vector2(-facing * r, -r * 0.28), pos + Vector2(-facing * r * 1.9, r * 0.2 + sin(t * 8.0) * r * 0.15), r * 0.36, r * 0.1, accent)
			Style.brush(ci, pos + Vector2(facing * r * 0.22, r * 0.08), pos + Vector2(facing * r * 0.75, -r * 0.04), r * 0.2, r * 0.08, PAPER)
		"neon":
			ci.draw_circle(pos, r, Color(body, 0.12))
			ci.draw_arc(pos, r, 0.0, TAU, 32, Color(body, 0.12), r * 0.9, true)
			ci.draw_arc(pos, r, 0.0, TAU, 32, Color(body, 0.35), r * 0.45, true)
			ci.draw_arc(pos, r, 0.0, TAU, 32, Color(body.lerp(Color(1, 1, 1), 0.6), 1.0), maxf(1.0, r * 0.14), true)
			if accent.a > 0.0:
				ci.draw_line(pos + Vector2(-r, -r * 0.28), pos + Vector2(r, -r * 0.28), Color(accent, 0.35), r * 0.4)
				ci.draw_line(pos + Vector2(-r, -r * 0.28), pos + Vector2(r, -r * 0.28), Color(accent.lerp(Color(1, 1, 1), 0.5), 1.0), maxf(1.0, r * 0.12))
			ci.draw_line(pos + Vector2(facing * r * 0.2, 0.0), pos + Vector2(facing * r * 0.7, -r * 0.08), Color(1, 1, 1), maxf(1.0, r * 0.18))
		_:
			ci.draw_circle(pos, r + maxf(1.0, r * 0.2), Color(body.darkened(0.82), 1.0))
			ci.draw_circle(pos, r, body)
			ci.draw_circle(pos + Vector2(-facing * r * 0.3, -r * 0.3), r * 0.35, Color(1, 1, 1, 0.35))
			if accent.a > 0.0:
				ci.draw_line(pos + Vector2(-r, -r * 0.28), pos + Vector2(r, -r * 0.28), accent, maxf(1.5, r * 0.4))
			ci.draw_rect(Rect2(pos + Vector2(facing * r * 0.25 - r * 0.15, -r * 0.1), Vector2(r * 0.4, r * 0.3)), Color(0, 0, 0))


## A slanted (parallelogram) bar. Fills from the left, or from the right when mirror is true.
static func bar(ci: CanvasItem, pos: Vector2, size: Vector2, ratio: float, trail: float, col: Color, style: String,
		mirror: bool = false, t: float = 0.0) -> void:
	var s := size.y * 0.9
	var fr := _para(pos, size.x, size.y, s, 0.0, 1.0, mirror)
	var bg: Color
	var trail_col: Color
	match style:
		"shadow":
			bg = Color(0.0, 0.0, 0.03, 0.6)
			trail_col = Color(0.95, 0.6, 0.35, 0.8)
		"ink":
			bg = Color(PAPER, 0.8)
			trail_col = Color(0.45, 0.38, 0.33, 0.9)
		"neon":
			bg = Color(0.02, 0.0, 0.06, 0.65)
			trail_col = Color(1, 1, 1, 0.55)
		_:
			bg = Color(0.18, 0.03, 0.05)
			trail_col = Color(1.0, 1.0, 1.0)
	ci.draw_colored_polygon(fr, bg)
	ratio = clampf(ratio, 0.0, 1.0)
	trail = clampf(trail, 0.0, 1.0)
	if trail > ratio:
		ci.draw_colored_polygon(_para(pos, size.x, size.y, s, ratio, trail, mirror), trail_col)
	if ratio > 0.0:
		ci.draw_colored_polygon(_para(pos, size.x, size.y, s, 0.0, ratio, mirror), col)
		# light stripe on top
		ci.draw_colored_polygon(_para(pos, size.x, size.y * 0.32, s * 0.32, 0.0, ratio, mirror), Color(col.lightened(0.45), 0.8))
	var closed := fr.duplicate()
	closed.append(fr[0])
	match style:
		"shadow":
			ci.draw_polyline(closed, Color(SILVER, 0.85), 1.0, true)
			var start2: Vector2 = pos + Vector2(size.x if mirror else 0.0, size.y * 0.5)
			var d := size.y * 0.9
			ci.draw_colored_polygon(PackedVector2Array([start2 + Vector2(0, -d), start2 + Vector2(d * 0.7, 0), start2 + Vector2(0, d), start2 + Vector2(-d * 0.7, 0)]), Color(0.02, 0.02, 0.05))
			ci.draw_polyline(PackedVector2Array([start2 + Vector2(0, -d), start2 + Vector2(d * 0.7, 0), start2 + Vector2(0, d), start2 + Vector2(-d * 0.7, 0), start2 + Vector2(0, -d)]), SILVER, 1.0, true)
		"ink":
			for i in 4:
				var a: Vector2 = closed[i]
				var b: Vector2 = closed[i + 1]
				var w := 2.6 if i % 2 == 0 else 1.6
				Style.brush(ci, a, b, w, w * 0.6, INK)
			# ink blot at the start
			var start: Vector2 = pos + Vector2(size.x if mirror else 0.0, size.y * 0.5)
			ci.draw_circle(start, size.y * 0.8, INK)
		"neon":
			ci.draw_polyline(closed, Color(col, 0.12), 6.0, true)
			ci.draw_polyline(closed, Color(col, 0.35), 2.6, true)
			ci.draw_polyline(closed, Color(col.lerp(Color(1, 1, 1), 0.6), 0.95), 1.0, true)
		_:
			ci.draw_polyline(closed, Color(0, 0, 0), 3.0)
			ci.draw_polyline(closed, Color(1, 1, 1), 1.0)
			var n := int(size.x / 10.0)
			for i in range(1, n):
				var k := float(i) / float(n)
				var x := pos.x + (size.x * (1.0 - k) if mirror else size.x * k)
				var top := Vector2(x if mirror else x + s, pos.y + 1.0)
				var bot := Vector2(x + s if mirror else x, pos.y + size.y - 1.0)
				ci.draw_line(top, bot, Color(0, 0, 0, 0.35), 1.0)


static func _para(pos: Vector2, w: float, h: float, s: float, k0: float, k1: float, mirror: bool) -> PackedVector2Array:
	if mirror:
		var r := pos.x + w
		var xa := r - w * k1
		var xb := r - w * k0
		return PackedVector2Array([Vector2(xa, pos.y), Vector2(xb, pos.y), Vector2(xb + s, pos.y + h), Vector2(xa + s, pos.y + h)])
	var x0 := pos.x + w * k0
	var x1 := pos.x + w * k1
	return PackedVector2Array([Vector2(x0 + s, pos.y), Vector2(x1 + s, pos.y), Vector2(x1, pos.y + h), Vector2(x0, pos.y + h)])


## Portrait frame (square) behind a head.
static func frame(ci: CanvasItem, r: Rect2, style: String, col: Color) -> void:
	match style:
		"shadow":
			ci.draw_rect(r, Color(0.0, 0.0, 0.04, 0.65))
			ci.draw_rect(r, Color(SILVER, 0.8), false, 1.0)
			for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
				ci.draw_rect(Rect2(c - Vector2(1.5, 1.5), Vector2(3, 3)), SILVER)
		"ink":
			ci.draw_rect(r, Color(PAPER, 0.85))
			var p := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
			for i in 4:
				Style.brush(ci, p[i], p[i + 1], 2.4, 1.4, INK)
		"neon":
			ci.draw_rect(r, Color(0.02, 0.0, 0.06, 0.7))
			ci.draw_rect(r, Color(col, 0.18), false, 4.0)
			ci.draw_rect(r, Color(col.lerp(Color(1, 1, 1), 0.5), 0.95), false, 1.0)
		_:
			ci.draw_rect(r.grow(1.0), Color(0, 0, 0))
			ci.draw_rect(r, Color(0.15, 0.1, 0.25))
			ci.draw_rect(r, Color(1, 1, 1), false, 1.0)

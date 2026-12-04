extends RefCounted
## Draws a stickman pose in one of three art styles: "ink" (sumi-e brush), "neon" (glowing tubes)
## and "pixel" (chunky outlined shapes, pixelated later by the post-process shader).

const BONES = [["neck", "elbow_b", "hand_b"], ["hip", "knee_b", "foot_b"], ["hip", "neck"],
	["hip", "knee_f", "foot_f"], ["neck", "elbow_f", "hand_f"]]


static func transform_pose(pose: Dictionary, facing: float, sc: float) -> Dictionary:
	var m := Vector2(facing * sc, sc)
	var out := {}
	for k in pose:
		out[k] = (pose[k] as Vector2) * m
	return out


## body: main colour, accent: headband / scarf colour, alpha: overall opacity,
## ghost: true for afterimages (simplified drawing).
static func draw_fighter(ci: CanvasItem, pose: Dictionary, facing: float, sc: float, style: String,
		body: Color, accent: Color, t: float, alpha: float = 1.0, ghost: bool = false,
		eye: Color = Color(0.85, 0.95, 1.0)) -> void:
	if pose.is_empty():
		return
	var p := transform_pose(pose, facing, sc)
	match style:
		"shadow":
			_shadow(ci, p, facing, sc, body, accent, t, alpha, ghost, eye)
		"ink":
			_ink(ci, p, facing, sc, body, accent, t, alpha, ghost)
		"neon":
			_neon(ci, p, facing, sc, body, accent, t, alpha, ghost)
		_:
			_pixel(ci, p, facing, sc, body, accent, t, alpha, ghost)


# ------------------------------------------------------------------ ink

static func brush(ci: CanvasItem, a: Vector2, b: Vector2, wa: float, wb: float, col: Color) -> void:
	var d := b - a
	if d.length() < 0.05:
		ci.draw_circle(a, maxf(wa, wb) * 0.5, col)
		return
	var n := Vector2(-d.y, d.x).normalized()
	ci.draw_colored_polygon(PackedVector2Array([a + n * wa * 0.5, b + n * wb * 0.5, b - n * wb * 0.5, a - n * wa * 0.5]), col)
	ci.draw_circle(a, wa * 0.5, col)
	ci.draw_circle(b, wb * 0.5, col)


static func ribbon(ci: CanvasItem, pts: PackedVector2Array, w0: float, w1: float, col: Color, fade: bool = false) -> void:
	var n := pts.size()
	if n < 2:
		return
	for i in n - 1:
		var k0 := float(i) / float(n - 1)
		var k1 := float(i + 1) / float(n - 1)
		var c := col
		if fade:
			c.a = col.a * (1.0 - k0)
		brush(ci, pts[i], pts[i + 1], lerpf(w0, w1, k0), lerpf(w0, w1, k1), c)


static func _scarf_points(p: Dictionary, facing: float, sc: float, t: float, length: int) -> PackedVector2Array:
	var head: Vector2 = p["head"]
	var start := head + Vector2(-facing * 4.5 * sc, -1.0 * sc)
	var pts := PackedVector2Array()
	for i in length:
		var fi := float(i)
		pts.append(start + Vector2(-facing * fi * 3.4 * sc, (fi * 0.9 + sin(t * 9.0 - fi * 0.9) * fi * 0.55) * sc))
	return pts


static func _ink(ci: CanvasItem, p: Dictionary, facing: float, sc: float, body: Color, accent: Color,
		t: float, alpha: float, ghost: bool) -> void:
	var col := Color(body, body.a * alpha)
	var wash := Color(body, 0.10 * alpha)
	var w := 1.0 * sc
	if not ghost:
		# ink bleed halo
		for chain in BONES:
			for i in chain.size() - 1:
				brush(ci, p[chain[i]], p[chain[i + 1]], 7.0 * w, 5.0 * w, wash)
		ci.draw_circle(p["head"], 8.0 * w, wash)
	var back := Color(col.lerp(Color(0.5, 0.45, 0.4, col.a), 0.25), col.a)
	brush(ci, p["neck"], p["elbow_b"], 3.2 * w, 2.5 * w, back)
	brush(ci, p["elbow_b"], p["hand_b"], 2.5 * w, 1.6 * w, back)
	ci.draw_circle(p["hand_b"], 2.0 * w, back)
	brush(ci, p["hip"], p["knee_b"], 3.8 * w, 2.7 * w, back)
	brush(ci, p["knee_b"], p["foot_b"], 2.7 * w, 1.7 * w, back)
	brush(ci, p["foot_b"], (p["foot_b"] as Vector2) + Vector2(facing * 3.5 * w, 0.0), 2.0 * w, 1.0 * w, back)
	# torso: slightly curved by drawing through a midpoint
	var hip: Vector2 = p["hip"]
	var neck: Vector2 = p["neck"]
	var mid := (hip + neck) * 0.5 + Vector2(-facing * 0.8 * w, 0.0)
	brush(ci, hip, mid, 4.6 * w, 4.0 * w, col)
	brush(ci, mid, neck, 4.0 * w, 3.2 * w, col)
	brush(ci, hip, p["knee_f"], 3.8 * w, 2.7 * w, col)
	brush(ci, p["knee_f"], p["foot_f"], 2.7 * w, 1.7 * w, col)
	brush(ci, p["foot_f"], (p["foot_f"] as Vector2) + Vector2(facing * 3.5 * w, 0.0), 2.0 * w, 1.0 * w, col)
	brush(ci, neck, p["elbow_f"], 3.2 * w, 2.5 * w, col)
	brush(ci, p["elbow_f"], p["hand_f"], 2.5 * w, 1.6 * w, col)
	ci.draw_circle(p["hand_f"], 2.1 * w, col)
	# dry brush texture streak on torso
	if not ghost:
		brush(ci, hip + Vector2(facing * 1.2 * w, -2.0 * w), neck + Vector2(facing * 1.0 * w, 2.0 * w), 0.8 * w, 0.4 * w,
			Color(1, 1, 1, 0.18 * alpha))
	var head: Vector2 = p["head"]
	ci.draw_circle(head, 5.4 * w, col)
	if accent.a > 0.0:
		var ac := Color(accent, accent.a * alpha)
		brush(ci, head + Vector2(-5.2 * w, -1.4 * w), head + Vector2(5.2 * w, -1.4 * w), 2.0 * w, 2.0 * w, ac)
		if not ghost:
			ribbon(ci, _scarf_points(p, facing, sc, t, 7), 2.2 * w, 0.5 * w, ac)
	if not ghost:
		# eye: a tiny white brush flick
		brush(ci, head + Vector2(facing * 1.2 * w, 0.4 * w), head + Vector2(facing * 4.0 * w, -0.2 * w), 1.1 * w, 0.4 * w,
			Color(0.97, 0.94, 0.86, alpha))


# ------------------------------------------------------------------ neon

static func _glow_line(ci: CanvasItem, pts: PackedVector2Array, col: Color, w: float, alpha: float, ghost: bool) -> void:
	if ghost:
		ci.draw_polyline(pts, Color(col, 0.35 * alpha), w * 2.4, true)
		return
	ci.draw_polyline(pts, Color(col, 0.07 * alpha), w * 6.0, true)
	ci.draw_polyline(pts, Color(col, 0.16 * alpha), w * 3.2, true)
	ci.draw_polyline(pts, Color(col, 0.9 * alpha), w * 1.6, true)
	ci.draw_polyline(pts, Color(col.lerp(Color(1, 1, 1), 0.75), alpha), w * 0.6, true)


static func _neon(ci: CanvasItem, p: Dictionary, facing: float, sc: float, body: Color, accent: Color,
		t: float, alpha: float, ghost: bool) -> void:
	var w := 1.1 * sc
	var dim := Color(body.r * 0.6, body.g * 0.6, body.b * 0.6)
	_glow_line(ci, PackedVector2Array([p["neck"], p["elbow_b"], p["hand_b"]]), dim, w, alpha, ghost)
	_glow_line(ci, PackedVector2Array([p["hip"], p["knee_b"], p["foot_b"]]), dim, w, alpha, ghost)
	_glow_line(ci, PackedVector2Array([p["foot_f"], p["knee_f"], p["hip"], p["neck"], p["elbow_f"], p["hand_f"]]), body, w, alpha, ghost)
	var head: Vector2 = p["head"]
	var r := 5.2 * sc
	if ghost:
		ci.draw_arc(head, r, 0.0, TAU, 18, Color(body, 0.35 * alpha), w * 2.4, true)
		return
	ci.draw_circle(head, r, Color(body, 0.10 * alpha))
	ci.draw_arc(head, r, 0.0, TAU, 24, Color(body, 0.07 * alpha), w * 6.0, true)
	ci.draw_arc(head, r, 0.0, TAU, 24, Color(body, 0.18 * alpha), w * 3.2, true)
	ci.draw_arc(head, r, 0.0, TAU, 24, Color(body, 0.9 * alpha), w * 1.6, true)
	ci.draw_arc(head, r, 0.0, TAU, 24, Color(body.lerp(Color(1, 1, 1), 0.75), alpha), w * 0.6, true)
	ci.draw_circle(p["hand_f"], 1.6 * w, Color(1, 1, 1, 0.8 * alpha))
	if accent.a > 0.0:
		_glow_line(ci, _scarf_points(p, facing, sc, t, 7), accent, w * 0.8, alpha, false)
		_glow_line(ci, PackedVector2Array([head + Vector2(-r, -1.4 * sc), head + Vector2(r, -1.4 * sc)]), accent, w * 0.8, alpha, false)
	# eye
	ci.draw_line(head + Vector2(facing * 1.0 * sc, 0.0), head + Vector2(facing * 3.6 * sc, -0.4 * sc), Color(1, 1, 1, alpha), 1.2 * sc)


# ------------------------------------------------------------------ pixel

static func _pixel(ci: CanvasItem, p: Dictionary, facing: float, sc: float, body: Color, accent: Color,
		t: float, alpha: float, ghost: bool) -> void:
	var w := 3.0 * sc
	var outline := Color(body.darkened(0.82), alpha)
	var col := Color(body, alpha)
	var back := Color(body.darkened(0.3), alpha)
	var chains_back := [PackedVector2Array([p["neck"], p["elbow_b"], p["hand_b"]]), PackedVector2Array([p["hip"], p["knee_b"], p["foot_b"]])]
	var chains_front := [PackedVector2Array([p["foot_f"], p["knee_f"], p["hip"], p["neck"]]), PackedVector2Array([p["neck"], p["elbow_f"], p["hand_f"]])]
	if ghost:
		for c in chains_back + chains_front:
			ci.draw_polyline(c, Color(body, 0.35 * alpha), w)
		ci.draw_circle(p["head"], 5.4 * sc, Color(body, 0.35 * alpha))
		return
	for c in chains_back:
		ci.draw_polyline(c, outline, w + 2.4 * sc)
	for c in chains_back:
		ci.draw_polyline(c, back, w)
	for c in chains_front:
		ci.draw_polyline(c, outline, w + 2.4 * sc)
	ci.draw_circle(p["hand_f"], 2.6 * sc + 1.2 * sc, outline)
	ci.draw_circle(p["head"], 5.6 * sc + 1.2 * sc, outline)
	for c in chains_front:
		ci.draw_polyline(c, col, w)
	ci.draw_circle(p["hand_f"], 2.6 * sc, col)
	var head: Vector2 = p["head"]
	ci.draw_circle(head, 5.6 * sc, col)
	ci.draw_circle(head + Vector2(-facing * 1.5 * sc, -1.5 * sc), 2.0 * sc, Color(1, 1, 1, 0.35 * alpha))
	if accent.a > 0.0:
		var ac := Color(accent, alpha)
		ci.draw_line(head + Vector2(-5.6 * sc, -1.5 * sc), head + Vector2(5.6 * sc, -1.5 * sc), ac, 2.4 * sc)
		var sp := _scarf_points(p, facing, sc, t, 5)
		ci.draw_polyline(sp, outline, 3.6 * sc)
		ci.draw_polyline(sp, ac, 2.0 * sc)
	ci.draw_rect(Rect2(head + Vector2(facing * 1.5 * sc - 1.0 * sc, -0.6 * sc), Vector2(2.2 * sc, 1.6 * sc)), Color(0, 0, 0, alpha))


# ------------------------------------------------------------------ shadow
## Dark silhouette with a hood, glowing eyes, a short flowing cloak, a long scarf and a cool rim light.

static func _shadow(ci: CanvasItem, p: Dictionary, facing: float, sc: float, body: Color, accent: Color,
		t: float, alpha: float, ghost: bool, eye: Color) -> void:
	var w := 1.0 * sc
	var col := Color(body, body.a * alpha)
	var back := Color(body.lerp(Color(0.16, 0.2, 0.27), 0.4), body.a * alpha)
	var rim := Color(0.62, 0.78, 0.95, 0.5 * alpha)
	var neck: Vector2 = p["neck"]
	var hip: Vector2 = p["hip"]
	var head: Vector2 = p["head"]
	if ghost:
		for chain in BONES:
			for i in chain.size() - 1:
				brush(ci, p[chain[i]], p[chain[i + 1]], 3.0 * w, 2.0 * w, col)
		ci.draw_circle(head, 5.6 * w, col)
		return
	# long scarf behind everything
	if accent.a > 0.0:
		var sp := PackedVector2Array()
		var start := neck + Vector2(-facing * 1.5 * w, -1.5 * w)
		for i in 10:
			var fi := float(i)
			sp.append(start + Vector2(-facing * fi * 3.6 * w, (fi * 0.7 + sin(t * 7.0 - fi * 0.8) * fi * 0.6) * w))
		ribbon(ci, sp, 3.0 * w, 0.6 * w, Color(accent.darkened(0.15), accent.a * alpha))
	# cloak
	var wave := sin(t * 6.0) * 2.0 * w
	var cloak := PackedVector2Array([neck + Vector2(facing * 2.8 * w, -0.5 * w), neck + Vector2(-facing * 3.0 * w, -0.5 * w),
		hip + Vector2(-facing * (10.0 * w + wave), 5.0 * w), hip + Vector2(-facing * (5.0 * w - wave * 0.5), 8.5 * w),
		hip + Vector2(facing * 1.0 * w, 3.0 * w)])
	ci.draw_colored_polygon(cloak, Color(back, back.a * 0.95))
	# back limbs (slightly lighter, as if further away)
	brush(ci, neck, p["elbow_b"], 2.6 * w, 2.0 * w, back)
	brush(ci, p["elbow_b"], p["hand_b"], 2.0 * w, 1.3 * w, back)
	brush(ci, hip, p["knee_b"], 3.0 * w, 2.2 * w, back)
	brush(ci, p["knee_b"], p["foot_b"], 2.2 * w, 1.2 * w, back)
	brush(ci, p["foot_b"], (p["foot_b"] as Vector2) + Vector2(facing * 3.0 * w, 0.0), 1.6 * w, 0.8 * w, back)
	# torso: wide shoulders, narrow waist
	var chest := neck.lerp(hip, 0.25)
	brush(ci, neck, chest, 4.6 * w, 4.4 * w, col)
	brush(ci, chest, hip, 4.4 * w, 2.6 * w, col)
	brush(ci, hip, p["knee_f"], 3.0 * w, 2.2 * w, col)
	brush(ci, p["knee_f"], p["foot_f"], 2.2 * w, 1.2 * w, col)
	brush(ci, p["foot_f"], (p["foot_f"] as Vector2) + Vector2(facing * 3.0 * w, 0.0), 1.6 * w, 0.8 * w, col)
	brush(ci, neck, p["elbow_f"], 2.6 * w, 2.0 * w, col)
	brush(ci, p["elbow_f"], p["hand_f"], 2.0 * w, 1.3 * w, col)
	ci.draw_circle(p["hand_f"], 1.7 * w, col)
	# rim light along the upper / front edges (moonlight from above)
	var lo := Vector2(facing * 0.6 * w, -0.9 * w)
	ci.draw_line(neck + lo, chest + lo, rim, 0.7 * w)
	ci.draw_line(neck + lo, (p["elbow_f"] as Vector2) + lo, rim, 0.6 * w)
	ci.draw_line((p["elbow_f"] as Vector2) + lo, (p["hand_f"] as Vector2) + lo, rim, 0.5 * w)
	ci.draw_line(hip + lo, (p["knee_f"] as Vector2) + lo, rim, 0.5 * w)
	# hooded head with a pointed tip at the back
	var hood := PackedVector2Array([head + Vector2(-facing * 3.5 * w, -4.0 * w), head + Vector2(-facing * 10.0 * w, -6.5 * w + sin(t * 5.0) * w),
		head + Vector2(-facing * 4.5 * w, 1.5 * w)])
	ci.draw_colored_polygon(hood, col)
	ci.draw_circle(head, 5.6 * w, col)
	ci.draw_arc(head, 5.6 * w, -PI * 0.85, -PI * 0.15, 10, rim, 0.6 * w)
	# glowing eyes
	var e1 := head + Vector2(facing * 1.6 * w, -0.2 * w)
	var e2 := head + Vector2(facing * 4.0 * w, -0.4 * w)
	ci.draw_circle(e1, 2.6 * w, Color(eye, 0.12 * alpha))
	ci.draw_circle(e2, 2.2 * w, Color(eye, 0.12 * alpha))
	ci.draw_circle(e1, 1.05 * w, Color(eye.lerp(Color(1, 1, 1), 0.5), alpha))
	ci.draw_circle(e2, 0.9 * w, Color(eye.lerp(Color(1, 1, 1), 0.5), alpha))

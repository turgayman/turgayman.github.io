extends RefCounted
## Draws Blip with its costume (colour + hat) and the hats themselves. Hats are drawn in the
## character texture's pixel space: `top` is the top centre of the helmet bubble, x grows to
## the side Blip faces (the caller flips the transform), y grows downwards.

const INK := Color(0.16, 0.16, 0.23)

## Helmet top (texture y) per animation frame; x is always the texture centre (64).
const HEAD_TOP := {"idle": 31.0, "walk_a": 31.0, "walk_b": 31.0, "jump": 31.0, "duck": 43.0,
	"hit": 31.0, "front": 31.0, "climb_a": 29.0}


## Blip standing with feet at `feet`, the given frame, scale and facing, plus the hat.
static func draw_blip(ci: CanvasItem, feet: Vector2, skin: String, hat: String, frame: String,
		scale: float, facing: float = 1.0, t: float = 0.0) -> void:
	ci.draw_set_transform(feet, 0.0, Vector2(facing, 1.0) * scale)
	ci.draw_texture(Game.tex("chars/character_%s_%s" % [skin, frame]), Vector2(-64, -126))
	draw_hat(ci, hat, Vector2(0, float(HEAD_TOP.get(frame, 31.0)) - 126.0), t)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _outline_poly(ci: CanvasItem, pts: PackedVector2Array, fill: Color, w: float = 5.0) -> void:
	ci.draw_colored_polygon(pts, fill)
	var loop := pts.duplicate()
	loop.append(pts[0])
	ci.draw_polyline(loop, INK, w, true)


static func _disc(ci: CanvasItem, c: Vector2, r: float, fill: Color, w: float = 4.0) -> void:
	ci.draw_circle(c, r + w * 0.5, INK)
	ci.draw_circle(c, r - w * 0.5, fill)


static func draw_hat(ci: CanvasItem, id: String, top: Vector2, t: float = 0.0) -> void:
	match id:
		"hat_party":
			var base := top + Vector2(2, 6)
			var pts := PackedVector2Array([base + Vector2(-22, 0), base + Vector2(22, 0), base + Vector2(6, -50)])
			_outline_poly(ci, pts, Color(0.36, 0.66, 0.96))
			for k in 3:
				var f := 0.25 + 0.25 * float(k)
				var a: Vector2 = pts[0].lerp(pts[2], f)
				var b: Vector2 = pts[1].lerp(pts[2], f)
				ci.draw_line(a, b, Color(1.0, 0.85, 0.3), 5.0, true)
			_disc(ci, pts[2] + Vector2(0, -4), 8.0, Color(0.95, 0.38, 0.36))
		"hat_crown":
			var b2 := top + Vector2(0, 4)
			var pts2 := PackedVector2Array([b2 + Vector2(-26, 0), b2 + Vector2(-30, -30), b2 + Vector2(-14, -16),
				b2 + Vector2(0, -36), b2 + Vector2(14, -16), b2 + Vector2(30, -30), b2 + Vector2(26, 0)])
			_outline_poly(ci, pts2, Color(1.0, 0.8, 0.22))
			_disc(ci, b2 + Vector2(0, -10), 5.0, Color(0.95, 0.3, 0.35), 3.0)
			_disc(ci, b2 + Vector2(-16, -7), 4.0, Color(0.36, 0.66, 0.96), 3.0)
			_disc(ci, b2 + Vector2(16, -7), 4.0, Color(0.36, 0.86, 0.5), 3.0)
		"hat_cap":
			var c := top + Vector2(0, 18)
			var dome := PackedVector2Array()
			for k in 13:
				var a2 := PI + PI * float(k) / 12.0
				dome.append(c + Vector2(cos(a2) * 31.0, sin(a2) * 32.0))
			var brim := PackedVector2Array([c + Vector2(8, -6), c + Vector2(50, -2), c + Vector2(48, 7), c + Vector2(8, 3)])
			_outline_poly(ci, brim, Color(0.85, 0.3, 0.3))
			_outline_poly(ci, dome, Color(0.95, 0.38, 0.36))
			ci.draw_line(c + Vector2(-30, -6), c + Vector2(30, -6), Color(1, 1, 1, 0.8), 4.0)
			_disc(ci, c + Vector2(0, -32), 5.0, Color(1, 1, 1), 3.0)
		"hat_flower":
			var fc := top + Vector2(18, 6)
			for k in 5:
				var a3 := TAU * float(k) / 5.0 + t * 0.6
				_disc(ci, fc + Vector2(cos(a3), sin(a3)) * 11.0, 8.0, Color(1, 1, 1), 3.0)
			_disc(ci, fc, 7.0, Color(1.0, 0.82, 0.25), 3.0)
		"hat_pirate":
			var pb := top + Vector2(0, 8)
			var hp := PackedVector2Array([pb + Vector2(-40, 0), pb + Vector2(-26, -26), pb + Vector2(0, -34),
				pb + Vector2(26, -26), pb + Vector2(40, 0), pb + Vector2(0, -8)])
			_outline_poly(ci, hp, Color(0.18, 0.18, 0.24))
			ci.draw_circle(pb + Vector2(0, -20), 7.0, Color(0.96, 0.95, 0.9))
			ci.draw_line(pb + Vector2(-8, -10), pb + Vector2(8, -6), Color(0.96, 0.95, 0.9), 3.0)
			ci.draw_line(pb + Vector2(8, -10), pb + Vector2(-8, -6), Color(0.96, 0.95, 0.9), 3.0)
		"hat_wizard":
			var wb := top + Vector2(0, 8)
			var brim2 := PackedVector2Array()
			for k in 16:
				var a4 := TAU * float(k) / 16.0
				brim2.append(wb + Vector2(cos(a4) * 40.0, sin(a4) * 8.0))
			_outline_poly(ci, brim2, Color(0.42, 0.32, 0.8))
			var cone := PackedVector2Array([wb + Vector2(-22, -2), wb + Vector2(22, -2), wb + Vector2(-14, -62)])
			_outline_poly(ci, cone, Color(0.5, 0.38, 0.9))
			_star(ci, wb + Vector2(-2, -24), 7.0, Color(1.0, 0.85, 0.3))
			_star(ci, wb + Vector2(-12, -46), 5.0, Color(1.0, 0.85, 0.3))
		"hat_phones":
			var hc := top + Vector2(0, 36)
			var band := PackedVector2Array()
			for k in 17:
				var a5 := PI + PI * float(k) / 16.0
				band.append(hc + Vector2(cos(a5) * 34.0, sin(a5) * 40.0))
			ci.draw_polyline(band, INK, 12.0, true)
			ci.draw_polyline(band, Color(0.95, 0.38, 0.36), 6.0, true)
			for sx in [-1.0, 1.0]:
				var cup := PackedVector2Array()
				for k in 12:
					var a6 := TAU * float(k) / 12.0
					cup.append(hc + Vector2(sx * 34.0, 0) + Vector2(cos(a6) * 9.0, sin(a6) * 14.0))
				_outline_poly(ci, cup, Color(0.25, 0.25, 0.32))
		"hat_horns":
			for sx2 in [-1.0, 1.0]:
				var hb := top + Vector2(sx2 * 16.0, 8)
				var horn := PackedVector2Array([hb + Vector2(-8 * sx2, 0), hb + Vector2(8 * sx2, 0),
					hb + Vector2(16 * sx2, -22), hb + Vector2(8 * sx2, -30)])
				_outline_poly(ci, horn, Color(0.95, 0.35, 0.3), 4.0)
		"hat_halo":
			var hh := top + Vector2(0, -16 + sin(t * 2.5) * 3.0)
			ci.draw_circle(hh, 30.0, Color(1.0, 0.9, 0.4, 0.18))
			var ring := PackedVector2Array()
			for k in 25:
				var a7 := TAU * float(k) / 24.0
				ring.append(hh + Vector2(cos(a7) * 26.0, sin(a7) * 8.0))
			ci.draw_polyline(ring, Color(0.75, 0.55, 0.1), 9.0, true)
			ci.draw_polyline(ring, Color(1.0, 0.88, 0.35), 5.0, true)
		"hat_top":
			var tb := top + Vector2(0, 6)
			_outline_poly(ci, PackedVector2Array([tb + Vector2(-34, 0), tb + Vector2(34, 0), tb + Vector2(34, -8), tb + Vector2(-34, -8)]),
				Color(0.18, 0.18, 0.24), 4.0)
			_outline_poly(ci, PackedVector2Array([tb + Vector2(-22, -6), tb + Vector2(22, -6), tb + Vector2(20, -46), tb + Vector2(-20, -46)]),
				Color(0.2, 0.2, 0.27))
			ci.draw_rect(Rect2(tb + Vector2(-21, -16), Vector2(42, 8)), Color(0.95, 0.38, 0.36))


static func _star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a := -PI * 0.5 + PI * float(k) / 5.0
		var rr := r if k % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(pts, col)


static func _heart(ci: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(p + Vector2(-r * 0.5, 0), r * 0.58, col)
	ci.draw_circle(p + Vector2(r * 0.5, 0), r * 0.58, col)
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 1.05, r * 0.15), p + Vector2(r * 1.05, r * 0.15), p + Vector2(0, r * 1.25)]), col)


## Small picture for a trail or death effect item, centred on `c`, about `s` px wide.
static func draw_icon(ci: CanvasItem, id: String, c: Vector2, s: float, t: float = 0.0) -> void:
	var k := s / 100.0
	match id:
		"trail_none", "hat_none":
			ci.draw_arc(c, 30.0 * k, 0.0, TAU, 32, Color(INK, 0.5), 6.0 * k, true)
			ci.draw_line(c + Vector2(-21, 21) * k, c + Vector2(21, -21) * k, Color(INK, 0.5), 6.0 * k, true)
		"trail_bubbles":
			for b in [[Vector2(-22, 14), 14.0], [Vector2(12, -4), 18.0], [Vector2(-6, -28), 9.0], [Vector2(26, 26), 8.0]]:
				var bp: Vector2 = c + Vector2(b[0]) * k + Vector2(0, sin(t * 2.0 + float(b[1])) * 3.0 * k)
				ci.draw_circle(bp, float(b[1]) * k, Color(0.7, 0.9, 1.0, 0.35))
				ci.draw_arc(bp, float(b[1]) * k, 0.0, TAU, 20, Color(0.45, 0.7, 0.95), 3.0 * k, true)
				ci.draw_circle(bp + Vector2(-0.35, -0.35) * float(b[1]) * k, float(b[1]) * 0.25 * k, Color(1, 1, 1, 0.9))
		"trail_hearts", "death_hearts":
			_heart(ci, c + Vector2(-14, 8) * k, 22.0 * k, Color(1.0, 0.42, 0.58))
			_heart(ci, c + Vector2(22, -14) * k, 13.0 * k, Color(1.0, 0.6, 0.72))
			if id == "death_hearts":
				_heart(ci, c + Vector2(-26, -26) * k, 9.0 * k, Color(1.0, 0.5, 0.62))
				_heart(ci, c + Vector2(30, 24) * k, 9.0 * k, Color(1.0, 0.5, 0.62))
		"trail_fire":
			for f in [[Vector2(0, 8), 30.0, Color(0.95, 0.35, 0.2)], [Vector2(0, 14), 20.0, Color(1.0, 0.65, 0.2)], [Vector2(0, 18), 11.0, Color(1.0, 0.92, 0.5)]]:
				var fp: Vector2 = c + Vector2(f[0]) * k
				var r: float = float(f[1]) * k * (1.0 + sin(t * 9.0) * 0.04)
				var pts := PackedVector2Array()
				for j in 13:
					var a := PI * float(j) / 12.0
					pts.append(fp + Vector2(cos(a) * r, sin(a) * r))
				pts.append(fp + Vector2(-r * 0.5, -r * 1.4))
				pts.append(fp + Vector2(0, -r * 2.1))
				pts.append(fp + Vector2(r * 0.6, -r * 1.2))
				ci.draw_colored_polygon(pts, f[2])
		"trail_sparkle", "death_stars":
			var col := Color(1.0, 0.85, 0.3)
			_star(ci, c + Vector2(-8, 4) * k, 30.0 * k, col)
			_star(ci, c + Vector2(26, -22) * k, 13.0 * k, col.lightened(0.3))
			_star(ci, c + Vector2(24, 26) * k, 10.0 * k, col.lightened(0.3))
			if id == "death_stars":
				_star(ci, c + Vector2(-32, -26) * k, 10.0 * k, col)
		"trail_rainbow":
			for j in 6:
				var hc := Color.from_hsv(float(j) / 6.0, 0.7, 1.0)
				ci.draw_arc(c + Vector2(0, 26) * k, (44.0 - float(j) * 6.0) * k, PI, TAU, 24, hc, 6.0 * k, true)
		"death_goo":
			ci.draw_circle(c + Vector2(0, 8) * k, 28.0 * k, Color(0.16, 0.45, 0.36))
			ci.draw_circle(c + Vector2(0, 8) * k, 24.0 * k, Color(0.38, 0.85, 0.62))
			for g in [Vector2(-34, -16), Vector2(30, -22), Vector2(34, 22), Vector2(-28, 30)]:
				ci.draw_circle(c + g * k, 8.0 * k, Color(0.38, 0.85, 0.62))
			ci.draw_circle(c + Vector2(-8, 0) * k, 8.0 * k, Color(1, 1, 1, 0.5))
		"death_confetti":
			for j in 12:
				var a2 := float(j) * 2.4
				var p := c + Vector2(cos(a2), sin(a2)) * (12.0 + float(j % 4) * 9.0) * k
				var ax := Vector2(cos(a2), sin(a2)) * 7.0 * k
				var ay := Vector2(-sin(a2), cos(a2)) * 3.5 * k
				ci.draw_colored_polygon(PackedVector2Array([p - ax - ay, p + ax - ay, p + ax + ay, p - ax + ay]),
					Color.from_hsv(float(j) / 12.0, 0.7, 1.0))
		"death_coins":
			var tx: Texture2D = Game.tex("tiles/coin_gold")
			ci.draw_texture_rect(tx, Rect2(c + Vector2(-36, -6) * k, Vector2(40, 40) * k), false)
			ci.draw_texture_rect(tx, Rect2(c + Vector2(0, -34) * k, Vector2(36, 36) * k), false)
			ci.draw_texture_rect(tx, Rect2(c + Vector2(6, 6) * k, Vector2(34, 34) * k), false)


## Treasure chest, `s` px wide, base centre at `c`. open: 0 closed .. 1 lid fully up.
static func draw_chest(ci: CanvasItem, c: Vector2, s: float, open: float = 0.0, glow: float = 0.0) -> void:
	var k := s / 100.0
	var wood := Color(0.72, 0.42, 0.22)
	var dark := Color(0.52, 0.28, 0.14)
	var gold := Color(1.0, 0.8, 0.26)
	if glow > 0.0:
		for i in 3:
			ci.draw_circle(c + Vector2(0, -40) * k, (60.0 + float(i) * 22.0) * k * glow, Color(1.0, 0.9, 0.5, 0.18))
	# box
	var box := Rect2(c + Vector2(-50, -52) * k, Vector2(100, 52) * k)
	ci.draw_rect(box.grow(4.0 * k), INK)
	ci.draw_rect(box, wood)
	ci.draw_rect(Rect2(box.position + Vector2(0, 30) * k, Vector2(100, 6) * k), dark)
	for sx in [-1.0, 1.0]:
		ci.draw_rect(Rect2(c + Vector2(sx * 38.0 - 6.0, -52) * k, Vector2(12, 52) * k), gold)
	# lid: hinged at the back, rises and tilts
	var lift := open * 46.0 * k
	var lid := PackedVector2Array()
	var lc := c + Vector2(0, -52) * k - Vector2(0, lift)
	for i in 13:
		var a := PI + PI * float(i) / 12.0
		lid.append(lc + Vector2(cos(a) * 52.0, sin(a) * (28.0 * (1.0 - open * 0.6))) * k)
	ci.draw_colored_polygon(lid, wood)
	var loop := lid.duplicate()
	loop.append(lid[0])
	ci.draw_polyline(loop, INK, 4.0 * k, true)
	ci.draw_line(lc + Vector2(-52, 0) * k, lc + Vector2(52, 0) * k, INK, 4.0 * k)
	for sx in [-1.0, 1.0]:
		ci.draw_line(lc + Vector2(sx * 38.0, 0) * k, lc + Vector2(sx * 38.0, -26.0 * (1.0 - open * 0.6)) * k, gold, 12.0 * k)
	# lock
	if open < 0.2:
		var lk := c + Vector2(0, -50) * k
		ci.draw_rect(Rect2(lk + Vector2(-10, -10) * k, Vector2(20, 22) * k).grow(3.0 * k), INK)
		ci.draw_rect(Rect2(lk + Vector2(-10, -10) * k, Vector2(20, 22) * k), gold)
		ci.draw_circle(lk + Vector2(0, 0) * k, 4.0 * k, INK)

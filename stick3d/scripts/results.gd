extends Control
## The end-of-stage scroll: three stars that stamp in one by one (clear, no deaths, under the
## target time), the run's numbers, and the gold counting up into the purse.

var title_text := ""
var stage_name := ""
var time := 0.0
var deaths := 0
var par := 0.0
var got := 0  # star bits earned this run
var fresh := 0  # star bits earned for the first time
var gold_run := 0
var bonus := 0
var _t := 0.0
var _gold_shown := 0.0
var _stamped := [false, false, false]

const STAR_T := [1.0, 1.45, 1.9]
const GOLD := Color(1.0, 0.78, 0.25)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(dt: float) -> void:
	_t += dt
	for i in 3:
		if not _stamped[i] and _t >= STAR_T[i]:
			_stamped[i] = true
			if got & (1 << i):
				Sfx.play("hit_heavy", -8.0, 1.4 + 0.15 * i)
				Sfx.play("coin", -4.0, 1.0 + 0.2 * i)
				if fresh & (1 << i):
					Sfx.play("gong", -10.0, 1.5)
			else:
				Sfx.play("wood", -12.0, 0.8)
	if _t > 2.4:
		var total := float(gold_run + bonus)
		var before := _gold_shown
		_gold_shown = move_toward(_gold_shown, total, maxf(30.0, total * 1.2) * dt)
		if int(before / 5.0) != int(_gold_shown / 5.0):
			Sfx.play("coin", -14.0, 1.3, 0.1)
	queue_redraw()


static func star_points(c: Vector2, r: float, rot: float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + rot + float(i) * PI / 5.0
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	return pts


func _txt(p: Vector2, s: String, size: int, col: Color, font: Font) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var q := p - Vector2(w * 0.5, 0)
	draw_string_outline(font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8, Color(0, 0, 0, col.a * 0.75))
	draw_string(font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _draw() -> void:
	var vs := size
	var a0 := clampf((_t - 0.3) / 0.6, 0.0, 1.0)
	var cx := vs.x * 0.5
	_txt(Vector2(cx, vs.y * 0.17), title_text, 52, Color(0.96, 0.92, 0.85, a0), Game.font_title)
	_txt(Vector2(cx, vs.y * 0.24), stage_name, 24, Color(0.85, 0.2, 0.15, a0), Game.font_ui)
	# the three stars
	var labels := ["Bölümü bitir", "Hiç ölmeden", "Süre  " + Game.fmt_time(par) + " altı"]
	var sy := vs.y * 0.4
	for i in 3:
		var c := Vector2(cx + (float(i) - 1.0) * 170.0, sy - (12.0 if i == 1 else 0.0))
		var r := 46.0 if i == 1 else 40.0
		var on: bool = (got & (1 << i)) != 0
		var k := clampf((_t - STAR_T[i]) / 0.25, 0.0, 1.0)
		# empty socket first
		var sock := star_points(c, r)
		draw_colored_polygon(sock, Color(0.02, 0.02, 0.03, 0.75 * a0))
		var ol := sock.duplicate()
		ol.append(sock[0])
		draw_polyline(ol, Color(0.6, 0.55, 0.45, 0.6 * a0), 2.0, true)
		if k > 0.0 and on:
			# stamps in large, settles, then a ring rolls outwards
			var sc := 1.0 + (1.0 - k) * 1.2
			draw_colored_polygon(star_points(c, r * 0.92 * sc, (1.0 - k) * 0.6), GOLD.lerp(Color.WHITE, (1.0 - k) * 0.6))
			draw_colored_polygon(star_points(c + Vector2(0, -r * 0.1), r * 0.5 * sc), Color(1.0, 0.92, 0.6, 0.8))
			var e := clampf((_t - STAR_T[i]) / 0.7, 0.0, 1.0)
			if e < 1.0:
				draw_arc(c, r * (1.0 + e * 1.4), 0.0, TAU, 40, Color(1.0, 0.85, 0.4, (1.0 - e) * 0.8), 4.0, true)
			if (fresh & (1 << i)) != 0:
				var bob := sin(_t * 5.0 + float(i)) * 3.0
				_txt(c + Vector2(0, -r - 14.0 + bob), "YENİ!", 18, Color(1.0, 0.45, 0.3, k), Game.font_title)
		_txt(c + Vector2(0, r + 30.0), labels[i], 17, Color(0.85, 0.85, 0.82, a0) if on else Color(0.55, 0.55, 0.55, a0), Game.font_ui)
	# numbers
	var ny := vs.y * 0.62
	var a1 := clampf((_t - 2.1) / 0.4, 0.0, 1.0)
	_txt(Vector2(cx, ny), "Süre  " + Game.fmt_time(time) + "        Ölüm  " + str(deaths), 24, Color(0.88, 0.88, 0.88, a1), Game.font_ui)
	var gs := "+" + str(int(_gold_shown)) + " altın"
	if bonus > 0:
		gs += "   (yıldız ödülü " + str(bonus) + ")"
	_txt(Vector2(cx, ny + 40.0), gs, 26, Color(1.0, 0.82, 0.35, a1), Game.font_title)

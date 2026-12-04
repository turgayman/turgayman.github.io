extends CanvasLayer
## Cinematic overlays drawn above the post-processing and below the HUD:
## letterbox bars, stage title card, boss name card, super move cut-in and the K.O. impact.
## All timers run on real time so hitstop / slow motion do not stretch them.

const UI = preload("res://scripts/ui_style.gd")
const Style = preload("res://scripts/style.gd")
const Poses = preload("res://scripts/poses.gd")

var style := "pixel"
var level = null
var canvas: Node2D
var cut_ctrl: Control
var font: Font
var time := 0.0
var bars := 0.0
var bars_target := 0.0

var card := ""
var card_t := 0.0
var card_dur := 1.0
var card_title := ""
var card_sub := ""
var card_num := 0
var card_fighter = null

var cut_t := 0.0
var cut_dur := 1.0
var cut_fighter = null
var cut_text := ""

var ko_t := 99.0
var ko_dur := 2.0
var ko_pos := Vector2.ZERO


func _ready() -> void:
	layer = 6
	font = ThemeDB.fallback_font
	canvas = Node2D.new()
	add_child(canvas)
	canvas.draw.connect(_draw_main)
	cut_ctrl = Control.new()
	cut_ctrl.clip_contents = true
	cut_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cut_ctrl.visible = false
	add_child(cut_ctrl)
	cut_ctrl.draw.connect(_draw_cut)


# ------------------------------------------------------------ public API

func stage_card(num: int, stage_name: String) -> void:
	card = "stage"
	card_num = num
	card_title = "STAGE %d" % num
	card_sub = stage_name
	card_dur = 2.2
	card_t = 0.0


func boss_card(b) -> void:
	card = "boss"
	card_fighter = b
	card_title = str(b.boss_name)
	card_sub = "STAGE BOSS"
	card_dur = 2.8
	card_t = 0.0
	bars_target = 1.0


func cut_in(f, text: String) -> void:
	cut_fighter = f
	cut_text = text
	cut_t = 0.0
	cut_dur = 0.95


func ko(f) -> void:
	ko_t = 0.0
	ko_dur = 2.0
	if f != null and is_instance_valid(f):
		ko_pos = f.get_global_transform_with_canvas().origin + Vector2(0, -30)
	else:
		ko_pos = canvas.get_viewport_rect().size * 0.5


func is_cutting() -> bool:
	return cut_t < cut_dur and cut_fighter != null


# ------------------------------------------------------------ update

func _process(delta: float) -> void:
	var real_dt := minf(delta / maxf(Engine.time_scale, 0.01), 0.1)
	time += real_dt
	bars = move_toward(bars, bars_target, real_dt * 4.0)
	if card != "":
		card_t += real_dt
		if card_t >= card_dur:
			if card == "boss":
				bars_target = 0.0
			card = ""
	if cut_fighter != null:
		cut_t += real_dt
		if cut_t >= cut_dur:
			cut_fighter = null
			if level != null and level.post != null:
				level.post.dim_target = 0.0
	ko_t += real_dt
	_layout_cut()
	canvas.queue_redraw()
	cut_ctrl.queue_redraw()


func _vs() -> Vector2:
	return canvas.get_viewport_rect().size


static func _ease_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - (1.0 - x) * (1.0 - x) * (1.0 - x)


func _fade(t: float, dur: float, fin: float = 0.25, fout: float = 0.3) -> float:
	return clampf(t / fin, 0.0, 1.0) * clampf((dur - t) / fout, 0.0, 1.0)


# ------------------------------------------------------------ main canvas

func _draw_main() -> void:
	var vs := _vs()
	if bars > 0.0:
		var h := 30.0 * bars
		canvas.draw_rect(Rect2(0, 0, vs.x, h), Color(0, 0, 0))
		canvas.draw_rect(Rect2(0, vs.y - h, vs.x, h), Color(0, 0, 0))
	if is_cutting():
		_draw_cut_backdrop(vs)
	match card:
		"stage":
			_draw_stage_card(vs)
		"boss":
			_draw_boss_card(vs)
	if ko_t < ko_dur:
		_draw_ko(vs)


func _hash(i: int) -> float:
	var v := sin(float(i) * 12.9898) * 43758.5453
	return v - floorf(v)


# ---------------- stage card

func _draw_stage_card(vs: Vector2) -> void:
	var t := card_t
	var a := _fade(t, card_dur, 0.15, 0.35)
	var grow := _ease_out(t / 0.35)
	var y := vs.y * 0.4
	match style:
		"ink":
			var x0 := vs.x * 0.14
			var x1 := lerpf(x0, vs.x * 0.86, grow)
			var n := 26
			for i in n:
				var k0 := float(i) / float(n)
				var k1 := float(i + 1) / float(n)
				var xa := lerpf(x0, x1, k0)
				var xb := lerpf(x0, x1, k1)
				var w := 34.0 + sin(k0 * 9.0) * 4.0 + _hash(i) * 5.0
				w *= minf(1.0, k0 * 6.0 + 0.3) * minf(1.0, (1.0 - k0) * 5.0 + 0.4)
				Style.brush(canvas, Vector2(xa, y + sin(k0 * 3.0) * 2.0), Vector2(xb, y + sin(k1 * 3.0) * 2.0), w, w, Color(UI.INK, 0.93 * a))
			# dry-brush streaks
			for j in 5:
				var yy := y - 12.0 + float(j) * 6.0
				canvas.draw_line(Vector2(x1 - 30.0 - _hash(j + 40) * 40.0, yy), Vector2(x1 + 4.0, yy + 1.0), Color(UI.INK, 0.5 * a), 1.5)
			UI.text(canvas, font, Vector2(0, y + 9.0), card_title, 24, Color(UI.PAPER, a), "pixel", HORIZONTAL_ALIGNMENT_CENTER, vs.x)
			UI.text(canvas, font, Vector2(0, y + 40.0), card_sub, 13, Color(UI.INK, a), "ink", HORIZONTAL_ALIGNMENT_CENTER, vs.x)
			# red seal stamp
			if t > 0.35:
				var pop := 1.0 + maxf(0.0, 0.5 - t) * 4.0
				canvas.draw_set_transform(Vector2(x1 - 8.0, y - 22.0), 0.12, Vector2(pop, pop))
				canvas.draw_rect(Rect2(-12, -12, 24, 24), Color(UI.SEAL, a))
				canvas.draw_rect(Rect2(-9, -9, 18, 18), Color(UI.PAPER, a), false, 1.5)
				canvas.draw_string(font, Vector2(-12, 6), str(card_num), HORIZONTAL_ALIGNMENT_CENTER, 24, 16, Color(UI.PAPER, a))
				canvas.draw_set_transform(Vector2.ZERO)
		"neon":
			var c1 := Color(1.0, 0.25, 0.85)
			var c2 := Color(0.2, 0.9, 1.0)
			if level != null and str((level.data["theme"] as Dictionary)["deco"]) == "palace":
				c1 = Color(1.0, 0.65, 0.15)
				c2 = Color(1.0, 0.25, 0.15)
			var hw := vs.x * 0.42 * grow
			for k in 2:
				var ly := y - 26.0 + float(k) * 42.0
				var c := c1 if k == 0 else c2
				canvas.draw_line(Vector2(vs.x * 0.5 - hw, ly), Vector2(vs.x * 0.5 + hw, ly), Color(c, 0.15 * a), 7.0)
				canvas.draw_line(Vector2(vs.x * 0.5 - hw, ly), Vector2(vs.x * 0.5 + hw, ly), Color(c.lerp(Color(1, 1, 1), 0.5), a), 1.5)
			var flick := 1.0
			if t < 0.55 and _hash(int(time * 30.0)) < 0.45:
				flick = 0.25
			UI.text(canvas, font, Vector2(0, y + 6.0), card_title, 26, Color(1, 1, 1, a * flick), "neon", HORIZONTAL_ALIGNMENT_CENTER, vs.x, c1)
			UI.text(canvas, font, Vector2(0, y + 30.0), card_sub, 12, Color(1, 1, 1, a), "neon", HORIZONTAL_ALIGNMENT_CENTER, vs.x, c2)
		"shadow":
			var hw2 := vs.x * 0.3 * grow
			for ly in [y - 26.0, y + 20.0]:
				canvas.draw_line(Vector2(vs.x * 0.5 - hw2, ly), Vector2(vs.x * 0.5 + hw2, ly), Color(UI.SILVER, 0.75 * a), 1.0)
				var dc := Vector2(vs.x * 0.5, ly)
				canvas.draw_colored_polygon(PackedVector2Array([dc + Vector2(0, -3.5), dc + Vector2(3.5, 0), dc + Vector2(0, 3.5), dc + Vector2(-3.5, 0)]), Color(UI.SILVER, a))
				for side in [-1.0, 1.0]:
					var ec := Vector2(vs.x * 0.5 + side * hw2, ly)
					canvas.draw_circle(ec, 1.5, Color(UI.SILVER, a))
			var ta := a * clampf(t / 0.7, 0.0, 1.0)
			UI.text(canvas, font, Vector2(0, y + 4.0), card_title, 24, Color(0.93, 0.96, 1.0, ta), "shadow", HORIZONTAL_ALIGNMENT_CENTER, vs.x)
			UI.text(canvas, font, Vector2(0, y + 38.0), card_sub, 12, Color(UI.SILVER, ta), "shadow", HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		_:
			var off := (1.0 - grow) * -vs.x
			var r := Rect2(vs.x * 0.2 + off, y - 28.0, vs.x * 0.6, 54.0)
			canvas.draw_rect(r.grow(3.0), Color(0, 0, 0, a))
			canvas.draw_rect(r, Color(0.1, 0.08, 0.3, a))
			for i in int(r.size.y / 4.0):
				canvas.draw_rect(Rect2(r.position.x, r.position.y + float(i) * 4.0, r.size.x, 2.0), Color(1, 1, 1, 0.04 * a))
			canvas.draw_rect(r, Color(1, 1, 1, a), false, 2.0)
			UI.text(canvas, font, Vector2(r.position.x, y + 4.0), card_title, 24, Color(1.0, 0.85, 0.2, a), "pixel", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			UI.text(canvas, font, Vector2(r.position.x, y + 20.0), card_sub, 11, Color(1, 1, 1, a), "pixel", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			if fmod(time, 0.5) < 0.3:
				canvas.draw_colored_polygon(PackedVector2Array([Vector2(r.position.x + 10.0, y - 6.0), Vector2(r.position.x + 18.0, y - 1.0),
					Vector2(r.position.x + 10.0, y + 4.0)]), Color(1.0, 0.85, 0.2, a))


# ---------------- boss card

func _draw_boss_card(vs: Vector2) -> void:
	var b = card_fighter
	if b == null or not is_instance_valid(b):
		return
	var t := card_t
	var a := _fade(t, card_dur, 0.2, 0.35)
	var slide := _ease_out(t / 0.4)
	var band_y := vs.y * 0.66
	var band_h := 48.0
	var off := (1.0 - slide) * vs.x
	var body: Color = b.body_color()
	var accent: Color = b.band_color
	match style:
		"ink":
			var n := 30
			for i in n:
				var k0 := float(i) / float(n)
				var k1 := float(i + 1) / float(n)
				var w := band_h + _hash(i + 7) * 8.0
				Style.brush(canvas, Vector2(off + vs.x * k0, band_y + k0 * -10.0), Vector2(off + vs.x * k1, band_y + k1 * -10.0), w, w, Color(UI.INK, 0.92 * a))
		"shadow":
			var r2 := Rect2(off, band_y - band_h * 0.5, vs.x, band_h)
			for k in 8:
				var kk := float(k) / 7.0
				canvas.draw_rect(Rect2(r2.position.x, r2.position.y + band_h * kk * 0.875, vs.x, band_h / 8.0 + 0.5), Color(0.0, 0.01, 0.04, (0.55 + 0.35 * (1.0 - absf(kk - 0.5) * 2.0)) * a))
			canvas.draw_line(r2.position, Vector2(r2.end.x, r2.position.y), Color(UI.SILVER, 0.8 * a), 1.0)
			canvas.draw_line(Vector2(r2.position.x, r2.end.y), r2.end, Color(UI.SILVER, 0.8 * a), 1.0)
		"neon":
			var c: Color = b.neon_color
			var pts := PackedVector2Array([Vector2(off, band_y - band_h * 0.5 + 6.0), Vector2(off + vs.x, band_y - band_h * 0.5 - 6.0),
				Vector2(off + vs.x, band_y + band_h * 0.5 - 6.0), Vector2(off, band_y + band_h * 0.5 + 6.0)])
			canvas.draw_colored_polygon(pts, Color(0.02, 0.0, 0.05, 0.8 * a))
			for k in 2:
				var p0: Vector2 = pts[0] if k == 0 else pts[3]
				var p1: Vector2 = pts[1] if k == 0 else pts[2]
				canvas.draw_line(p0, p1, Color(c, 0.18 * a), 7.0)
				canvas.draw_line(p0, p1, Color(c.lerp(Color(1, 1, 1), 0.5), a), 1.5)
		_:
			var r := Rect2(off, band_y - band_h * 0.5, vs.x, band_h)
			canvas.draw_rect(r.grow_individual(0, 3, 0, 3), Color(0, 0, 0, a))
			canvas.draw_rect(r, Color(0.55, 0.08, 0.1, a))
			for i in int(vs.x / 8.0):
				canvas.draw_rect(Rect2(off + float(i) * 8.0, r.position.y, 4.0, 3.0), Color(1.0, 0.85, 0.2, a))
				canvas.draw_rect(Rect2(off + float(i) * 8.0 + 4.0, r.end.y - 3.0, 4.0, 3.0), Color(1.0, 0.85, 0.2, a))
	# big boss figure
	var pose: Dictionary = Poses.get_pose("idle")
	var fpos := Vector2(off + vs.x * 0.78, band_y + band_h * 0.5 + 4.0)
	canvas.draw_set_transform(fpos)
	Style.draw_fighter(canvas, pose, -1.0, 2.6, style, body, accent, time, a, false, b.neon_color)
	canvas.draw_set_transform(Vector2.ZERO)
	# texts
	var tx := off + vs.x * 0.08
	var title_col := Color(1, 1, 1, a)
	var sub_col := Color(1.0, 0.4, 0.3, a)
	if style == "ink":
		title_col = Color(UI.PAPER, a)
		sub_col = Color(UI.SEAL.lightened(0.2), a)
	elif style == "neon" or style == "shadow":
		sub_col = Color(b.neon_color, a)
	UI.text(canvas, font, Vector2(tx, band_y - 12.0), card_sub, 10, sub_col, "pixel" if style == "ink" else style)
	UI.text(canvas, font, Vector2(tx, band_y + 14.0), card_title, 26, title_col, "pixel" if style == "ink" else style, HORIZONTAL_ALIGNMENT_LEFT, -1.0, b.neon_color)
	if style == "ink" and t > 0.5:
		var pop := 1.0 + maxf(0.0, 0.65 - t) * 4.0
		canvas.draw_set_transform(Vector2(tx + 6.0, band_y - 30.0), -0.1, Vector2(pop, pop))
		canvas.draw_rect(Rect2(-10, -10, 20, 20), Color(UI.SEAL, a))
		canvas.draw_rect(Rect2(-7, -7, 14, 14), Color(UI.PAPER, a), false, 1.2)
		canvas.draw_set_transform(Vector2.ZERO)


# ---------------- super cut-in

func _cut_rect() -> Rect2:
	var vs := _vs()
	var h := 64.0
	var t := cut_t
	var open := _ease_out(t / 0.12)
	var close := clampf((cut_dur - t) / 0.15, 0.0, 1.0)
	var hh := h * open * close
	return Rect2(0, vs.y * 0.42 - hh * 0.5, vs.x, hh)


func _layout_cut() -> void:
	if not is_cutting():
		cut_ctrl.visible = false
		return
	var r := _cut_rect()
	cut_ctrl.visible = true
	cut_ctrl.position = r.position
	cut_ctrl.size = r.size


func _draw_cut_backdrop(vs: Vector2) -> void:
	var r := _cut_rect()
	var edge := Color(1, 1, 1)
	match style:
		"shadow":
			edge = UI.SILVER
		"ink":
			edge = UI.INK
		"neon":
			edge = Color(0.4, 0.95, 1.0)
	canvas.draw_rect(Rect2(0, r.position.y - 3.0, vs.x, 3.0), edge)
	canvas.draw_rect(Rect2(0, r.end.y, vs.x, 3.0), edge)


func _draw_cut() -> void:
	var f = cut_fighter
	if f == null or not is_instance_valid(f):
		return
	var sz := cut_ctrl.size
	var full_h := 64.0
	var cy := sz.y * 0.5
	var bg: Color
	var line_col: Color
	match style:
		"shadow":
			bg = Color(0.02, 0.03, 0.07)
			line_col = Color(0.75, 0.85, 1.0, 0.45)
		"ink":
			bg = UI.PAPER
			line_col = Color(UI.INK, 0.55)
		"neon":
			bg = Color(0.03, 0.0, 0.08)
			line_col = Color(0.4, 0.95, 1.0, 0.5)
		_:
			bg = Color(0.95, 0.45, 0.1)
			line_col = Color(1.0, 0.9, 0.4, 0.8)
	cut_ctrl.draw_rect(Rect2(Vector2.ZERO, sz), bg)
	# speed lines
	for i in 26:
		var y := cy + (_hash(i) - 0.5) * full_h
		var spd := 500.0 + _hash(i + 50) * 600.0
		var ln := 40.0 + _hash(i + 90) * 120.0
		var x := fposmod(-time * spd + _hash(i + 20) * sz.x * 2.0, sz.x + ln) - ln
		cut_ctrl.draw_line(Vector2(x, y), Vector2(x + ln, y), line_col, 1.0 + _hash(i + 3) * 2.0)
	# close-up of the fighter's head
	var pose: Dictionary = Poses.get_pose("idle")
	var sc := 5.0
	var head: Vector2 = pose["head"]
	var target := Vector2(sz.x * 0.26 + (1.0 - _ease_out(cut_t / 0.3)) * -40.0, cy + 6.0)
	var origin := target - Vector2(head.x * sc, head.y * sc)
	cut_ctrl.draw_set_transform(origin)
	Style.draw_fighter(cut_ctrl, pose, 1.0, sc, style, f.body_color(), f.band_color, time, 1.0, false, f.neon_color)
	cut_ctrl.draw_set_transform(Vector2.ZERO)
	# move name
	var tx := sz.x * 0.45 + (1.0 - _ease_out((cut_t - 0.1) / 0.25)) * 80.0
	var col := Color(1.0, 0.85, 0.2)
	match style:
		"shadow":
			col = Color(1.0, 0.72, 0.42)
		"ink":
			col = UI.SEAL
		"neon":
			col = Color(1.0, 0.4, 0.9)
	UI.text(cut_ctrl, font, Vector2(tx, cy + 9.0), cut_text, 24, col, style)


# ---------------- K.O. impact

func _draw_ko(vs: Vector2) -> void:
	var t := ko_t
	var a := clampf((ko_dur - t) / 0.4, 0.0, 1.0)
	# impact frame: radial lines from the hit point
	if t < 0.35:
		var k := 1.0 - t / 0.35
		var lc := Color(1, 1, 1, 0.8 * k)
		if style == "ink":
			lc = Color(UI.INK, 0.8 * k)
		for i in 28:
			var ang := TAU * float(i) / 28.0 + _hash(i) * 0.2
			var r0 := 30.0 + _hash(i + 9) * 30.0 + t * 200.0
			var r1 := r0 + 60.0 + _hash(i + 30) * 120.0
			canvas.draw_line(ko_pos + Vector2.from_angle(ang) * r0, ko_pos + Vector2.from_angle(ang) * r1, lc, 1.0 + _hash(i + 60) * 3.0)
	var pop := 1.0 + maxf(0.0, 0.18 - t) * 6.0
	var y := vs.y * 0.45
	match style:
		"ink":
			if t > 0.05:
				for i in 7:
					var p := Vector2(vs.x * 0.5, y - 12.0) + Vector2((_hash(i) - 0.5) * 140.0, (_hash(i + 5) - 0.5) * 50.0)
					canvas.draw_circle(p, (8.0 + _hash(i + 11) * 18.0) * minf(1.0, t * 8.0), Color(UI.SEAL, 0.85 * a))
			UI.text(canvas, font, Vector2(0, y), "K.O.", int(56.0 * pop), Color(UI.INK, a), "ink", HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		"shadow":
			UI.text(canvas, font, Vector2(0, y), "K.O.", int(56.0 * pop), Color(0.93, 0.96, 1.0, a), "shadow", HORIZONTAL_ALIGNMENT_CENTER, vs.x, Color(0.6, 0.8, 1.0))
		"neon":
			UI.text(canvas, font, Vector2(0, y), "K.O.", int(56.0 * pop), Color(1.0, 0.85, 0.3, a), "neon", HORIZONTAL_ALIGNMENT_CENTER, vs.x, Color(1.0, 0.5, 0.1))
		_:
			UI.text(canvas, font, Vector2(0, y), "K.O.", int(56.0 * pop), Color(1.0, 0.85, 0.2, a), "pixel", HORIZONTAL_ALIGNMENT_CENTER, vs.x)

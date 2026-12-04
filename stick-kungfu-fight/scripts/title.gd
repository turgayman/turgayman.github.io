extends Control
## Title screen with animated sparring stickmen.

signal start_game(stage: int, fresh: bool)

const Poses = preload("res://scripts/poses.gd")
const Style = preload("res://scripts/style.gd")
const UI = preload("res://scripts/ui_style.gd")

const HELP_TEXT := """KLAVYE: A/D veya oklar = yürü   W/Space = zıpla   S = çömel
J = YUMRUK   K = TEKME   L = ÖZEL   Shift = BLOK   Esc = duraklat
DOKUNMATİK: sol taraf = hareket çubuğu, sağ = P K S J B tuşları

KOMBOLAR
 P-P-P : Jab > Kroşe > Aparkat (rakibi havaya kaldırır)
 K-K : Ön tekme > Döner tekme      P-P-K : Jab > Kroşe > Döner tekme
 Aşağı+P : Aparkat     Aşağı+K : Süpürme (bloğu kırar)
 Havada P / K : Hava yumruğu / Uçan tekme
 İleri-İleri : Atılma  (atılırken P = Avuç darbesi)
 Aşağı, Çapraz, İleri + P  veya  S : Chi topu (enerji ister)
 S (enerji %100) : YÜZ YUMRUK süper hareketi

AKROBASİ
 Havada duvara doğru bas : duvarda kay, sonra zıpla = duvardan sek
 Havada İleri-İleri : havada atılma (her zıplayışta bir kez)
 Havada Aşağı + P / K : aşağı vuruş, isabet edince havaya sekersin
 Darbe gelmeden hemen önce BLOK : SAVUŞTURMA (PARRY), rakip sersemler"""

var time := 0.0
var font: Font
var help_panel: Control
var touch_btn: Button
var first_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	font = ThemeDB.fallback_font
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	center.add_child(box)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 196)
	box.add_child(spacer)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	first_btn = _small(Game.make_button("START", _on_start))
	row.add_child(first_btn)
	if Game.unlocked_stage > 1:
		row.add_child(_small(Game.make_button("CONTINUE %d" % Game.unlocked_stage, _on_continue)))
	row.add_child(_small(Game.make_button("STAGE 6: NEW!", _on_shadow)))
	touch_btn = _small(Game.make_button(Game.touch_mode_label(), _on_touch))
	row.add_child(touch_btn)
	row.add_child(_small(Game.make_button("HOW TO PLAY", _on_help)))
	_build_help()
	first_btn.grab_focus.call_deferred()


func _small(b: Button) -> Button:
	b.custom_minimum_size = Vector2(86, 22)
	b.add_theme_font_size_override("font_size", 9)
	return b


func _build_help() -> void:
	help_panel = ColorRect.new()
	(help_panel as ColorRect).color = Color(0, 0, 0, 0.88)
	help_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	help_panel.visible = false
	add_child(help_panel)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	help_panel.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	center.add_child(box)
	var label := Label.new()
	label.text = HELP_TEXT
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.8))
	box.add_child(label)
	var close := Game.make_button("OK", _close_help)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(close)


func _close_help() -> void:
	help_panel.visible = false
	first_btn.grab_focus()


func _on_start() -> void:
	start_game.emit(1, true)


func _on_shadow() -> void:
	start_game.emit(6, false)


func _on_continue() -> void:
	start_game.emit(Game.unlocked_stage, false)


func _on_touch() -> void:
	Game.touch_mode = (Game.touch_mode + 1) % 3
	touch_btn.text = Game.touch_mode_label()
	Game.save_game()


func _on_help() -> void:
	help_panel.visible = true


func _process(delta: float) -> void:
	time += delta
	queue_redraw()


## Horizontal band [y0, y1] of a slanted panel whose left / right edges go from top x to bottom x.
func _band(xl0: float, xl1: float, xr0: float, xr1: float, h: float, y0: float, y1: float) -> PackedVector2Array:
	var k0 := y0 / h
	var k1 := y1 / h
	return PackedVector2Array([Vector2(lerpf(xl0, xl1, k0), y0), Vector2(lerpf(xr0, xr1, k0), y0),
		Vector2(lerpf(xr0, xr1, k1), y1), Vector2(lerpf(xl0, xl1, k1), y1)])


func _h(i: int) -> float:
	var v := sin(float(i) * 12.9898 + 4.1) * 43758.5453
	return v - floorf(v)


func _grad_panel(xl0: float, xl1: float, xr0: float, xr1: float, h: float, y0: float, y1: float, top: Color, bot: Color, n: int) -> void:
	for b in n:
		var a := y0 + (y1 - y0) * float(b) / float(n)
		var c := y0 + (y1 - y0) * float(b + 1) / float(n) + 0.6
		draw_colored_polygon(_band(xl0, xl1, xr0, xr1, h, a, c), top.lerp(bot, float(b) / float(n - 1)))


func _draw() -> void:
	var vs := size
	var w := vs.x / 3.0
	var sl := 22.0
	var gy := vs.y * 0.72
	# panel edges (top x, bottom x)
	var e1t := w + sl
	var e1b := w - sl
	var e2t := 2.0 * w + sl
	var e2b := 2.0 * w - sl
	var cycle := ["idle", "jab_h", "cross_h", "idle2", "kick_h", "round_h", "idle", "upper_h", "palm_h", "idle2"]
	var i := int(time * 2.2)

	# ---- INK panel (left)
	_grad_panel(-1, -1, e1t, e1b, vs.y, 0.0, gy, Color(0.96, 0.92, 0.82), Color(0.88, 0.83, 0.72), 10)
	draw_circle(Vector2(w * 0.62, vs.y * 0.3), 26.0, Color(0.8, 0.12, 0.08))
	var m := PackedVector2Array()
	for k in 13:
		var x := float(k) / 12.0 * w
		m.append(Vector2(x, gy - 40.0 - sin(float(k) * 0.9) * 22.0 - _h(k) * 10.0))
	m.append(Vector2(w, gy))
	m.append(Vector2(0, gy))
	draw_colored_polygon(m, Color(0.55, 0.52, 0.48, 0.6))
	for k in 4:
		var bx := 8.0 + float(k) * 34.0 + _h(k + 20) * 10.0
		if bx < w - 30.0:
			Style.brush(self, Vector2(bx, gy), Vector2(bx + 3.0, 0.0), 4.0, 3.0, Color(0.08, 0.07, 0.07, 0.75))
	draw_colored_polygon(_band(-1, -1, e1t, e1b, vs.y, gy, vs.y), Color(0.82, 0.76, 0.64))
	Style.brush(self, Vector2(0, gy), Vector2(e1b + (e1t - e1b) * (1.0 - gy / vs.y), gy), 3.0, 2.0, Color(0.08, 0.07, 0.07))
	# falling petals
	for k in 8:
		var px := fposmod(_h(k + 30) * w + time * 12.0, w)
		var py := fposmod(_h(k + 40) * vs.y + time * (18.0 + _h(k) * 10.0), gy)
		draw_circle(Vector2(px, py), 1.6, Color(0.9, 0.45, 0.5, 0.8))

	# ---- PIXEL panel (middle)
	_grad_panel(e1t, e1b, e2t, e2b, vs.y, 0.0, gy, Color(0.25, 0.1, 0.4), Color(1.0, 0.55, 0.25), 9)
	var sun := Vector2(w * 1.5, gy - 30.0)
	draw_circle(sun, 30.0, Color(1.0, 0.85, 0.3))
	for k in 5:
		draw_rect(Rect2(sun.x - 32.0, sun.y + 4.0 + float(k) * 6.0, 64.0, 1.0 + float(k) * 0.8), Color(1.0, 0.55, 0.25))
	draw_colored_polygon(_band(e1t, e1b, e2t, e2b, vs.y, gy - 6.0, gy), Color(0.2, 0.25, 0.55))
	draw_colored_polygon(_band(e1t, e1b, e2t, e2b, vs.y, gy, vs.y), Color(0.45, 0.28, 0.15))
	for k in 6:
		var py2 := gy + 6.0 + float(k) * 8.0
		draw_colored_polygon(_band(e1t, e1b, e2t, e2b, vs.y, py2, py2 + 1.0), Color(0.3, 0.18, 0.1))

	# ---- NEON panel (right)
	_grad_panel(e2t, e2b, vs.x + 1.0, vs.x + 1.0, vs.y, 0.0, gy, Color(0.02, 0.0, 0.06), Color(0.2, 0.02, 0.25), 9)
	for k in 3:
		var hx := 2.0 * w + 30.0 + float(k) * 44.0
		var hh := 50.0 + _h(k + 60) * 50.0
		draw_rect(Rect2(hx, gy - hh, 34.0, hh), Color(0.06, 0.02, 0.12))
		for wy in int(hh / 10.0):
			if _h(k * 10 + wy) > 0.5:
				draw_rect(Rect2(hx + 6.0, gy - hh + 6.0 + float(wy) * 10.0, 4.0, 3.0), Color(1.0, 0.8, 0.4, 0.5))
	var ring := Vector2(w * 2.62, vs.y * 0.3)
	draw_arc(ring, 22.0, 0.0, TAU, 40, Color(1.0, 0.25, 0.85, 0.2), 6.0, true)
	draw_arc(ring, 22.0, 0.0, TAU, 40, Color(1.0, 0.6, 0.95), 1.6, true)
	draw_colored_polygon(_band(e2t, e2b, vs.x + 1.0, vs.x + 1.0, vs.y, gy, vs.y), Color(0.03, 0.0, 0.07))
	draw_line(Vector2(e2b + (e2t - e2b) * (1.0 - gy / vs.y), gy), Vector2(vs.x, gy), Color(1.0, 0.3, 0.9, 0.3), 5.0)
	draw_line(Vector2(e2b + (e2t - e2b) * (1.0 - gy / vs.y), gy), Vector2(vs.x, gy), Color(1.0, 0.7, 1.0), 1.2)
	for k in 5:
		var gyl := gy + 6.0 + float(k * k) * 3.0
		draw_line(Vector2(lerpf(e2t, e2b, gyl / vs.y), gyl), Vector2(vs.x, gyl), Color(0.4, 0.3, 1.0, 0.35), 1.0)

	# ---- panel separators
	for e in [[e1t, e1b], [e2t, e2b]]:
		draw_line(Vector2(e[0], 0), Vector2(e[1], vs.y), Color(0, 0, 0), 5.0)
		draw_line(Vector2(e[0], 0), Vector2(e[1], vs.y), Color(1.0, 0.8, 0.3), 1.2)

	# ---- fighters, one per style
	var p0: Dictionary = Poses.get_pose(cycle[i % cycle.size()])
	var p1: Dictionary = Poses.get_pose(cycle[(i + 3) % cycle.size()])
	var p2: Dictionary = Poses.get_pose(cycle[(i + 6) % cycle.size()])
	_fighter(Vector2(w * 0.42, gy), p0, 1.0, "ink", Color(0.08, 0.07, 0.07), Color(0.85, 0.12, 0.1))
	_fighter(Vector2(w * 1.5, gy), p1, 1.0 if (i / 4) % 2 == 0 else -1.0, "pixel", Color(0.96, 0.96, 0.96), Color(0.9, 0.12, 0.12))
	_fighter(Vector2(w * 2.58, gy), p2, -1.0, "neon", Color(0.45, 0.95, 1.0), Color(1.0, 0.3, 0.85))

	# ---- logo
	var bob := sin(time * 2.0) * 1.5
	draw_rect(Rect2(0, 10.0, vs.x, 66.0), Color(0, 0, 0, 0.35))
	UI.text(self, font, Vector2(0, 42.0 + bob), "STICK KUNG FU", 34, Color(1.0, 0.88, 0.25), "pixel", HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	UI.text(self, font, Vector2(0, 70.0 + bob), "FIGHT", 28, Color(1.0, 0.3, 0.2), "neon", HORIZONTAL_ALIGNMENT_CENTER, vs.x, Color(1.0, 0.2, 0.1))
	UI.text(self, font, Vector2(0, vs.y * 0.72 + 14.0), "INK  -  PIXEL  -  NEON  -  SHADOW", 9, Color(1, 1, 1, 0.8), "pixel", HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	UI.text(self, font, Vector2(0, vs.y - 6.0), "HIGH SCORE %07d" % Game.high_score, 9, Color(1, 1, 1), "pixel", HORIZONTAL_ALIGNMENT_CENTER, vs.x)


func _fighter(pos: Vector2, pose: Dictionary, facing: float, style: String, body: Color, accent: Color) -> void:
	draw_set_transform(pos, 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, 16.0, Color(0, 0, 0, 0.3))
	draw_set_transform(pos)
	Style.draw_fighter(self, pose, facing, 1.9, style, body, accent, time)
	draw_set_transform(Vector2.ZERO)

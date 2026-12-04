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


func _h(i: int) -> float:
	var v := sin(float(i) * 12.9898 + 4.1) * 43758.5453
	return v - floorf(v)


func _draw() -> void:
	var vs := size
	var gy := vs.y * 0.72
	# sky
	var n := 24
	for b in n:
		var k := float(b) / float(n - 1)
		draw_rect(Rect2(0.0, gy * float(b) / float(n), vs.x, gy / float(n) + 1.0), Color(0.015, 0.02, 0.045).lerp(Color(0.2, 0.27, 0.34), k))
	var moon := Vector2(vs.x * 0.5, gy * 0.42)
	for k in 6:
		draw_circle(moon, 40.0 + float(k) * 14.0, Color(0.5, 0.65, 0.8, 0.035))
	draw_circle(moon, 36.0, Color(0.64, 0.7, 0.75))
	draw_circle(moon + Vector2(-9.0, -6.0), 7.0, Color(0.56, 0.62, 0.68))
	draw_circle(moon + Vector2(11.0, 8.0), 4.0, Color(0.58, 0.64, 0.7))
	# light shafts
	for k in 3:
		var bx := vs.x * (0.15 + 0.32 * float(k)) + sin(time * 0.2 + float(k)) * 10.0
		var f := 0.6 + 0.4 * sin(time * 0.5 + float(k) * 1.7)
		draw_colored_polygon(PackedVector2Array([Vector2(bx, 0.0), Vector2(bx + 24.0, 0.0), Vector2(bx + 110.0, gy), Vector2(bx + 50.0, gy)]), Color(0.55, 0.7, 0.85, 0.05 * f))
	# far spires
	for k in 12:
		var x := float(k) / 11.0 * vs.x + (_h(k) - 0.5) * 20.0
		var h := 40.0 + _h(k + 10) * 60.0
		var w := 10.0 + _h(k + 20) * 12.0
		var c := Color(0.2, 0.26, 0.33)
		draw_rect(Rect2(x - w * 0.5, gy - h, w, h), c)
		draw_colored_polygon(PackedVector2Array([Vector2(x - w * 0.6, gy - h), Vector2(x, gy - h - 16.0 - _h(k + 30) * 18.0), Vector2(x + w * 0.6, gy - h)]), c)
	for b in 10:
		var k2 := float(b) / 9.0
		draw_rect(Rect2(0.0, gy - 80.0 + 8.0 * float(b), vs.x, 9.0), Color(0.3, 0.38, 0.46, 0.05 * k2))
	# ruined arches
	for k in 4:
		var x2 := vs.x * (0.1 + 0.27 * float(k))
		var ah := 60.0 + _h(k + 40) * 30.0
		var c2 := Color(0.11, 0.15, 0.2)
		draw_rect(Rect2(x2 - 36.0, gy - ah, 11.0, ah), c2)
		draw_rect(Rect2(x2 + 25.0, gy - ah * 0.8, 11.0, ah * 0.8), c2)
		draw_arc(Vector2(x2, gy - ah), 30.0, PI, PI * 1.6 if k % 2 == 0 else TAU, 18, c2, 8.0)
	# ground
	draw_rect(Rect2(0.0, gy, vs.x, vs.y - gy), Color(0.035, 0.04, 0.06))
	draw_line(Vector2(0.0, gy + 0.5), Vector2(vs.x, gy + 0.5), Color(0.42, 0.52, 0.62, 0.8), 1.0)
	for k in 30:
		var gx := _h(k + 60) * vs.x
		draw_line(Vector2(gx, gy + 1.0), Vector2(gx + sin(time + float(k)) * 1.5, gy - 3.0 - _h(k + 70) * 6.0), Color(0.02, 0.025, 0.04), 1.4)
	# sparring silhouettes
	var cycle := ["idle", "jab_h", "idle2", "cross_h", "kick_h", "idle", "round_h", "idle2"]
	var react := ["idle", "block", "idle2", "block", "hurt", "idle", "hurt", "idle2"]
	var i := int(time * 2.5) % cycle.size()
	var lp: Dictionary = Poses.get_pose(cycle[i])
	var rp: Dictionary = Poses.get_pose(react[i])
	_fighter(Vector2(vs.x * 0.36, gy), lp, 1.0, "shadow", Color(0.03, 0.03, 0.045), Color(0.85, 0.12, 0.12), Color(0.45, 0.95, 1.0))
	_fighter(Vector2(vs.x * 0.64, gy), rp, -1.0, "shadow", Color(0.07, 0.07, 0.09), Color(0.88, 0.9, 0.96), Color(1.0, 0.72, 0.35))
	# drifting motes
	for k in 40:
		var y := vs.y - fposmod(time * (6.0 + _h(k + 80) * 10.0) + _h(k + 90) * vs.y, vs.y + 10.0)
		var x3 := fposmod(_h(k + 100) * vs.x + sin(time * 0.6 + float(k)) * 14.0, vs.x)
		var tw := 0.5 + 0.5 * sin(time * 2.0 + float(k) * 1.3)
		draw_circle(Vector2(x3, y), 0.9 + _h(k + 110) * 0.9, Color(0.7, 0.85, 1.0, 0.45 * tw))
	# foreground roots
	for k in 7:
		var rx := float(k) / 6.0 * vs.x + (_h(k + 120) - 0.5) * 40.0
		var ln := 18.0 + _h(k + 130) * 40.0
		var pts := PackedVector2Array()
		for q in 7:
			var kk := float(q) / 6.0
			pts.append(Vector2(rx + sin(time * 0.9 + float(k) + kk * 2.0) * 3.0 * kk + kk * 5.0, -2.0 + kk * ln))
		Style.ribbon(self, pts, 5.0, 0.8, Color(0.01, 0.01, 0.02, 0.92))
	# vignette
	for k in 8:
		var m := float(k) * 6.0
		draw_rect(Rect2(m, m, vs.x - m * 2.0, vs.y - m * 2.0), Color(0, 0, 0, 0.07), false, 6.0)
	# logo
	var bob := sin(time * 1.5) * 1.5
	UI.text(self, font, Vector2(0, 40.0 + bob), "STICK KUNG FU", 34, Color(0.92, 0.95, 1.0), "shadow", HORIZONTAL_ALIGNMENT_CENTER, vs.x, Color(0.55, 0.75, 1.0))
	UI.text(self, font, Vector2(0, 68.0 + bob), "SHADOW FIGHT", 22, Color(1.0, 0.72, 0.42), "shadow", HORIZONTAL_ALIGNMENT_CENTER, vs.x, Color(1.0, 0.5, 0.2))
	var lw := 90.0
	draw_line(Vector2(vs.x * 0.5 - lw, 76.0 + bob), Vector2(vs.x * 0.5 + lw, 76.0 + bob), Color(UI.SILVER, 0.6), 1.0)
	var dc := Vector2(vs.x * 0.5, 76.0 + bob)
	draw_colored_polygon(PackedVector2Array([dc + Vector2(0, -3), dc + Vector2(3, 0), dc + Vector2(0, 3), dc + Vector2(-3, 0)]), UI.SILVER)
	UI.text(self, font, Vector2(0, vs.y - 6.0), "HIGH SCORE %07d" % Game.high_score, 9, Color(UI.SILVER, 0.9), "shadow", HORIZONTAL_ALIGNMENT_CENTER, vs.x)


func _fighter(pos: Vector2, pose: Dictionary, facing: float, style: String, body: Color, accent: Color,
		eye: Color = Color(0.85, 0.95, 1.0)) -> void:
	draw_set_transform(pos, 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, 16.0, Color(0, 0, 0, 0.3))
	draw_set_transform(pos)
	Style.draw_fighter(self, pose, facing, 1.9, style, body, accent, time, 1.0, false, eye)
	draw_set_transform(Vector2.ZERO)

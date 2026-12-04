extends Control
## Title screen with animated sparring stickmen.

signal start_game(stage: int, fresh: bool)

const Poses = preload("res://scripts/poses.gd")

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
 S (enerji %100) : YÜZ YUMRUK süper hareketi"""

var time := 0.0
var font: Font
var help_panel: Control
var touch_btn: Button
var first_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(_fit)
	font = ThemeDB.fallback_font
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	center.add_child(box)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 92)
	box.add_child(spacer)
	first_btn = Game.make_button("START GAME", _on_start)
	box.add_child(first_btn)
	if Game.unlocked_stage > 1:
		box.add_child(Game.make_button("CONTINUE - STAGE %d" % Game.unlocked_stage, _on_continue))
	touch_btn = Game.make_button(Game.touch_mode_label(), _on_touch)
	box.add_child(touch_btn)
	box.add_child(Game.make_button("HOW TO PLAY", _on_help))
	_build_help()
	first_btn.grab_focus.call_deferred()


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
	label.add_theme_font_size_override("font_size", 9)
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


func _draw() -> void:
	var vs := size
	var bands := 12
	for b in bands:
		var c := Color(0.35, 0.03, 0.05).lerp(Color(0.95, 0.45, 0.15), float(b) / float(bands - 1))
		draw_rect(Rect2(0.0, vs.y * 0.75 * float(b) / float(bands), vs.x, vs.y * 0.75 / float(bands) + 1.0), c)
	draw_rect(Rect2(0.0, vs.y * 0.75, vs.x, vs.y * 0.25), Color(0.12, 0.05, 0.04))
	draw_circle(Vector2(vs.x * 0.5, vs.y * 0.5), 70.0, Color(1.0, 0.8, 0.3, 0.9))
	for k in 5:
		draw_rect(Rect2(vs.x * 0.5 - 70.0, vs.y * 0.5 + 10.0 + float(k) * 9.0, 140.0, 2.0 + float(k)), Color(0.85, 0.35, 0.12))
	# sparring fighters
	var cycle := ["idle", "jab_h", "idle2", "cross_h", "kick_h", "idle", "round_h", "idle2"]
	var react := ["idle", "block", "idle2", "block", "hurt", "idle", "hurt", "idle2"]
	var i := int(time * 2.5) % cycle.size()
	var gy := vs.y * 0.75
	var lp: Dictionary = Poses.get_pose(cycle[i])
	var rp: Dictionary = Poses.get_pose(react[i])
	_draw_fighter_at(Vector2(vs.x * 0.18, gy), lp, 1.0, Color(0.96, 0.96, 0.96), Color(0.9, 0.12, 0.12))
	_draw_fighter_at(Vector2(vs.x * 0.82, gy), rp, -1.0, Color(0.1, 0.1, 0.1), Color(0.95, 0.8, 0.2))
	# title
	var tcol := Color(1.0, 0.9, 0.2)
	draw_string_outline(font, Vector2(0, 46), "STICK KUNG FU", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 34, 8, Color(0.4, 0.0, 0.0))
	draw_string(font, Vector2(0, 46), "STICK KUNG FU", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 34, tcol)
	draw_string_outline(font, Vector2(0, 80), "FIGHT", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 30, 8, Color(0.4, 0.0, 0.0))
	draw_string(font, Vector2(0, 80), "FIGHT", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 30, Color(1, 1, 1))
	draw_string_outline(font, Vector2(0, vs.y - 8.0), "HIGH SCORE %07d" % Game.high_score, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 10, 3, Color(0, 0, 0))
	draw_string(font, Vector2(0, vs.y - 8.0), "HIGH SCORE %07d" % Game.high_score, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 10, Color(1, 1, 1))


func _draw_fighter_at(pos: Vector2, pose: Dictionary, facing: float, col: Color, band: Color) -> void:
	draw_set_transform(pos)
	draw_rect(Rect2(-14.0, -1.0, 28.0, 3.0), Color(0, 0, 0, 0.35))
	Poses.draw_stickman(self, pose, facing, 1.6, col, 3.0, band, time)
	draw_set_transform(Vector2.ZERO)


func _fit() -> void:
	size = get_viewport_rect().size

extends CanvasLayer
## In-game HUD: health / chi bars, score, combo counter, boss bar, messages and pause menu.

signal quit_requested

const UI = preload("res://scripts/ui_style.gd")
const Poses = preload("res://scripts/poses.gd")

var level = null
var canvas: Node2D
var font: Font
var time := 0.0
var msg := ""
var msg_sub := ""
var msg_color := Color(1, 1, 1)
var msg_t := 0.0
var msg_dur := 1.0
var combo := 0
var combo_t := 0.0
var go_on := false
var boss = null
var pause_panel: Control
var style := "pixel"
var p_trail := 1.0
var p_trail_hold := 0.0
var p_last := 1.0
var b_trail := 1.0
var b_trail_hold := 0.0
var b_last := 1.0
var combo_best := 0
var resume_btn: Button


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = ThemeDB.fallback_font
	if level != null:
		style = str(level.style)
	canvas = Node2D.new()
	add_child(canvas)
	canvas.draw.connect(_on_draw)
	_build_pause()
	if level != null and level.player != null:
		level.player.combo_changed.connect(_on_combo)


func _build_pause() -> void:
	pause_panel = ColorRect.new()
	(pause_panel as ColorRect).color = Color(0, 0, 0, 0.65)
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_panel.visible = false
	add_child(pause_panel)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_panel.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	center.add_child(box)
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	box.add_child(title)
	resume_btn = Game.make_button("RESUME", toggle_pause)
	box.add_child(resume_btn)
	box.add_child(Game.make_button("QUIT TO TITLE", _on_quit_pressed))


func _on_quit_pressed() -> void:
	pause_panel.visible = false
	quit_requested.emit()


func toggle_pause() -> void:
	if level == null or level.phase == "over":
		return
	var tree := get_tree()
	tree.paused = not tree.paused
	pause_panel.visible = tree.paused
	if tree.paused:
		if level.touch:
			level.touch.release_all()
		resume_btn.grab_focus()


func _pause_rect() -> Rect2:
	var vs := canvas.get_viewport_rect().size
	return Rect2(vs.x - 28.0, 4.0, 24.0, 20.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and not get_tree().paused and _pause_rect().grow(6.0).has_point(st.position):
			toggle_pause()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	time += delta
	_update_trails(delta)
	if level != null and level.cine != null:
		canvas.modulate.a = 1.0 - clampf(float(level.cine.bars) * 1.2, 0.0, 1.0)
	if msg_t > 0.0:
		msg_t -= delta
	if combo_t > 0.0:
		combo_t -= delta
	canvas.queue_redraw()


# ------------------------------------------------------------ public API

func show_message(text: String, dur: float, sub: String = "", col: Color = Color(1, 1, 1)) -> void:
	msg = text
	msg_sub = sub
	msg_color = col
	msg_t = dur
	msg_dur = dur


func show_go() -> void:
	go_on = true


func hide_go() -> void:
	go_on = false


func show_boss(b) -> void:
	boss = b


func _on_combo(count: int) -> void:
	combo = count
	if count >= 2:
		combo_t = 1.2


# ------------------------------------------------------------ drawing

func _update_trails(delta: float) -> void:
	if level == null:
		return
	var p = level.player
	if p != null and is_instance_valid(p):
		var r: float = clampf(p.hp / p.max_hp, 0.0, 1.0)
		if r < p_last:
			p_trail_hold = 0.45
		elif r > p_trail:
			p_trail = r
		p_last = r
		p_trail_hold -= delta
		if p_trail_hold <= 0.0:
			p_trail = move_toward(p_trail, r, delta * 0.6)
	if boss != null and is_instance_valid(boss):
		var br: float = clampf(boss.hp / boss.max_hp, 0.0, 1.0)
		if br < b_last:
			b_trail_hold = 0.45
		elif br > b_trail:
			b_trail = br
		b_last = br
		b_trail_hold -= delta
		if b_trail_hold <= 0.0:
			b_trail = move_toward(b_trail, br, delta * 0.4)


func _text(pos: Vector2, text: String, size: int, col: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	UI.text(canvas, font, pos, text, size, col, style, align, width)


func _main_col() -> Color:
	match style:
		"shadow":
			return Color(0.86, 0.91, 0.97)
		"ink":
			return UI.INK
		"neon":
			return Color(0.85, 0.97, 1.0)
	return Color(1, 1, 1)


func _accent_col() -> Color:
	match style:
		"shadow":
			return Color(1.0, 0.72, 0.42)
		"ink":
			return UI.SEAL
		"neon":
			return Color(1.0, 0.35, 0.85)
	return Color(1.0, 0.85, 0.2)


func _hp_col() -> Color:
	match style:
		"shadow":
			return Color(0.88, 0.94, 1.0)
		"ink":
			return Color(0.78, 0.1, 0.07)
		"neon":
			return Color(0.35, 0.95, 1.0)
	return Color(0.98, 0.82, 0.15)


func _chi_col() -> Color:
	match style:
		"shadow":
			return Color(0.5, 0.72, 1.0)
		"ink":
			return Color(0.2, 0.3, 0.62)
		"neon":
			return Color(0.8, 0.5, 1.0)
	return Color(0.3, 0.8, 1.0)


func _on_draw() -> void:
	if level == null:
		return
	var vs := canvas.get_viewport_rect().size
	var p = level.player
	var main := _main_col()
	if p != null and is_instance_valid(p):
		var pr := Rect2(6, 5, 24, 24)
		UI.frame(canvas, pr, style, _hp_col())
		UI.head(canvas, pr.get_center() + Vector2(0, 1), 7.5, style, p.body_color(), p.band_color, 1.0, time, p.neon_color)
		UI.bar(canvas, Vector2(34, 7), Vector2(150, 9), p.hp / p.max_hp, p_trail, _hp_col(), style, false, time)
		var chi_col := _chi_col()
		var full: bool = p.energy >= 100.0
		if full and fmod(time, 0.4) < 0.2:
			chi_col = Color(1, 1, 1)
		UI.bar(canvas, Vector2(34, 19), Vector2(110, 5), p.energy / 100.0, 0.0, chi_col, style, false, time)
		if full:
			_text(Vector2(150, 25), "SUPER!", 8, chi_col)
		for i in Game.lives:
			UI.head(canvas, Vector2(39.0 + float(i) * 10.0, 32.0), 3.2, style, p.body_color(), p.band_color, 1.0, time)
		_text(Vector2(72, 35), "%07d" % Game.score, 9, main)

	# pause button
	var prr := _pause_rect()
	match style:
		"ink":
			canvas.draw_rect(prr, Color(UI.PAPER, 0.7))
			canvas.draw_rect(Rect2(prr.position + Vector2(8, 5), Vector2(3, 10)), UI.INK)
			canvas.draw_rect(Rect2(prr.position + Vector2(14, 5), Vector2(3, 10)), UI.INK)
		_:
			canvas.draw_rect(prr, Color(0, 0, 0, 0.4))
			canvas.draw_rect(Rect2(prr.position + Vector2(8, 5), Vector2(3, 10)), Color(1, 1, 1, 0.8))
			canvas.draw_rect(Rect2(prr.position + Vector2(14, 5), Vector2(3, 10)), Color(1, 1, 1, 0.8))

	# boss bar (mirrored, top right)
	if boss != null and is_instance_valid(boss):
		var bcol := Color(0.55, 0.05, 0.05)
		if style == "neon" or style == "shadow":
			bcol = boss.neon_color
		elif style == "pixel":
			bcol = Color(0.92, 0.2, 0.18)
		var right := vs.x - 36.0
		var br := Rect2(right - 24.0, 5, 24, 24)
		UI.frame(canvas, br, style, bcol)
		UI.head(canvas, br.get_center() + Vector2(0, 1), 7.5, style, boss.body_color(), boss.band_color, -1.0, time, boss.neon_color)
		var bw := minf(150.0, vs.x * 0.5 - 70.0)
		UI.bar(canvas, Vector2(right - 30.0 - bw, 7), Vector2(bw, 9), boss.hp / boss.max_hp, b_trail, bcol, style, true, time)
		_text(Vector2(right - 30.0 - bw, 30), str(boss.boss_name), 9, main, HORIZONTAL_ALIGNMENT_RIGHT, bw)

	# combo counter with rating
	if combo >= 2 and combo_t > 0.0:
		var a := clampf(combo_t / 0.3, 0.0, 1.0)
		var pop := 1.0 + maxf(0.0, combo_t - 1.0) * 2.0
		var x := vs.x - 14.0
		var cc := _accent_col()
		_text(Vector2(0, 76), "%d" % combo, int(26.0 * pop), Color(cc, a), HORIZONTAL_ALIGNMENT_RIGHT, x - 34.0)
		_text(Vector2(0, 72), "HITS", 11, Color(main, a), HORIZONTAL_ALIGNMENT_RIGHT, x)
		var rating := ""
		if combo >= 20:
			rating = "KUNG FU MASTER!"
		elif combo >= 12:
			rating = "INCREDIBLE!"
		elif combo >= 8:
			rating = "AWESOME!"
		elif combo >= 5:
			rating = "GREAT!"
		elif combo >= 3:
			rating = "GOOD"
		if rating != "":
			_text(Vector2(0, 90), rating, 11, Color(cc.lightened(0.2), a), HORIZONTAL_ALIGNMENT_RIGHT, x)

	# go arrow
	if go_on and fmod(time, 0.6) < 0.4:
		var gx := vs.x - 50.0
		var gy := vs.y * 0.42
		var gc := _accent_col()
		_text(Vector2(gx - 32.0, gy + 6.0), "GO", 16, gc)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(gx, gy - 8.0), Vector2(gx + 16.0, gy),
			Vector2(gx, gy + 8.0)]), gc)

	# center message
	if msg_t > 0.0:
		var age := msg_dur - msg_t
		var sc := 1.0 + maxf(0.0, 0.15 - age) * 4.0
		var a2 := clampf(msg_t / 0.25, 0.0, 1.0)
		var mc := msg_color
		if style == "ink" and mc.get_luminance() > 0.8:
			mc = UI.INK
		_text(Vector2(0, vs.y * 0.42), msg, int(32.0 * sc), Color(mc, a2), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		if msg_sub != "":
			_text(Vector2(0, vs.y * 0.42 + 20.0), msg_sub, 12, Color(main, a2), HORIZONTAL_ALIGNMENT_CENTER, vs.x)

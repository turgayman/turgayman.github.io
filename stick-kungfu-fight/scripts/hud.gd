extends CanvasLayer
## In-game HUD: health / chi bars, score, combo counter, boss bar, messages and pause menu.

signal quit_requested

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
var resume_btn: Button


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = ThemeDB.fallback_font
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

func _text(pos: Vector2, text: String, size: int, col: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	canvas.draw_string_outline(font, pos, text, align, width, size, maxi(2, int(size / 5.0)), Color(0, 0, 0, col.a))
	canvas.draw_string(font, pos, text, align, width, size, col)


func _bar(pos: Vector2, size: Vector2, ratio: float, col: Color) -> void:
	canvas.draw_rect(Rect2(pos - Vector2(1, 1), size + Vector2(2, 2)), Color(0, 0, 0, 0.8))
	canvas.draw_rect(Rect2(pos, size), Color(0.25, 0.05, 0.05))
	canvas.draw_rect(Rect2(pos, Vector2(size.x * clampf(ratio, 0.0, 1.0), size.y)), col)
	canvas.draw_rect(Rect2(pos, Vector2(size.x * clampf(ratio, 0.0, 1.0), 1.0)), col.lightened(0.4))


func _on_draw() -> void:
	if level == null:
		return
	var vs := canvas.get_viewport_rect().size
	var p = level.player
	if p != null and is_instance_valid(p):
		_text(Vector2(6, 13), "P1", 10, Color(1.0, 0.85, 0.2))
		_bar(Vector2(24, 6), Vector2(130, 8), p.hp / p.max_hp, Color(0.95, 0.8, 0.15))
		var chi_col := Color(0.3, 0.8, 1.0)
		if p.energy >= 100.0 and fmod(time, 0.4) < 0.2:
			chi_col = Color(1, 1, 1)
		_bar(Vector2(24, 17), Vector2(100, 4), p.energy / 100.0, chi_col)
		canvas.draw_rect(Rect2(24.0 + 35.0, 17.0, 1.0, 4.0), Color(0, 0, 0, 0.8))
		canvas.draw_rect(Rect2(24.0 + 70.0, 17.0, 1.0, 4.0), Color(0, 0, 0, 0.8))
		if p.energy >= 100.0:
			_text(Vector2(128, 22), "SUPER!", 8, chi_col)
	for i in Game.lives:
		canvas.draw_circle(Vector2(164.0 + float(i) * 10.0, 10.0), 3.5, Color(1, 1, 1))
		canvas.draw_line(Vector2(164.0 + float(i) * 10.0, 10.0), Vector2(164.0 + float(i) * 10.0, 18.0), Color(1, 1, 1), 1.5)
	_text(Vector2(0, 13), "SCORE %07d" % Game.score, 10, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	_text(Vector2(0, 24), "STAGE %d  %s" % [level.stage, str(level.data["name"])], 8, Color(1.0, 0.85, 0.5), HORIZONTAL_ALIGNMENT_CENTER, vs.x)

	# pause button
	var pr := _pause_rect()
	canvas.draw_rect(pr, Color(0, 0, 0, 0.4))
	canvas.draw_rect(Rect2(pr.position + Vector2(8, 5), Vector2(3, 10)), Color(1, 1, 1, 0.8))
	canvas.draw_rect(Rect2(pr.position + Vector2(14, 5), Vector2(3, 10)), Color(1, 1, 1, 0.8))

	# boss bar
	if boss != null and is_instance_valid(boss):
		var bw := minf(220.0, vs.x - 160.0)
		var bx := (vs.x - bw) * 0.5
		_text(Vector2(bx, 38), str(boss.boss_name), 9, Color(1.0, 0.4, 0.3))
		_bar(Vector2(bx, 41), Vector2(bw, 6), boss.hp / boss.max_hp, Color(0.9, 0.2, 0.2))

	# combo counter
	if combo >= 2 and combo_t > 0.0:
		var a := clampf(combo_t / 0.3, 0.0, 1.0)
		var pop := 1.0 + maxf(0.0, combo_t - 1.0) * 2.0
		_text(Vector2(0, 70), "%d HITS" % combo, int(18.0 * pop), Color(1.0, 0.85, 0.2, a), HORIZONTAL_ALIGNMENT_RIGHT, vs.x - 12.0)
		_text(Vector2(0, 82), "COMBO!", 10, Color(1.0, 0.45, 0.2, a), HORIZONTAL_ALIGNMENT_RIGHT, vs.x - 12.0)

	# go arrow
	if go_on and fmod(time, 0.6) < 0.4:
		var gx := vs.x - 50.0
		var gy := vs.y * 0.42
		_text(Vector2(gx - 30.0, gy + 6.0), "GO", 16, Color(1.0, 0.9, 0.2))
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(gx, gy - 8.0), Vector2(gx + 16.0, gy),
			Vector2(gx, gy + 8.0)]), Color(1.0, 0.9, 0.2))

	# center message
	if msg_t > 0.0:
		var age := msg_dur - msg_t
		var s := 1.0 + maxf(0.0, 0.15 - age) * 4.0
		var a2 := clampf(msg_t / 0.25, 0.0, 1.0)
		_text(Vector2(0, vs.y * 0.42), msg, int(32.0 * s), Color(msg_color, a2), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		if msg_sub != "":
			_text(Vector2(0, vs.y * 0.42 + 20.0), msg_sub, 12, Color(1, 1, 1, a2), HORIZONTAL_ALIGNMENT_CENTER, vs.x)

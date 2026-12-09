extends CanvasLayer
## Duel HUD: two health bars facing each other (left: the host / player one, right: player two),
## chi beads, round seals, the clock, and the big brush-stroke announcements.

signal exit_pressed

var duel  # duel.gd
var _c: Control
var _t := 0.0
var _msg_t := 0.0  # (the cinema reads this)
var _big := ""
var _big_sub := ""
var _big_t := -1.0
var _big_col := Color(0.97, 0.94, 0.86)
var _lag := [1.0, 1.0]
var _flash := [0.0, 0.0]
var _exit_rect := Rect2()


func _ready() -> void:
	layer = 10
	_c = Control.new()
	_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_c.draw.connect(_draw_hud)
	add_child(_c)


func flash_hp() -> void:
	pass


func flash_chi() -> void:
	pass


func hurt() -> void:
	pass


func hit(i: int) -> void:
	_flash[i] = 1.0


func announce(text: String, sub: String = "", col: Color = Color(0.97, 0.94, 0.86)) -> void:
	_big = text
	_big_sub = sub
	_big_t = 0.0
	_big_col = col


func _process(dt: float) -> void:
	_t += dt
	if _big_t >= 0.0:
		_big_t += dt
		if _big_t > 1.6:
			_big_t = -1.0
	for i in 2:
		_flash[i] = maxf(0.0, _flash[i] - dt * 3.0)
		var p = duel.fighters[i] if duel != null and duel.fighters.size() > i else null
		if p != null:
			var want := float(p.hp) / float(maxi(1, p.max_hp))
			_lag[i] = want if want > _lag[i] else lerpf(_lag[i], want, 1.0 - exp(-dt * 2.5))
	_c.queue_redraw()


func _input(e: InputEvent) -> void:
	var pos := Vector2(-1, -1)
	if e is InputEventScreenTouch and (e as InputEventScreenTouch).pressed:
		pos = (e as InputEventScreenTouch).position
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		pos = (e as InputEventMouseButton).position
	if pos.x >= 0.0 and _exit_rect.grow(14.0).has_point(pos):
		exit_pressed.emit()
		get_viewport().set_input_as_handled()


func _text(p: Vector2, s: String, size: int, col: Color, font: Font, centered: bool, outline: int = 6) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := p - Vector2(w * 0.5 if centered else 0.0, 0)
	_c.draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, col.a * 0.8))
	_c.draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _draw_hud() -> void:
	if duel == null:
		return
	var vs := _c.size
	var k := 1.15 if Game.touch_enabled else 1.0
	var bw := minf(vs.x * 0.36, 470.0)
	var by := 34.0 * k
	for i in 2:
		var p = duel.fighters[i] if duel.fighters.size() > i else null
		if p == null:
			continue
		var right := i == 1
		var x0 := 26.0 if not right else vs.x - 26.0 - bw
		# ink plate
		var plate := Rect2(x0 - 14.0, by - 26.0 * k, bw + 28.0, 76.0 * k)
		_c.draw_rect(plate, Color(0, 0, 0, 0.32))
		# name
		var nm: String = duel.names[i]
		if duel.local_index == i and duel.mode != "watch":
			nm += "  (SEN)"
		_text(Vector2(x0 if not right else x0 + bw - Game.font_ui.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, int(17 * k)).x, by - 6.0 * k),
			nm, int(17 * k), Color(0.95, 0.92, 0.85), Game.font_ui, false, 4)
		# bar: drains toward the middle of the screen
		var hb := Rect2(x0, by + 2.0, bw, 16.0 * k)
		_c.draw_rect(hb.grow(2.0), Color(0, 0, 0, 0.75))
		var frac := clampf(float(p.hp) / float(maxi(1, p.max_hp)), 0.0, 1.0)
		var lag: float = _lag[i]
		var col: Color = duel.colors[i]
		var lw := bw * lag
		var fw := bw * frac
		if right:
			_c.draw_rect(Rect2(hb.position.x, hb.position.y, lw, hb.size.y), Color(1.0, 0.92, 0.8, 0.8))
			_c.draw_rect(Rect2(hb.position.x, hb.position.y, fw, hb.size.y), col)
		else:
			_c.draw_rect(Rect2(hb.end.x - lw, hb.position.y, lw, hb.size.y), Color(1.0, 0.92, 0.8, 0.8))
			_c.draw_rect(Rect2(hb.end.x - fw, hb.position.y, fw, hb.size.y), col)
		if _flash[i] > 0.0:
			_c.draw_rect(hb, Color(1, 1, 1, _flash[i] * 0.5))
		# segment ticks
		for s in range(1, p.max_hp):
			var sx := hb.position.x + bw * float(s) / float(p.max_hp)
			_c.draw_line(Vector2(sx, hb.position.y), Vector2(sx, hb.end.y), Color(0, 0, 0, 0.45), 1.0)
		# chi beads
		var cy: float = hb.end.y + 14.0 * k
		for c in 9:
			var cx := (x0 + 8.0 + c * 18.0 * k) if not right else (x0 + bw - 8.0 - c * 18.0 * k)
			var r := 5.5 * k
			var pts := PackedVector2Array([Vector2(cx, cy - r * 1.25), Vector2(cx + r, cy), Vector2(cx, cy + r * 1.25), Vector2(cx - r, cy)])
			if c < p.chi:
				_c.draw_circle(Vector2(cx, cy), r * 1.7, Color(1.0, 0.85, 0.5, 0.25))
				_c.draw_colored_polygon(pts, Color(1.0, 0.96, 0.85))
			else:
				_c.draw_colored_polygon(pts, Color(0.03, 0.03, 0.04, 0.6))
		# round seals won
		for w in duel.WINS_NEEDED:
			var sx2: float = (x0 + bw - 14.0 - w * 26.0 * k) if not right else (x0 + 14.0 + w * 26.0 * k)
			var sc := Vector2(sx2, cy)
			var won: bool = w < int(duel.wins[i])
			_c.draw_circle(sc, 9.0 * k, Color(0, 0, 0, 0.6))
			_c.draw_circle(sc, 7.0 * k, Color(0.85, 0.1, 0.08) if won else Color(0.25, 0.25, 0.28, 0.8))
	# clock
	var tl := int(ceil(maxf(0.0, duel.round_left)))
	_text(Vector2(vs.x * 0.5, by + 22.0 * k), str(tl), int(40 * k), Color(1.0, 0.95, 0.85) if tl > 10 else Color(1.0, 0.45, 0.35), Game.font_title, true, 8)
	_text(Vector2(vs.x * 0.5, by - 8.0 * k), "RAUNT %d" % duel.round_num, int(14 * k), Color(0.85, 0.82, 0.75, 0.85), Game.font_ui, true, 4)
	# exit button (top middle, under the clock)
	var er := Rect2(vs.x * 0.5 - 34.0 * k, by + 40.0 * k, 68.0 * k, 26.0 * k)
	_exit_rect = er
	_c.draw_rect(er, Color(0, 0, 0, 0.35))
	_text(Vector2(er.get_center().x, er.end.y - 7.0 * k), "ÇIK", int(14 * k), Color(0.9, 0.88, 0.82, 0.8), Game.font_ui, true, 3)
	# waiting for the other phone
	if duel.waiting > 0.6:
		_text(Vector2(vs.x * 0.5, vs.y * 0.62), "Rakip bekleniyor…", int(24 * k), Color(1.0, 0.9, 0.7, 0.7 + 0.3 * sin(_t * 5.0)), Game.font_ui, true, 6)
	# announcement
	if _big_t >= 0.0:
		var a := clampf(_big_t / 0.12, 0.0, 1.0) * clampf((1.6 - _big_t) / 0.3, 0.0, 1.0)
		var sc2 := 1.0 + 0.4 * exp(-_big_t * 10.0)
		var cy2 := vs.y * 0.4
		var bw2 := minf(vs.x * 0.7, 760.0)
		var stroke := PackedVector2Array([Vector2(vs.x * 0.5 - bw2 * 0.5, cy2 - 46), Vector2(vs.x * 0.5 + bw2 * 0.5, cy2 - 58),
			Vector2(vs.x * 0.5 + bw2 * 0.46, cy2 + 30), Vector2(vs.x * 0.5 - bw2 * 0.48, cy2 + 40)])
		_c.draw_colored_polygon(stroke, Color(0.0, 0.0, 0.0, 0.45 * a))
		_text(Vector2(vs.x * 0.5, cy2 + 18.0), _big, int(78 * sc2 * k), Color(_big_col, a), Game.font_title, true, 10)
		if _big_sub != "":
			_text(Vector2(vs.x * 0.5, cy2 + 64.0 * k), _big_sub, int(24 * k), Color(0.95, 0.9, 0.8, a), Game.font_ui, true, 5)

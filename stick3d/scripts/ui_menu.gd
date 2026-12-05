extends Control
## A vertical text menu with an ink brush highlight. Keyboard / gamepad (up, down, accept) and
## mouse / touch (tap an item). Emits chosen(index).

signal chosen(i: int)
signal back

var items: Array = []
var sel := 0
var font_size := 34
var line_h := 58.0
var center := true
var enabled := true
var _t := 0.0
var _rects: Array[Rect2] = []
var _pulse := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	process_mode = Node.PROCESS_MODE_ALWAYS


func set_items(list: Array, start: int = 0) -> void:
	items = list
	sel = clampi(start, 0, maxi(0, list.size() - 1))
	queue_redraw()


func _process(dt: float) -> void:
	_t += dt
	_pulse = maxf(0.0, _pulse - dt * 4.0)
	queue_redraw()


func _move(d: int) -> void:
	if items.is_empty():
		return
	sel = (sel + d + items.size()) % items.size()
	Sfx.play("ui_move", -6.0)


func _pick() -> void:
	if items.is_empty() or Game.is_changing():
		return
	_pulse = 1.0
	Sfx.play("ui_select", -4.0)
	chosen.emit(sel)


func _input(e: InputEvent) -> void:
	if not enabled or not is_visible_in_tree():
		return
	if e is InputEventKey or e is InputEventJoypadButton or e is InputEventJoypadMotion:
		if e.is_action_pressed("up", true):
			_move(-1)
			get_viewport().set_input_as_handled()
		elif e.is_action_pressed("down", true):
			_move(1)
			get_viewport().set_input_as_handled()
		elif e.is_action_pressed("pause") or e.is_action_pressed("back"):
			back.emit()
			get_viewport().set_input_as_handled()
		elif e.is_action_pressed("accept") or e.is_action_pressed("attack"):
			_pick()
			get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var lp: Vector2 = get_global_transform_with_canvas().affine_inverse() * e.position
		for i in _rects.size():
			if _rects[i].has_point(lp):
				sel = i
				_pick()
				get_viewport().set_input_as_handled()
				return
	elif e is InputEventMouseMotion:
		var lp2: Vector2 = get_global_transform_with_canvas().affine_inverse() * e.position
		for i in _rects.size():
			if _rects[i].has_point(lp2) and sel != i:
				sel = i
				Sfx.play("ui_move", -8.0)


func _draw() -> void:
	_rects.clear()
	var f: Font = Game.font_title
	for i in items.size():
		var txt := String(items[i])
		var y := float(i) * line_h
		var sz := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var x := -sz.x * 0.5 if center else 0.0
		var r := Rect2(x - 40.0, y - font_size * 0.95, sz.x + 80.0, line_h * 0.95)
		_rects.append(r)
		var on := i == sel
		if on:
			# brush stroke behind the selected item
			var w := sz.x + 70.0 + _pulse * 30.0
			var cx := x + sz.x * 0.5
			var cy := y - font_size * 0.32
			var pts := PackedVector2Array()
			for k in 16:
				var u := float(k) / 15.0
				pts.append(Vector2(cx - w * 0.5 + u * w, cy - 17.0 + sin(u * 9.0 + _t) * 1.5 - (1.0 - u) * 3.0))
			for k in 16:
				var u2 := 1.0 - float(k) / 15.0
				pts.append(Vector2(cx - w * 0.5 + u2 * w, cy + 15.0 + sin(u2 * 7.0) * 2.0 + u2 * 3.0))
			draw_colored_polygon(pts, Color(0.62, 0.05, 0.06, 0.85))
			var dx := cx - w * 0.5 - 16.0
			var d := PackedVector2Array([Vector2(dx, cy - 7), Vector2(dx + 7, cy), Vector2(dx, cy + 7), Vector2(dx - 7, cy)])
			draw_colored_polygon(d, Color(0.95, 0.9, 0.8))
		draw_string_outline(f, Vector2(x, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 8, Color(0, 0, 0, 0.6))
		draw_string(f, Vector2(x, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(1, 0.97, 0.9) if on else Color(0.72, 0.72, 0.72))

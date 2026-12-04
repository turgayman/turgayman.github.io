extends CanvasLayer
## On-screen touch controls: floating joystick on the left, action buttons on the right.
## Buttons press the same input actions as the keyboard, so gameplay code stays the same.

var canvas: Node2D
var font: Font
var buttons: Array = []
var button_touches := {}
var stick_index := -1
var stick_origin := Vector2.ZERO
var stick_pos := Vector2.ZERO
var dirs := {"left": false, "right": false, "down": false, "up": false}


func _ready() -> void:
	layer = 9
	font = ThemeDB.fallback_font
	canvas = Node2D.new()
	add_child(canvas)
	canvas.draw.connect(_on_draw)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _vs() -> Vector2:
	return get_viewport().get_visible_rect().size


func _layout() -> void:
	var vs := _vs()
	var bx := vs.x - 30.0
	var by := vs.y - 30.0
	buttons = [
		{"action": "punch", "label": "P", "pos": Vector2(bx - 40.0, by), "r": 17.0, "color": Color(1.0, 0.85, 0.2)},
		{"action": "kick", "label": "K", "pos": Vector2(bx, by - 14.0), "r": 17.0, "color": Color(1.0, 0.4, 0.3)},
		{"action": "special", "label": "S", "pos": Vector2(bx - 52.0, by - 40.0), "r": 15.0, "color": Color(0.4, 0.8, 1.0)},
		{"action": "jump", "label": "J", "pos": Vector2(bx - 12.0, by - 54.0), "r": 15.0, "color": Color(0.5, 1.0, 0.5)},
		{"action": "block", "label": "B", "pos": Vector2(bx - 82.0, by + 2.0), "r": 14.0, "color": Color(0.85, 0.85, 0.95)},
	]


func _button_at(pos: Vector2) -> Dictionary:
	for b in buttons:
		var bp: Vector2 = b["pos"]
		if pos.distance_to(bp) <= float(b["r"]) + 6.0:
			return b
	return {}


func _input(event: InputEvent) -> void:
	if not visible or get_tree().paused:
		return
	var vs := _vs()
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			var b := _button_at(st.position)
			if not b.is_empty():
				button_touches[st.index] = b["action"]
				Input.action_press(str(b["action"]))
				get_viewport().set_input_as_handled()
			elif st.position.x < vs.x * 0.45 and st.position.y > 30.0 and stick_index == -1:
				stick_index = st.index
				stick_origin = st.position
				stick_pos = st.position
				_update_stick()
				get_viewport().set_input_as_handled()
		else:
			if button_touches.has(st.index):
				Input.action_release(str(button_touches[st.index]))
				button_touches.erase(st.index)
			if st.index == stick_index:
				stick_index = -1
				_release_dirs()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == stick_index:
			stick_pos = sd.position
			var d := stick_pos - stick_origin
			if d.length() > 28.0:
				stick_origin = stick_pos - d.normalized() * 28.0
			_update_stick()
			get_viewport().set_input_as_handled()
		elif button_touches.has(sd.index):
			var b2 := _button_at(sd.position)
			if not b2.is_empty() and str(b2["action"]) != str(button_touches[sd.index]):
				Input.action_release(str(button_touches[sd.index]))
				button_touches[sd.index] = b2["action"]
				Input.action_press(str(b2["action"]))


func _update_stick() -> void:
	var d := stick_pos - stick_origin
	_set_dir("left", d.x < -8.0)
	_set_dir("right", d.x > 8.0)
	_set_dir("down", d.y > 12.0)
	_set_dir("up", d.y < -16.0)


func _set_dir(action: String, on: bool) -> void:
	if dirs[action] == on:
		return
	dirs[action] = on
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _release_dirs() -> void:
	for k in dirs.keys():
		_set_dir(str(k), false)


func release_all() -> void:
	for idx in button_touches.keys():
		Input.action_release(str(button_touches[idx]))
	button_touches.clear()
	stick_index = -1
	_release_dirs()


func _exit_tree() -> void:
	release_all()


func _process(_delta: float) -> void:
	if visible:
		canvas.queue_redraw()


func _on_draw() -> void:
	var vs := _vs()
	for b in buttons:
		var pos: Vector2 = b["pos"]
		var r: float = b["r"]
		var col: Color = b["color"]
		var pressed := Input.is_action_pressed(str(b["action"]))
		canvas.draw_circle(pos, r, Color(col, 0.45 if pressed else 0.18))
		canvas.draw_arc(pos, r, 0.0, TAU, 24, Color(col, 0.8), 1.5)
		canvas.draw_string(font, pos + Vector2(-r, 4.0), str(b["label"]), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 12, Color(col, 0.9))
	if stick_index >= 0:
		canvas.draw_circle(stick_origin, 28.0, Color(1, 1, 1, 0.12))
		canvas.draw_arc(stick_origin, 28.0, 0.0, TAU, 24, Color(1, 1, 1, 0.4), 1.5)
		canvas.draw_circle(stick_pos, 11.0, Color(1, 1, 1, 0.45))
	else:
		var hint := Vector2(56.0, vs.y - 56.0)
		canvas.draw_arc(hint, 28.0, 0.0, TAU, 24, Color(1, 1, 1, 0.2), 1.5)
		canvas.draw_circle(hint, 11.0, Color(1, 1, 1, 0.15))
		canvas.draw_string(font, hint + Vector2(-28.0, 42.0), "MOVE", HORIZONTAL_ALIGNMENT_CENTER, 56.0, 8, Color(1, 1, 1, 0.35))

extends CanvasLayer
## Phone controls. Left part of the screen: a floating stick that appears where the thumb lands
## (left/right, up for rising strikes, down for the diving kick / dropping through platforms).
## Bottom right: four small translucent buttons in a fan, ZIPLA (jump) the biggest. Multi-touch.
## The camera keeps the hero in the upper part of the screen, so the buttons never cover him.

var _c: Control
var _stick_id := -1
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _btn_touch := {}  # touch index -> action
var _pressed := {}  # action -> bool (what we pushed into Input)
var _flash := {}

const BUTTONS := [
	["jump", "ZIPLA", Vector2(-104, -92), 62.0],
	["attack", "VUR", Vector2(-236, -70), 50.0],
	["dash", "ATIL", Vector2(-196, -194), 42.0],
	["chi", "CHİ", Vector2(-80, -228), 40.0],
]


func _ready() -> void:
	layer = 15
	visible = Game.touch_enabled
	_c = Control.new()
	_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_c.draw.connect(_draw_pad)
	add_child(_c)


func _exit_tree() -> void:
	for a in ["left", "right", "up", "down", "jump", "attack", "dash", "chi"]:
		_push(a, false)


func _btn_center(b: Array) -> Vector2:
	var off: Vector2 = b[2]
	return _c.size + off


func _input(e: InputEvent) -> void:
	if not (e is InputEventScreenTouch or e is InputEventScreenDrag):
		return
	if not visible:
		Game.touch_enabled = true
		visible = true
	var vs := _c.size
	if e is InputEventScreenTouch:
		if e.pressed:
			if e.position.x > vs.x - 100 and e.position.y < 100:
				return  # pause button
			var hit := _button_at(e.position)
			if hit != "":
				_btn_touch[e.index] = hit
				_flash[hit] = 1.0
			elif e.position.x < vs.x * 0.5 and _stick_id == -1:
				_stick_id = e.index
				_stick_origin = e.position
				_stick_pos = e.position
		else:
			if e.index == _stick_id:
				_stick_id = -1
			_btn_touch.erase(e.index)
	else:
		if e.index == _stick_id:
			_stick_pos = e.position
			# the stick follows the thumb if dragged far, so it never runs out of travel
			var d: Vector2 = _stick_pos - _stick_origin
			if d.length() > 90.0:
				_stick_origin = _stick_pos - d.normalized() * 90.0
		elif _btn_touch.has(e.index):
			# sliding between buttons
			var hit2 := _button_at(e.position)
			if hit2 != "" and hit2 != _btn_touch[e.index]:
				_btn_touch[e.index] = hit2
				_flash[hit2] = 1.0
	_refresh()


func _button_at(p: Vector2) -> String:
	var best := ""
	var bd := INF
	for b in BUTTONS:
		var c := _btn_center(b)
		var r: float = b[3]
		var d := p.distance_to(c)
		if d < r + 26.0 and d < bd:
			bd = d
			best = b[0]
	return best


func _refresh() -> void:
	var want := {"left": false, "right": false, "up": false, "down": false, "jump": false, "attack": false, "dash": false, "chi": false}
	if _stick_id != -1:
		var d := _stick_pos - _stick_origin
		if d.x < -22.0:
			want["left"] = true
		elif d.x > 22.0:
			want["right"] = true
		if d.y < -38.0 and absf(d.y) > absf(d.x) * 0.6:
			want["up"] = true
		elif d.y > 38.0 and absf(d.y) > absf(d.x) * 0.6:
			want["down"] = true
	for k in _btn_touch:
		want[_btn_touch[k]] = true
	for a in want:
		_push(a, want[a])


func _push(a: String, on: bool) -> void:
	if bool(_pressed.get(a, false)) == on:
		return
	_pressed[a] = on
	if on:
		Input.action_press(a)
	else:
		Input.action_release(a)


func _process(dt: float) -> void:
	for k in _flash.keys():
		_flash[k] = maxf(0.0, _flash[k] - dt * 5.0)
	if visible:
		_c.queue_redraw()


func _draw_pad() -> void:
	var f: Font = Game.font_title
	for b in BUTTONS:
		var c := _btn_center(b)
		var r: float = b[3]
		var on: bool = _pressed.get(b[0], false)
		var fl: float = _flash.get(b[0], 0.0)
		_c.draw_circle(c, r, Color(0.0, 0.0, 0.0, 0.32 if on else 0.18))
		_c.draw_arc(c, r, 0.0, TAU, 40, Color(1, 1, 1, 0.5 if on else 0.28), 2.5, true)
		if fl > 0.0:
			_c.draw_arc(c, r + 10.0 * (1.0 - fl), 0.0, TAU, 40, Color(1, 0.9, 0.7, fl * 0.6), 3.0, true)
		var txt: String = b[1]
		var fs := 22 if r > 45.0 else 17
		var sz := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		_c.draw_string(f, c + Vector2(-sz.x * 0.5, fs * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.85 if on else 0.55))
	# the stick
	var vs := _c.size
	if _stick_id != -1:
		_c.draw_circle(_stick_origin, 70.0, Color(0, 0, 0, 0.2))
		_c.draw_arc(_stick_origin, 70.0, 0, TAU, 40, Color(1, 1, 1, 0.3), 2.0, true)
		var d := (_stick_pos - _stick_origin).limit_length(70.0)
		_c.draw_circle(_stick_origin + d, 30.0, Color(1, 1, 1, 0.35))
	else:
		var hc := Vector2(150, vs.y - 120)
		_c.draw_arc(hc, 56.0, 0, TAU, 40, Color(1, 1, 1, 0.14), 2.0, true)
		_c.draw_circle(hc, 22.0, Color(1, 1, 1, 0.12))

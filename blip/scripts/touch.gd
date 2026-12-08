extends CanvasLayer
## On-screen controls for phones. The screen is split into big invisible zones, so there is no
## button to aim at: a thumb that lands in the first quarter moves left, in the second quarter
## right; the right half jumps. After landing the thumb steers by sliding: it turns only once it
## has slid FLIP pixels back from the furthest point it reached, so a thumb resting near the
## middle never makes Blip wobble. Drag down to duck. The drawn icons are small hints at the
## very bottom edge so they never cover Blip. Multi-touch.

const FLIP := 40.0

const UI = preload("res://scripts/ui.gd")

var level
var _c: Control
var _touches := {}  # index -> {"zone": "move"/"jump", "pos": Vector2}
var _dir := 0
var _down := false
var _jump := false
var _jump_flash := 0.0
var _hint_t := 3.5  # zone labels shown at the start of a level


func _ready() -> void:
	layer = 15
	visible = Game.touch_enabled
	_c = Control.new()
	_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_c.draw.connect(_draw_pad)
	add_child(_c)


func _exit_tree() -> void:
	_apply(0, false, false)


func _split() -> float:
	return _c.size.x * 0.22


func _left_icon() -> Vector2:
	return Vector2(_split() * 0.5, _c.size.y - 58.0)


func _right_icon() -> Vector2:
	return Vector2(_split() * 1.5, _c.size.y - 58.0)


func _jump_center() -> Vector2:
	var vs := _c.size
	return Vector2(vs.x - 120.0, vs.y - 66.0)


func _input(e: InputEvent) -> void:
	if not (e is InputEventScreenTouch or e is InputEventScreenDrag):
		return
	if not visible:
		Game.touch_enabled = true
		visible = true
	var vs := _c.size
	if e is InputEventScreenTouch:
		if e.pressed:
			if e.position.y < 110.0:
				return  # top bar belongs to the HUD
			var zone := "move" if e.position.x < vs.x * 0.45 else "jump"
			var d0 := -1 if e.position.x < _split() else 1
			_touches[e.index] = {"zone": zone, "pos": e.position, "start": e.position, "dir": d0, "anchor": e.position.x}
		else:
			_touches.erase(e.index)
	else:
		if _touches.has(e.index):
			var t: Dictionary = _touches[e.index]
			t["pos"] = e.position
			if t["zone"] == "move":
				_steer(t, e.position.x)
	_refresh()


func _refresh() -> void:
	var dir := 0
	var down := false
	var jump := false
	for k in _touches:
		var t: Dictionary = _touches[k]
		var p: Vector2 = t["pos"]
		if t["zone"] == "move":
			dir = int(t["dir"])
			var st: Vector2 = t["start"]
			if p.y - st.y > 70.0:
				down = true
		else:
			jump = true
	if jump and not _jump:
		_jump_flash = 1.0
	_apply(dir, down, jump)


## Sliding steers with a dead band: the anchor follows the thumb while it keeps going the same way,
## and the direction turns only after the thumb comes back FLIP pixels from it.
func _steer(t: Dictionary, x: float) -> void:
	var a: float = t["anchor"]
	if int(t["dir"]) == 1:
		if x > a:
			a = x
		elif x < a - FLIP:
			t["dir"] = -1
			a = x
	else:
		if x < a:
			a = x
		elif x > a + FLIP:
			t["dir"] = 1
			a = x
	t["anchor"] = a


func _apply(dir: int, down: bool, jump: bool) -> void:
	if dir != _dir:
		if _dir == -1:
			Input.action_release("left")
		if _dir == 1:
			Input.action_release("right")
		if dir == -1:
			Input.action_press("left")
		if dir == 1:
			Input.action_press("right")
		_dir = dir
	if down != _down:
		if down:
			Input.action_press("down")
		else:
			Input.action_release("down")
		_down = down
	if jump != _jump:
		if jump:
			Input.action_press("jump")
		else:
			Input.action_release("jump")
		_jump = jump


func _process(dt: float) -> void:
	_jump_flash = maxf(0.0, _jump_flash - dt * 5.0)
	_hint_t = maxf(0.0, _hint_t - dt)
	if visible:
		_c.queue_redraw()


func _arrow(c: Vector2, dir: float, on: bool) -> void:
	var r := 40.0
	_c.draw_circle(c, r, Color(UI.INK, 0.32 if on else 0.16))
	_c.draw_arc(c, r, 0.0, TAU, 32, Color(1, 1, 1, 0.55 if on else 0.3), 3.0, true)
	var s := 15.0
	var pts := PackedVector2Array([c + Vector2(dir * s, 0), c + Vector2(-dir * s * 0.6, -s), c + Vector2(-dir * s * 0.6, s)])
	_c.draw_colored_polygon(pts, Color(1, 1, 1, 0.85 if on else 0.5))


func _draw_pad() -> void:
	if _hint_t > 0.0:
		var a := clampf(_hint_t / 0.8, 0.0, 1.0)
		var vs := _c.size
		var top := 120.0
		var zones := [[0.0, _split(), "SOLA"], [_split(), vs.x * 0.45, "SAĞA"], [vs.x * 0.45, vs.x, "ZIPLA"]]
		for z in zones:
			var x0: float = z[0]
			var x1: float = z[1]
			_c.draw_rect(Rect2(x0 + 4.0, top, x1 - x0 - 8.0, vs.y - top - 4.0), Color(1, 1, 1, 0.07 * a))
			_c.draw_rect(Rect2(x0 + 4.0, top, x1 - x0 - 8.0, vs.y - top - 4.0), Color(1, 1, 1, 0.35 * a), false, 3.0)
			var f: Font = Game.font_title
			var txt: String = z[2]
			var sz := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 40)
			var pos := Vector2((x0 + x1) * 0.5 - sz.x * 0.5, vs.y * 0.3)
			_c.draw_string_outline(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, 10, Color(UI.INK, 0.8 * a))
			_c.draw_string(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 1, 1, a))
	_arrow(_left_icon(), -1.0, _dir == -1)
	_arrow(_right_icon(), 1.0, _dir == 1)
	# a thin hint where left turns into right
	var sx := _split()
	_c.draw_line(Vector2(sx, _c.size.y - 92.0), Vector2(sx, _c.size.y - 24.0), Color(1, 1, 1, 0.18), 2.0)
	var jc := _jump_center()
	var r := 50.0 + _jump_flash * 6.0
	_c.draw_circle(jc, r, Color(UI.GREEN, 0.55 if _jump else 0.22))
	_c.draw_arc(jc, r, 0.0, TAU, 40, Color(1, 1, 1, 0.6 if _jump else 0.32), 3.0, true)
	var s := 17.0
	_c.draw_colored_polygon(PackedVector2Array([jc + Vector2(0, -s - 3), jc + Vector2(s, s * 0.5), jc + Vector2(-s, s * 0.5)]), Color(1, 1, 1, 0.9 if _jump else 0.55))

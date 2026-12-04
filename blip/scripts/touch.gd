extends CanvasLayer
## On-screen controls for phones: the left part of the screen is a left/right pad (slide your
## thumb, no need to hit exact buttons), the right part is one big jump area. Multi-touch.

const UI = preload("res://scripts/ui.gd")

var level
var _c: Control
var _touches := {}  # index -> {"zone": "move"/"jump", "pos": Vector2}
var _dir := 0
var _down := false
var _jump := false
var _jump_flash := 0.0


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


func _pad_center() -> Vector2:
	var vs := _c.size
	return Vector2(minf(250.0, vs.x * 0.2), vs.y - 130.0)


func _jump_center() -> Vector2:
	var vs := _c.size
	return Vector2(vs.x - 170.0, vs.y - 140.0)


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
			_touches[e.index] = {"zone": zone, "pos": e.position}
		else:
			_touches.erase(e.index)
	else:
		if _touches.has(e.index):
			_touches[e.index]["pos"] = e.position
	_refresh()


func _refresh() -> void:
	var dir := 0
	var down := false
	var jump := false
	var pc := _pad_center()
	for k in _touches:
		var t: Dictionary = _touches[k]
		var p: Vector2 = t["pos"]
		if t["zone"] == "move":
			var dx := p.x - pc.x
			if dx < -22.0:
				dir = -1
			elif dx > 22.0:
				dir = 1
			if p.y - pc.y > 70.0:
				down = true
		else:
			jump = true
	if jump and not _jump:
		_jump_flash = 1.0
	_apply(dir, down, jump)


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
	if visible:
		_c.queue_redraw()


func _arrow(c: Vector2, dir: float, on: bool) -> void:
	var r := 62.0
	_c.draw_circle(c + Vector2(0, 5), r, Color(UI.INK, 0.35))
	_c.draw_circle(c, r, Color(UI.INK, 0.45))
	_c.draw_circle(c, r - 5.0, Color(1, 1, 1, 0.55 if on else 0.28))
	var s := 24.0
	var pts := PackedVector2Array([c + Vector2(dir * s, 0), c + Vector2(-dir * s * 0.6, -s), c + Vector2(-dir * s * 0.6, s)])
	_c.draw_colored_polygon(pts, Color(UI.INK, 0.75))


func _draw_pad() -> void:
	var pc := _pad_center()
	_arrow(pc + Vector2(-84, 0), -1.0, _dir == -1)
	_arrow(pc + Vector2(84, 0), 1.0, _dir == 1)
	var jc := _jump_center()
	var r := 84.0 + _jump_flash * 8.0
	_c.draw_circle(jc + Vector2(0, 6), r, Color(UI.INK, 0.35))
	_c.draw_circle(jc, r, Color(UI.INK, 0.45))
	_c.draw_circle(jc, r - 6.0, Color(UI.GREEN, 0.75 if _jump else 0.45))
	var s := 26.0
	_c.draw_colored_polygon(PackedVector2Array([jc + Vector2(0, -s - 4), jc + Vector2(s, s * 0.5), jc + Vector2(-s, s * 0.5)]), Color(1, 1, 1, 0.9))

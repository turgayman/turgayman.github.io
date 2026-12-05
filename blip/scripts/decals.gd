extends Node2D
## Goo stains left by the last couple of deaths. Drawn faint and behind the tiles and hazards,
## so they never hide a spike; older stains fade away as new ones come in.

const GOO := Color(0.38, 0.85, 0.62)
const GOO_DARK := Color(0.16, 0.45, 0.36)
const MAX := 70  # about two deaths' worth of drops

var _blobs: Array = []


func _ready() -> void:
	z_index = -1


func add_blob(pos: Vector2, r: float) -> void:
	_blobs.append([pos, r * randf_range(0.9, 1.5), randf() * TAU])
	if _blobs.size() > MAX:
		_blobs.pop_front()
	queue_redraw()


func clear_all() -> void:
	_blobs.clear()
	queue_redraw()


func _draw() -> void:
	var n := _blobs.size()
	for i in n:
		var b: Array = _blobs[i]
		var p: Vector2 = b[0]
		var r: float = b[1]
		var a: float = b[2]
		# the oldest drops fade out first
		var al := 0.55 * clampf(float(i + 1) / float(n) * 2.0, 0.25, 1.0)
		draw_circle(p, r + 2.0, Color(GOO_DARK, al))
		draw_circle(p, r, Color(GOO, al))
		draw_circle(p + Vector2(cos(a), sin(a)) * r * 0.9, r * 0.45, Color(GOO, al))

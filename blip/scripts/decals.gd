extends Node2D
## Goo stains left on the level by every death. They stay for the whole level, which shows
## where the player keeps failing (part of the fun).

const GOO := Color(0.38, 0.85, 0.62)
const GOO_DARK := Color(0.16, 0.45, 0.36)
const MAX := 900

var _blobs: Array = []


func _ready() -> void:
	z_index = 1


func add_blob(pos: Vector2, r: float) -> void:
	_blobs.append([pos, r * randf_range(0.9, 1.5), randf() * TAU])
	if _blobs.size() > MAX:
		_blobs.pop_front()
	queue_redraw()


func clear_all() -> void:
	_blobs.clear()
	queue_redraw()


func _draw() -> void:
	for b in _blobs:
		var p: Vector2 = b[0]
		var r: float = b[1]
		draw_circle(p, r + 2.0, Color(GOO_DARK, 0.85))
	for b in _blobs:
		var p2: Vector2 = b[0]
		var r2: float = b[1]
		var a: float = b[2]
		draw_circle(p2, r2, GOO)
		draw_circle(p2 + Vector2(cos(a), sin(a)) * r2 * 0.9, r2 * 0.45, GOO)
		draw_circle(p2 + Vector2(-r2 * 0.3, -r2 * 0.35), r2 * 0.3, Color(1, 1, 1, 0.45))

extends Node2D
## Short lived visual effects: hit sparks, block rings, dust and floating text.

var kind := "spark"
var t := 0.0
var dur := 0.25
var text := ""
var color := Color(1, 0.9, 0.4)
var fx_size := 1.0
var rot := 0.0


func _ready() -> void:
	rot = randf() * TAU
	z_index = 10
	match kind:
		"spark":
			dur = 0.18
		"block":
			dur = 0.2
		"dust":
			dur = 0.35
		"text":
			dur = 0.9


func _process(delta: float) -> void:
	t += delta
	if t >= dur:
		queue_free()
		return
	if kind == "text":
		position.y -= 30.0 * delta
	queue_redraw()


func _draw() -> void:
	var k := t / dur
	match kind:
		"spark":
			var n := 8
			for i in n:
				var ang := rot + TAU * float(i) / float(n)
				var r0 := (3.0 + k * 6.0) * fx_size
				var r1 := r0 + (10.0 - k * 8.0) * fx_size
				draw_line(Vector2.from_angle(ang) * r0, Vector2.from_angle(ang) * r1, Color(color, 1.0 - k), 2.0)
			draw_circle(Vector2.ZERO, maxf(0.5, (5.0 - k * 4.0) * fx_size), Color(1, 1, 1, 1.0 - k))
		"block":
			draw_arc(Vector2.ZERO, 6.0 + k * 10.0, 0.0, TAU, 16, Color(0.5, 0.8, 1.0, 1.0 - k), 2.0)
		"dust":
			for i in 3:
				var p := Vector2(float(i - 1) * 8.0 * (0.5 + k), -2.0 - k * 4.0)
				draw_circle(p, 3.0 + k * 3.0, Color(0.8, 0.75, 0.65, 0.6 * (1.0 - k)))
		"text":
			var f := ThemeDB.fallback_font
			draw_string_outline(f, Vector2(-50, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 100, 10, 3, Color(0, 0, 0, 1.0 - k))
			draw_string(f, Vector2(-50, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 100, 10, Color(color, 1.0 - k))

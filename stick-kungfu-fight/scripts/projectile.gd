extends Node2D
## Chi energy ball.

var owner_f = null
var team := 0
var dir := 1.0
var speed := 230.0
var life := 1.6
var radius := 5.0
var color := Color(0.35, 0.85, 1.0)
var data: Dictionary = {}
var level = null
var t := 0.0
var style := "pixel"
var _trail_t := 0.0


func _ready() -> void:
	z_index = 15
	if level != null:
		style = str(level.style)
	if style == "neon":
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m


func _physics_process(delta: float) -> void:
	t += delta
	life -= delta
	position.x += dir * speed * delta
	if life <= 0.0 or level == null:
		queue_free()
		return
	var r := Rect2(global_position - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
	for f in level.get_targets_for_team(team):
		if not f.can_be_hit():
			continue
		var hr: Rect2 = f.hurt_rect()
		if r.intersects(hr):
			var res: int = f.receive_hit(data, dir, owner_f)
			level.on_hit(owner_f, f, data, res, global_position)
			if (res == 1 or res == 2) and owner_f != null and is_instance_valid(owner_f):
				owner_f._on_hit_landed(f, res, data)
			queue_free()
			return
	_trail_t -= delta
	if _trail_t <= 0.0:
		_trail_t = 0.03
		match style:
			"ink":
				level.fx.emit("blob", global_position + Vector2(randf_range(-2, 2), randf_range(-3, 3)), Vector2(-dir * 20.0, randf_range(-10, 10)), 0.4, radius * 0.6, Color(0.08, 0.07, 0.07, 0.8), 60.0, 2.0)
			"neon", "shadow":
				level.fx_add.emit("ember", global_position, Vector2(-dir * 40.0, randf_range(-25, 25)), 0.45, 1.4, color, 0.0, 2.0)
			_:
				level.fx.emit("square", global_position + Vector2(0, randf_range(-3, 3)), Vector2(-dir * 30.0, 0.0), 0.3, 2.5, color, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	match style:
		"shadow":
			draw_circle(Vector2.ZERO, radius * 2.4, Color(color, 0.08))
			for i in 4:
				var off2 := Vector2(-dir * float(i + 1) * 6.0, sin(t * 18.0 + float(i)) * 2.0)
				draw_circle(off2, radius * (0.8 - float(i) * 0.15), Color(0.02, 0.02, 0.05, 0.6 - float(i) * 0.12))
			draw_circle(Vector2.ZERO, radius * 1.1, Color(0.02, 0.02, 0.05))
			draw_arc(Vector2.ZERO, radius * 1.1, 0.0, TAU, 20, Color(color, 0.9), 1.4, true)
			draw_circle(Vector2.ZERO, radius * 0.4, Color(1, 1, 1))
		"ink":
			# swirling ink ball with red core
			for i in 5:
				var a := t * 14.0 + float(i) * TAU / 5.0
				draw_circle(Vector2.from_angle(a) * radius * 0.7, radius * 0.6, Color(0.08, 0.07, 0.07, 0.85))
			draw_circle(Vector2.ZERO, radius * 0.95, Color(0.08, 0.07, 0.07))
			draw_circle(Vector2.ZERO, radius * 0.45, Color(0.8, 0.1, 0.08))
			for i in 3:
				var off := Vector2(-dir * float(i + 1) * 6.0, sin(t * 20.0 + float(i)) * 2.0)
				draw_circle(off, radius * (0.7 - float(i) * 0.18), Color(0.08, 0.07, 0.07, 0.5 - float(i) * 0.12))
		"neon":
			for i in 5:
				var off := Vector2(-dir * float(i + 1) * 5.0, 0.0)
				draw_circle(off, radius * (1.0 - float(i) * 0.16), Color(color, 0.22 - float(i) * 0.04))
			draw_circle(Vector2.ZERO, radius * 2.6, Color(color, 0.08))
			draw_circle(Vector2.ZERO, radius * 1.7, Color(color, 0.18))
			draw_arc(Vector2.ZERO, radius + 2.0 + sin(t * 30.0), 0.0, TAU, 20, Color(color, 0.8), 1.4, true)
			draw_circle(Vector2.ZERO, radius, color)
			draw_circle(Vector2.ZERO, radius * 0.55, Color(1, 1, 1))
		_:
			var s := radius * 2.0
			var outline := color.darkened(0.8)
			for i in 3:
				var o := Vector2(-dir * float(i + 1) * 6.0, 0.0)
				var ss := s * (0.7 - float(i) * 0.18)
				draw_rect(Rect2(o - Vector2(ss, ss) * 0.5, Vector2(ss, ss)), Color(color, 0.5 - float(i) * 0.14))
			draw_rect(Rect2(-Vector2(s + 2, s + 2) * 0.5, Vector2(s + 2, s + 2)), outline)
			draw_rect(Rect2(-Vector2(s, s) * 0.5, Vector2(s, s)), color)
			draw_rect(Rect2(-Vector2(s, s) * 0.25, Vector2(s, s) * 0.5), Color(1, 1, 1))

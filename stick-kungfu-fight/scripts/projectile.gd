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
			if res > 0 and owner_f != null and is_instance_valid(owner_f):
				owner_f._on_hit_landed(f, res, data)
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	for i in 4:
		var off := Vector2(-dir * float(i + 1) * 5.0, 0.0)
		draw_circle(off, radius * (1.0 - float(i) * 0.2), Color(color, 0.35 - float(i) * 0.08))
	draw_circle(Vector2.ZERO, radius + 2.0 + sin(t * 30.0), Color(color, 0.4))
	draw_circle(Vector2.ZERO, radius, color)
	draw_circle(Vector2.ZERO, radius * 0.5, Color(1, 1, 1))

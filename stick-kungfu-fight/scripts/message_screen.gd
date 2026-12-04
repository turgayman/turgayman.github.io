extends Control
## Simple full screen message with buttons (game over, ending).

signal choice(id: String)

const Poses = preload("res://scripts/poses.gd")

var title_text := ""
var sub_text := ""
var title_color := Color(1.0, 0.85, 0.2)
var pose_name := "lying"
## Array of [id, label]
var options: Array = []
var time := 0.0
var font: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(_fit)
	font = ThemeDB.fallback_font
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	center.add_child(box)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 110)
	box.add_child(spacer)
	var first: Button = null
	for o in options:
		var id: String = o[0]
		var b := Game.make_button(str(o[1]), func() -> void: choice.emit(id))
		box.add_child(b)
		if first == null:
			first = b
	if first != null:
		first.grab_focus.call_deferred()


func _process(delta: float) -> void:
	time += delta
	queue_redraw()


func _draw() -> void:
	var vs := size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.05, 0.02, 0.03))
	for i in 30:
		var y := fmod(float(i) * 23.0 + time * 20.0, vs.y)
		draw_rect(Rect2(0.0, y, vs.x, 1.0), Color(0.3, 0.05, 0.05, 0.4))
	draw_string_outline(font, Vector2(0, 60), title_text, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 30, 8, Color(0.3, 0, 0))
	draw_string(font, Vector2(0, 60), title_text, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 30, title_color)
	draw_string(font, Vector2(0, 82), sub_text, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 12, Color(1, 1, 1))
	draw_string(font, Vector2(0, 100), "SCORE %07d" % Game.score, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 12, Color(1.0, 0.9, 0.5))
	draw_set_transform(Vector2(vs.x * 0.5, 150.0))
	Poses.draw_stickman(self, Poses.get_pose(pose_name), 1.0, 1.5, Color(0.95, 0.95, 0.95), 3.0, Color(0.9, 0.12, 0.12), time)
	draw_set_transform(Vector2.ZERO)


func _fit() -> void:
	size = get_viewport_rect().size

extends Control
## Simple full screen message with buttons (game over, ending).

signal choice(id: String)

const Poses = preload("res://scripts/poses.gd")
const Style = preload("res://scripts/style.gd")
const UI = preload("res://scripts/ui_style.gd")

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
	var n := 20
	for b in n:
		var k := float(b) / float(n - 1)
		draw_rect(Rect2(0.0, vs.y * float(b) / float(n), vs.x, vs.y / float(n) + 1.0), Color(0.015, 0.02, 0.045).lerp(Color(0.13, 0.18, 0.24), k))
	for i in 40:
		var y := vs.y - fposmod(time * (6.0 + float(i % 7) * 2.0) + float(i) * 37.0, vs.y + 10.0)
		var x := fposmod(float(i) * 53.0 + sin(time * 0.6 + float(i)) * 14.0, vs.x)
		draw_circle(Vector2(x, y), 1.1, Color(0.7, 0.85, 1.0, 0.4 * (0.5 + 0.5 * sin(time * 2.0 + float(i)))))
	UI.text(self, font, Vector2(0, 60), title_text, 30, title_color, "shadow", HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	UI.text(self, font, Vector2(0, 82), sub_text, 12, Color(0.86, 0.91, 0.97), "shadow", HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	UI.text(self, font, Vector2(0, 100), "SCORE %07d" % Game.score, 12, Color(1.0, 0.72, 0.42), "shadow", HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	draw_line(Vector2(0.0, 150.5), Vector2(vs.x, 150.5), Color(0.42, 0.52, 0.62, 0.6), 1.0)
	draw_set_transform(Vector2(vs.x * 0.5, 150.0))
	Style.draw_fighter(self, Poses.get_pose(pose_name), 1.0, 1.5, "shadow", Color(0.03, 0.03, 0.045), Color(0.85, 0.12, 0.12), time, 1.0, false, Color(0.45, 0.95, 1.0))
	draw_set_transform(Vector2.ZERO)

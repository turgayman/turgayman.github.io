extends Node2D
## Contact sheet of every Monster Builder boss (capture mode --only=monsters).

const Defs = preload("res://scripts/boss_defs.gd")
const Art = preload("res://scripts/monster_art.gd")

var pose_kind := "idle"
var ids: Array = []
var arts: Array = []
var t := 0.0


func _ready() -> void:
	for id in Defs.TOWER:
		var d: Dictionary = Defs.DEFS[id]
		if d.has("classic"):
			continue
		ids.append(id)
		arts.append(Art.new(d["look"]))


func _process(dt: float) -> void:
	t += dt
	queue_redraw()


func _draw() -> void:
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.62, 0.78, 0.9))
	var cols := 7
	var cw := vs.x / cols
	var ch := vs.y / 4.0
	for i in ids.size():
		var cx := (i % cols + 0.5) * cw
		var cy := (i / cols + 1) * ch - 22.0
		draw_rect(Rect2(cx - cw * 0.5, cy, cw, 22), Color(0.35, 0.5, 0.3))
		var a = arts[i]
		var k := minf(1.0, (ch - 40.0) / (a.height() + 40.0))
		var p := {"t": t}
		match pose_kind:
			"roar":
				p = {"t": t, "face": "roar", "arm_l": 1.6, "arm_r": 1.6, "sq": Vector2(1.06, 0.95), "rage": 1.0}
			"tired":
				p = {"t": t, "face": "dizzy", "sit": 1.0, "sq": Vector2(1.1, 0.9)}
			"walk":
				p = {"t": t, "walk": t * 8.0, "walk_amp": 0.45, "arm_l": 0.3, "arm_r": 0.3, "face": "hurt", "wing": t * 12.0}
			"ball":
				p = {"t": t, "ball": true, "spin": t * 5.0}
		a.draw(self, Vector2(cx, cy), p, Vector2(1, 0), k)
		draw_string(Game.font_ui, Vector2(cx - cw * 0.5 + 4, cy + 18), Defs.DEFS[ids[i]]["name"], HORIZONTAL_ALIGNMENT_CENTER, cw - 8, 15, Color.WHITE)

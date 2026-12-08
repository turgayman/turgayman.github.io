extends Node2D
## The Boss Tower: 32 floors, one boss each, opened one after another. Every card shows the
## boss itself; beaten floors get a seal, the next one glows.

const UI = preload("res://scripts/ui.gd")
const Defs = preload("res://scripts/boss_defs.gd")
const Art = preload("res://scripts/monster_art.gd")
const BossArt = preload("res://scripts/boss_art.gd")
const BackgroundScript = preload("res://scripts/background.gd")

var _bg
var _t := 0.0
var _cards: Array = []
var _arts := {}


func _ready() -> void:
	var bl := CanvasLayer.new()
	bl.layer = -10
	add_child(bl)
	_bg = BackgroundScript.new()
	_bg.scene = "mushrooms"
	_bg.ground = "dirt"
	_bg.tint = Color(0.55, 0.45, 0.7)
	_bg.level_h = 720.0
	bl.add_child(_bg)

	var ui := CanvasLayer.new()
	add_child(ui)
	var root := MarginContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		root.add_theme_constant_override("margin_" + side, 24)
	root.add_theme_constant_override("margin_top", 18)
	root.add_theme_constant_override("margin_bottom", 14)
	ui.add_child(root)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	root.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	v.add_child(top)
	var back := UI.button("‹ Geri", UI.CREAM, 28, 150)
	back.pressed.connect(func(): Game.main.show_title())
	top.add_child(back)
	var hdr := VBoxContainer.new()
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_constant_override("separation", -6)
	top.add_child(hdr)
	hdr.add_child(UI.label("BOSS KULESİ", 50, Color(1.0, 0.85, 0.35)))
	var done := Game.tower_cleared()
	hdr.add_child(UI.label("%d / %d kat  ·  Her katta bir boss. Yorulunca kafasına zıpla!" % [done, Defs.TOWER.size()], 22, Color.WHITE, false))

	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(center)
	center.add_child(grid)
	var focus: Button = null
	for i in Defs.TOWER.size():
		var b := _card(i, done)
		grid.add_child(b)
		if not b.disabled:
			focus = b
	if focus != null:
		focus.call_deferred("grab_focus")
	Sfx.music("w4")


func _card(i: int, done: int) -> Button:
	var id: String = Defs.TOWER[i]
	var d := Defs.get_def(id)
	var open := i <= done or Game.capture_dir != ""
	var beaten := i < done
	var col := Color(0.32, 0.26, 0.42)
	if beaten:
		col = Color(0.36, 0.62, 0.42)
	elif open:
		col = Color(0.92, 0.38, 0.36)
	var b := UI.button("", col if open else Color(0.25, 0.23, 0.3), 20, 142)
	b.custom_minimum_size = Vector2(142, 128)
	b.disabled = not open
	var art := Control.new()
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(func(): _draw_card(art, i, id, d, open, beaten))
	b.add_child(art)
	_cards.append(art)
	var fl := i
	b.pressed.connect(func(): Game.main.play_tower(fl))
	return b


func _draw_card(c: Control, i: int, id: String, d: Dictionary, open: bool, beaten: bool) -> void:
	var s := c.size
	var feet := Vector2(s.x * 0.5, s.y - 30.0)
	var bob := sin(_t * 2.5 + float(i)) * 2.0 if open and not beaten else 0.0
	if d.has("classic"):
		_classic(c, String(d["classic"]), feet + Vector2(0, bob), open)
	else:
		if not _arts.has(id):
			_arts[id] = Art.new(d["look"])
		var a = _arts[id]
		var k := minf(0.42, 82.0 / (a.height() + 20.0))
		var p := {"t": _t, "face": "angry" if open else "angry", "alpha": 1.0 if open else 0.25}
		if open and not beaten:
			p["arm_l"] = 0.4 + 0.3 * sin(_t * 3.0)
			p["arm_r"] = p["arm_l"]
		a.draw(c, feet + Vector2(0, bob), p, Vector2.ZERO, k, false)
	# floor number and name
	var nm := String(d.get("name", "?")) if open else "?"
	c.draw_string(Game.font_title, Vector2(8, 24), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.9))
	c.draw_string_outline(Game.font_ui, Vector2(0, s.y - 8.0), nm, HORIZONTAL_ALIGNMENT_CENTER, s.x, 17, 5, UI.INK)
	c.draw_string(Game.font_ui, Vector2(0, s.y - 8.0), nm, HORIZONTAL_ALIGNMENT_CENTER, s.x, 17, Color.WHITE)
	if beaten:
		var sp := Vector2(s.x - 22.0, 22.0)
		c.draw_circle(sp, 15.0, UI.INK)
		c.draw_circle(sp, 12.0, UI.YELLOW)
		c.draw_polyline(PackedVector2Array([sp + Vector2(-6, 0), sp + Vector2(-1, 5), sp + Vector2(7, -5)]), UI.INK, 3.5, true)
	elif not open:
		c.draw_string(Game.font_title, Vector2(0, s.y * 0.55), "?", HORIZONTAL_ALIGNMENT_CENTER, s.x, 46, Color(1, 1, 1, 0.35))


## Small pictures of the four old guardians.
func _classic(c: Control, kind: String, feet: Vector2, open: bool) -> void:
	var a := 1.0 if open else 0.25
	var ink := Color(UI.INK, a)
	match kind:
		"worm":
			for k in 4:
				var p := feet + Vector2(-30.0 + float(k) * 16.0, -14.0 - sin(float(k) * 0.9) * 22.0)
				c.draw_circle(p, 19.0 - float(k) * 1.5, ink)
				c.draw_circle(p, 15.0 - float(k) * 1.5, Color(0.92, 0.66, 0.42, a))
			var h := feet + Vector2(34, -44)
			c.draw_circle(h, 25.0, ink)
			c.draw_circle(h, 21.0, Color(0.95, 0.7, 0.45, a))
			if open:
				BossArt.eyes(c, h + Vector2(0, -4), 9.0, 6.5, Vector2(-1, 0), "angry", _t)
		"bee":
			var b := feet + Vector2(0, -46)
			for sd: float in [-1.0, 1.0]:
				c.draw_circle(b + Vector2(sd * 14, -26), 16.0, Color(0.85, 0.95, 1.0, 0.8 * a))
			c.draw_circle(b, 33.0, ink)
			c.draw_circle(b, 29.0, Color(1.0, 0.82, 0.3, a))
			for x: float in [-8.0, 8.0]:
				c.draw_line(b + Vector2(x, -26), b + Vector2(x, 26), ink, 7.0)
			if open:
				BossArt.eyes(c, b + Vector2(-14, -6), 8.0, 6.0, Vector2(-1, 0), "angry", _t)
				BossArt.horns(c, b + Vector2(-12, -24), 26.0, Color(0.75, 0.92, 1.0))
		_:
			var col := Color(0.38, 0.85, 0.55, a) if kind == "slime" else Color(0.95, 0.42, 0.28, a)
			var pts := PackedVector2Array()
			for k in 17:
				var an := PI + PI * float(k) / 16.0
				pts.append(feet + Vector2(cos(an) * 44.0, sin(an) * 62.0))
			c.draw_colored_polygon(pts, col)
			var loop := pts.duplicate()
			loop.append(pts[0])
			c.draw_polyline(loop, ink, 4.0, true)
			c.draw_line(pts[0], pts[pts.size() - 1], ink, 4.0)
			if open:
				BossArt.eyes(c, feet + Vector2(0, -34), 14.0, 8.0, Vector2.ZERO, "angry", _t)
				BossArt.horns(c, feet + Vector2(0, -56), 40.0, Color(0.92, 0.88, 0.78))


func _process(dt: float) -> void:
	_t += dt
	_bg.cam = Vector2(_t * 30.0, 360.0)
	for c in _cards:
		c.queue_redraw()
	if Input.is_action_just_pressed("back") and not Game.is_changing():
		Game.main.show_title()

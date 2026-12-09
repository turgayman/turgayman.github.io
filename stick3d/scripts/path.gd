extends Node
## The Way (Yol): the hero's belt rank, today's three quests and the achievements.
## Finished quests and achievements are claimed here for gold; each claimed achievement
## and every star also raise the rank toward the black belt.

const ResultsScript = preload("res://scripts/results.gd")

var sel := 0
var _scroll := 0.0
var _scroll_to := 0.0
var _c: Control
var _t := 0.0
var _rows: Array[Rect2] = []
var _back_rect := Rect2()
var _msg := ""
var _msg_t := 0.0
var _pop := 0.0
var _drag_y := 0.0
var _dragged := 0.0
var _press_at := Vector2.INF
var _belt_was := -1


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.04, 0.05)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bg)
	_c = Control.new()
	_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_PASS
	_c.draw.connect(_draw_ui)
	_c.gui_input.connect(_on_gui)
	layer.add_child(_c)
	Sfx.music("title")
	_belt_was = Meta.belt_index()


## Rows: the three quests, then the achievements (ready ones first, then unfinished, then claimed).
func _entries() -> Array:
	var out: Array = []
	var qs := Meta.daily_quests()
	for i in qs.size():
		var q: Dictionary = qs[i]
		out.append({"quest": i, "name": q["text"], "desc": "Günlük görev", "prog": q["prog"], "n": q["n"],
			"gold": q["gold"], "claimed": q["claimed"]})
	var ready: Array = []
	var open: Array = []
	var done: Array = []
	for a in Meta.ACHIEVEMENTS:
		var e := {"ach": a, "name": a["name"], "desc": a["desc"], "prog": mini(Meta.stat(a["stat"]), int(a["n"])),
			"n": a["n"], "gold": a["gold"], "claimed": Meta.ach_claimed(a["id"])}
		if e["claimed"]:
			done.append(e)
		elif e["prog"] >= e["n"]:
			ready.append(e)
		else:
			open.append(e)
	return out + ready + open + done


func _process(dt: float) -> void:
	_t += dt
	_msg_t = maxf(0.0, _msg_t - dt)
	_pop = maxf(0.0, _pop - dt * 2.0)
	_scroll = lerpf(_scroll, _scroll_to, 1.0 - exp(-dt * 14.0))
	_c.queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if Game.is_changing():
		return
	if e.is_action_pressed("up", true):
		_set_sel(sel - 1)
	elif e.is_action_pressed("down", true):
		_set_sel(sel + 1)
	elif e.is_action_pressed("accept") or e.is_action_pressed("attack"):
		_claim(sel)
	elif e.is_action_pressed("back") or e.is_action_pressed("pause"):
		_leave()


func _leave() -> void:
	Sfx.play("ui_select", -8.0, 0.8)
	Game.main.show_title()


func _set_sel(i: int) -> void:
	var n := _entries().size()
	i = clampi(i, 0, n - 1)
	if i != sel:
		sel = i
		Sfx.play("ui_move", -6.0)
		# keep the chosen row in view
		var rh := 74.0
		var view := _c.size.y - 230.0
		var top := float(sel) * rh
		if top - _scroll_to < 0.0:
			_scroll_to = top
		elif top + rh - _scroll_to > view:
			_scroll_to = top + rh - view


func _claim(i: int) -> void:
	var es := _entries()
	if i < 0 or i >= es.size():
		return
	var e: Dictionary = es[i]
	if e["claimed"]:
		_say("Ödül zaten alındı")
		Sfx.play("ui_move", -6.0, 0.7)
		return
	if e["prog"] < e["n"]:
		_say("Henüz tamamlanmadı: %d / %d" % [e["prog"], e["n"]])
		Sfx.play("clash", -10.0, 0.7)
		return
	var g := 0
	if e.has("quest"):
		g = Meta.claim_quest(int(e["quest"]))
	else:
		g = Meta.claim_ach(e["ach"])
	if g > 0:
		_pop = 1.0
		Sfx.play("coin", -2.0, 1.0)
		Sfx.play("gong", -8.0, 1.3)
		var b := Meta.belt_index()
		if b > _belt_was:
			_belt_was = b
			_say("YENİ KUŞAK: " + String(Meta.belt()["name"]) + "!")
			Sfx.play("gong", -2.0, 0.9)
		else:
			_say("+%d altın" % g)


func _say(s: String) -> void:
	_msg = s
	_msg_t = 2.4


func _on_gui(e: InputEvent) -> void:
	if e is InputEventScreenDrag or (e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0):
		var dy: float = e.relative.y
		_dragged += absf(dy)
		_scroll_to = clampf(_scroll_to - dy, 0.0, _max_scroll())
		_scroll = _scroll_to
		return
	var down: bool = (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) or e is InputEventScreenTouch
	if e is InputEventMouseButton and e.pressed and (e.button_index == MOUSE_BUTTON_WHEEL_DOWN or e.button_index == MOUSE_BUTTON_WHEEL_UP):
		_scroll_to = clampf(_scroll_to + (60.0 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -60.0), 0.0, _max_scroll())
		return
	if not down:
		return
	if e.pressed:
		_press_at = e.position
		_dragged = 0.0
		return
	if _dragged > 14.0 or _press_at == Vector2.INF:
		return
	var p: Vector2 = e.position
	_press_at = Vector2.INF
	if _back_rect.has_point(p):
		_leave()
		return
	for i in _rows.size():
		if _rows[i].has_point(p):
			if i == sel:
				_claim(i)
			else:
				sel = i
				Sfx.play("ui_move", -6.0)
			return


func _max_scroll() -> float:
	return maxf(0.0, float(_entries().size()) * 74.0 - (_c.size.y - 230.0))


func _txt(p: Vector2, s: String, size: int, col: Color, font: Font, center: bool = false, outline: int = 5) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var q := p - Vector2(w * 0.5 if center else 0.0, 0)
	if outline > 0:
		_c.draw_string_outline(font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, col.a * 0.7))
	_c.draw_string(font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _txt_w(s: String, size: int, font: Font) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## A cloth belt tied in a knot, with its two tails hanging.
func _draw_belt(c: Vector2, w: float, col: Color) -> void:
	var edge := col.darkened(0.45)
	var h := w * 0.14
	_c.draw_rect(Rect2(c.x - w * 0.5, c.y - h * 0.5, w, h), edge)
	_c.draw_rect(Rect2(c.x - w * 0.5 + 3, c.y - h * 0.5 + 3, w - 6, h - 6), col)
	for s in [-1.0, 1.0]:
		var tail := PackedVector2Array([c + Vector2(s * h * 0.3, 0), c + Vector2(s * h * 1.9, h * 2.8 + sin(_t * 2.0 + s) * 3.0),
			c + Vector2(s * h * 1.1, h * 3.0 + sin(_t * 2.0 + s) * 3.0), c + Vector2(-s * h * 0.1, h * 0.4)])
		_c.draw_colored_polygon(tail, edge)
		var inner := PackedVector2Array()
		for v in tail:
			inner.append(c + (v - c) * 0.88 + Vector2(0, 2))
		_c.draw_colored_polygon(inner, col)
	_c.draw_circle(c, h * 0.75, edge)
	_c.draw_circle(c, h * 0.6, col)


func _draw_ui() -> void:
	var vs := _c.size
	# --- the belt panel
	var lx := vs.x * 0.2
	_txt(Vector2(lx, 70), "YOL", 50, Color(0.96, 0.93, 0.86), Game.font_title, true, 8)
	_c.draw_rect(Rect2(lx - 60, 84, 120, 5), Color(0.62, 0.05, 0.05, 0.9))
	var b := Meta.belt()
	var bi := Meta.belt_index()
	_draw_belt(Vector2(lx, vs.y * 0.38), minf(300.0, vs.x * 0.3), b["col"])
	_txt(Vector2(lx, vs.y * 0.58), String(b["name"]), 34, Color(1.0, 0.92, 0.75), Game.font_title, true, 6)
	var pts := Meta.rank_points()
	var bw := minf(300.0, vs.x * 0.3)
	var by := vs.y * 0.64
	_c.draw_rect(Rect2(lx - bw * 0.5, by, bw, 12), Color(1, 1, 1, 0.1))
	_c.draw_rect(Rect2(lx - bw * 0.5, by, bw * Meta.belt_progress(), 12), Color(0.85, 0.15, 0.1))
	var next := "en yüksek rütbe" if bi >= Meta.BELTS.size() - 1 else "%d / %d puan → %s" % [pts, Meta.BELTS[bi + 1]["pts"], Meta.BELTS[bi + 1]["name"]]
	_txt(Vector2(lx, by + 40), next, 18, Color(0.75, 0.72, 0.68), Game.font_ui, true, 0)
	_txt(Vector2(lx, by + 76), "Yıldız ×10  ·  Başarım ×15  ·  Düşman ×0.1  ·  Usta ×10", 15, Color(0.55, 0.55, 0.55), Game.font_ui, true, 0)
	# belts ladder
	var n := Meta.BELTS.size()
	for i in n:
		var px := lx - bw * 0.5 + bw * (float(i) + 0.5) / float(n)
		var bc: Color = Meta.BELTS[i]["col"]
		_c.draw_rect(Rect2(px - 14, by + 100, 28, 10), bc if i <= bi else Color(bc, 0.2))
		if i == bi:
			_c.draw_rect(Rect2(px - 16, by + 98, 32, 14), Color(1, 1, 1, 0.8), false, 2.0)
	# --- quests and achievements
	var x0 := vs.x * 0.42
	var w := vs.x - x0 - 30.0
	_txt(Vector2(x0, 70), "GÖREVLER VE BAŞARIMLAR", 34, Color(0.96, 0.93, 0.86), Game.font_title, false, 6)
	var gs := str(Meta.gold())
	var gx := vs.x - 40.0
	_c.draw_circle(Vector2(gx, 56), 15, Color(1.0, 0.75, 0.2))
	_c.draw_circle(Vector2(gx, 56), 10, Color(0.85, 0.55, 0.1))
	_txt(Vector2(gx - 24 - _txt_w(gs, 28, Game.font_title), 66), gs, 28, Color(1.0, 0.9, 0.6), Game.font_title)
	_back_rect = Rect2(14, 14, 64, 64)
	_c.draw_circle(_back_rect.get_center(), 26, Color(0, 0, 0, 0.5))
	_c.draw_arc(_back_rect.get_center(), 26, 0, TAU, 32, Color(1, 1, 1, 0.4), 2.0, true)
	var bc2 := _back_rect.get_center()
	_c.draw_polyline(PackedVector2Array([bc2 + Vector2(6, -11), bc2 + Vector2(-6, 0), bc2 + Vector2(6, 11)]), Color(1, 1, 1, 0.85), 3.0, true)
	_rows.clear()
	var es := _entries()
	var top := 120.0
	var bottom := vs.y - 90.0
	var rh := 74.0
	for i in es.size():
		var e: Dictionary = es[i]
		var y := top + float(i) * rh - _scroll
		var r := Rect2(x0, y, w, rh - 8.0)
		_rows.append(r if y > top - rh * 0.5 and y + rh < bottom + rh * 0.5 else Rect2())
		if y < top - rh + 8.0 or y > bottom:
			continue
		var fade := clampf(minf((y - top + rh) / rh, (bottom - y) / rh), 0.0, 1.0)
		var on := i == sel
		var ready: bool = not e["claimed"] and e["prog"] >= e["n"]
		var base := Color(1, 1, 1, (0.1 + _pop * 0.1) if on else 0.035)
		if ready:
			base = Color(1.0, 0.75, 0.25, 0.16 + 0.06 * sin(_t * 5.0))
		_c.draw_rect(r, Color(base, base.a * fade))
		if on:
			_c.draw_rect(Rect2(r.position, Vector2(5, r.size.y)), Color(0.85, 0.15, 0.1, fade))
		if e.has("quest"):
			_c.draw_rect(Rect2(r.position.x + 14, r.position.y + 10, 4, r.size.y - 20), Color(0.95, 0.6, 0.2, fade))
		var cy := r.position.y + r.size.y * 0.5
		var nc := Color(0.96, 0.93, 0.86, fade) if not e["claimed"] else Color(0.6, 0.6, 0.58, fade)
		_txt(Vector2(r.position.x + 28, cy - 4), String(e["name"]), 24, nc, Game.font_title, false, 4)
		_txt(Vector2(r.position.x + 28, cy + 21), String(e["desc"]), 15, Color(0.65, 0.65, 0.62, fade), Game.font_ui, false, 0)
		# progress bar
		var pw := 160.0
		var px := r.end.x - pw - 150.0
		var k := clampf(float(e["prog"]) / float(e["n"]), 0.0, 1.0)
		_c.draw_rect(Rect2(px, cy - 4, pw, 8), Color(1, 1, 1, 0.1 * fade))
		_c.draw_rect(Rect2(px, cy - 4, pw * k, 8), Color(0.85, 0.2, 0.12, fade) if k < 1.0 else Color(0.95, 0.7, 0.25, fade))
		_txt(Vector2(px + pw * 0.5, cy - 10), "%d / %d" % [e["prog"], e["n"]], 14, Color(0.75, 0.75, 0.72, fade), Game.font_ui, true, 0)
		# reward
		var right := "ALINDI" if e["claimed"] else str(e["gold"])
		var rc := Color(0.6, 0.9, 0.6, fade) if e["claimed"] else Color(1.0, 0.85, 0.45, fade)
		var rx := r.end.x - 20.0 - _txt_w(right, 24, Game.font_title)
		if not e["claimed"]:
			_c.draw_circle(Vector2(rx - 18, cy - 1), 10, Color(1.0, 0.75, 0.2, fade))
			_c.draw_circle(Vector2(rx - 18, cy - 1), 6, Color(0.85, 0.55, 0.1, fade))
		_txt(Vector2(rx, cy + 9), right, 24, rc, Game.font_title, false, 4)
	if _msg_t > 0.0:
		var a := clampf(_msg_t / 0.4, 0.0, 1.0)
		_txt(Vector2(x0 + w * 0.5, vs.y - 40), _msg, 24, Color(1.0, 0.9, 0.6, a), Game.font_ui, true)
	elif not Game.touch_enabled:
		_txt(Vector2(x0 + w * 0.5, vs.y - 40), "Yukarı / Aşağı: seç   ·   Enter: ödülü al   ·   Esc: geri", 16, Color(0.6, 0.6, 0.6), Game.font_ui, true, 0)
	else:
		_txt(Vector2(x0 + w * 0.5, vs.y - 40), "Kaydır · seçmek için dokun · almak için tekrar dokun", 16, Color(0.6, 0.6, 0.6), Game.font_ui, true, 0)

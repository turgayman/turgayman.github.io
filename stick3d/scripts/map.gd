extends Node
## The Saga Map: a painted night scroll. Five chapters along an ink road over mountain ridges;
## cleared ones carry their stars, the next one glows, the rest wait behind a seal.
## Left / right to choose, accept to fight; tap a seal on touch screens.

const StageData = preload("res://scripts/stage_data.gd")
const MenuScript = preload("res://scripts/ui_menu.gd")
const ResultsScript = preload("res://scripts/results.gd")

var _c: Control
var _menu
var _t := 0.0
var sel := 0
var _nodes: Array[Vector2] = []
var _sel_anim := 0.0
var _rng := RandomNumberGenerator.new()
var _stars_bg: Array = []
var _go_t := -1.0


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_c = Control.new()
	_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_PASS
	_c.draw.connect(_draw_map)
	_c.gui_input.connect(_on_gui)
	layer.add_child(_c)
	_menu = MenuScript.new()
	_menu.anchor_left = 0.84
	_menu.anchor_right = 0.84
	_menu.anchor_top = 0.76
	_menu.anchor_bottom = 0.76
	_menu.font_size = 28
	_menu.line_h = 48.0
	_menu.set_items(["SAVAŞ", "HAYATTA KALMA", "DOJO", "GERİ"])
	_menu.chosen.connect(_on_menu)
	_menu.back.connect(func() -> void: Game.main.show_title())
	layer.add_child(_menu)
	_rng.seed = 7
	for i in 90:
		_stars_bg.append(Vector3(_rng.randf(), _rng.randf() * 0.55, _rng.randf_range(0.6, 2.0)))
	# start on the furthest chapter that is open
	for i in StageData.CHAPTERS.size():
		if _open(i):
			sel = i
	Sfx.music("title")


func _stage_of(i: int) -> int:
	return int(StageData.CHAPTERS[i]["stage"])


func _open(i: int) -> bool:
	var s := _stage_of(i)
	return s >= 0 and Game.stage_unlocked(s)


func _unhandled_input(e: InputEvent) -> void:
	if _go_t >= 0.0:
		return
	if e.is_action_pressed("left", true):
		_select(sel - 1)
	elif e.is_action_pressed("right", true):
		_select(sel + 1)


func _select(i: int) -> void:
	var n := StageData.CHAPTERS.size()
	i = clampi(i, 0, n - 1)
	if i != sel:
		sel = i
		_sel_anim = 1.0
		Sfx.play("ui_move", -6.0)


func _on_gui(e: InputEvent) -> void:
	if _go_t >= 0.0:
		return
	if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
		for i in _nodes.size():
			if _nodes[i].distance_to(e.position) < 52.0:
				if i == sel and _open(i):
					_fight()
				else:
					_select(i)
				return


func _on_menu(i: int) -> void:
	match i:
		0:
			_fight()
		1:
			_survive()
		2:
			Game.main.show_dojo()
		3:
			Game.main.show_title()


func _fight() -> void:
	if _go_t >= 0.0:
		return
	if not _open(sel):
		Sfx.play("clash", -10.0, 0.7)
		_sel_anim = 1.0
		return
	_go_t = 0.0
	_menu.enabled = false
	Sfx.play("gong", -4.0, 1.1)
	Sfx.play("swing_heavy", -4.0, 0.8)
	get_tree().create_timer(0.45).timeout.connect(func() -> void: Game.main.start_stage(_stage_of(sel)))


## Endless waves in the setting of the chosen chapter (any chapter already reached).
func _survive() -> void:
	if _go_t >= 0.0:
		return
	if not _open(sel):
		Sfx.play("clash", -10.0, 0.7)
		_sel_anim = 1.0
		return
	_go_t = 0.0
	_menu.enabled = false
	Sfx.play("gong", -4.0, 0.9)
	get_tree().create_timer(0.45).timeout.connect(func() -> void: Game.main.start_survival(_stage_of(sel)))


func _process(dt: float) -> void:
	_t += dt
	_sel_anim = maxf(0.0, _sel_anim - dt * 3.0)
	if _go_t >= 0.0:
		_go_t += dt
	_c.queue_redraw()


func _txt(p: Vector2, s: String, size: int, col: Color, font: Font, center: bool = true, outline: int = 6) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var q := p - Vector2(w * 0.5 if center else 0.0, 0)
	if outline > 0:
		_c.draw_string_outline(font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, col.a * 0.7))
	_c.draw_string(font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _ridge(vs: Vector2, base_y: float, amp: float, freq: float, seed_v: float, col: Color) -> void:
	var pts := PackedVector2Array()
	pts.append(Vector2(0, vs.y))
	var n := 60
	for i in n + 1:
		var u := float(i) / float(n)
		var y := base_y - absf(sin(u * freq + seed_v)) * amp - sin(u * freq * 2.7 + seed_v * 3.0) * amp * 0.25
		pts.append(Vector2(u * vs.x, y))
	pts.append(Vector2(vs.x, vs.y))
	_c.draw_colored_polygon(pts, col)


func _draw_map() -> void:
	var vs := _c.size
	# night sky wash, deep at the top
	var steps := 24
	for i in steps:
		var k := float(i) / float(steps)
		var col := Color(0.03, 0.035, 0.07).lerp(Color(0.16, 0.12, 0.16), k)
		_c.draw_rect(Rect2(0, vs.y * k, vs.x, vs.y / steps + 1.0), col)
	for s in _stars_bg:
		var tw: float = 0.5 + 0.5 * sin(_t * s.z * 1.7 + s.x * 40.0)
		_c.draw_circle(Vector2(s.x * vs.x, s.y * vs.y), s.z * 0.8, Color(1, 1, 1, 0.25 + tw * 0.5))
	# the moon
	var mc := Vector2(vs.x * 0.64, vs.y * 0.24)
	_c.draw_circle(mc, 90.0, Color(1.0, 0.95, 0.85, 0.06))
	_c.draw_circle(mc, 62.0, Color(1.0, 0.95, 0.85, 0.1))
	_c.draw_circle(mc, 44.0, Color(0.98, 0.94, 0.86))
	# mountain ridges, far to near
	_ridge(vs, vs.y * 0.52, 120.0, 5.0, 0.3, Color(0.1, 0.1, 0.15))
	_ridge(vs, vs.y * 0.66, 90.0, 7.0, 1.7, Color(0.07, 0.07, 0.1))
	_ridge(vs, vs.y * 0.84, 70.0, 9.0, 2.9, Color(0.04, 0.04, 0.06))
	# mist band
	for i in 6:
		_c.draw_rect(Rect2(0, vs.y * (0.55 + i * 0.012), vs.x, 10), Color(0.8, 0.8, 0.9, 0.025))
	# title brush
	_c.draw_rect(Rect2(0, 24, vs.x * 0.46, 64), Color(0, 0, 0, 0.45))
	_c.draw_rect(Rect2(0, 92, vs.x * 0.3, 5), Color(0.62, 0.05, 0.05, 0.9))
	_txt(Vector2(40, 72), "DESTAN HARİTASI", 44, Color(0.96, 0.93, 0.86), Game.font_title, false, 8)
	# purse and stars
	var tot := Meta.total_stars()
	var max_st := 0
	for ch in StageData.CHAPTERS:
		if int(ch["stage"]) >= 0:
			max_st += 3
	var px := vs.x - 40.0
	var gs := str(Meta.gold())
	var gw := Game.font_title.get_string_size(gs, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	_c.draw_circle(Vector2(px - 6, 56), 15, Color(1.0, 0.75, 0.2))
	_c.draw_circle(Vector2(px - 6, 56), 10, Color(0.85, 0.55, 0.1))
	_txt(Vector2(px - 30 - gw, 66), gs, 28, Color(1.0, 0.9, 0.6), Game.font_title, false)
	var ss := "%d / %d" % [tot, max_st]
	var sw := Game.font_title.get_string_size(ss, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	var sx := px - 30 - gw - 50 - sw
	_c.draw_colored_polygon(ResultsScript.star_points(Vector2(sx - 22, 56), 16), Color(1.0, 0.8, 0.3))
	_txt(Vector2(sx, 66), ss, 28, Color(1.0, 0.9, 0.6), Game.font_title, false)
	# the road
	var n := StageData.CHAPTERS.size()
	_nodes.clear()
	for i in n:
		var u := (float(i) + 0.5) / float(n)
		_nodes.append(Vector2(vs.x * (0.08 + u * 0.84), vs.y * (0.5 + sin(float(i) * 1.9 + 0.6) * 0.09)))
	for i in n - 1:
		var a := _nodes[i]
		var b := _nodes[i + 1]
		var lit := _open(i + 1)
		var segs := 18
		for k in segs:
			if k % 2 == 1:
				continue
			var u0 := float(k) / segs
			var u1 := float(k + 1) / segs
			var p0 := a.lerp(b, u0) + Vector2(0, -sin(u0 * PI) * 40.0)
			var p1 := a.lerp(b, u1) + Vector2(0, -sin(u1 * PI) * 40.0)
			_c.draw_line(p0, p1, Color(0.95, 0.8, 0.5, 0.75) if lit else Color(0.5, 0.5, 0.55, 0.4), 4.0 if lit else 3.0, true)
	# chapter seals
	for i in n:
		var ch: Dictionary = StageData.CHAPTERS[i]
		var c := _nodes[i]
		var open := _open(i)
		var soon := _stage_of(i) < 0
		var on := i == sel
		var col: Color = ch["col"]
		var r := 38.0 + (8.0 if on else 0.0) + _sel_anim * (6.0 if on else 0.0)
		if on:
			var pulse := 0.5 + 0.5 * sin(_t * 4.0)
			_c.draw_circle(c, r + 20.0 + pulse * 8.0, Color(col, 0.12))
			_c.draw_arc(c, r + 10.0 + pulse * 4.0, 0.0, TAU, 48, Color(col, 0.7), 2.5, true)
		_c.draw_circle(c, r + 4.0, Color(0, 0, 0, 0.6))
		if open:
			_c.draw_circle(c, r, col.darkened(0.55))
			_c.draw_circle(c, r * 0.82, col.darkened(0.2))
		else:
			_c.draw_circle(c, r, Color(0.12, 0.12, 0.14))
		_txt(c + Vector2(0, 11), String(ch["num"]), 32, Color(1.0, 0.97, 0.9) if open else Color(0.45, 0.45, 0.5), Game.font_title, true, 4)
		if not open:
			# a red seal across the locked ones
			_c.draw_rect(Rect2(c + Vector2(r * 0.25, r * 0.2), Vector2(26, 26)), Color(0.65, 0.06, 0.06, 0.9))
			_txt(c + Vector2(r * 0.25 + 13, r * 0.2 + 20), "×", 22, Color(1, 0.9, 0.85), Game.font_title, true, 0)
		# stars under the seal, then the name
		if not soon:
			var st := Meta.stars_mask(_stage_of(i))
			for k in 3:
				var sc := c + Vector2((float(k) - 1.0) * 24.0, r + 26.0)
				var lit2 := (st & (1 << k)) != 0
				_c.draw_colored_polygon(ResultsScript.star_points(sc, 10.0), Color(1.0, 0.8, 0.3) if lit2 else Color(0.2, 0.2, 0.22))
		var nm := String(ch["name"])
		_txt(c + Vector2(0, r + 60.0), nm, 18 if on else 15, Color(0.95, 0.92, 0.85, 1.0 if on else 0.6), Game.font_ui, true, 5)
		if soon:
			_txt(c + Vector2(0, r + 32.0), "YAKINDA", 16, Color(0.75, 0.6, 0.45, 0.8), Game.font_title, true, 4)
	# the hero's mask hovers over the chosen seal
	var hc := _nodes[sel] + Vector2(0, -78.0 - abs(sin(_t * 3.0)) * 8.0)
	var mk: Dictionary = Meta.mask()
	_c.draw_circle(hc + Vector2(0, 3), 15.0, Color(0, 0, 0, 0.5))
	_c.draw_circle(hc, 14.0, mk["col"])
	_c.draw_line(hc + Vector2(-8, -2), hc + Vector2(-2, 1), mk["eye"], 3.0, true)
	_c.draw_line(hc + Vector2(8, -2), hc + Vector2(2, 1), mk["eye"], 3.0, true)
	_c.draw_line(hc + Vector2(-6, 13), hc + Vector2(-26, 22 + sin(_t * 6.0) * 4.0), Meta.scarf_color(), 4.0, true)
	# details of the chosen chapter
	var ch2: Dictionary = StageData.CHAPTERS[sel]
	var by := vs.y * 0.83
	_c.draw_rect(Rect2(0, by - 46, vs.x * 0.62, 132), Color(0, 0, 0, 0.5))
	_c.draw_rect(Rect2(0, by - 46, 6, 132), ch2["col"])
	_txt(Vector2(36, by - 8), "BÖLÜM " + String(ch2["num"]) + "  ·  " + String(ch2["name"]).to_upper(), 26, Color(0.96, 0.93, 0.86), Game.font_title, false)
	var line2 := "Usta: " + String(ch2["boss"])
	var s_idx := _stage_of(sel)
	if s_idx < 0:
		line2 += "      Ekibimiz bu bölümü hazırlıyor."
	elif not _open(sel):
		line2 += "      Önceki bölümü bitirince açılır."
	else:
		var bt := Game.best_time(s_idx)
		var par := float(StageData.STAGES[s_idx].get("par", 0.0))
		line2 += "      En iyi süre: " + (Game.fmt_time(bt) if bt > 0.0 else "—") + "   ·   Hedef: " + Game.fmt_time(par)
	_txt(Vector2(36, by + 28), line2, 18, Color(0.8, 0.8, 0.78), Game.font_ui, false, 4)
	if s_idx >= 0 and _open(sel):
		var best := Meta.stat("survival_best")
		_txt(Vector2(36, by + 60), "Yıldızlar: bitir · hiç ölme · hedef sürenin altında" + ("   ·   Hayatta Kalma rekoru: %d dalga" % best if best > 0 else ""), 16, Color(0.95, 0.75, 0.4, 0.8), Game.font_ui, false, 4)
	# this week's event: one chapter's yard pays double in Hayatta Kalma
	var ev := Meta.week_theme(StageData.CHAPTERS.size())
	if ev < _nodes.size():
		var ec := _nodes[ev] + Vector2(0, -64.0)
		var pulse := 0.6 + 0.4 * sin(_t * 4.0)
		_txt(ec + Vector2(0, -24.0 if ev == sel else 0.0), "HAFTALIK x%d" % Meta.EVENT_GOLD_K, 15, Color(1.0, 0.8, 0.3, pulse), Game.font_title, true, 5)
		if ev == sel and _open(sel):
			_txt(Vector2(vs.x * 0.62 - 20, by - 18), "Haftalık etkinlik: bu diyarda Hayatta Kalma altını x%d" % Meta.EVENT_GOLD_K, 16, Color(1.0, 0.8, 0.3), Game.font_ui, false, 4)
	if _go_t >= 0.0:
		_c.draw_rect(Rect2(Vector2.ZERO, vs), Color(1, 1, 1, clampf(_go_t / 0.45, 0.0, 1.0) * 0.6))

extends CanvasLayer
## In-level HUD: level badge, timer, death counter, bonus star slot, pause button and the
## level-name banner at the start.

const UI = preload("res://scripts/ui.gd")

var level
var _c: Control
var _t := 0.0
var _death_pop := 0.0
var _star_pop := 0.0
var _coin_pop := 0.0
var _pause_rect := Rect2()


func _ready() -> void:
	layer = 10
	_c = Control.new()
	_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_c.draw.connect(_draw_hud)
	add_child(_c)


func on_death() -> void:
	_death_pop = 1.0


func flash_star() -> void:
	_star_pop = 1.0


func on_coin() -> void:
	_coin_pop = 1.0


var _floats: Array = []  # [world pos, amount, age]
var _power_msg := ""
var _power_t := 0.0


## "+10" with a coin rising from a spot in the level.
func float_gold(at: Vector2, n: int) -> void:
	_floats.append([at, n, 0.0])


func on_power(pw: String) -> void:
	_power_msg = {"shield": "KALKAN! Bir darbe seni korur", "magnet": "MIKNATIS! Altınlar sana gelir",
		"x2": "ALTIN x2!", "shield_lost": "Kalkan kırıldı!"}.get(pw, "")
	_power_t = 2.0


func _process(dt: float) -> void:
	_t += dt
	_death_pop = maxf(0.0, _death_pop - dt * 3.0)
	_star_pop = maxf(0.0, _star_pop - dt * 2.0)
	_coin_pop = maxf(0.0, _coin_pop - dt * 4.0)
	_power_t = maxf(0.0, _power_t - dt)
	for f in _floats:
		f[2] = float(f[2]) + dt
	_floats = _floats.filter(func(f): return float(f[2]) < 1.3)
	_c.queue_redraw()


func _input(e: InputEvent) -> void:
	if level == null or level.state != "play":
		return
	var p := Vector2(-1, -1)
	if e is InputEventScreenTouch and e.pressed:
		p = e.position
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		p = e.position
	if p.x >= 0.0 and _pause_rect.grow(14.0).has_point(p):
		get_viewport().set_input_as_handled()
		level.open_pause()


func _draw_hud() -> void:
	var vs := _c.size
	var m := 22.0
	# level badge
	var name_s: String = level.data.get("name", "")
	var fw := Game.font_title.get_string_size(name_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	var iw := maxf(88.0, Game.font_title.get_string_size(level.level_id, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x + 30.0)
	UI.pill(_c, Rect2(m, m, iw + 24.0 + fw, 58), UI.CREAM)
	UI.pill(_c, Rect2(m, m, iw, 58), UI.YELLOW if level.mode != "tower" else UI.RED)
	UI.text(_c, Vector2(m, m + 41), level.level_id, 32, Color.WHITE, 1, iw)
	_c.draw_string(Game.font_title, Vector2(m + iw + 10.0, m + 40), name_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UI.INK)

	# coins picked up in this level
	if not level.coins.is_empty():
		var cr := Rect2(m, m + 70.0, 150, 50)
		var cp := 1.0 + _coin_pop * 0.12
		var crr := Rect2(cr.get_center() - cr.size * 0.5 * cp, cr.size * cp)
		UI.pill(_c, crr, UI.CREAM.lerp(UI.YELLOW, _coin_pop * 0.5))
		_c.draw_texture_rect(Game.tex("tiles/hud_coin"), Rect2(crr.position + Vector2(8, 5), Vector2(40, 40)), false)
		_c.draw_string(Game.font_title, Vector2(crr.position.x + 50, crr.position.y + 37),
			"%d" % level.coins_got, HORIZONTAL_ALIGNMENT_CENTER, crr.size.x - 58, 30, UI.INK)
		# power-ups from gift boxes
		var px := crr.end.x + 12.0
		for pw in [["shield", 1.0 if level.power_shield else 0.0, UI.BLUE], ["magnet", level.power_magnet / 14.0, UI.RED],
				["x2", level.power_x2 / 14.0, UI.YELLOW]]:
			var k: float = pw[1]
			if k <= 0.0:
				continue
			var pr := Rect2(px, crr.position.y, 50, 50)
			UI.pill(_c, pr, UI.CREAM)
			_c.draw_arc(pr.get_center(), 19.0, -PI * 0.5, -PI * 0.5 + TAU * k, 24, pw[2], 5.0, true)
			_draw_power_icon(String(pw[0]), pr.get_center())
			px += 58.0
	for f in _floats:
		var age: float = f[2]
		var sp: Vector2 = level.get_viewport().get_canvas_transform() * (f[0] as Vector2) + Vector2(0, -50.0 - age * 70.0)
		var a := clampf(1.3 - age, 0.0, 1.0)
		var s2 := "+%d" % int(f[1])
		_c.draw_texture_rect(Game.tex("coin/coin_gold"), Rect2(sp + Vector2(-44, -30), Vector2(36, 36)), false, Color(1, 1, 1, a))
		_c.draw_string_outline(Game.font_title, sp + Vector2(-4, 0), s2, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 8, Color(UI.INK, a))
		_c.draw_string(Game.font_title, sp + Vector2(-4, 0), s2, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(UI.YELLOW, a))
	if _power_t > 0.0 and _power_msg != "":
		var pk := clampf(minf((2.0 - _power_t) / 0.15, _power_t / 0.4), 0.0, 1.0)
		var pmw := Game.font_title.get_string_size(_power_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 56.0
		var pmr := Rect2(vs.x * 0.5 - pmw * 0.5, m + 140.0 - (1.0 - pk) * 40.0, pmw, 52)
		UI.pill(_c, pmr, Color(UI.PURPLE, pk))
		_c.draw_string(Game.font_title, Vector2(pmr.position.x, pmr.position.y + 37), _power_msg, HORIZONTAL_ALIGNMENT_CENTER, pmw, 30, Color(1, 1, 1, pk))

	# pause button
	_pause_rect = Rect2(vs.x - m - 62, m, 62, 58)
	UI.pill(_c, _pause_rect, UI.CREAM)
	var pc := _pause_rect.get_center()
	_c.draw_rect(Rect2(pc + Vector2(-12, -13), Vector2(8, 26)), UI.INK)
	_c.draw_rect(Rect2(pc + Vector2(4, -13), Vector2(8, 26)), UI.INK)

	# timer
	var tx := _pause_rect.position.x - 14.0
	var tw := 168.0
	var trect := Rect2(tx - tw, m, tw, 58)
	UI.pill(_c, trect, UI.CREAM)
	var ts: String = Game.fmt_time(level.time)
	var tcol := UI.INK
	if level.timer_running() and level.time <= float(level.data.get("par", 10.0)):
		tcol = Color(0.14, 0.55, 0.32)
	_c.draw_string(Game.font_title, Vector2(trect.position.x, m + 42), ts, HORIZONTAL_ALIGNMENT_CENTER, tw, 36, tcol)

	# deaths
	var dw := 132.0
	var drect := Rect2(trect.position.x - 14.0 - dw, m, dw, 58)
	var pop := 1.0 + _death_pop * 0.25
	var dc := drect.get_center()
	var dr := Rect2(dc - drect.size * 0.5 * pop, drect.size * pop)
	UI.pill(_c, dr, UI.CREAM.lerp(UI.RED, _death_pop * 0.6))
	_c.draw_texture_rect(Game.tex("tiles/hud_player_helmet_" + Game.skin()), Rect2(dr.position + Vector2(10, 9), Vector2(40, 40)), false)
	_c.draw_string(Game.font_title, Vector2(dr.position.x + 52, m + 42), str(level.deaths), HORIZONTAL_ALIGNMENT_CENTER, dr.size.x - 60, 34, UI.INK)

	# star slot
	if not level.stars.is_empty():
		var sr := Rect2(drect.position.x - 14.0 - 62, m, 62, 58)
		UI.pill(_c, sr, UI.CREAM)
		var got: bool = level._star_this_life
		var sp := 1.0 + _star_pop * 0.5
		var c := sr.get_center()
		_c.draw_texture_rect(Game.tex("tiles/star"), Rect2(c - Vector2(24, 24) * sp, Vector2(48, 48) * sp), false,
			Color(1, 1, 1, 1) if got else Color(0.3, 0.3, 0.4, 0.35))

	# checkpoint toast
	var ct: float = level.checkpoint_toast()
	if ct > 0.0:
		var ka := clampf(minf((1.6 - ct) / 0.15, ct / 0.4), 0.0, 1.0)
		var msg := "KONTROL NOKTASI!"
		var mw := Game.font_title.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x + 56.0
		var mr := Rect2(vs.x * 0.5 - mw * 0.5, m + 76.0 - (1.0 - ka) * 90.0, mw, 54)
		UI.pill(_c, mr, UI.GREEN)
		_c.draw_string(Game.font_title, Vector2(mr.position.x, mr.position.y + 39), msg, HORIZONTAL_ALIGNMENT_CENTER, mw, 32, Color.WHITE)

	# tip for this level
	var ht: float = level.hint_t
	if ht > 0.0 and level.state == "play":
		var hk := clampf(minf(ht / 0.4, 1.0), 0.0, 1.0)
		var hs: String = level.hint
		var hw := Game.font_ui.get_string_size(hs, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 60.0
		# up under the top bar, never across the middle of the screen where Blip runs
		var hr := Rect2(vs.x * 0.5 - hw * 0.5, m + 142.0, hw, 54)
		UI.pill(_c, hr, Color(UI.CREAM, hk))
		_c.draw_string(Game.font_ui, Vector2(hr.position.x, hr.position.y + 36), hs, HORIZONTAL_ALIGNMENT_CENTER, hw, 26, Color(UI.INK, hk))

	if level.boss != null:
		_draw_boss(vs, m)
	if level.mode == "endless":
		_draw_run(vs, m)

	# intro banner
	var it: float = level._intro_t
	if it > 0.0:
		var k := clampf(minf((1.6 - it) / 0.25, it / 0.35), 0.0, 1.0)
		var bh := 120.0 * k
		var cy := vs.y * 0.36
		_c.draw_rect(Rect2(0, cy - bh * 0.5 - 6.0, vs.x, bh + 12.0), Color(UI.INK, 0.9 * k))
		_c.draw_rect(Rect2(0, cy - bh * 0.5, vs.x, bh), Color(UI.YELLOW, 0.95 * k))
		if k > 0.6:
			var wname: String = level.world["name"]
			UI.text(_c, Vector2(0, cy - 8), "%s  ·  %s" % [wname, level.level_id], 26, Color(1, 1, 1, k), 1, vs.x, Game.font_ui)
			UI.text(_c, Vector2(0, cy + 42), name_s.to_upper(), 50, Color(1, 1, 1, k), 1, vs.x)


func _draw_boss(vs: Vector2, m: float) -> void:
	var b = level.boss
	var bi: float = level.boss_intro
	var total: float = b.intro_len()
	# health bar under the top row
	if bi <= 0.0 and b.state != "gone":
		var bw := minf(560.0, vs.x - 2.0 * m)
		var r := Rect2(vs.x * 0.5 - bw * 0.5, m + 74.0, bw, 50)
		UI.pill(_c, r, UI.CREAM)
		var nm: String = b.title
		_c.draw_string(Game.font_title, Vector2(r.position.x + 18, r.position.y + 35), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UI.RED.darkened(0.2))
		var nw := Game.font_title.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var bar := Rect2(r.position.x + 32.0 + nw, r.position.y + 13.0, r.size.x - nw - 50.0, 24.0)
		_c.draw_rect(bar, Color(UI.INK, 0.8))
		var inner := bar.grow(-4.0)
		var shown: float = level.boss_bar
		var real: float = b.health_frac()
		_c.draw_rect(Rect2(inner.position, Vector2(inner.size.x * shown, inner.size.y)), Color(1.0, 0.95, 0.7))
		_c.draw_rect(Rect2(inner.position, Vector2(inner.size.x * real, inner.size.y)), UI.RED.lerp(Color.WHITE, b.flash * 0.6))
		# one notch per hit
		for k in range(1, b.max_hp):
			var x := inner.position.x + inner.size.x * float(k) / float(b.max_hp)
			_c.draw_line(Vector2(x, inner.position.y), Vector2(x, inner.end.y), Color(UI.INK, 0.8), 3.0)
	# entrance: letterbox and the boss's name
	if bi > 0.0:
		var k := clampf(minf((total - bi) / 0.3, bi / 0.3), 0.0, 1.0)
		var lb := 84.0 * k
		_c.draw_rect(Rect2(0, 0, vs.x, lb), UI.INK)
		_c.draw_rect(Rect2(0, vs.y - lb, vs.x, lb), UI.INK)
		var nk := clampf((total - bi - 0.7) / 0.35, 0.0, 1.0) * clampf(bi / 0.3, 0.0, 1.0)
		if nk > 0.0:
			var cy := vs.y * 0.3
			var sc := 1.0 + (1.0 - nk) * 0.6
			var col := Color(1, 1, 1, nk)
			UI.text(_c, Vector2(0, cy - 30), "BOSS", int(30 * sc), Color(UI.RED.lightened(0.3), nk), 1, vs.x, Game.font_ui)
			UI.text(_c, Vector2(0, cy + 34), String(b.title), int(64 * sc), col, 1, vs.x)
			UI.text(_c, Vector2(0, cy + 78), String(b.subtitle), 26, Color(1, 1, 1, nk * 0.9), 1, vs.x, Game.font_ui)
	# victory banner
	var wt: float = level.boss_win_t
	if wt > 0.0:
		var k2 := clampf(minf((3.0 - wt) / 0.25, wt / 0.4), 0.0, 1.0)
		var bh := 104.0 * k2
		var cy2 := vs.y * 0.3
		_c.draw_rect(Rect2(0, cy2 - bh * 0.5 - 6.0, vs.x, bh + 12.0), Color(UI.INK, 0.9 * k2))
		_c.draw_rect(Rect2(0, cy2 - bh * 0.5, vs.x, bh), Color(UI.GREEN, 0.95 * k2))
		if k2 > 0.6:
			UI.text(_c, Vector2(0, cy2 + 20), "%s YENİLDİ!" % String(b.title), 50, Color(1, 1, 1, k2), 1, vs.x)


func _draw_run(vs: Vector2, m: float) -> void:
	var d: int = level.distance()
	var best := int(Meta._sg("runs", "endless_best", 0))
	var txt := "%d m" % d
	var w := 200.0
	var r := Rect2(vs.x * 0.5 - w * 0.5, m + 76.0, w, 58)
	UI.pill(_c, r, UI.CREAM.lerp(UI.PURPLE, 0.25 if d > best and best > 0 else 0.0))
	_c.draw_string(Game.font_title, Vector2(r.position.x, r.position.y + 42), txt, HORIZONTAL_ALIGNMENT_CENTER, w, 38, UI.PURPLE.darkened(0.2))
	if best > 0:
		_c.draw_string(Game.font_ui, Vector2(r.position.x, r.end.y + 26), "En iyi: %d m" % best, HORIZONTAL_ALIGNMENT_CENTER, w, 20, Color(UI.INK, 0.8))
	# the storm is close: red glow on the left edge
	var st = level.storm
	if st != null and level.state == "play":
		var gap: float = st.gap()
		var k := clampf(1.0 - (gap - 250.0) / 600.0, 0.0, 1.0)
		if k > 0.0:
			var pulse := 0.6 + 0.4 * sin(_t * 10.0)
			for i in 6:
				var a := k * pulse * 0.16 * (1.0 - float(i) / 6.0)
				_c.draw_rect(Rect2(float(i) * 22.0, 0, 22.0, vs.y), Color(0.9, 0.2, 0.4, a))
			var ec := Vector2(150, vs.y * 0.5)
			_c.draw_circle(ec, 38.0 * (0.9 + 0.1 * pulse), Color(UI.INK, k))
			_c.draw_circle(ec, 31.0 * (0.9 + 0.1 * pulse), Color(UI.RED, k))
			UI.text(_c, ec + Vector2(-40, 18), "!", 50, Color(1, 1, 1, k), 1, 80.0)


func _draw_power_icon(pw: String, c: Vector2) -> void:
	match pw:
		"shield":
			var pts := PackedVector2Array([c + Vector2(-11, -12), c + Vector2(11, -12), c + Vector2(11, 0), c + Vector2(0, 13), c + Vector2(-11, 0)])
			_c.draw_colored_polygon(pts, UI.BLUE)
			_c.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[4], pts[0]]), UI.INK, 3.0, true)
		"magnet":
			_c.draw_arc(c + Vector2(0, 2), 9.0, 0.0, PI, 12, UI.RED, 7.0)
			_c.draw_rect(Rect2(c + Vector2(-12.5, -10), Vector2(7, 12)), UI.RED)
			_c.draw_rect(Rect2(c + Vector2(5.5, -10), Vector2(7, 12)), UI.RED)
			_c.draw_rect(Rect2(c + Vector2(-12.5, -12), Vector2(7, 5)), Color.WHITE)
			_c.draw_rect(Rect2(c + Vector2(5.5, -12), Vector2(7, 5)), Color.WHITE)
		"x2":
			_c.draw_texture_rect(Game.tex("coin/coin_gold"), Rect2(c - Vector2(14, 14), Vector2(28, 28)), false)
			_c.draw_string(Game.font_title, c + Vector2(-2, 14), "2", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UI.INK)

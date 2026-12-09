extends CanvasLayer
## In-stage HUD: health masks, the chi bead string, boss bar, stage title banner, hint messages,
## hurt vignette and the pause button for touch screens.

signal pause_pressed

var player
var boss
var ally  # the other hero in Birlikte Hikâye
var ally_name := "ORTAK"
var ally_revive := -1.0  # 0..1 while the fallen partner comes back
var wave := 0  # Hayatta Kalma: the wave we are on (0 = none)
var best_wave := 0
var _c: Control
var _t := 0.0
var _hp_flash := 0.0
var _chi_flash := 0.0
var _hurt := 0.0
var _shown_hp := 5.0
var _boss_lag := 1.0
var _boss_alpha := 0.0
var _banner_t := -1.0
var _banner := ["", "", ""]
var _msg := ""
var _msg_t := 0.0
var _hp_pop := []  # per mask pop timer
var _prev_hp := -1
var _prev_chi := 0
var _chi_pop := []
var _gold_pop := 0.0
var _gold_show := -1.0


func _ready() -> void:
	layer = 10
	_c = Control.new()
	_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_c.draw.connect(_draw_hud)
	add_child(_c)
	for i in 12:
		_hp_pop.append(0.0)
	for i in 9:
		_chi_pop.append(0.0)


func flash_hp() -> void:
	_hp_flash = 1.0


func flash_chi() -> void:
	_chi_flash = 1.0


func gold_ping(_run: int) -> void:
	_gold_pop = 1.0


func hurt() -> void:
	_hurt = 1.0


func banner(num: String, title: String, sub: String) -> void:
	_banner = [num, title, sub]
	_banner_t = 0.0


func message(text: String, dur: float = 2.4) -> void:
	_msg = text
	_msg_t = dur


func _process(dt: float) -> void:
	_t += dt
	_hp_flash = maxf(0.0, _hp_flash - dt * 2.0)
	_chi_flash = maxf(0.0, _chi_flash - dt * 3.0)
	_hurt = maxf(0.0, _hurt - dt * 1.6)
	_msg_t = maxf(0.0, _msg_t - dt)
	if _banner_t >= 0.0:
		_banner_t += dt
		if _banner_t > 4.2:
			_banner_t = -1.0
	for i in _hp_pop.size():
		_hp_pop[i] = maxf(0.0, _hp_pop[i] - dt * 3.0)
	for i in _chi_pop.size():
		_chi_pop[i] = maxf(0.0, _chi_pop[i] - dt * 4.0)
	_gold_pop = maxf(0.0, _gold_pop - dt * 3.0)
	var gw := float(Meta.gold())
	_gold_show = gw if _gold_show < 0.0 else move_toward(_gold_show, gw, maxf(20.0, absf(gw - _gold_show) * 6.0) * dt)
	if player != null:
		if _prev_hp >= 0 and player.hp != _prev_hp:
			var lo := mini(player.hp, _prev_hp)
			var hi := maxi(player.hp, _prev_hp)
			for i in range(lo, hi):
				if i < _hp_pop.size():
					_hp_pop[i] = 1.0
		_prev_hp = player.hp
		if player.chi > _prev_chi:
			for i in range(_prev_chi, mini(player.chi, 9)):
				_chi_pop[i] = 1.0
		_prev_chi = player.chi
	if boss != null and is_instance_valid(boss):
		var k := float(boss.hp) / float(boss.max_hp)
		_boss_lag = move_toward(_boss_lag, k, dt * 0.35) if _boss_lag > k else k
		_boss_alpha = minf(1.0, _boss_alpha + dt * 2.0) if boss.alive else maxf(0.0, _boss_alpha - dt * 1.0)
	else:
		_boss_alpha = maxf(0.0, _boss_alpha - dt * 2.0)
	_c.queue_redraw()


# ---------------------------------------------------------------- drawing

func _text(pos: Vector2, s: String, size: int, col: Color, font: Font, center: bool = true, outline: int = 0) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := pos - Vector2(w * 0.5 if center else 0.0, 0)
	if outline > 0:
		_c.draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, col.a * 0.7))
	_c.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _mask(c: Vector2, full: bool, pop: float, scale_k: float) -> void:
	var s := 15.0 * scale_k * (1.0 + pop * 0.35)
	# the mask outline: an egg shape
	var pts := PackedVector2Array()
	for i in 24:
		var a := float(i) / 24.0 * TAU
		var r := Vector2(cos(a) * s * 0.82, sin(a) * s * (1.05 if sin(a) > 0.0 else 0.95))
		pts.append(c + r)
	if full:
		_c.draw_colored_polygon(pts, Color(0.94, 0.92, 0.87, 1.0).lerp(Color(1, 1, 1), pop))
		# eye slits, slanted like the hero's mask
		for sg in [-1.0, 1.0]:
			var e0 := c + Vector2(sg * s * 0.18, -s * 0.12)
			var e1 := c + Vector2(sg * s * 0.58, -s * 0.3)
			_c.draw_line(e0, e1, Color(0.05, 0.05, 0.07), s * 0.18, true)
		# little horns
		for sg2 in [-1.0, 1.0]:
			_c.draw_line(c + Vector2(sg2 * s * 0.45, -s * 0.85), c + Vector2(sg2 * s * 0.7, -s * 1.35), Color(0.94, 0.92, 0.87), s * 0.16, true)
	else:
		pts.append(pts[0])
		_c.draw_colored_polygon(pts, Color(0.02, 0.02, 0.03, 0.55))
		_c.draw_polyline(pts, Color(0.75, 0.75, 0.75, 0.45), 2.0, true)
	if pop > 0.0 and not full:
		_c.draw_circle(c, s * (1.0 + (1.0 - pop) * 1.5), Color(1.0, 0.3, 0.25, pop * 0.4))


func _draw_hud() -> void:
	var vs := _c.size
	var ui_k := 1.15 if Game.touch_enabled else 1.0
	# hurt vignette and low-health pulse
	var low: bool = player != null and player.alive and player.hp == 1
	var vig := _hurt * 0.55 + (0.18 + 0.1 * sin(_t * 5.0) if low else 0.0)
	if vig > 0.0:
		var steps := 10
		for i in steps:
			var k := float(i) / steps
			var w := 90.0 * (1.0 - k)
			var col := Color(0.6, 0.0, 0.02, vig * 0.12)
			_c.draw_rect(Rect2(0, 0, vs.x, w), col)
			_c.draw_rect(Rect2(0, vs.y - w, vs.x, w), col)
			_c.draw_rect(Rect2(0, 0, w, vs.y), col)
			_c.draw_rect(Rect2(vs.x - w, 0, w, vs.y), col)
	if player != null:
		# ink brush backdrop
		var base := Vector2(36, 44) * ui_k
		var bd := PackedVector2Array([Vector2(6, 10), Vector2(380 * ui_k, 14), Vector2(330 * ui_k, 52 * ui_k), Vector2(250 * ui_k, 96 * ui_k), Vector2(6, 100 * ui_k)])
		_c.draw_colored_polygon(bd, Color(0.0, 0.0, 0.0, 0.32))
		for i in player.max_hp:
			var c := base + Vector2(i * 38.0 * ui_k, 0)
			_mask(c, i < player.hp, _hp_pop[i] if i < _hp_pop.size() else 0.0, ui_k)
		if _hp_flash > 0.0:
			_c.draw_circle(base + Vector2(2 * 38.0 * ui_k, 0), 120.0 * (1.0 - _hp_flash) + 20.0, Color(1.0, 0.85, 0.5, _hp_flash * 0.25))
		# chi beads on a cord
		var cy := base.y + 42.0 * ui_k
		var x0 := base.x - 10.0
		var x1 := x0 + 9 * 24.0 * ui_k + 10.0
		_c.draw_line(Vector2(x0 - 6, cy), Vector2(x1, cy), Color(0.55, 0.1, 0.1, 0.8), 2.0, true)
		for i in 9:
			var gap := float(i / 3) * 8.0 * ui_k
			var bc := Vector2(x0 + 8.0 + i * 22.0 * ui_k + gap, cy)
			var on: bool = i < player.chi
			var r: float = 7.0 * ui_k * (1.0 + _chi_pop[i] * 0.6)
			var dpts := PackedVector2Array([bc + Vector2(0, -r * 1.25), bc + Vector2(r, 0), bc + Vector2(0, r * 1.25), bc + Vector2(-r, 0)])
			if on:
				var full: bool = player.chi >= 9
				var glow := Color(1.0, 0.85, 0.5, 0.25 + (0.25 * sin(_t * 6.0) if full else 0.0))
				_c.draw_circle(bc, r * 1.9, glow)
				_c.draw_colored_polygon(dpts, Color(1.0, 0.96, 0.85))
			else:
				dpts.append(dpts[0])
				_c.draw_colored_polygon(dpts, Color(0.03, 0.03, 0.04, 0.7))
				_c.draw_polyline(dpts, Color(0.7, 0.7, 0.7, 0.5 + _chi_flash * 0.5).lerp(Color(1, 0.3, 0.2), _chi_flash), 1.5, true)
		if player.chi >= 9 and player.hp < player.max_hp:
			_text(Vector2(x0, cy + 32.0 * ui_k), "Chi dolu: iyileşmek için CHİ'yi basılı tut", int(15 * ui_k), Color(1.0, 0.9, 0.65, 0.6 + 0.3 * sin(_t * 4.0)), Game.font_ui, false, 4)
	# the partner: a smaller row of masks under ours
	if ally != null and is_instance_valid(ally):
		var ay := 44.0 * ui_k + 104.0 * ui_k
		var ax := 36.0 * ui_k
		var acol: Color = (ally.look.get("scarf", Color(0.8, 0.2, 0.2)) as Color).lightened(0.15)
		_text(Vector2(ax - 18.0, ay + 6.0), ally_name, int(15 * ui_k), acol, Game.font_ui, false, 4)
		var nx := ax + Game.font_ui.get_string_size(ally_name, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * ui_k)).x + 4.0
		for i in ally.max_hp:
			_mask(Vector2(nx + i * 22.0 * ui_k, ay), i < ally.hp, 0.0, 0.55 * ui_k)
		if not ally.alive and ally_revive >= 0.0:
			var rc := Vector2(nx + ally.max_hp * 22.0 * ui_k + 18.0, ay)
			_c.draw_arc(rc, 11.0, -PI * 0.5, -PI * 0.5 + TAU * ally_revive, 24, Color(1.0, 0.85, 0.5), 3.0, true)
			_text(rc + Vector2(18, 6), "kalkıyor", int(14 * ui_k), Color(1.0, 0.85, 0.6, 0.8), Game.font_ui, false, 4)
	# survival: the wave counter, top centre
	if wave > 0:
		_text(Vector2(vs.x * 0.5, 52.0), "DALGA %d" % wave, 34, Color(0.96, 0.9, 0.8), Game.font_title, true, 8)
		if best_wave > 0:
			_text(Vector2(vs.x * 0.5, 78.0), "en iyi: %d" % best_wave, 16, Color(0.85, 0.8, 0.7, 0.75), Game.font_ui, true, 4)
	# boss bar
	if _boss_alpha > 0.0 and boss != null and is_instance_valid(boss):
		var a := _boss_alpha
		var w2 := minf(vs.x * 0.6, 760.0)
		var bx := vs.x * 0.5 - w2 * 0.5
		var by := vs.y - 46.0
		if Game.touch_enabled:
			by = 92.0
		_text(Vector2(vs.x * 0.5, by - 12.0), String(boss.boss_name), 26, Color(0.95, 0.9, 0.82, a), Game.font_title, true, 6)
		_c.draw_rect(Rect2(bx - 3, by - 3, w2 + 6, 14), Color(0, 0, 0, 0.7 * a))
		_c.draw_rect(Rect2(bx, by, w2 * _boss_lag, 8), Color(1.0, 0.9, 0.8, 0.85 * a))
		var k2 := float(boss.hp) / float(boss.max_hp)
		_c.draw_rect(Rect2(bx, by, w2 * k2, 8), Color(0.72, 0.08, 0.08, a))
		# end caps
		for ex in [bx - 10.0, bx + w2 + 10.0]:
			var dp := PackedVector2Array([Vector2(ex, by - 4), Vector2(ex + 6, by + 4), Vector2(ex, by + 12), Vector2(ex - 6, by + 4)])
			_c.draw_colored_polygon(dp, Color(0.85, 0.65, 0.3, a))
	# stage banner
	if _banner_t >= 0.0:
		var bt := _banner_t
		var ba := clampf(bt / 0.8, 0.0, 1.0) * clampf((4.2 - bt) / 1.0, 0.0, 1.0)
		var cy2 := vs.y * 0.36
		var lw := 360.0 * clampf(bt / 1.2, 0.0, 1.0)
		_c.draw_line(Vector2(vs.x * 0.5 - lw, cy2 + 16), Vector2(vs.x * 0.5 + lw, cy2 + 16), Color(0.9, 0.85, 0.75, ba * 0.6), 2.0, true)
		_text(Vector2(vs.x * 0.5, cy2 - 64), String(_banner[0]), 30, Color(0.8, 0.15, 0.12, ba), Game.font_title, true, 6)
		_text(Vector2(vs.x * 0.5, cy2), String(_banner[1]), 58, Color(0.96, 0.94, 0.88, ba), Game.font_title, true, 10)
		_text(Vector2(vs.x * 0.5, cy2 + 56), String(_banner[2]), 22, Color(0.85, 0.85, 0.85, ba * 0.9), Game.font_ui, true, 6)
	if _msg_t > 0.0:
		var ma := clampf(_msg_t / 0.5, 0.0, 1.0)
		_text(Vector2(vs.x * 0.5, vs.y * 0.24), _msg, 26, Color(1.0, 0.92, 0.75, ma), Game.font_ui, true, 8)
	# the purse: gold counts up as coins fly in
	if player != null:
		var gx := vs.x - (120.0 if Game.touch_enabled else 40.0)
		var gc := Vector2(gx, 46.0)
		var pr := 15.0 * (1.0 + _gold_pop * 0.35)
		_c.draw_circle(gc, pr + 3.0, Color(0, 0, 0, 0.4))
		_c.draw_circle(gc, pr, Color(1.0, 0.75, 0.2))
		_c.draw_circle(gc, pr * 0.66, Color(0.85, 0.55, 0.1))
		_c.draw_rect(Rect2(gc.x - pr * 0.2, gc.y - pr * 0.2, pr * 0.4, pr * 0.4), Color(1.0, 0.85, 0.4))
		if _gold_pop > 0.0:
			_c.draw_circle(gc, pr * (1.6 + (1.0 - _gold_pop)), Color(1.0, 0.8, 0.3, _gold_pop * 0.3))
		var gs := str(int(round(_gold_show)))
		var fw := Game.font_title.get_string_size(gs, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		_text(Vector2(gc.x - pr - 12.0 - fw, gc.y + 10.0), gs, 28, Color(1.0, 0.9, 0.6).lerp(Color.WHITE, _gold_pop), Game.font_title, false, 6)
	# pause button for touch
	if Game.touch_enabled:
		var pc := Vector2(vs.x - 50, 46)
		_c.draw_circle(pc, 26, Color(0, 0, 0, 0.35))
		_c.draw_arc(pc, 26, 0, TAU, 32, Color(1, 1, 1, 0.4), 2.0, true)
		_c.draw_rect(Rect2(pc.x - 9, pc.y - 10, 6, 20), Color(1, 1, 1, 0.75))
		_c.draw_rect(Rect2(pc.x + 3, pc.y - 10, 6, 20), Color(1, 1, 1, 0.75))


func _input(e: InputEvent) -> void:
	if not Game.touch_enabled:
		return
	if e is InputEventScreenTouch and e.pressed:
		var vs := _c.size
		if e.position.distance_to(Vector2(vs.x - 50, 46)) < 44.0:
			pause_pressed.emit()
			get_viewport().set_input_as_handled()

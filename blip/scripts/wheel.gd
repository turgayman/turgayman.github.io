extends "res://scripts/overlay.gd"
## Lucky wheel: one free spin a day. The slice is picked first (Meta.wheel_spin), then the
## wheel eases out onto it.

var _w: Control
var _btn: Button
var _info: Label
var _ang := 0.0
var _from := 0.0
var _to := 0.0
var _st := -1.0
var _slice := -1
var _last_tick := 0
const SPIN_T := 4.2
const COLS := [Color(0.95, 0.38, 0.36), Color(1.0, 0.8, 0.26), Color(0.36, 0.66, 0.96), Color(0.33, 0.82, 0.55)]


func _ready() -> void:
	frame("ŞANS ÇARKI", UI.RED, Vector2(720, 660))
	_w = Control.new()
	_w.custom_minimum_size = Vector2(660, 420)
	_w.draw.connect(_draw_wheel)
	body.add_child(_w)
	_info = UI.label("", 26, UI.INK, true, 0)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_info)
	_btn = UI.button("ÇEVİR!", UI.GREEN, 36, 420)
	_btn.pressed.connect(_spin)
	var bc := CenterContainer.new()
	bc.add_child(_btn)
	body.add_child(bc)
	if Meta.wheel_ready():
		_info.text = "Bugünkü bedava çevirme hakkın hazır!"
	else:
		_info.text = "Bugün çevirdin. Yarın yine gel!"
		_btn.text = "Tamam"
	_btn.call_deferred("grab_focus")


func _spin() -> void:
	if _st >= 0.0:
		return
	if _slice >= 0 or not Meta.wheel_ready():
		close()
		return
	_slice = Meta.wheel_spin()
	if _slice < 0:
		return
	var n := Catalog.WHEEL.size()
	var seg := TAU / float(n)
	# slice i is centred at angle i*seg (clockwise from the top pointer); land a little off-centre
	var target := -float(_slice) * seg + randf_range(-0.3, 0.3) * seg
	_from = _ang
	_to = target - TAU * 6.0
	while _to > _from - TAU * 5.0:
		_to -= TAU
	_st = 0.0
	_btn.disabled = true
	_info.text = "..."


func _process(dt: float) -> void:
	super._process(dt)
	if _st >= 0.0:
		_st += dt
		var k := minf(1.0, _st / SPIN_T)
		var e := 1.0 - pow(1.0 - k, 4.0)
		_ang = lerpf(_from, _to, e)
		var seg := TAU / float(Catalog.WHEEL.size())
		var tick := int(floor(-_ang / seg + 0.5))
		if tick != _last_tick:
			_last_tick = tick
			Sfx.play("tick", -10.0, 1.2)
		if k >= 1.0:
			_st = -1.0
			Meta.wheel_pay(_slice)
			var s = Catalog.WHEEL[_slice]
			var at := _w.get_global_rect().get_center()
			Sfx.play("unlock", -2.0)
			Sfx.play("crystal", -6.0, 1.3)
			if s is String:
				_info.text = "SANDIK KAZANDIN!"
				float_text(at, "+1 SANDIK", UI.PURPLE, 40)
			else:
				_info.text = "+%d altın kazandın!" % int(s)
				coin_burst(at, 20)
				float_text(at, "+%d" % int(s))
			_btn.text = "Süper!"
			_btn.disabled = false
			_btn.grab_focus()
	_w.queue_redraw()


func _draw_wheel() -> void:
	var c := _w.size * 0.5 + Vector2(0, 14)
	var r := 190.0
	var n := Catalog.WHEEL.size()
	var seg := TAU / float(n)
	_w.draw_circle(c + Vector2(0, 8), r + 14.0, Color(UI.INK, 0.8))
	_w.draw_circle(c, r + 14.0, UI.INK)
	_w.draw_circle(c, r + 8.0, Color(1.0, 0.85, 0.35))
	for i in n:
		var a0 := -PI * 0.5 + _ang + float(i) * seg - seg * 0.5
		var pts := PackedVector2Array([c])
		for j in 13:
			var a := a0 + seg * float(j) / 12.0
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		var col: Color = COLS[i % COLS.size()]
		if Catalog.WHEEL[i] is String:
			col = UI.PURPLE
		_w.draw_colored_polygon(pts, col)
		_w.draw_line(c, c + Vector2(cos(a0), sin(a0)) * r, UI.INK, 4.0, true)
		var am := a0 + seg * 0.5
		var lp := c + Vector2(cos(am), sin(am)) * r * 0.66
		var s = Catalog.WHEEL[i]
		_w.draw_set_transform(lp, am + PI * 0.5, Vector2.ONE)
		if s is String:
			Cosmetics.draw_chest(_w, Vector2(0, 18), 48.0)
		else:
			_w.draw_texture_rect(Game.tex("tiles/hud_coin"), Rect2(-15, -34, 30, 30), false)
			UI.text(_w, Vector2(-60, 24), str(int(s)), 30, Color.WHITE, 1, 120.0)
		_w.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in n:
		var a1 := -PI * 0.5 + _ang + float(i) * seg - seg * 0.5
		var lit := int(t * 6.0 + float(i)) % 2 == 0
		_w.draw_circle(c + Vector2(cos(a1), sin(a1)) * (r + 5.0), 5.0, Color.WHITE if lit else Color(1, 0.6, 0.3))
	_w.draw_circle(c, 36.0, UI.INK)
	_w.draw_circle(c, 30.0, UI.CREAM)
	Cosmetics._star(_w, c, 18.0, UI.YELLOW)
	# pointer
	var pt := c + Vector2(0, -r - 4.0)
	var pp := PackedVector2Array([pt + Vector2(-22, -30), pt + Vector2(22, -30), pt + Vector2(0, 14)])
	_w.draw_colored_polygon(PackedVector2Array([pp[0] + Vector2(0, 5), pp[1] + Vector2(0, 5), pp[2] + Vector2(0, 5)]), Color(UI.INK, 0.6))
	_w.draw_colored_polygon(pp, UI.RED)
	var loop := pp.duplicate()
	loop.append(pp[0])
	_w.draw_polyline(loop, UI.INK, 4.0, true)

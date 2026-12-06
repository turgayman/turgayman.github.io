extends "res://scripts/overlay.gd"
## Blip's crashed ship: spend gold to repair and upgrade six parts. Every level changes how the
## ship looks, and some give a small bonus in the levels (gold, coin magnet, daily reward).

const FxScript = preload("res://scripts/fx.gd")
const PART_POS := {"hull": Vector2(330, 300), "engine": Vector2(150, 300), "antenna": Vector2(380, 150),
	"cockpit": Vector2(470, 250), "wings": Vector2(300, 370), "garden": Vector2(560, 450)}

var _stage: Control
var _fx: Node2D
var _list: VBoxContainer
var _smoke_t := 0.0
var _hover := 0.0


func _ready() -> void:
	frame("BLIP'İN GEMİSİ", UI.BLUE, Vector2(1200, 650))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	body.add_child(h)
	_stage = Control.new()
	_stage.custom_minimum_size = Vector2(660, 520)
	_stage.clip_contents = true
	_stage.draw.connect(_draw_stage)
	h.add_child(_stage)
	_fx = FxScript.new()
	_stage.add_child(_fx)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	h.add_child(right)
	var sub := UI.label("Altınla gemini onar. Her parça bir bonus verir!", 20, Color(UI.INK, 0.7), false, 0)
	right.add_child(sub)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 7)
	right.add_child(_list)
	_build()


func _build() -> void:
	for c in _list.get_children():
		c.queue_free()
	var first: Button = null
	for p in Catalog.SHIP:
		var id: String = p["id"]
		var lv := Meta.ship_level(id)
		var row := PanelContainer.new()
		var sb := UI.box(UI.CREAM.darkened(0.05) if lv < 3 else UI.GREEN.lightened(0.5), 16, 4, 4)
		sb.content_margin_top = 6
		sb.content_margin_bottom = 8
		row.add_theme_stylebox_override("panel", sb)
		_list.add_child(row)
		var hh := HBoxContainer.new()
		hh.add_theme_constant_override("separation", 10)
		row.add_child(hh)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hh.add_child(v)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		v.add_child(top)
		top.add_child(UI.label(String(p["name"]), 24, UI.INK, true, 0))
		var pips := Control.new()
		pips.custom_minimum_size = Vector2(80, 28)
		pips.draw.connect(func():
			for i in 3:
				var cc := Vector2(14 + i * 24, 15)
				pips.draw_circle(cc, 9.0, UI.INK)
				pips.draw_circle(cc, 6.0, UI.YELLOW if i < lv else Color(1, 1, 1)))
		top.add_child(pips)
		var bonus := String(p["bonus"])
		if p.has("per"):
			bonus = bonus % (int(p["per"]) * maxi(1, lv))
		v.add_child(UI.label(bonus, 17, Color(UI.INK, 0.65), false, 0))
		var cost := Meta.ship_cost(id)
		var b: Button
		if cost < 0:
			b = UI.button("TAMAM", UI.GREY, 22, 150)
			b.disabled = true
		else:
			b = UI.button(("ONAR  %d" if lv == 0 else "GELİŞTİR  %d") % cost, UI.YELLOW, 20, 150)
			b.disabled = Game.gold() < cost
			b.pressed.connect(func(): _upgrade(id, b))
			if first == null and not b.disabled:
				first = b
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hh.add_child(b)
	if first != null:
		first.call_deferred("grab_focus")


func _upgrade(id: String, b: Button) -> void:
	var cost := Meta.ship_cost(id)
	if not Meta.ship_upgrade(id):
		return
	Sfx.play("unlock", -2.0)
	Sfx.play("switch", -4.0, 1.2)
	var at := b.get_global_rect().get_center()
	float_text(at + Vector2(0, -36), "-%d" % cost)
	var pp: Vector2 = PART_POS[id]
	_fx.ring(pp, Color(1, 1, 1), 120.0)
	for i in 18:
		_fx.sparkle(pp + Vector2(randf_range(-60, 60), randf_range(-50, 50)), Color(1.0, 0.85, 0.3))
	_fx.puff(pp, 10, Color(1, 1, 1, 0.8))
	_build()


func _process(dt: float) -> void:
	super._process(dt)
	_smoke_t -= dt
	var eng := Meta.ship_level("engine")
	if _smoke_t <= 0.0:
		_smoke_t = 0.12
		var ep := Vector2(118, 300 - _hover)
		if eng == 0:
			_fx.dust(ep, Vector2(randf_range(-20, 10), randf_range(-90, -50)), 1.4)
		elif eng == 1:
			_fx.dust(ep, Vector2(-60, -30), 0.9)
		else:
			for i in eng:
				_fx.flame(ep + Vector2(randf_range(-6, 0), randf_range(-8, 8)))
	var hull := Meta.ship_level("hull")
	if hull >= 2 and randf() < dt * 4.0:
		_fx.sparkle(Vector2(330, 300 - _hover) + Vector2(randf_range(-140, 140), randf_range(-50, 40)), Color(1, 1, 1))
	if Meta.ship_level("wings") >= 3:
		_hover = 10.0 + sin(t * 2.0) * 8.0
	_stage.queue_redraw()


# ------------------------------------------------------------------ drawing

func _draw_stage() -> void:
	var s := _stage.size
	var ci := _stage
	# sky and ground
	UI.pill(ci, Rect2(Vector2(4, 4), s - Vector2(8, 14)), Color(0.55, 0.78, 0.98), 4.0)
	ci.draw_circle(Vector2(560, 90), 46.0, Color(1.0, 0.95, 0.7, 0.9))
	for k in 3:
		var cx := fmod(80.0 + k * 230.0 + t * 12.0, s.x + 160.0) - 80.0
		ci.draw_circle(Vector2(cx, 70 + k * 24), 26.0, Color(1, 1, 1, 0.85))
		ci.draw_circle(Vector2(cx + 30, 66 + k * 24), 32.0, Color(1, 1, 1, 0.85))
		ci.draw_circle(Vector2(cx + 62, 72 + k * 24), 22.0, Color(1, 1, 1, 0.85))
	ci.draw_rect(Rect2(12, 420, s.x - 24, s.y - 440), Color(0.45, 0.78, 0.4))
	ci.draw_rect(Rect2(12, 414, s.x - 24, 10), Color(0.62, 0.9, 0.5))
	# crash furrow
	if Meta.ship_level("hull") == 0:
		ci.draw_colored_polygon(PackedVector2Array([Vector2(20, 430), Vector2(200, 418), Vector2(200, 440), Vector2(20, 446)]), Color(0.5, 0.36, 0.22))
	_draw_garden(ci)
	var o := Vector2(0, -_hover)
	if _hover > 0.0:
		ci.draw_circle(Vector2(330, 430), 120.0 - _hover, Color(0, 0, 0, 0.12))
	_draw_wings(ci, o, false)
	_draw_engine(ci, o)
	_draw_hull(ci, o)
	_draw_wings(ci, o, true)
	_draw_cockpit(ci, o)
	_draw_antenna(ci, o)
	if Meta.ship_total() >= 18:
		UI.text(ci, Vector2(0, 470), "GEMİ UÇUŞA HAZIR!", 30, UI.YELLOW, 1, s.x)


func _poly(ci: CanvasItem, pts: PackedVector2Array, fill: Color, w: float = 5.0) -> void:
	Cosmetics._outline_poly(ci, pts, fill, w)


func _ellipse(c: Vector2, rx: float, ry: float, n: int = 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _draw_hull(ci: CanvasItem, o: Vector2) -> void:
	var lv := Meta.ship_level("hull")
	var c := Vector2(330, 310) + o
	var tilt := 0.0 if lv > 0 else 0.12
	var cols := [Color(0.62, 0.62, 0.66), Color(0.82, 0.84, 0.88), Color(0.92, 0.94, 0.98), Color(0.98, 0.98, 1.0)]
	var body := PackedVector2Array()
	for i in 32:
		var a := TAU * float(i) / 32.0
		var p := Vector2(cos(a) * 190.0, sin(a) * 62.0)
		if cos(a) > 0.0:
			p.x *= 1.0 + 0.25 * cos(a)  # pointy nose
		body.append(c + p.rotated(tilt))
	_poly(ci, body, cols[lv])
	# stripe
	var stripe_col: Color = [Color(0.5, 0.5, 0.55), UI.RED, UI.RED, UI.BLUE][lv]
	ci.draw_line(c + Vector2(-170, 10).rotated(tilt), c + Vector2(200, 10).rotated(tilt), stripe_col, 12.0)
	if lv >= 3:
		ci.draw_line(c + Vector2(-160, 28).rotated(tilt), c + Vector2(180, 28).rotated(tilt), UI.YELLOW, 6.0)
	# windows
	for i in 3:
		var wp := c + Vector2(-90 + i * 60, -16).rotated(tilt)
		ci.draw_circle(wp, 15.0, UI.INK)
		ci.draw_circle(wp, 11.0, Color(0.55, 0.8, 1.0) if lv > 0 else Color(0.3, 0.32, 0.38))
		if lv > 0:
			ci.draw_circle(wp + Vector2(-4, -4), 3.5, Color(1, 1, 1, 0.8))
	if lv == 0:
		# dents and cracks
		for cr in [[Vector2(40, -30), Vector2(70, -5), Vector2(55, 20)], [Vector2(-140, 20), Vector2(-110, 0), Vector2(-120, -30)]]:
			var pl := PackedVector2Array()
			for q in cr:
				pl.append(c + Vector2(q).rotated(tilt))
			ci.draw_polyline(pl, UI.INK, 4.0, true)
	elif lv == 1:
		# patches
		for pp in [Vector2(55, 0), Vector2(-125, -2)]:
			var r := Rect2(c + pp - Vector2(16, 12), Vector2(32, 24))
			ci.draw_rect(r.grow(3), UI.INK)
			ci.draw_rect(r, Color(0.75, 0.6, 0.4))
			ci.draw_circle(r.position + Vector2(5, 5), 2.5, UI.INK)
			ci.draw_circle(r.end - Vector2(5, 5), 2.5, UI.INK)
	if lv >= 2:
		ci.draw_line(c + Vector2(-120, -44), c + Vector2(60, -52), Color(1, 1, 1, 0.7), 6.0, true)


func _draw_engine(ci: CanvasItem, o: Vector2) -> void:
	var lv := Meta.ship_level("engine")
	var c := Vector2(150, 300) + o
	var col: Color = [Color(0.45, 0.42, 0.42), Color(0.6, 0.6, 0.66), Color(0.95, 0.55, 0.3), Color(0.95, 0.38, 0.36)][lv]
	_poly(ci, PackedVector2Array([c + Vector2(30, -44), c + Vector2(-30, -36), c + Vector2(-30, 36), c + Vector2(30, 44)]), col)
	_poly(ci, PackedVector2Array([c + Vector2(-30, -30), c + Vector2(-44, -38), c + Vector2(-44, 38), c + Vector2(-30, 30)]), col.darkened(0.3), 4.0)
	if lv >= 3:
		for i in 3:
			var fl := c + Vector2(-50 - i * 6, -20 + i * 20)
			ci.draw_circle(fl, 9.0 + sin(t * 20.0 + i) * 2.0, Color(0.4, 0.8, 1.0, 0.8))


func _draw_wings(ci: CanvasItem, o: Vector2, front: bool) -> void:
	var lv := Meta.ship_level("wings")
	var c := Vector2(300, 330) + o
	var col: Color = [Color(0.5, 0.5, 0.55), Color(0.36, 0.66, 0.96), Color(0.36, 0.66, 0.96), Color(1.0, 0.8, 0.26)][lv]
	if not front:
		# far wing, up and smaller
		if lv == 0:
			_poly(ci, PackedVector2Array([c + Vector2(-20, -50), c + Vector2(30, -50), c + Vector2(0, -80)]), col.darkened(0.25), 4.0)
		else:
			var span := 70.0 + lv * 25.0
			_poly(ci, PackedVector2Array([c + Vector2(-40, -50), c + Vector2(60, -50), c + Vector2(-10, -50 - span), c + Vector2(-60, -50 - span)]), col.darkened(0.25), 4.0)
		return
	if lv == 0:
		# broken stub
		_poly(ci, PackedVector2Array([c + Vector2(-30, 20), c + Vector2(40, 20), c + Vector2(20, 56), c + Vector2(-10, 44), c + Vector2(-24, 62)]), col)
		return
	var span2 := 70.0 + lv * 25.0
	var w := PackedVector2Array([c + Vector2(-50, 20), c + Vector2(70, 20), c + Vector2(-10, 20 + span2), c + Vector2(-80, 20 + span2)])
	_poly(ci, w, col)
	ci.draw_line(c + Vector2(-30, 26), c + Vector2(-50, 14 + span2), Color(1, 1, 1, 0.6), 5.0)
	if lv >= 2:
		var lit := int(t * 2.0) % 2 == 0
		ci.draw_circle(c + Vector2(-80, 20 + span2), 8.0, UI.INK)
		ci.draw_circle(c + Vector2(-80, 20 + span2), 5.0, UI.GREEN if lit else UI.GREEN.darkened(0.5))


func _draw_cockpit(ci: CanvasItem, o: Vector2) -> void:
	var lv := Meta.ship_level("cockpit")
	var c := Vector2(450, 262) + o
	var dome := PackedVector2Array()
	for i in 17:
		var a := PI + PI * float(i) / 16.0
		dome.append(c + Vector2(cos(a) * 70.0, sin(a) * 58.0))
	if lv == 0:
		_poly(ci, dome, Color(0.4, 0.45, 0.55, 0.9))
		ci.draw_polyline(PackedVector2Array([c + Vector2(-30, -50), c + Vector2(-10, -20), c + Vector2(-30, -4)]), Color(1, 1, 1, 0.8), 3.0)
		ci.draw_polyline(PackedVector2Array([c + Vector2(20, -52), c + Vector2(10, -28), c + Vector2(34, -10)]), Color(1, 1, 1, 0.8), 3.0)
		return
	# Blip at the controls
	Cosmetics.draw_blip(ci, c + Vector2(0, 30), Game.skin(), Game.hat(), "front", 0.58, 1.0, t)
	var glass := Color(0.6, 0.85, 1.0, 0.35 + 0.1 * lv)
	ci.draw_colored_polygon(dome, glass)
	var loop := dome.duplicate()
	ci.draw_polyline(loop, UI.INK, 5.0, true)
	ci.draw_line(c + Vector2(-70, 0), c + Vector2(70, 0), UI.INK, 5.0)
	ci.draw_arc(c, 50.0, PI * 1.15, PI * 1.45, 10, Color(1, 1, 1, 0.8), 6.0, true)
	if lv >= 3:
		ci.draw_arc(c, 76.0, PI, TAU, 24, UI.YELLOW, 5.0, true)


func _draw_antenna(ci: CanvasItem, o: Vector2) -> void:
	var lv := Meta.ship_level("antenna")
	var b := Vector2(360, 256) + o
	if lv == 0:
		ci.draw_polyline(PackedVector2Array([b, b + Vector2(10, -40), b + Vector2(44, -52)]), UI.INK, 7.0, true)
		ci.draw_polyline(PackedVector2Array([b, b + Vector2(10, -40), b + Vector2(44, -52)]), Color(0.6, 0.6, 0.65), 3.0, true)
		return
	var tip := b + Vector2(0, -60 - lv * 18)
	ci.draw_line(b, tip, UI.INK, 8.0)
	ci.draw_line(b, tip, Color(0.75, 0.76, 0.8), 4.0)
	if lv >= 2:
		var d := tip + Vector2(0, 26)
		var dish := PackedVector2Array()
		for i in 9:
			var a := PI * 0.15 + PI * 0.7 * float(i) / 8.0
			dish.append(d + Vector2(cos(a) * 30.0, sin(a) * 14.0 - 14.0))
		_poly(ci, dish, Color(0.85, 0.86, 0.9), 4.0)
	var blink := 0.5 + 0.5 * sin(t * (4.0 + lv * 2.0))
	ci.draw_circle(tip, 10.0, UI.INK)
	ci.draw_circle(tip, 7.0, UI.RED.lerp(Color(1, 0.9, 0.9), blink))
	if lv >= 3:
		for k in 3:
			var rr := fmod(t * 50.0 + k * 22.0, 66.0)
			ci.draw_arc(tip, rr, -PI * 0.8, -PI * 0.2, 12, Color(1, 1, 1, 1.0 - rr / 66.0), 3.0, true)


func _draw_garden(ci: CanvasItem) -> void:
	var lv := Meta.ship_level("garden")
	var g := Vector2(560, 440)
	ci.draw_colored_polygon(_ellipse(g, 74.0, 16.0), Color(0.5, 0.33, 0.2))
	if lv == 0:
		for i in 3:
			ci.draw_line(g + Vector2(-40 + i * 40, -2), g + Vector2(-40 + i * 40, -10), Color(0.4, 0.3, 0.2), 4.0)
		return
	for i in 5:
		var x := -56.0 + i * 28.0
		var sway := sin(t * 2.0 + i) * 3.0
		var top := g + Vector2(x + sway, -26 - (i % 2) * 10)
		ci.draw_line(g + Vector2(x, 0), top, Color(0.3, 0.6, 0.3), 5.0)
		if lv >= 2:
			var fc: Color = [UI.RED, UI.YELLOW, Color(1, 1, 1), UI.PURPLE, UI.BLUE][i]
			for k in 5:
				var a := TAU * float(k) / 5.0 + t
				ci.draw_circle(top + Vector2(cos(a), sin(a)) * 7.0, 5.0, fc)
			ci.draw_circle(top, 4.0, UI.YELLOW.darkened(0.2))
		else:
			ci.draw_circle(top, 6.0, Color(0.45, 0.8, 0.4))
	if lv >= 3:
		var tr := g + Vector2(60, 0)
		ci.draw_line(tr, tr + Vector2(0, -110), Color(0.5, 0.33, 0.2), 12.0)
		for k in 4:
			ci.draw_circle(tr + Vector2(-26 + k * 17, -118 - (k % 2) * 16), 30.0, Color(0.3, 0.68, 0.35))
		for k in 3:
			ci.draw_circle(tr + Vector2(-18 + k * 18, -104 - k * 10), 6.0, UI.RED)

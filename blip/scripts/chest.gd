extends "res://scripts/overlay.gd"
## Opening treasure chests: the chest shakes, bursts open and shows the gold and the
## cosmetic inside (if any).

var _stage: Control
var _btn: Button
var _info: Label
var _phase := "idle"  # idle, shake, open
var _pt := 0.0
var _res := {}
var _rays := 0.0


func _ready() -> void:
	frame("SANDIKLAR", UI.PURPLE, Vector2(760, 600))
	_stage = Control.new()
	_stage.custom_minimum_size = Vector2(700, 360)
	_stage.draw.connect(_draw_stage)
	body.add_child(_stage)
	_info = UI.label("", 26, UI.INK, true, 0)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_info)
	_btn = UI.button("AÇ!", UI.GREEN, 36, 420)
	_btn.pressed.connect(_open)
	var bc := CenterContainer.new()
	bc.add_child(_btn)
	body.add_child(bc)
	_idle_text()
	_btn.call_deferred("grab_focus")


func _idle_text() -> void:
	var n := Meta.chests()
	if n > 0:
		_info.text = "%d sandığın var!" % n
		_btn.text = "AÇ!"
		_btn.disabled = false
	else:
		_info.text = "Sandığın yok. Dünya sonlarında, görevlerde ve çarkta kazanılır."
		_info.add_theme_font_size_override("font_size", 20)
		_btn.text = "Tamam"
		_btn.disabled = false


func _open() -> void:
	if _phase == "shake":
		return
	if _phase == "open" or Meta.chests() <= 0:
		if Meta.chests() <= 0:
			close()
			return
		_phase = "idle"
		_idle_text()
		return
	_phase = "shake"
	_pt = 0.0
	_btn.disabled = true
	Sfx.play("tick", -4.0, 0.7)


func _process(dt: float) -> void:
	super._process(dt)
	_pt += dt
	if _phase == "shake":
		if int(_pt * 10.0) != int((_pt - dt) * 10.0):
			Sfx.play("tick", -8.0, 0.7 + _pt * 0.5)
		if _pt > 1.0:
			_phase = "open"
			_pt = 0.0
			_res = Meta.open_chest()
			Sfx.play("crystal", 0.0)
			Sfx.play("unlock", -3.0)
			var at := _stage.get_global_rect().get_center() + Vector2(0, 40)
			coin_burst(at, 24)
			var txt := "+%d altın" % int(_res.get("gold", 0))
			var item := String(_res.get("item", ""))
			if item != "":
				txt += "  ·  YENİ: %s!" % String(Catalog.item(item).get("name", ""))
			_info.text = txt
			_btn.disabled = false
			_btn.text = "Bir tane daha aç (%d)" % Meta.chests() if Meta.chests() > 0 else "Süper!"
			_btn.grab_focus()
	_rays += dt
	_stage.queue_redraw()


func _draw_stage() -> void:
	var s := _stage.size
	var base := Vector2(s.x * 0.5, s.y - 30)
	var open := 0.0
	var off := Vector2.ZERO
	var glow := 0.0
	if _phase == "shake":
		var k := _pt
		off = Vector2(sin(_pt * 60.0) * 6.0 * k, -absf(sin(_pt * 14.0)) * 10.0 * k)
		glow = k * 0.6
	elif _phase == "open":
		open = minf(1.0, _pt * 4.0)
		glow = 1.0
		# light rays
		var cpos := base + Vector2(0, -110)
		for i in 12:
			var a := _rays * 0.6 + TAU * float(i) / 12.0
			var pts := PackedVector2Array([cpos, cpos + Vector2(cos(a - 0.12), sin(a - 0.12)) * 420.0, cpos + Vector2(cos(a + 0.12), sin(a + 0.12)) * 420.0])
			_stage.draw_colored_polygon(pts, Color(1.0, 0.92, 0.5, 0.22))
	var sc := 2.2
	if _phase == "open":
		sc = 2.2 + sin(minf(1.0, _pt * 3.0) * PI) * 0.25
	Cosmetics.draw_chest(_stage, base + off, 100.0 * sc, open, glow)
	if _phase == "open":
		var item := String(_res.get("item", ""))
		var rise := minf(1.0, _pt * 2.0)
		var ip := base + Vector2(0, -150 - 90 * rise)
		if item != "":
			var it := Catalog.item(item)
			var cat := String(it.get("cat", ""))
			UI.pill(_stage, Rect2(ip - Vector2(70, 70), Vector2(140, 140)), UI.CREAM, 5.0)
			if cat == "skin":
				Cosmetics.draw_blip(_stage, ip + Vector2(0, 58), item, "hat_none", "front", 0.9)
			elif cat == "hat":
				Cosmetics.draw_blip(_stage, ip + Vector2(0, 62), "green", item, "front", 0.7, 1.0, t)
			else:
				Cosmetics.draw_icon(_stage, item, ip, 100.0, t)
		else:
			for i in 5:
				var o := Vector2((float(i) - 2.0) * 34.0, -absf(float(i) - 2.0) * -10.0)
				_stage.draw_texture_rect(Game.tex("tiles/hud_coin"), Rect2(ip + o - Vector2(30, 30), Vector2(60, 60)), false)
	elif Meta.chests() > 1:
		UI.text(_stage, base + Vector2(110, -20), "x%d" % Meta.chests(), 44, UI.YELLOW)

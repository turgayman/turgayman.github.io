extends CanvasLayer
## Settings card: music and sound volume, touch controls mode.

const UI = preload("res://scripts/ui.gd")

signal closed

var _music: HSlider
var _sfx: HSlider
var _touch_btn: Button
var _vib_btn: Button
var _back: Button


func _ready() -> void:
	layer = 40
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(UI.INK, 0.5)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var pnl := UI.panel()
	center.add_child(pnl)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	pnl.add_child(v)
	var t := UI.label("AYARLAR", 50, UI.YELLOW)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	_music = _slider(v, "Müzik", float(Game.get_setting("music", 0.6)))
	_sfx = _slider(v, "Efektler", float(Game.get_setting("sfx", 0.8)))
	_touch_btn = UI.button("", UI.CREAM, 28, 420)
	_touch_btn.pressed.connect(_cycle_touch)
	v.add_child(_touch_btn)
	_update_touch_text()
	_vib_btn = UI.button("", UI.CREAM, 28, 420)
	_vib_btn.pressed.connect(_toggle_vib)
	v.add_child(_vib_btn)
	_update_vib_text()
	_back = UI.button("Tamam", UI.GREEN, 32, 420)
	_back.pressed.connect(_close)
	v.add_child(_back)
	_music.call_deferred("grab_focus")


func _slider(parent: Control, label_text: String, val: float) -> HSlider:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	var l := UI.label(label_text, 30, UI.INK, true, 0)
	l.custom_minimum_size.x = 150
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = val
	s.custom_minimum_size = Vector2(300, 48)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := UI.box(Color(UI.INK, 0.15), 10, 3, 0)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	s.add_theme_stylebox_override("slider", track)
	var fill := UI.box(UI.GREEN, 10, 3, 0)
	fill.content_margin_top = 6
	fill.content_margin_bottom = 6
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var g := Image.create(34, 34, false, Image.FORMAT_RGBA8)
	g.fill(Color(0, 0, 0, 0))
	for y in 34:
		for x in 34:
			var d := Vector2(x - 16.5, y - 16.5).length()
			if d < 16.5:
				g.set_pixel(x, y, UI.INK if d > 12.0 else Color.WHITE)
	var gt := ImageTexture.create_from_image(g)
	s.add_theme_icon_override("grabber", gt)
	s.add_theme_icon_override("grabber_highlight", gt)
	s.value_changed.connect(func(_v): _apply())
	h.add_child(s)
	parent.add_child(h)
	return s


func _apply() -> void:
	Sfx.set_volumes(_sfx.value, _music.value)


func _update_touch_text() -> void:
	var m: String = Game.get_setting("touch", "auto")
	var names := {"auto": "Otomatik", "on": "Açık", "off": "Kapalı"}
	_touch_btn.text = "Dokunmatik tuşlar: " + names[m]


func _cycle_touch() -> void:
	var m: String = Game.get_setting("touch", "auto")
	var nxt := {"auto": "on", "on": "off", "off": "auto"}[m] as String
	Game.set_setting("touch", nxt)
	if nxt == "on":
		Game.touch_enabled = true
	elif nxt == "off":
		Game.touch_enabled = false
	else:
		Game.touch_enabled = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	_update_touch_text()


func _update_vib_text() -> void:
	_vib_btn.text = "Titreşim: " + ("Açık" if bool(Game.get_setting("vibrate", true)) else "Kapalı")


func _toggle_vib() -> void:
	Game.set_setting("vibrate", not bool(Game.get_setting("vibrate", true)))
	_update_vib_text()
	Game.vibrate(60, 0.7)


func _close() -> void:
	Game.flush()
	closed.emit()
	queue_free()


func _process(_dt: float) -> void:
	if Input.is_action_just_pressed("back") and not _music.has_focus() and not _sfx.has_focus():
		_close()

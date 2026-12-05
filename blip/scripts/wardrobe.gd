extends CanvasLayer
## Costume card: Blip colours and trails. Locked ones show how many bonus stars they need.

const UI = preload("res://scripts/ui.gd")

signal closed

var _skin_btns: Array = []
var _trail_btns: Array = []
var _back: Button
var _t := 0.0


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
	v.add_theme_constant_override("separation", 12)
	pnl.add_child(v)
	var t := UI.label("KOSTÜMLER", 46, UI.YELLOW)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var have := Game.total_stars()
	var sub := UI.label("Yıldızların: %d   ·   Bölümlerdeki yıldızları topla, yeni kostümler aç!" % have, 20, Color(UI.INK, 0.75), false, 0)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	for it in Game.SKINS:
		var b := _item_button(String(it["name"]), int(it["stars"]), have,
			Game.tex("chars/character_%s_front" % it["id"]))
		var id: String = it["id"]
		b.pressed.connect(func(): _choose("skin", id))
		row.add_child(b)
		_skin_btns.append([b, id])

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 12)
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row2)
	for it in Game.TRAILS:
		var b2 := _item_button(String(it["name"]), int(it["stars"]), have, null)
		b2.custom_minimum_size = Vector2(236, 64)
		var id2: String = it["id"]
		b2.pressed.connect(func(): _choose("trail", id2))
		row2.add_child(b2)
		_trail_btns.append([b2, id2])

	_back = UI.button("Tamam", UI.GREEN, 32, 420)
	_back.pressed.connect(_close)
	var bc := CenterContainer.new()
	bc.add_child(_back)
	v.add_child(bc)
	_refresh()
	(_skin_btns[0][0] as Button).call_deferred("grab_focus")


func _item_button(nm: String, need: int, have: int, icon: Texture2D) -> Button:
	var locked := have < need and Game.capture_dir == ""
	var txt := nm if not locked else "%d yıldız" % need
	var b := UI.button(txt, UI.CREAM if not locked else UI.GREY, 22, 140)
	if icon != null:
		b.icon = icon
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.custom_minimum_size = Vector2(140, 190)
		if locked:
			b.modulate = Color(0.45, 0.45, 0.5)
	b.disabled = locked
	return b


func _choose(key: String, id: String) -> void:
	Game.set_setting(key, id)
	_refresh()


func _refresh() -> void:
	var cur_s := Game.skin()
	var cur_t := Game.trail()
	for pair in _skin_btns:
		_mark(pair[0], pair[1] == cur_s)
	for pair in _trail_btns:
		_mark(pair[0], pair[1] == cur_t)


func _mark(b: Button, on: bool) -> void:
	if b.disabled:
		return
	var sb := UI.box(UI.GREEN if on else UI.CREAM, 22, 5, 7)
	b.add_theme_stylebox_override("normal", sb)


func _close() -> void:
	Game.flush()
	closed.emit()
	queue_free()


func _process(dt: float) -> void:
	_t += dt
	if Input.is_action_just_pressed("back"):
		_close()

extends CanvasLayer
## Pause card: resume, restart, settings, level list, main menu.

const UI = preload("res://scripts/ui.gd")
const SettingsScript = preload("res://scripts/settings.gd")

var level
var _first: Button


func _ready() -> void:
	layer = 30
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(UI.INK, 0.55)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var pnl := UI.panel()
	center.add_child(pnl)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	pnl.add_child(v)
	var t := UI.label("DURAKLATILDI", 50, UI.YELLOW)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var info := UI.label("%s  ·  %s" % [level.level_id, String(level.data.get("name", ""))], 26, UI.INK, true, 0)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(info)
	_first = UI.button("Devam Et", UI.GREEN, 34, 340)
	_first.pressed.connect(func(): level.close_pause())
	v.add_child(_first)
	var r := UI.button("Yeniden Başla", UI.YELLOW, 30, 340)
	r.pressed.connect(func(): level.restart_from_menu())
	v.add_child(r)
	var s := UI.button("Ayarlar", UI.CREAM, 30, 340)
	s.pressed.connect(_settings)
	v.add_child(s)
	var l := UI.button("Bölümler", UI.BLUE, 30, 340)
	l.pressed.connect(func(): Game.main.show_select(level.world_index))
	v.add_child(l)
	_first.call_deferred("grab_focus")


func _settings() -> void:
	var st = SettingsScript.new()
	st.closed.connect(func(): _first.grab_focus())
	add_child(st)


func _process(_dt: float) -> void:
	if get_child_count() > 2:
		return  # settings open
	if Input.is_action_just_pressed("pause") or Input.is_action_just_pressed("back"):
		level.close_pause()

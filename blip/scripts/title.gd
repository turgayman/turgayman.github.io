extends Node2D
## Title screen: animated logo over the first world, Blip hopping along the ground, menu.

const UI = preload("res://scripts/ui.gd")
const BackgroundScript = preload("res://scripts/background.gd")
const SettingsScript = preload("res://scripts/settings.gd")
const WardrobeScript = preload("res://scripts/wardrobe.gd")

var _bg
var _t := 0.0
var _scene: Node2D
var _ui: CanvasLayer
var _logo: Control
var _play: Button
var _blip_x := 200.0
var _blip_dir := 1.0
var _blip_y := 0.0
var _blip_vy := 0.0
var _jump_t := 1.0


func _ready() -> void:
	var bl := CanvasLayer.new()
	bl.layer = -10
	add_child(bl)
	_bg = BackgroundScript.new()
	_bg.scene = "trees"
	_bg.ground = "grass"
	_bg.level_h = 720.0
	bl.add_child(_bg)

	_scene = Node2D.new()
	_scene.draw.connect(_draw_scene)
	add_child(_scene)

	_ui = CanvasLayer.new()
	_ui.layer = 5
	add_child(_ui)
	_logo = Control.new()
	_logo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo.draw.connect(_draw_logo)
	_ui.add_child(_logo)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.anchor_top = 0.56
	box.anchor_bottom = 0.56
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_END
	_ui.add_child(box)
	_play = UI.button("OYNA", UI.GREEN, 46, 340)
	_play.pressed.connect(func(): Game.main.show_select(-1))
	box.add_child(_play)
	var two := HBoxContainer.new()
	two.add_theme_constant_override("separation", 16)
	two.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(two)
	var wb := UI.button("Kostümler", UI.YELLOW, 30, 230)
	wb.pressed.connect(_wardrobe)
	two.add_child(wb)
	var st := UI.button("Ayarlar", UI.CREAM, 30, 200)
	st.pressed.connect(_settings)
	two.add_child(st)
	if not OS.has_feature("web") and not OS.has_feature("mobile"):
		var q := UI.button("Çıkış", UI.RED, 28, 340)
		q.pressed.connect(func(): get_tree().quit())
		box.add_child(q)
	_play.call_deferred("grab_focus")
	Sfx.music("title")


func _wardrobe() -> void:
	var w = WardrobeScript.new()
	w.closed.connect(func(): _play.grab_focus())
	add_child(w)


func _settings() -> void:
	var s = SettingsScript.new()
	s.closed.connect(func(): _play.grab_focus())
	add_child(s)


func _process(dt: float) -> void:
	_t += dt
	_bg.cam = Vector2(_t * 60.0, 360.0)
	# little demo Blip
	var vs := get_viewport_rect().size
	_blip_x += _blip_dir * 300.0 * dt
	if _blip_x > vs.x - 80.0:
		_blip_dir = -1.0
	elif _blip_x < 80.0:
		_blip_dir = 1.0
	_jump_t -= dt
	if _jump_t <= 0.0 and _blip_y >= 0.0:
		_blip_vy = -900.0
		_jump_t = randf_range(0.6, 1.6)
	_blip_vy += 3000.0 * dt
	_blip_y = minf(0.0, _blip_y + _blip_vy * dt)
	if _blip_y >= 0.0:
		_blip_vy = 0.0
	_scene.queue_redraw()
	_logo.queue_redraw()


func _draw_scene() -> void:
	var vs := get_viewport_rect().size
	var gy := vs.y - 96.0
	var n := int(vs.x / 64.0) + 2
	for i in n:
		var x := float(i) * 64.0
		_scene.draw_texture_rect(Game.tex("tiles/terrain_grass_block_top"), Rect2(x, gy, 64, 64), false)
		_scene.draw_texture_rect(Game.tex("tiles/terrain_grass_block_center"), Rect2(x, gy + 64, 64, 64), false)
	for i in [2, 7, 13, 18, 24]:
		if float(i) * 64.0 < vs.x:
			_scene.draw_texture_rect(Game.tex("tiles/" + ["bush", "grass", "mushroom_red", "rock", "grass"][i % 5]), Rect2(float(i) * 64.0, gy - 60.0, 64, 64), false)
	# saw on the right
	var sp := Vector2(vs.x - 160.0, gy - 150.0 + sin(_t * 1.5) * 60.0)
	_scene.draw_set_transform(sp, _t * 8.0, Vector2.ONE)
	_scene.draw_texture_rect(Game.tex("enemies/saw_a"), Rect2(-60, -60, 120, 120), false)
	_scene.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# blip
	var frame := "jump" if _blip_y < 0.0 else ("walk_a" if int(_t * 10.0) % 2 == 0 else "walk_b")
	var sq := Vector2(1, 1)
	if _blip_y < 0.0:
		sq = Vector2(0.92, 1.08)
	_scene.draw_set_transform(Vector2(_blip_x, gy + 2.0 + _blip_y), 0.0, Vector2(_blip_dir * sq.x, sq.y) * 0.7)
	_scene.draw_texture(Game.tex("chars/character_%s_%s" % [Game.skin(), frame]), Vector2(-64, -126))
	_scene.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_logo() -> void:
	var vs := _logo.size
	var cx := vs.x * 0.5
	var top := vs.y * 0.2
	var word := "BLIP"
	var size := 180
	var f := Game.font_title
	var total := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 30.0
	var x := cx - total * 0.5
	var cols := [UI.GREEN, UI.YELLOW, UI.BLUE, Color(1.0, 0.55, 0.45)]
	for i in word.length():
		var ch := word[i]
		var cw := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var bob := sin(_t * 3.0 + float(i) * 0.8) * 8.0
		var p := Vector2(x, top + 120.0 + bob)
		_logo.draw_string_outline(f, p + Vector2(0, 12), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 34, Color(UI.INK, 0.6))
		_logo.draw_string_outline(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 34, UI.INK)
		_logo.draw_string(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, cols[i])
		x += cw + 10.0
	# exclamation helmet
	var hp := Vector2(x + 30.0, top + 30.0 + sin(_t * 3.0 + 3.2) * 8.0)
	_logo.draw_texture_rect(Game.tex("tiles/hud_player_helmet_green"), Rect2(hp - Vector2(10, -10), Vector2(92, 92)), false)
	# subtitle ribbon
	var sub := "KAYIP KRİSTALLER"
	var sw := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x + 60.0
	var r := Rect2(cx - sw * 0.5, top + 150.0, sw, 60)
	UI.pill(_logo, r, UI.YELLOW)
	_logo.draw_string(f, Vector2(r.position.x, r.position.y + 44), sub, HORIZONTAL_ALIGNMENT_CENTER, sw, 40, UI.INK)
	# footer
	var stars := Game.total_stars()
	var foot := "Altın: %d   ·   Yıldız: %d   ·   Toplam ölüm: %d" % [Game.gold(), stars, Game.total_deaths()]
	UI.text(_logo, Vector2(0, vs.y - 24.0), foot, 22, Color.WHITE, 1, vs.x, Game.font_ui)
	_logo.draw_string(Game.font_ui, Vector2(vs.x - 16.0 - 600.0, 30), "Grafik ve ses: Kenney, Juhani Junkala (CC0)", HORIZONTAL_ALIGNMENT_RIGHT, 600.0, 16, Color(UI.INK, 0.55))

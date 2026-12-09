extends Node2D
## Title screen: animated logo over the first world, Blip hopping along the ground, menu.

const UI = preload("res://scripts/ui.gd")
const Cosmetics = preload("res://scripts/cosmetics.gd")
const BackgroundScript = preload("res://scripts/background.gd")
const SettingsScript = preload("res://scripts/settings.gd")
const ShopScript = preload("res://scripts/shop.gd")
const ShipScript = preload("res://scripts/ship.gd")
const WheelScript = preload("res://scripts/wheel.gd")
const MissionsScript = preload("res://scripts/missions.gd")
const BadgesScript = preload("res://scripts/badges.gd")
const SeasonScript = preload("res://scripts/season.gd")
const ChestScript = preload("res://scripts/chest.gd")
const DailyScript = preload("res://scripts/daily.gd")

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
var _gold: Label
var _open = null
var _badges: Array = []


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
	box.anchor_top = 0.4
	box.anchor_bottom = 0.4
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_END
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_ui.add_child(box)
	# the big one: carry on where you left off
	_play = UI.button("", UI.GREEN, 46, 520)
	_play.custom_minimum_size = Vector2(520, 104)
	_play.pressed.connect(func(): Game.main.play_continue())
	var pv := VBoxContainer.new()
	pv.set_anchors_preset(Control.PRESET_FULL_RECT)
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_theme_constant_override("separation", -8)
	_play.add_child(pv)
	var c := Game.continue_target()
	var started := Game.level_record(0, 0).size() > 0 or Game.resume_flag(c.x, c.y) >= 0 or c != Vector2i(0, 0)
	var pl := UI.label("DEVAM ET  ▶" if started else "OYNA  ▶", 50, Color.WHITE)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_child(pl)
	var ld: Dictionary = Game.Levels.WORLDS[c.x]["levels"][c.y]
	var what := "%s  ·  %s" % [Game.level_label(c.x, c.y), String(ld.get("name", ""))]
	if ld.has("boss"):
		what = "BOSS  ·  " + String(ld.get("name", "")).to_upper()
	var cp := Game.resume_flag(c.x, c.y)
	if cp >= 0:
		what += "  ·  %d. bayraktan" % (cp + 1)
	var sl := UI.label(what, 22, Color(1, 1, 1, 0.92), false, 0)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_child(sl)
	var pc := HBoxContainer.new()
	pc.add_theme_constant_override("separation", 14)
	pc.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(_center(_play))
	box.add_child(pc)
	var sb := _menu_btn(pc, "Bölüm Seç", UI.BLUE, null, "", 230)
	sb.pressed.connect(func(): Game.main.show_select(c.x))
	var tb := _menu_btn(pc, "Boss Kulesi", UI.RED, null, "", 230)
	tb.pressed.connect(func(): Game.main.show_tower())
	var eb := _menu_btn(pc, "Sonsuz Koşu", UI.PURPLE, null, "", 230)
	eb.pressed.connect(func(): Game.main.play_run("endless", -1))
	var db := _menu_btn(pc, "Günün Bölümü", UI.ORANGE, null, "run_daily", 240)
	db.pressed.connect(func(): Game.main.play_run("daily", -1))
	# everything else: one tidy bar along the bottom
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_top = -92.0
	bar.offset_bottom = -30.0
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_ui.add_child(bar)
	_menu_btn(bar, "Mağaza", UI.YELLOW, ShopScript, "", 128, 22)
	_menu_btn(bar, "Gemi", UI.BLUE, ShipScript, "", 104, 22)
	_menu_btn(bar, "Sezon", UI.ORANGE, SeasonScript, "season", 110, 22)
	_menu_btn(bar, "Çark", UI.RED, WheelScript, "wheel", 100, 22)
	_menu_btn(bar, "Görevler", UI.CREAM, MissionsScript, "missions", 130, 22)
	_menu_btn(bar, "Rozetler", UI.PURPLE, BadgesScript, "ach", 128, 22)
	_menu_btn(bar, "Sandık", UI.CREAM, ChestScript, "chests", 114, 22)
	_menu_btn(bar, "Ödül", UI.GREEN, DailyScript, "daily", 96, 22)
	var st := UI.button("Ayarlar", UI.CREAM, 22, 120)
	st.pressed.connect(_settings)
	bar.add_child(st)
	if not OS.has_feature("web") and not OS.has_feature("mobile"):
		var q := UI.button("Çıkış", UI.GREY, 22, 96)
		q.pressed.connect(func(): get_tree().quit())
		bar.add_child(q)
	# gold, top left
	var gp := PanelContainer.new()
	var gsb := UI.box(UI.CREAM, 26, 5, 5)
	gsb.content_margin_top = 4
	gsb.content_margin_bottom = 6
	gp.add_theme_stylebox_override("panel", gsb)
	gp.position = Vector2(16, 14)
	_ui.add_child(gp)
	var gh := HBoxContainer.new()
	gh.add_theme_constant_override("separation", 6)
	gp.add_child(gh)
	var gi := TextureRect.new()
	gi.texture = Game.tex("tiles/hud_coin")
	gi.custom_minimum_size = Vector2(40, 40)
	gi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gh.add_child(gi)
	_gold = UI.label(str(Game.gold()), 32, UI.YELLOW)
	gh.add_child(_gold)
	Meta.changed.connect(_on_meta)
	_on_meta()
	if Meta.daily_ready() and not Meta.daily_prompted and Game.capture_dir == "":
		Meta.daily_prompted = true
		get_tree().create_timer(0.7).timeout.connect(func():
			if is_inside_tree() and _open == null:
				_open_screen(DailyScript))
	_play.call_deferred("grab_focus")
	Sfx.music("title")


func _shop() -> void:
	_open_screen(ShopScript)


func _center(c: Control) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.add_child(c)
	return cc


func _menu_btn(row: HBoxContainer, text: String, col: Color, scr: Script, badge: String, w: float, fs: int = 26) -> Button:
	var b := UI.button(text, col, fs, w)
	if scr != null:
		b.pressed.connect(func(): _open_screen(scr))
	row.add_child(b)
	if badge != "":
		var dot := Control.new()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.anchor_left = 1.0
		dot.anchor_right = 1.0
		dot.offset_left = -12.0
		dot.offset_right = -12.0
		dot.offset_top = -8.0
		dot.offset_bottom = -8.0
		dot.draw.connect(func(): _draw_badge(dot, badge))
		b.add_child(dot)
		_badges.append(dot)
	return b


func _draw_badge(dot: Control, key: String) -> void:
	var v = Meta.badges().get(key, 0)
	var n := int(v) if not (v is bool) else (1 if v else 0)
	if n <= 0:
		return
	var p := Vector2(0, 4 + sin(_t * 6.0) * 2.0)
	dot.draw_circle(p, 17.0, UI.INK)
	dot.draw_circle(p, 13.0, UI.RED)
	var txt := "!" if v is bool else str(n)
	dot.draw_string(Game.font_title, p + Vector2(-20, 8), txt, HORIZONTAL_ALIGNMENT_CENTER, 40, 22, Color.WHITE)


func _open_screen(scr: Script) -> void:
	if _open != null and is_instance_valid(_open):
		return
	var w = scr.new()
	_open = w
	w.closed.connect(func():
		_open = null
		_play.grab_focus())
	add_child(w)


func _on_meta() -> void:
	_gold.text = str(Game.gold())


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
	for d in _badges:
		d.queue_redraw()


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
	Cosmetics.draw_hat(_scene, Game.hat(), Vector2(0, float(Cosmetics.HEAD_TOP.get(frame, 31.0)) - 126.0), _t)
	_scene.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_logo() -> void:
	var vs := _logo.size
	var cx := vs.x * 0.5
	var top := 6.0
	var word := "BLIP"
	var size := 150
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
	var r := Rect2(cx - sw * 0.5, top + 138.0, sw, 56)
	UI.pill(_logo, r, UI.YELLOW)
	_logo.draw_string(f, Vector2(r.position.x, r.position.y + 44), sub, HORIZONTAL_ALIGNMENT_CENTER, sw, 40, UI.INK)
	# footer
	var stars := Game.total_stars()
	var foot := "Yıldız: %d   ·   Toplam ölüm: %d" % [stars, Game.total_deaths()]
	UI.text(_logo, Vector2(0, vs.y - 6.0), foot, 18, Color.WHITE, 1, vs.x, Game.font_ui)
	_logo.draw_string(Game.font_ui, Vector2(vs.x - 16.0 - 600.0, 30), "Grafik ve ses: Kenney, Juhani Junkala (CC0)", HORIZONTAL_ALIGNMENT_RIGHT, 600.0, 16, Color(UI.INK, 0.55))

extends Node3D
## Title screen: the masked hero stands on a cliff edge in front of the moon, scarf in the wind,
## bamboo forest and mist below. Menu: BAŞLA / AYARLAR / ÇIKIŞ.

const SceneryScript = preload("res://scripts/scenery.gd")
const WorldScript = preload("res://scripts/world.gd")
const RigScript = preload("res://scripts/rig.gd")
const Poses = preload("res://scripts/poses.gd")
const MenuScript = preload("res://scripts/ui_menu.gd")
const StageData = preload("res://scripts/stage_data.gd")

var hero
var cam: Camera3D
var _t := 0.0
var _menu
var _settings
var _ui: CanvasLayer
var _title_root: Control
var _set_root: Control


func _ready() -> void:
	var w = WorldScript.new()
	w.add_solid(-60.0, -30.0, 1.2, 0.0)
	w.add_solid(-60.0, 0.0, -2.5, 0.8)
	var base: Dictionary = StageData.STAGES[0]
	var d := {"name": "title", "theme": base["theme"].duplicate(), "cam_min_x": -20.0, "cam_max_x": 40.0,
		"shrines": [], "exit": []}
	d["theme"]["moon_pos"] = Vector2(0.62, 0.62)
	var sc = SceneryScript.new()
	add_child(sc)
	sc.build(d, w)
	cam = Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	cam.position = Vector3(-2.2, 2.0, 9.0)
	cam.rotation_degrees = Vector3(-3.0, 0, 0)
	cam.current = true
	sc.make_sky(cam)
	var amb := Node3D.new()
	cam.add_child(amb)
	amb.position = Vector3(0, -1.0, -10.0)
	sc.make_ambient_particles(amb)
	hero = RigScript.new()
	add_child(hero)
	hero.setup({"style": "hero", "body": Color(0.045, 0.045, 0.06), "head": Color(0.93, 0.91, 0.86),
		"accent": Color(0.8, 0.06, 0.09), "scarf": true})
	hero.position = Vector3(0.55, 0.0, 0.0)
	hero.face(1.0, true)
	hero.snap_pose(Poses.idle(0.0))
	hero.reset_scarf()

	_ui = CanvasLayer.new()
	add_child(_ui)
	_title_root = Control.new()
	_title_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_root.draw.connect(_draw_title)
	_ui.add_child(_title_root)
	_menu = MenuScript.new()
	_menu.anchor_left = 0.22
	_menu.anchor_right = 0.22
	_menu.anchor_top = 0.56
	_menu.anchor_bottom = 0.56
	_menu.set_items(["BAŞLA", "AYARLAR", "ÇIKIŞ"] if not OS.has_feature("web") else ["BAŞLA", "AYARLAR"])
	_menu.chosen.connect(_on_menu)
	_ui.add_child(_menu)
	_build_settings()
	Sfx.music("title")
	Sfx.ambience("ambient_night")


func _process(dt: float) -> void:
	_t += dt
	hero.set_pose(Poses.idle(_t), 6.0)
	hero.tick(dt)
	cam.position.x = -2.2 + sin(_t * 0.15) * 0.25
	cam.position.y = 2.0 + sin(_t * 0.21) * 0.12
	_title_root.queue_redraw()


func _draw_title() -> void:
	var vs := _title_root.size
	var c := Vector2(vs.x * 0.22, vs.y * 0.24)
	var a := clampf(_t / 1.2, 0.0, 1.0)
	var f: Font = Game.font_title
	var big := "STICK KUNG FU"
	var sz := f.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, 64)
	_title_root.draw_string_outline(f, c + Vector2(-sz.x * 0.5, 0), big, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, 12, Color(0, 0, 0, 0.6 * a))
	_title_root.draw_string(f, c + Vector2(-sz.x * 0.5, 0), big, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Color(0.96, 0.94, 0.88, a))
	var sub := "F I G H T"
	var sz2 := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 34)
	_title_root.draw_line(c + Vector2(-sz.x * 0.5, 22), c + Vector2(sz.x * 0.5, 22), Color(0.9, 0.85, 0.75, 0.5 * a), 2.0, true)
	_title_root.draw_string(f, c + Vector2(-sz2.x * 0.5, 64), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(0.85, 0.82, 0.75, a))
	# red seal stamp with "3D"
	var sc := c + Vector2(sz.x * 0.5 + 34, -36)
	_title_root.draw_rect(Rect2(sc - Vector2(28, 28), Vector2(56, 56)), Color(0.7, 0.07, 0.07, 0.9 * a))
	_title_root.draw_rect(Rect2(sc - Vector2(23, 23), Vector2(46, 46)), Color(0.96, 0.9, 0.85, 0.85 * a), false, 2.0)
	var s3 := f.get_string_size("3D", HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
	_title_root.draw_string(f, sc + Vector2(-s3.x * 0.5, 9), "3D", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.98, 0.94, 0.88, a))
	var hint := "Dokun / Enter" if not Game.touch_enabled else ""
	if hint != "":
		var fu: Font = Game.font_ui
		_title_root.draw_string(fu, Vector2(24, vs.y - 24), "v1.0  ·  Bölüm I: Gece Bambu Ormanı", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.6, 0.6, 0.6, 0.7))


func _on_menu(i: int) -> void:
	match i:
		0:
			Game.main.start_stage(0)
		1:
			_menu.visible = false
			_menu.enabled = false
			_set_root.visible = true
			_settings.enabled = true
			_settings.set_items(_settings_items(), 0)
		2:
			get_tree().quit()


# ---------------------------------------------------------------- settings

func _settings_items() -> Array:
	var sv: float = Game.get_setting("sfx", 0.8)
	var mv: float = Game.get_setting("music", 0.6)
	var tm: String = Game.get_setting("touch", "auto")
	var tname: String = {"auto": "OTOMATİK", "on": "AÇIK", "off": "KAPALI"}.get(tm, "OTOMATİK")
	var sh: bool = Game.get_setting("shake", true)
	var cn: bool = Game.get_setting("cinema", true)
	return ["SES  %d%%" % int(round(sv * 100.0)), "MÜZİK  %d%%" % int(round(mv * 100.0)),
		"DOKUNMATİK: " + tname, "SARSINTI: " + ("AÇIK" if sh else "KAPALI"),
		"SİNEMATİK ANLAR: " + ("AÇIK" if cn else "KAPALI"), "GERİ"]


func _build_settings() -> void:
	_set_root = Control.new()
	_set_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_set_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_root.visible = false
	_ui.add_child(_set_root)
	_settings = MenuScript.new()
	_settings.anchor_left = 0.22
	_settings.anchor_right = 0.22
	_settings.anchor_top = 0.5
	_settings.anchor_bottom = 0.5
	_settings.font_size = 28
	_settings.line_h = 50.0
	_settings.enabled = false
	_set_root.add_child(_settings)
	_settings.chosen.connect(_on_setting)
	_settings.back.connect(_close_settings)


func _close_settings() -> void:
	_set_root.visible = false
	_settings.enabled = false
	_menu.visible = true
	_menu.enabled = true


func _on_setting(i: int) -> void:
	var sv: float = Game.get_setting("sfx", 0.8)
	var mv: float = Game.get_setting("music", 0.6)
	match i:
		0:
			sv = 0.0 if sv >= 0.99 else minf(1.0, sv + 0.2)
			Sfx.set_volumes(sv, mv)
		1:
			mv = 0.0 if mv >= 0.99 else minf(1.0, mv + 0.2)
			Sfx.set_volumes(sv, mv)
		2:
			var order := ["auto", "on", "off"]
			var cur: String = Game.get_setting("touch", "auto")
			var nx: String = order[(order.find(cur) + 1) % 3]
			Game.set_setting("touch", nx)
			if nx == "on":
				Game.touch_enabled = true
			elif nx == "off":
				Game.touch_enabled = false
			else:
				Game.touch_enabled = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
		3:
			Game.set_setting("shake", not bool(Game.get_setting("shake", true)))
		4:
			Game.set_setting("cinema", not bool(Game.get_setting("cinema", true)))
		5:
			_close_settings()
			return
	_settings.set_items(_settings_items(), i)

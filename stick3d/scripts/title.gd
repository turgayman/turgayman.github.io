extends Node3D
## Title screen: the masked hero stands on a cliff edge in front of the moon, scarf in the wind,
## bamboo forest and mist below. Menu: HİKÂYE (the Saga Map) / DOJO / GÜNLÜK ÖDÜL / AYARLAR / ÇIKIŞ.
## The daily reward scroll opens by itself once a day.

const SceneryScript = preload("res://scripts/scenery.gd")
const WorldScript = preload("res://scripts/world.gd")
const RigScript = preload("res://scripts/rig.gd")
const Poses = preload("res://scripts/poses.gd")
const MenuScript = preload("res://scripts/ui_menu.gd")
const StageData = preload("res://scripts/stage_data.gd")
const ResultsScript = preload("res://scripts/results.gd")

var hero
var cam: Camera3D
var _t := 0.0
var _menu
var _settings
var _ui: CanvasLayer
var _title_root: Control
var _set_root: Control
var _scenery
var _sky_mat: ShaderMaterial
var _start_t := -1.0
var _kata_t := 0.0
var _flash: ColorRect
var _daily_root: Control
var _daily_menu
var _daily_t := -1.0
var _daily_got := 0
var _daily_auto := false

const CAM_FROM := Vector3(-1.6, 0.9, 7.6)
const HERO_X := 0.55


## A few dark stalks at the edges of the frame, close to the camera, swaying.
func _frame_bamboo(sc) -> void:
	var mat: ShaderMaterial = sc._bamboo_mat(Color(0.05, 0.08, 0.07), true, 0.35)
	var stalk := CylinderMesh.new()
	stalk.top_radius = 1.0
	stalk.bottom_radius = 1.0
	stalk.height = 1.0
	stalk.rings = 8
	for p in [[-6.6, 1.5, 0.16], [-5.6, 0.6, 0.12], [-7.4, -0.4, 0.2], [5.2, 1.0, 0.15], [6.4, -1.0, 0.2]]:
		var mi := MeshInstance3D.new()
		mi.mesh = stalk
		mi.material_override = mat
		mi.scale = Vector3(p[2], 22.0, p[2])
		mi.position = Vector3(p[0], 8.0, p[1])
		mi.rotation.z = randf_range(-0.05, 0.05)
		add_child(mi)

func _ready() -> void:
	var w = WorldScript.new()
	w.add_solid(-60.0, -30.0, 1.2, 0.0)
	var base: Dictionary = StageData.STAGES[0]
	var d := {"name": "title", "theme": base["theme"].duplicate(), "cam_min_x": -20.0, "cam_max_x": 40.0,
		"shrines": [], "exit": []}
	# an open vista: no forest wall behind the hero, just mist, far ridges and a huge moon
	d["theme"]["deco"] = "vista"
	d["theme"]["moon_r"] = 6.0
	d["theme"]["ridge_y"] = -16.0  # low ridges so the hero stands against the moon
	d["theme"]["fog_density"] = 0.008
	var sc = SceneryScript.new()
	add_child(sc)
	sc.build(d, w)
	_scenery = sc
	cam = Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	cam.position = CAM_FROM
	cam.rotation_degrees = Vector3(6.0, 0, 0)  # a low camera looking up at the hero
	cam.current = true
	sc.make_sky(cam)
	_frame_bamboo(sc)
	var amb := Node3D.new()
	cam.add_child(amb)
	amb.position = Vector3(0, -1.0, -10.0)
	sc.make_ambient_particles(amb)
	hero = RigScript.new()
	add_child(hero)
	var mk: Dictionary = Meta.mask()
	hero.setup({"style": "hero", "body": Color(0.022, 0.022, 0.028), "head": mk["col"], "eye": mk["eye"],
		"accent": Meta.scarf_color(), "scarf": true, "weapon": "katana", "grip_hand": true, "belt": Meta.belt()["col"]})
	hero.position = Vector3(HERO_X, 0.0, 0.0)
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
	_menu.anchor_top = 0.52
	_menu.anchor_bottom = 0.52
	_menu.font_size = 30
	_menu.line_h = 50.0
	_menu.set_items(_menu_items())
	_menu.chosen.connect(_on_menu)
	_ui.add_child(_menu)
	_build_settings()
	_build_daily()
	_menu.modulate.a = 0.0
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(1, 1, 1, 0)
	_ui.add_child(_flash)
	for c in cam.get_children():
		if c is MeshInstance3D and c.material_override is ShaderMaterial:
			_sky_mat = c.material_override
	Sfx.music("title")
	Sfx.ambience("ambient_night")


func _process(dt: float) -> void:
	_t += dt
	# the hero breathes in the wind, and now and then runs a slow kata
	_kata_t += dt
	var kk := _kata_t - 6.0
	var kata_len: float = RigScript.clip_len("n_slash3") / 0.7
	if _start_t >= 0.0:
		hero.play("n_dash", 0.2)
	elif kk > 0.0 and kk < kata_len:
		hero.play("n_slash3", 0.15, 0.7)
	else:
		if kk >= kata_len:
			_kata_t = 0.0
		hero.play("n_idle", 0.3, 0.8)
	hero.tick(dt)
	# a slow push in, then idle drift
	var push := 1.0 - exp(-_t * 0.35)
	cam.position = CAM_FROM.lerp(Vector3(-1.1, 1.0, 6.6), push) + Vector3(sin(_t * 0.15) * 0.18, sin(_t * 0.21) * 0.08, 0)
	if _start_t >= 0.0:
		# BAŞLA: the camera rushes the hero, a flash, then the stage
		_start_t += dt
		var k := Poses._ease(clampf(_start_t / 0.7, 0.0, 1.0))
		cam.position = cam.position.lerp(Vector3(HERO_X - 0.2, 1.5, 2.2), k)
		cam.fov = lerpf(40.0, 30.0, k)
		_flash.color.a = clampf((_start_t - 0.45) / 0.25, 0.0, 1.0) * 0.8
	_place_moon()
	if not _daily_auto and _t > 2.2 and Meta.daily_ready() and Game.capture_dir == "":
		_daily_auto = true
		_open_daily()
	if _daily_t >= 0.0:
		_daily_t += dt
		_daily_root.queue_redraw()
	_menu.modulate.a = clampf((_t - 1.6) / 0.6, 0.0, 1.0) * (1.0 if _start_t < 0.0 else maxf(0.0, 1.0 - _start_t * 4.0))
	_title_root.queue_redraw()


## Keeps the moon right behind the hero's head, wherever the camera drifts.
func _place_moon() -> void:
	if _sky_mat == null:
		return
	var vs := get_viewport().get_visible_rect().size
	var sp := cam.unproject_position(Vector3(HERO_X + 0.25, 1.45, 0.0)) / vs
	var hh := 2.0 * 190.0 * tan(deg_to_rad(cam.fov * 0.5))
	var ww := hh * vs.x / vs.y
	var uvx := 0.5 + (sp.x - 0.5) * ww / 380.0
	var uvy := 0.5 + ((0.5 - sp.y) * hh - 6.0) / 150.0
	_sky_mat.set_shader_parameter("moon_pos", Vector2(uvx, uvy))


## An ink brush swash: thick where the brush lands, dry and broken where it lifts off.
func _brush(from: Vector2, length: float, thick: float, reveal: float, col: Color, streaks: bool = true) -> void:
	var n := 40
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for i in n + 1:
		var u := float(i) / float(n) * reveal
		var x := from.x + u * length
		var prof := sin(minf(u * 6.0, 1.0) * PI * 0.5) * (1.0 - pow(u, 3.0) * 0.75)
		var wob := sin(u * 23.0) * 0.06 + sin(u * 51.0 + 1.0) * 0.04
		top.append(Vector2(x, from.y - thick * 0.5 * prof * (1.0 + wob) + u * thick * 0.25))
		bot.append(Vector2(x, from.y + thick * 0.5 * prof * (1.0 - wob) + u * thick * 0.18))
	var poly := top.duplicate()
	bot.reverse()
	poly.append_array(bot)
	_title_root.draw_colored_polygon(poly, col)
	# dry bristle streaks trailing off the end
	for j in (7 if streaks else 0):
		var yy := from.y + (float(j) / 6.0 - 0.5) * thick * 0.7
		var start := length * (0.62 + 0.05 * float((j * 3) % 5))
		var endx := length * (0.9 + 0.04 * float((j * 7) % 4))
		var e := minf(endx, length * reveal)
		if e > start:
			_title_root.draw_line(Vector2(from.x + start, yy + start / length * thick * 0.22), Vector2(from.x + e, yy + e / length * thick * 0.24),
				Color(col.r, col.g, col.b, col.a * 0.9), maxf(1.5, thick * 0.022), true)


func _draw_title() -> void:
	if _daily_t >= 0.0:
		return
	var vs := _title_root.size
	var c := Vector2(vs.x * 0.24, vs.y * 0.26)
	var reveal := Poses._ease(clampf((_t - 0.3) / 0.7, 0.0, 1.0))
	var fade := 1.0 if _start_t < 0.0 else maxf(0.0, 1.0 - _start_t * 3.0)
	if reveal > 0.0 and fade > 0.0:
		_brush(Vector2(c.x - vs.x * 0.2, c.y - 20.0), vs.x * 0.42, 150.0, reveal, Color(0.0, 0.0, 0.0, 0.72 * fade))
		_brush(Vector2(c.x - vs.x * 0.16, c.y + 52.0), vs.x * 0.3, 16.0, Poses._ease(clampf((_t - 0.8) / 0.5, 0.0, 1.0)), Color(0.62, 0.05, 0.05, 0.9 * fade))
		# a soft wash of ink behind the menu so it reads on the bright sky
		var mr := Poses._ease(clampf((_t - 1.4) / 0.6, 0.0, 1.0))
		if mr > 0.0:
			_brush(Vector2(vs.x * 0.22 - 170.0, vs.y * 0.62), 340.0, 200.0, mr, Color(0.0, 0.0, 0.0, 0.36 * fade), false)
	var a := clampf((_t - 0.7) / 0.8, 0.0, 1.0)
	if _start_t >= 0.0:
		a *= maxf(0.0, 1.0 - _start_t * 3.0)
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
	# purse and stars, top right
	var gs := str(Meta.gold())
	var gw := f.get_string_size(gs, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	var gp := Vector2(vs.x - 44, 52)
	_title_root.draw_circle(gp, 15, Color(1.0, 0.75, 0.2, a))
	_title_root.draw_circle(gp, 10, Color(0.85, 0.55, 0.1, a))
	_title_root.draw_string_outline(f, gp + Vector2(-26 - gw, 10), gs, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 6, Color(0, 0, 0, 0.6 * a))
	_title_root.draw_string(f, gp + Vector2(-26 - gw, 10), gs, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1.0, 0.9, 0.6, a))
	var ts := str(Meta.total_stars())
	var tsw := f.get_string_size(ts, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	var sp := gp + Vector2(-26 - gw - 40, 0)
	_title_root.draw_colored_polygon(ResultsScript.star_points(sp, 15), Color(1.0, 0.8, 0.3, a))
	_title_root.draw_string_outline(f, sp + Vector2(-22 - tsw, 10), ts, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 6, Color(0, 0, 0, 0.6 * a))
	_title_root.draw_string(f, sp + Vector2(-22 - tsw, 10), ts, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1.0, 0.9, 0.6, a))
	var hint := "Dokun / Enter" if not Game.touch_enabled else ""
	if hint != "":
		var fu: Font = Game.font_ui
		_title_root.draw_string(fu, Vector2(24, vs.y - 24), "v1.4  ·  Destan: 5 bölüm  ·  Hayatta Kalma  ·  Wi-Fi ve çevrimiçi: düello, birlikte oyun", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.6, 0.6, 0.6, 0.7))


func _menu_items() -> Array:
	var daily := "GÜNLÜK ÖDÜL" + ("  !" if Meta.daily_ready() else "")
	var way := "YOL" + ("  !" if Meta.quests_ready() + Meta.achs_ready() > 0 else "")
	var l := ["HİKÂYE", "DÜELLO · BİRLİKTE", "DOJO", way, daily, "AYARLAR"]
	if not OS.has_feature("web"):
		l.append("ÇIKIŞ")
	return l


func _on_menu(i: int) -> void:
	match i:
		0:
			if _start_t < 0.0:
				_start_t = 0.0
				_menu.enabled = false
				Sfx.play("swing_heavy", -2.0, 0.8)
				Sfx.play("gong", -8.0, 1.2)
				# a brand new player goes straight into the first fight; everyone else sees the map
				var first := Meta.total_stars() == 0 and not Game.stage_unlocked(1)
				get_tree().create_timer(0.55).timeout.connect(func():
					if first:
						Game.main.start_stage(0)
					else:
						Game.main.show_map())
		1:
			Game.main.show_lobby()
		2:
			Game.main.show_dojo()
		3:
			Game.main.show_path()
		4:
			_open_daily()
		5:
			_menu.visible = false
			_menu.enabled = false
			_set_root.visible = true
			_settings.enabled = true
			_settings.set_items(_settings_items(), 0)
		6:
			get_tree().quit()


# ---------------------------------------------------------------- daily reward

func _build_daily() -> void:
	_daily_root = Control.new()
	_daily_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_daily_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_daily_root.visible = false
	_daily_root.draw.connect(_draw_daily)
	_ui.add_child(_daily_root)
	_daily_menu = MenuScript.new()
	_daily_menu.anchor_left = 0.5
	_daily_menu.anchor_right = 0.5
	_daily_menu.anchor_top = 0.8
	_daily_menu.anchor_bottom = 0.8
	_daily_menu.font_size = 30
	_daily_menu.enabled = false
	_daily_root.add_child(_daily_menu)
	_daily_menu.chosen.connect(_on_daily)
	_daily_menu.back.connect(_close_daily)


func _open_daily() -> void:
	_menu.enabled = false
	_menu.visible = false
	_daily_root.visible = true
	_daily_menu.enabled = true
	_daily_got = 0
	_daily_t = 0.0
	_daily_menu.set_items(["AL", "KAPAT"] if Meta.daily_ready() else ["KAPAT"], 0)
	Sfx.play("gong", -8.0, 1.3)


func _close_daily() -> void:
	_daily_root.visible = false
	_daily_menu.enabled = false
	_daily_t = -1.0
	_menu.visible = true
	_menu.enabled = true
	_menu.set_items(_menu_items(), 4 if Meta.daily_ready() else 0)


func _on_daily(i: int) -> void:
	if i == 0 and Meta.daily_ready():
		_daily_got = Meta.claim_daily()
		_daily_t = 0.0
		Sfx.play("coin", -2.0, 1.0)
		Sfx.play("gong", -4.0, 1.5)
		_daily_menu.set_items(["KAPAT"], 0)
		return
	_close_daily()


func _draw_daily() -> void:
	var r := _daily_root
	var vs := r.size
	var a := clampf(_daily_t / 0.3, 0.0, 1.0)
	r.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0.01, 0.72 * a))
	var f: Font = Game.font_title
	var fu: Font = Game.font_ui
	var title := "GÜNLÜK ÖDÜL"
	var tw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
	r.draw_string_outline(f, Vector2(vs.x * 0.5 - tw * 0.5, vs.y * 0.2), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, 8, Color(0, 0, 0, a))
	r.draw_string(f, Vector2(vs.x * 0.5 - tw * 0.5, vs.y * 0.2), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(0.96, 0.93, 0.86, a))
	var sub := "Her gün gel, zincir uzadıkça ödül büyür. Yedinci gün büyük kese!"
	var sw := fu.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	r.draw_string(fu, Vector2(vs.x * 0.5 - sw * 0.5, vs.y * 0.2 + 38), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.8, 0.8, 0.78, a))
	var today := Meta.daily_day()
	var ready := Meta.daily_ready()
	var n: int = Meta.DAILY.size()
	var cw := minf(130.0, (vs.x - 120.0) / n)
	var x0 := vs.x * 0.5 - cw * n * 0.5
	var y0 := vs.y * 0.36
	for i in n:
		var rc := Rect2(x0 + i * cw + 6, y0, cw - 12, 170 if i == n - 1 else 150)
		var claimed := i < today or (i == today and not ready)
		var cur := i == today and ready
		var just := i == today and _daily_got > 0
		var bgc := Color(0.1, 0.09, 0.1, 0.9 * a)
		if cur:
			bgc = Color(0.45, 0.06, 0.06, 0.95 * a)
		elif claimed:
			bgc = Color(0.15, 0.13, 0.1, 0.9 * a)
		r.draw_rect(rc, bgc)
		var edge := Color(1.0, 0.75, 0.3, a) if cur or just else Color(1, 1, 1, 0.15 * a)
		r.draw_rect(rc, edge, false, 2.0 if cur else 1.0)
		var day := "GÜN " + str(i + 1)
		var dw := fu.get_string_size(day, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		r.draw_string(fu, Vector2(rc.get_center().x - dw * 0.5, rc.position.y + 26), day, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.85, 0.85, 0.85, a))
		var cc := rc.get_center() + Vector2(0, 4)
		var big := i == n - 1
		var cr := 22.0 if big else 16.0
		if just:
			cr *= 1.0 + maxf(0.0, 1.0 - _daily_t * 2.0) * 0.8
		for k in (3 if big else 1):
			var off := Vector2((float(k) - 1.0) * 14.0, -absf(float(k) - 1.0) * -6.0) if big else Vector2.ZERO
			r.draw_circle(cc + off, cr, Color(1.0, 0.75, 0.2, a * (0.45 if claimed and not just else 1.0)))
			r.draw_circle(cc + off, cr * 0.66, Color(0.85, 0.55, 0.1, a * (0.45 if claimed and not just else 1.0)))
		var amt := str(Meta.DAILY[i])
		var aw := f.get_string_size(amt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		r.draw_string(f, Vector2(rc.get_center().x - aw * 0.5, rc.end.y - 18), amt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1.0, 0.88, 0.5, a))
		if claimed and not just:
			r.draw_polyline(PackedVector2Array([cc + Vector2(-14, 0), cc + Vector2(-4, 10), cc + Vector2(16, -12)]), Color(0.6, 0.95, 0.6, a), 4.0, true)
	if _daily_got > 0:
		var k2 := clampf(_daily_t / 0.4, 0.0, 1.0)
		var msg := "+" + str(_daily_got) + " altın!"
		var mw := f.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		r.draw_string_outline(f, Vector2(vs.x * 0.5 - mw * 0.5, vs.y * 0.69), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, 8, Color(0, 0, 0, k2))
		r.draw_string(f, Vector2(vs.x * 0.5 - mw * 0.5, vs.y * 0.69), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1.0, 0.85, 0.35, k2))
	elif not ready:
		var msg2 := "Bugünkü ödülü aldın. Yarın yine gel!"
		var mw2 := fu.get_string_size(msg2, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		r.draw_string(fu, Vector2(vs.x * 0.5 - mw2 * 0.5, vs.y * 0.69), msg2, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.8, 0.8, 0.8, a))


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

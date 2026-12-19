extends Node
## The Dojo: spend gold on training (more health masks, starting chi, harder blows, a gold
## magnet) and on costumes (scarves and masks, some sealed until enough stars are earned).
## The hero stands on a lantern-lit mat in a live 3D preview and tries on whatever is chosen.

const RigScript = preload("res://scripts/rig.gd")
const Poses = preload("res://scripts/poses.gd")
const ResultsScript = preload("res://scripts/results.gd")

const TABS := ["EĞİTİM", "NEON", "GÖZ"]

var tab := 0
var sel := 0
var _c: Control
var _vp: SubViewport
var _vpc: SubViewportContainer
var _hero
var _hero_key := ""
var _t := 0.0
var _msg := ""
var _msg_t := 0.0
var _msg_good := true
var _pop := 0.0
var _rows: Array[Rect2] = []
var _tab_rects: Array[Rect2] = []
var _back_rect := Rect2()
var _kata_t := 0.0


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.04, 0.05)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bg)
	# the 3D preview on the left
	_vpc = SubViewportContainer.new()
	_vpc.stretch = true
	_vpc.anchor_left = 0.0
	_vpc.anchor_right = 0.42
	_vpc.anchor_top = 0.0
	_vpc.anchor_bottom = 1.0
	_vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_vpc)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = false
	_vp.msaa_3d = Viewport.MSAA_2X
	_vpc.add_child(_vp)
	_build_room()
	_c = Control.new()
	_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_PASS
	_c.draw.connect(_draw_ui)
	_c.gui_input.connect(_on_gui)
	layer.add_child(_c)
	Sfx.music("title")
	_refresh_hero()


func _build_room() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.07, 0.05, 0.06)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.35, 0.3, 0.32)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.6
	env.environment = e
	_vp.add_child(env)
	var cam := Camera3D.new()
	cam.fov = 34.0
	cam.position = Vector3(0.0, 1.25, 4.6)
	cam.rotation_degrees = Vector3(-6.0, 0.0, 0.0)
	_vp.add_child(cam)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.85, 0.7)
	key.light_energy = 1.4
	key.rotation_degrees = Vector3(-35.0, 35.0, 0.0)
	key.shadow_enabled = true
	_vp.add_child(key)
	var rim := OmniLight3D.new()
	rim.light_color = Color(0.9, 0.25, 0.2)
	rim.light_energy = 2.5
	rim.omni_range = 6.0
	rim.position = Vector3(-1.4, 2.0, -1.6)
	_vp.add_child(rim)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.6, 0.25)
	lamp.light_energy = 1.6
	lamp.omni_range = 5.0
	lamp.position = Vector3(1.6, 1.4, 0.8)
	_vp.add_child(lamp)
	# a wooden floor, a woven mat and a back wall of paper screens
	var floor_m := StandardMaterial3D.new()
	floor_m.albedo_color = Color(0.22, 0.14, 0.09)
	floor_m.roughness = 0.6
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(14, 10)
	fl.mesh = pm
	fl.material_override = floor_m
	_vp.add_child(fl)
	var mat := MeshInstance3D.new()
	var mb := BoxMesh.new()
	mb.size = Vector3(2.4, 0.03, 1.6)
	mat.mesh = mb
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.55, 0.48, 0.3)
	mat.material_override = mm
	mat.position = Vector3(0, 0.015, 0)
	_vp.add_child(mat)
	var wall := MeshInstance3D.new()
	var wq := QuadMesh.new()
	wq.size = Vector2(14, 6)
	wall.mesh = wq
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.85, 0.75, 0.6)
	wm.emission_enabled = true
	wm.emission = Color(1.0, 0.7, 0.4)
	wm.emission_energy_multiplier = 0.18
	wall.material_override = wm
	wall.position = Vector3(0, 3.0, -3.0)
	_vp.add_child(wall)
	var beam_m := StandardMaterial3D.new()
	beam_m.albedo_color = Color(0.08, 0.05, 0.04)
	for x in [-3.0, -1.5, 0.0, 1.5, 3.0]:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 6.0, 0.08)
		b.mesh = bm
		b.material_override = beam_m
		b.position = Vector3(x, 3.0, -2.95)
		_vp.add_child(b)
	for y in [1.2, 2.4, 3.6]:
		var b2 := MeshInstance3D.new()
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(14.0, 0.05, 0.08)
		b2.mesh = bm2
		b2.material_override = beam_m
		b2.position = Vector3(0, y, -2.95)
		_vp.add_child(b2)


## What the hero should be wearing right now: the chosen row is tried on.
func _look() -> Dictionary:
	var mk: Dictionary = Meta.mask()
	var sc: Color = Meta.scarf_color()
	if tab == 1:
		sc = Meta.SCARVES[sel]["col"]
	elif tab == 2:
		mk = Meta.MASKS[sel]
	return {"mask": mk, "scarf": sc}


func _refresh_hero() -> void:
	var lk := _look()
	var key := str(lk["mask"]["id"]) + str(lk["scarf"])
	if key == _hero_key:
		return
	_hero_key = key
	var old_rot := 0.0
	if _hero != null:
		old_rot = _hero.rotation.y
		_hero.queue_free()
	_hero = RigScript.new()
	_vp.add_child(_hero)
	_hero.setup({"style": "hero", "body": Color(0.022, 0.022, 0.028), "head": lk["mask"]["col"], "eye": lk["mask"]["eye"],
		"accent": lk["scarf"], "scarf": true, "size": 1.0, "weapon": "katana", "grip_hand": true, "belt": Meta.belt()["col"]})
	_hero.face(1.0, true)
	_hero.rotation.y = old_rot
	_hero.snap_pose(Poses.idle(_t))
	_hero.reset_scarf()


func _items() -> Array:
	match tab:
		0:
			return Meta.UPGRADES
		1:
			return Meta.SCARVES
	return Meta.MASKS


func _process(dt: float) -> void:
	_t += dt
	_msg_t = maxf(0.0, _msg_t - dt)
	_pop = maxf(0.0, _pop - dt * 2.5)
	if _hero != null:
		_kata_t += dt
		var kk := _kata_t - 4.0
		var kata_len: float = RigScript.clip_len("n_slash1") / 0.8
		if _pop > 0.0:
			_hero.play("n_up_slash", 0.1)
		elif kk > 0.0 and kk < kata_len:
			_hero.play("n_slash1", 0.15, 0.8)
		else:
			if kk >= kata_len:
				_kata_t = 0.0
			_hero.play("n_idle", 0.3, 0.8)
		_hero.wind = 0.6
		_hero.tick(dt)
		_hero.rotation.y = sin(_t * 0.4) * 0.6 - 0.3
	_c.queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if Game.is_changing():
		return
	if e.is_action_pressed("left", true):
		_set_tab(tab - 1)
	elif e.is_action_pressed("right", true):
		_set_tab(tab + 1)
	elif e.is_action_pressed("up", true):
		_set_sel(sel - 1)
	elif e.is_action_pressed("down", true):
		_set_sel(sel + 1)
	elif e.is_action_pressed("accept") or e.is_action_pressed("attack"):
		_act()
	elif e.is_action_pressed("back") or e.is_action_pressed("pause"):
		_leave()


func _leave() -> void:
	Sfx.play("ui_select", -8.0, 0.8)
	Game.main.show_map()


func _set_tab(t: int) -> void:
	t = (t + TABS.size()) % TABS.size()
	if t != tab:
		tab = t
		sel = 0
		if tab == 1:
			sel = _index_of(Meta.SCARVES, Meta.worn("scarf"))
		elif tab == 2:
			sel = _index_of(Meta.MASKS, Meta.worn("mask"))
		Sfx.play("ui_move", -6.0, 0.9)
		_refresh_hero()


func _index_of(list: Array, id: String) -> int:
	for i in list.size():
		if list[i]["id"] == id:
			return i
	return 0


func _set_sel(i: int) -> void:
	var n := _items().size()
	i = (i + n) % n
	if i != sel:
		sel = i
		Sfx.play("ui_move", -6.0)
		_refresh_hero()


func _say(s: String, good: bool) -> void:
	_msg = s
	_msg_t = 2.2
	_msg_good = good


func _act() -> void:
	var it: Dictionary = _items()[sel]
	if tab == 0:
		var l := Meta.level(it["id"])
		if l >= int(it["max"]):
			_say("Bu eğitim tamamlandı", true)
			Sfx.play("ui_move", -6.0, 0.7)
			return
		if Meta.buy_upgrade(it["id"]):
			_say(String(it["name"]) + " · seviye " + str(l + 1) + "!", true)
			_pop = 1.0
			Sfx.play("gong", -6.0, 1.3)
			Sfx.play("coin", -4.0, 0.9)
		else:
			_say("Yeterli altın yok", false)
			Sfx.play("clash", -10.0, 0.7)
		return
	var kind := "scarf" if tab == 1 else "mask"
	if Meta.owns(kind, it["id"]):
		Meta.equip(kind, it["id"])
		_say(String(it["name"]) + " takıldı", true)
		Sfx.play("ui_select", -4.0, 1.2)
		_pop = 0.6
		_hero_key = ""
		_refresh_hero()
		return
	if Meta.total_stars() < int(it["stars"]):
		_say("Önce " + str(it["stars"]) + " yıldız topla", false)
		Sfx.play("clash", -10.0, 0.7)
		return
	if Meta.buy_costume(kind, it):
		_say(String(it["name"]) + " senin!", true)
		_pop = 1.0
		Sfx.play("gong", -6.0, 1.4)
		Sfx.play("coin", -4.0, 0.9)
		_hero_key = ""
		_refresh_hero()
	else:
		_say("Yeterli altın yok", false)
		Sfx.play("clash", -10.0, 0.7)


func _on_gui(e: InputEvent) -> void:
	var p := Vector2.INF
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		p = e.position
	elif e is InputEventScreenTouch and e.pressed:
		p = e.position
	if p == Vector2.INF:
		return
	if _back_rect.has_point(p):
		_leave()
		return
	for i in _tab_rects.size():
		if _tab_rects[i].has_point(p):
			_set_tab(i)
			return
	for i in _rows.size():
		if _rows[i].has_point(p):
			if i == sel:
				_act()
			else:
				_set_sel(i)
			return


func _txt(p: Vector2, s: String, size: int, col: Color, font: Font, center: bool = false, outline: int = 5) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var q := p - Vector2(w * 0.5 if center else 0.0, 0)
	if outline > 0:
		_c.draw_string_outline(font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, col.a * 0.7))
	_c.draw_string(font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _txt_w(s: String, size: int, font: Font) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _draw_ui() -> void:
	var vs := _c.size
	var x0 := vs.x * 0.44
	var w := vs.x - x0 - 30.0
	# header
	_txt(Vector2(x0, 70), "DOJO", 50, Color(0.96, 0.93, 0.86), Game.font_title, false, 8)
	_c.draw_rect(Rect2(x0, 84, 160, 5), Color(0.62, 0.05, 0.05, 0.9))
	var gs := str(Meta.gold())
	var gx := vs.x - 40.0
	_c.draw_circle(Vector2(gx, 56), 15, Color(1.0, 0.75, 0.2))
	_c.draw_circle(Vector2(gx, 56), 10, Color(0.85, 0.55, 0.1))
	_txt(Vector2(gx - 24 - _txt_w(gs, 28, Game.font_title), 66), gs, 28, Color(1.0, 0.9, 0.6), Game.font_title)
	var ts := str(Meta.total_stars())
	var sx := gx - 24 - _txt_w(gs, 28, Game.font_title) - 46
	_c.draw_colored_polygon(ResultsScript.star_points(Vector2(sx, 56), 15), Color(1.0, 0.8, 0.3))
	_txt(Vector2(sx - 22 - _txt_w(ts, 28, Game.font_title), 66), ts, 28, Color(1.0, 0.9, 0.6), Game.font_title)
	# back button
	_back_rect = Rect2(14, 14, 64, 64)
	_c.draw_circle(_back_rect.get_center(), 26, Color(0, 0, 0, 0.5))
	_c.draw_arc(_back_rect.get_center(), 26, 0, TAU, 32, Color(1, 1, 1, 0.4), 2.0, true)
	var bc := _back_rect.get_center()
	_c.draw_polyline(PackedVector2Array([bc + Vector2(6, -11), bc + Vector2(-6, 0), bc + Vector2(6, 11)]), Color(1, 1, 1, 0.85), 3.0, true)
	# tabs
	_tab_rects.clear()
	var tx := x0
	for i in TABS.size():
		var tw := _txt_w(TABS[i], 24, Game.font_title) + 36.0
		var r := Rect2(tx, 108, tw, 44)
		_tab_rects.append(r)
		var on := i == tab
		_c.draw_rect(r, Color(0.62, 0.05, 0.06, 0.9) if on else Color(1, 1, 1, 0.06))
		_txt(Vector2(r.position.x + 18, r.position.y + 31), TABS[i], 24, Color(1, 0.97, 0.9) if on else Color(0.65, 0.65, 0.65), Game.font_title, false, 0)
		tx += tw + 8.0
	# rows
	_rows.clear()
	var items := _items()
	var rh := minf(78.0, (vs.y - 250.0) / float(items.size()))
	var y := 168.0
	for i in items.size():
		var it: Dictionary = items[i]
		var r2 := Rect2(x0, y, w, rh - 8.0)
		_rows.append(r2)
		var on2 := i == sel
		_c.draw_rect(r2, Color(1, 1, 1, 0.1 + _pop * 0.1) if on2 else Color(1, 1, 1, 0.035))
		if on2:
			_c.draw_rect(Rect2(r2.position, Vector2(5, r2.size.y)), Color(0.85, 0.15, 0.1))
		var cy := r2.position.y + r2.size.y * 0.5
		var right := ""
		var right_col := Color(1.0, 0.85, 0.45)
		if tab == 0:
			var l := Meta.level(it["id"])
			_txt(Vector2(r2.position.x + 22, cy - 4), String(it["name"]), 24, Color(0.96, 0.93, 0.86), Game.font_title)
			_txt(Vector2(r2.position.x + 22, cy + 22), String(it["desc"]), 16, Color(0.7, 0.7, 0.68), Game.font_ui, false, 0)
			var px := r2.position.x + 22 + _txt_w(String(it["name"]), 24, Game.font_title) + 18
			for k in int(it["max"]):
				var pr := Rect2(px + k * 20, cy - 20, 14, 14)
				_c.draw_rect(pr, Color(1.0, 0.75, 0.25) if k < l else Color(0.25, 0.25, 0.27))
			if l >= int(it["max"]):
				right = "TAMAM"
				right_col = Color(0.6, 0.9, 0.6)
			else:
				right = str(it["cost"][l])
		else:
			var kind := "scarf" if tab == 1 else "mask"
			var col: Color = it["col"]
			var sw := Vector2(r2.position.x + 40, cy)
			if tab == 1:
				_c.draw_rect(Rect2(sw - Vector2(18, 7), Vector2(44, 14)), col)
				_c.draw_line(sw + Vector2(26, 0), sw + Vector2(40, 8 + sin(_t * 5.0 + i) * 3.0), col, 5.0, true)
			else:
				_c.draw_circle(sw, 17, Color(0, 0, 0, 0.5))
				_c.draw_circle(sw, 15, col)
				var ec: Color = it["eye"]
				if ec.a < 0.5:
					ec = Meta.scarf_color()
				_c.draw_line(sw + Vector2(-9, -3), sw + Vector2(-3, 1), ec, 3.0, true)
				_c.draw_line(sw + Vector2(9, -3), sw + Vector2(3, 1), ec, 3.0, true)
			_txt(Vector2(r2.position.x + 84, cy + 9), String(it["name"]), 24, Color(0.96, 0.93, 0.86), Game.font_title)
			if Meta.worn(kind) == it["id"]:
				right = "TAKILI"
				right_col = Color(0.6, 0.9, 0.6)
			elif Meta.owns(kind, it["id"]):
				right = "TAK"
				right_col = Color(0.9, 0.9, 0.9)
			elif Meta.total_stars() < int(it["stars"]):
				right = "★" + str(it["stars"])
				right_col = Color(0.6, 0.6, 0.6)
			else:
				right = str(it["price"])
		if right != "":
			var rw := _txt_w(right, 24, Game.font_title)
			var rx := r2.end.x - 20 - rw
			var is_price := right.is_valid_int()
			if is_price:
				_c.draw_circle(Vector2(rx - 18, cy - 1), 10, Color(1.0, 0.75, 0.2))
				_c.draw_circle(Vector2(rx - 18, cy - 1), 6, Color(0.85, 0.55, 0.1))
				if int(right) > Meta.gold():
					right_col = Color(0.75, 0.4, 0.35)
			if right.begins_with("★"):
				_c.draw_colored_polygon(ResultsScript.star_points(Vector2(rx - 4, cy - 1), 11), right_col)
				right = right.substr(1)
				rx += 14
			_txt(Vector2(rx, cy + 9), right, 24, right_col, Game.font_title)
		y += rh
	# message and help
	if _msg_t > 0.0:
		var a := clampf(_msg_t / 0.4, 0.0, 1.0)
		var mc := Color(1.0, 0.9, 0.6) if _msg_good else Color(1.0, 0.5, 0.4)
		_txt(Vector2(x0 + w * 0.5, vs.y - 52), _msg, 24, Color(mc, a), Game.font_ui, true)
	elif not Game.touch_enabled:
		_txt(Vector2(x0 + w * 0.5, vs.y - 52), "Sol / Sağ: sekme   ·   Yukarı / Aşağı: seç   ·   Enter: al / tak   ·   Esc: geri", 16, Color(0.6, 0.6, 0.6), Game.font_ui, true, 0)
	else:
		_txt(Vector2(x0 + w * 0.5, vs.y - 52), "Seçmek için dokun, almak için tekrar dokun", 16, Color(0.6, 0.6, 0.6), Game.font_ui, true, 0)
	# a soft divider between the preview and the shop
	_c.draw_rect(Rect2(vs.x * 0.42, 0, 3, vs.y), Color(0.62, 0.05, 0.05, 0.6))

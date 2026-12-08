extends Node2D
## World and level select. Top row: world cards. Below: the selected world's levels with best
## time, rank and star. Works with touch, mouse, keyboard and gamepad (focus navigation).

const UI = preload("res://scripts/ui.gd")
const Levels = preload("res://scripts/levels.gd")
const BackgroundScript = preload("res://scripts/background.gd")

var world := -1
var _bg
var _ui: CanvasLayer
var _world_btns: Array = []
var _level_grid: GridContainer
var _title: Label
var _sub: Label
var _t := 0.0
var _pics: Array = []
var _arts := {}
const BossDefs = preload("res://scripts/boss_defs.gd")
const MonsterArt = preload("res://scripts/monster_art.gd")
const BossArt = preload("res://scripts/boss_art.gd")


func _ready() -> void:
	if world < 0:
		world = _last_open_world()
	var bl := CanvasLayer.new()
	bl.layer = -10
	add_child(bl)
	_bg = BackgroundScript.new()
	_bg.level_h = 720.0
	bl.add_child(_bg)

	_ui = CanvasLayer.new()
	add_child(_ui)
	var root := MarginContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		root.add_theme_constant_override("margin_" + side, 28)
	_ui.add_child(root)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	root.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	v.add_child(top)
	var back := UI.button("‹ Geri", UI.CREAM, 28, 150)
	back.pressed.connect(func(): Game.main.show_title())
	top.add_child(back)
	var hdr := VBoxContainer.new()
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_constant_override("separation", -6)
	top.add_child(hdr)
	_title = UI.label("", 52, Color.WHITE)
	hdr.add_child(_title)
	_sub = UI.label("", 24, Color.WHITE, false)
	hdr.add_child(_sub)

	var worlds := HBoxContainer.new()
	worlds.add_theme_constant_override("separation", 14)
	worlds.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(worlds)
	for i in Levels.WORLDS.size():
		var wd: Dictionary = Levels.WORLDS[i]
		var unlocked := Game.world_unlocked(i)
		var b := UI.button(("%d. %s" % [i + 1, wd["name"]]) if unlocked else "Kilitli", wd["color"] if unlocked else UI.GREY, 24, 250)
		b.custom_minimum_size.y = 64
		b.disabled = not unlocked
		var idx := i
		b.pressed.connect(func(): _pick_world(idx))
		b.focus_entered.connect(func(): _pick_world(idx))
		worlds.add_child(b)
		_world_btns.append(b)

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(center)
	_level_grid = GridContainer.new()
	_level_grid.columns = 5
	_level_grid.add_theme_constant_override("h_separation", 14)
	_level_grid.add_theme_constant_override("v_separation", 14)
	center.add_child(_level_grid)

	_pick_world(world)
	_focus_first_level()
	Sfx.music("title")


func _last_open_world() -> int:
	var w := 0
	for i in Levels.WORLDS.size():
		if Game.world_unlocked(i):
			w = i
	return w


func _pick_world(i: int) -> void:
	if not Game.world_unlocked(i):
		return
	var changed := i != world or _level_grid.get_child_count() == 0
	world = i
	var wd: Dictionary = Levels.WORLDS[i]
	_bg.scene = wd["bg"]
	_bg.ground = wd["ground"]
	_bg.tint = wd["tint"]
	_bg.snow = wd["terrain"] == "snow"
	_title.text = wd["name"]
	var lv: Array = wd["levels"]
	_sub.text = "%s   ·   Yıldız %d/%d" % [wd["story"], Game.world_stars(i), _star_count(i)]
	if not changed:
		return
	for c in _level_grid.get_children():
		c.queue_free()
	_level_grid.columns = 8 if lv.size() > 12 else (7 if lv.size() > 10 else 5)
	for li in lv.size():
		_level_grid.add_child(_level_card(i, li))


func _star_count(w: int) -> int:
	var n := 0
	for l in Levels.WORLDS[w]["levels"]:
		for row in l["map"]:
			if "s" in String(row):
				n += 1
				break
	return n


func _level_card(w: int, li: int) -> Button:
	var wd: Dictionary = Levels.WORLDS[w]
	var ld: Dictionary = wd["levels"][li]
	var unlocked := Game.is_unlocked(w, li)
	var rec := Game.level_record(w, li)
	var is_boss := ld.has("boss")
	var bg := UI.CREAM
	if is_boss:
		bg = Color(0.95, 0.42, 0.42)
	var small: bool = (wd["levels"] as Array).size() > 10
	var cw := 142.0 if small else 210.0
	var b := UI.button("", bg if unlocked else UI.GREY, 30, cw)
	b.custom_minimum_size = Vector2(cw, 140 if small else 150)
	b.disabled = not unlocked
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", -2)
	b.add_child(v)
	var num := UI.label("%d-%d" % [w + 1, li + 1] if unlocked else "?", 40 if small else 46, wd["color"] if unlocked else Color.WHITE)
	if is_boss:
		# the boss itself instead of a number
		num.text = " "
		num.custom_minimum_size.y = 70
		var pic := Control.new()
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bid := String(ld["boss"])
		pic.draw.connect(func(): _draw_boss_pic(pic, bid, unlocked))
		b.add_child(pic)
		_pics.append(pic)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(num)
	var nm := UI.label(String(ld.get("name", "")) if unlocked else "Kilitli", 17 if small else 20, Color.WHITE if is_boss else UI.INK, true, 0)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size.x = cw - 12.0
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nm)
	var info := ""
	if not rec.is_empty():
		var t: float = rec.get("time", 0.0)
		info = "%s  %s" % [Game.fmt_time(t), Game.rank(t, float(ld.get("par", 10.0)))]
		if rec.get("star", false):
			info += "  +yıldız"
		if is_boss:
			info = "YENİLDİ  " + info
	elif is_boss and unlocked:
		info = "BOSS  +100"
	var il := UI.label(info, 15 if small else 18, Color(1, 1, 1, 0.9) if is_boss else Color(UI.INK, 0.7), false, 0)
	il.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	il.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(il)
	b.pressed.connect(func(): Game.main.play_level(w, li))
	return b


func _draw_boss_pic(c: Control, bid: String, open: bool) -> void:
	var d := BossDefs.get_def(bid)
	var feet := Vector2(c.size.x * 0.5, 84.0)
	if d.has("classic") or d.is_empty():
		c.draw_circle(feet + Vector2(0, -34), 34.0, UI.INK)
		c.draw_circle(feet + Vector2(0, -34), 30.0, Color(0.95, 0.75, 0.3) if open else Color(0.5, 0.5, 0.55))
		if open:
			BossArt.eyes(c, feet + Vector2(0, -36), 11.0, 7.0, Vector2.ZERO, "angry", _t)
		BossArt.horns(c, feet + Vector2(0, -60), 40.0, Color(0.95, 0.92, 0.85, 1.0 if open else 0.4))
		return
	if not _arts.has(bid):
		_arts[bid] = MonsterArt.new(d["look"])
	var a = _arts[bid]
	var k := minf(0.4, 74.0 / (a.height() + 10.0))
	a.draw(c, feet + Vector2(0, sin(_t * 2.5) * 2.0 if open else 0.0), {"t": _t, "alpha": 1.0 if open else 0.3}, Vector2.ZERO, k, false)


func _focus_first_level() -> void:
	await get_tree().process_frame
	var best: Button = null
	for c in _level_grid.get_children():
		var b := c as Button
		if b != null and not b.disabled and not b.is_queued_for_deletion():
			best = b
	if best != null:
		best.grab_focus()


func _process(dt: float) -> void:
	_t += dt
	for p in _pics:
		if is_instance_valid(p):
			p.queue_redraw()
	_bg.cam = Vector2(_t * 40.0, 360.0)
	if Input.is_action_just_pressed("back") and not Game.is_changing():
		Game.main.show_title()

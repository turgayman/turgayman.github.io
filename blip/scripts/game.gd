extends Node
## Autoload "Game": input map, fonts, texture cache, save data, scene switching with an iris wipe.

const SAVE_PATH := "user://blip_save.cfg"
const Levels = preload("res://scripts/levels.gd")

var font_title: FontFile
var font_ui: FontFile
var capture_dir := ""
var touch_enabled := false

var _tex := {}
var _save := ConfigFile.new()
var _wipe_layer: CanvasLayer
var _wipe: ColorRect
var _busy := false

## The node currently shown by main.gd.
var screen: Node = null
var main: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture="):
			capture_dir = a.substr(10)
	_setup_input()
	font_title = _font("lilita")
	font_ui = _font("fredoka")
	_save.load(SAVE_PATH)
	_migrate()
	touch_enabled = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	var tm: String = get_setting("touch", "auto")
	if tm == "on":
		touch_enabled = true
	elif tm == "off":
		touch_enabled = false
	_build_wipe()


func _font(n: String) -> FontFile:
	var f: FontFile = load("res://assets/fonts/%s-latin.woff2" % n)
	var ext: FontFile = load("res://assets/fonts/%s-latin-ext.woff2" % n)
	f.fallbacks = [ext]
	return f


func tex(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load("res://assets/" + path + ".png")
	return _tex[path]


# ---------------------------------------------------------------- input

func _setup_input() -> void:
	var map := {
		"left": [KEY_LEFT, KEY_A],
		"right": [KEY_RIGHT, KEY_D],
		"up": [KEY_UP, KEY_W],
		"down": [KEY_DOWN, KEY_S],
		"jump": [KEY_SPACE, KEY_Z, KEY_K, KEY_C],
		"pause": [KEY_ESCAPE, KEY_P, KEY_ENTER],
		"restart": [KEY_R],
		"accept": [KEY_ENTER, KEY_SPACE, KEY_Z],
		"back": [KEY_ESCAPE, KEY_BACKSPACE, KEY_X],
	}
	var pads := {
		"left": [JOY_BUTTON_DPAD_LEFT],
		"right": [JOY_BUTTON_DPAD_RIGHT],
		"up": [JOY_BUTTON_DPAD_UP],
		"down": [JOY_BUTTON_DPAD_DOWN],
		"jump": [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER],
		"pause": [JOY_BUTTON_START],
		"restart": [JOY_BUTTON_BACK, JOY_BUTTON_Y],
		"accept": [JOY_BUTTON_A, JOY_BUTTON_START],
		"back": [JOY_BUTTON_B],
	}
	for action in map:
		if InputMap.has_action(action):
			InputMap.erase_action(action)
		InputMap.add_action(action, 0.35)
		for k in map[action]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(action, e)
		for b in pads[action]:
			var j := InputEventJoypadButton.new()
			j.button_index = b
			InputMap.action_add_event(action, j)
	var axes := {"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0],
		"up": [JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_AXIS_LEFT_Y, 1.0]}
	for action in axes:
		var m := InputEventJoypadMotion.new()
		m.axis = axes[action][0]
		m.axis_value = axes[action][1]
		InputMap.action_add_event(action, m)


# ---------------------------------------------------------------- save data

## Generic save access for Meta; writes are batched and flushed about once a second.
var _dirty := false
var _dirty_t := 0.0


func save_get(section: String, key: String, def: Variant) -> Variant:
	return _save.get_value(section, key, def)


func save_put(section: String, key: String, v: Variant) -> void:
	_save.set_value(section, key, v)
	_dirty = true


func _process(dt: float) -> void:
	if _dirty:
		_dirty_t += dt
		if _dirty_t > 1.0:
			_dirty = false
			_dirty_t = 0.0
			_save.save(SAVE_PATH)


## A short buzz on phones and gamepads (strength 0..1), unless turned off in the settings.
func vibrate(ms: int, strength: float = 0.6) -> void:
	if capture_dir != "" or not bool(get_setting("vibrate", true)):
		return
	Input.start_joy_vibration(0, strength * 0.7, strength, float(ms) / 1000.0)
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, clampf(strength, 0.05, 1.0))


func get_setting(key: String, def: Variant) -> Variant:
	return _save.get_value("settings", key, def)


func set_setting(key: String, v: Variant) -> void:
	_save.set_value("settings", key, v)
	_save.save(SAVE_PATH)


static func level_key(w: int, l: int) -> String:
	return "w%d_l%d" % [w, l]


## Old saves: layout 1 kept the boss at slot 8 of 9, layout 2 at slot 12 of 13. Layout 3 has
## a monster boss after every third level (16 slots): move every record to its new slot.
func _migrate() -> void:
	var layout := int(_save.get_value("meta", "layout", 1))
	if layout >= 3:
		return
	if not _save.has_section("levels"):
		_save.set_value("meta", "layout", 3)
		return
	var moved := {}
	for w in Levels.WORLDS.size():
		var old_boss := 8 if layout == 1 else 12
		for l in 13:
			var k := level_key(w, l)
			if not _save.has_section_key("levels", k):
				continue
			var nl := -1
			if l == old_boss:
				nl = (Levels.WORLDS[w]["levels"] as Array).size() - 1
			elif l < 12:
				nl = l + l / 3
			if nl >= 0:
				moved[level_key(w, nl)] = _save.get_value("levels", k)
			_save.erase_section_key("levels", k)
	for k in moved:
		_save.set_value("levels", k, moved[k])
	_save.set_value("meta", "layout", 3)
	_save.save(SAVE_PATH)


static func is_boss_level(w: int, l: int) -> bool:
	var lv: Array = Levels.WORLDS[w]["levels"]
	return l >= 0 and l < lv.size() and (lv[l] as Dictionary).has("boss")


## What the player sees: normal levels are numbered 1-1 ... 1-12 and the bosses 1-B1 ... 1-B4.
static func level_label(w: int, l: int) -> String:
	var lv: Array = Levels.WORLDS[w]["levels"]
	var boss := is_boss_level(w, l)
	var c := 0
	for i in mini(l + 1, lv.size()):
		if (lv[i] as Dictionary).has("boss") == boss:
			c += 1
	return "%d-%s%d" % [w + 1, "B" if boss else "", c]


## Slot of the n-th (0 based) normal level of a world.
static func normal_slot(w: int, n: int) -> int:
	var lv: Array = Levels.WORLDS[w]["levels"]
	var c := 0
	for i in lv.size():
		if not (lv[i] as Dictionary).has("boss"):
			if c == n:
				return i
			c += 1
	return lv.size() - 1


# ---------------------------------------------------------------- continue / tower

## Where "Devam Et" goes: the level last played (if it is not finished), otherwise the first
## open level that has not been finished yet, otherwise the last level played.
func continue_target() -> Vector2i:
	var r: Dictionary = _save.get_value("meta", "resume", {})
	if not r.is_empty():
		var w := int(r.get("w", 0))
		var l := int(r.get("l", 0))
		if w < Levels.WORLDS.size() and l < (Levels.WORLDS[w]["levels"] as Array).size() and is_unlocked(w, l):
			if level_record(w, l).is_empty() or int(r.get("cp", -1)) >= 0:
				return Vector2i(w, l)
	for w in Levels.WORLDS.size():
		if not world_unlocked(w):
			break
		var lv: Array = Levels.WORLDS[w]["levels"]
		for l in lv.size():
			if is_unlocked(w, l) and level_record(w, l).is_empty():
				return Vector2i(w, l)
	if not r.is_empty():
		return Vector2i(int(r.get("w", 0)), int(r.get("l", 0)))
	return Vector2i(0, 0)


## The flag to start from when continuing level w-l (-1: the start).
func resume_flag(w: int, l: int) -> int:
	var r: Dictionary = _save.get_value("meta", "resume", {})
	if int(r.get("w", -1)) == w and int(r.get("l", -1)) == l:
		return int(r.get("cp", -1))
	return -1


func set_resume(w: int, l: int, cp: int) -> void:
	_save.set_value("meta", "resume", {"w": w, "l": l, "cp": cp})
	_dirty = true


## Boss Tower floors beaten (they open one after another).
func tower_cleared() -> int:
	return int(_save.get_value("tower", "cleared", 0))


func tower_beat(fl: int) -> bool:
	var first := fl >= tower_cleared()
	if first:
		_save.set_value("tower", "cleared", fl + 1)
		_save.save(SAVE_PATH)
	return first


func level_record(w: int, l: int) -> Dictionary:
	return _save.get_value("levels", level_key(w, l), {})


func is_unlocked(w: int, l: int) -> bool:
	if capture_dir != "":
		return true
	if w == 0 and l == 0:
		return true
	if not level_record(w, l).is_empty():
		return true
	if l == 0:
		return world_unlocked(w)
	return not level_record(w, l - 1).is_empty()


func world_unlocked(w: int) -> bool:
	if w == 0 or capture_dir != "":
		return true
	# the 8th normal level opens the next world; the rest of the world is extra
	return not level_record(w - 1, normal_slot(w - 1, 7)).is_empty() or not level_record(w, 0).is_empty()


## Stores a finished run. Returns flags about new records.
func record_clear(w: int, l: int, time: float, deaths: int, star: bool) -> Dictionary:
	var r := level_record(w, l)
	var res := {"first": r.is_empty(), "best_time": false, "star_new": false}
	if r.is_empty() or time < float(r.get("time", 9999.0)):
		r["time"] = time
		res["best_time"] = true
	if star and not bool(r.get("star", false)):
		r["star"] = true
		res["star_new"] = true
	r["star"] = bool(r.get("star", false)) or star
	r["clears"] = int(r.get("clears", 0)) + 1
	_save.set_value("levels", level_key(w, l), r)
	_save.set_value("stats", "deaths", total_deaths() + 0)
	_save.save(SAVE_PATH)
	return res


func add_death() -> void:
	_save.set_value("stats", "deaths", total_deaths() + 1)


func total_deaths() -> int:
	return int(_save.get_value("stats", "deaths", 0))


func flush() -> void:
	_dirty = false
	_save.save(SAVE_PATH)


func world_stars(w: int) -> int:
	var n := 0
	var lv: Array = Levels.WORLDS[w]["levels"]
	for i in lv.size():
		if bool(level_record(w, i).get("star", false)):
			n += 1
	return n


func total_stars() -> int:
	var n := 0
	for w in Levels.WORLDS.size():
		n += world_stars(w)
	return n


# ---------------------------------------------------------------- gold

func gold() -> int:
	return int(_save.get_value("stats", "gold", 0))


func add_gold(n: int) -> void:
	_save.set_value("stats", "gold", maxi(0, gold() + n))
	_save.save(SAVE_PATH)
	Meta.changed.emit()


## Pays out a cleared level and returns the breakdown for the results card:
## {"lines": [[label, amount], ...], "total": n}.
func level_payout(coins: int, res: Dictionary, rk: String, deaths: int) -> Dictionary:
	var lines: Array = []
	if coins > 0:
		lines.append(["Toplanan altın", coins])
	if bool(res.get("first", false)):
		lines.append(["İlk kez bitirdin", 25])
	if bool(res.get("star_new", false)):
		lines.append(["Yeni yıldız", 20])
	if rk == "S":
		lines.append(["S derecesi", 15])
	if deaths == 0:
		lines.append(["Hiç ölmeden", 10])
	if bool(res.get("boss", false)):
		lines.append(["Boss yenildi!", 100])
	var total := 0
	for l in lines:
		total += int(l[1])
	var pct: int = Meta.gold_bonus_pct()
	if pct > 0 and total > 0:
		var extra := int(ceil(float(total) * float(pct) / 100.0))
		lines.append(["Gemi motoru %%%d" % pct, extra])
		total += extra
	add_gold(total)
	return {"lines": lines, "total": total}


# ---------------------------------------------------------------- costumes

func skin() -> String:
	return Meta.equipped("skin")


func hat() -> String:
	return Meta.equipped("hat")


func trail() -> String:
	return Meta.equipped("trail")


func death_fx() -> String:
	return Meta.equipped("death")


## Levels finished within their par time (S rank).
func s_rank_count() -> int:
	var n := 0
	for w in Levels.WORLDS.size():
		var lv: Array = Levels.WORLDS[w]["levels"]
		for i in lv.size():
			var r := level_record(w, i)
			if not r.is_empty() and float(r.get("time", 999.0)) <= float(lv[i].get("par", 10.0)):
				n += 1
	return n


## Rank letter for a time against the level's par time.
static func rank(time: float, par: float) -> String:
	if time <= par:
		return "S"
	if time <= par * 1.35:
		return "A"
	if time <= par * 2.0:
		return "B"
	return "C"


static func fmt_time(t: float) -> String:
	var m := int(t / 60.0)
	var s := t - float(m) * 60.0
	if m > 0:
		return "%d:%05.2f" % [m, s]
	return "%.2f" % s


# ---------------------------------------------------------------- transitions

func _build_wipe() -> void:
	_wipe_layer = CanvasLayer.new()
	_wipe_layer.layer = 100
	add_child(_wipe_layer)
	_wipe = ColorRect.new()
	_wipe.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float radius = 1.5;
uniform vec2 center = vec2(0.5, 0.5);
uniform float aspect = 1.777;
void fragment() {
	vec2 d = (UV - center) * vec2(aspect, 1.0);
	float r = length(d);
	float edge = smoothstep(radius, radius + 0.004, r);
	vec3 col = mix(vec3(0.12, 0.13, 0.22), vec3(0.08, 0.08, 0.15), UV.y);
	COLOR = vec4(col, edge);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	_wipe.material = m
	_wipe_layer.add_child(_wipe)
	_set_wipe(1.6)


func _set_wipe(r: float, center: Vector2 = Vector2(0.5, 0.5)) -> void:
	var m: ShaderMaterial = _wipe.material
	var vs := get_viewport().get_visible_rect().size
	m.set_shader_parameter("aspect", vs.x / maxf(1.0, vs.y))
	m.set_shader_parameter("radius", r)
	m.set_shader_parameter("center", center)
	_wipe.visible = r < 1.5


## Iris-closes, calls make() to build the next screen, iris-opens.
func change(make: Callable, center: Vector2 = Vector2(0.5, 0.5)) -> void:
	if _busy:
		return
	_busy = true
	var t := 0.0
	while t < 0.32:
		await get_tree().process_frame
		t += get_process_delta_time()
		var k := clampf(t / 0.32, 0.0, 1.0)
		_set_wipe(lerpf(1.2, 0.0, k * k), center)
	_set_wipe(0.0, center)
	get_tree().paused = false
	make.call()
	await get_tree().process_frame
	await get_tree().process_frame
	t = 0.0
	while t < 0.38:
		await get_tree().process_frame
		t += get_process_delta_time()
		var k2 := clampf(t / 0.38, 0.0, 1.0)
		_set_wipe(lerpf(0.0, 1.2, 1.0 - (1.0 - k2) * (1.0 - k2)))
	_set_wipe(1.6)
	_busy = false


func is_changing() -> bool:
	return _busy

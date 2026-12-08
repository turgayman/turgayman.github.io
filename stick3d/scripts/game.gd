extends Node
## Autoload "Game": input map, fonts, save data, settings and fade transitions between screens.

const SAVE_PATH := "user://stick3d_save.cfg"

var font_title: FontFile
var font_ui: FontFile
var capture_dir := ""
var touch_enabled := false
var main: Node = null

var _save := ConfigFile.new()
var _fade_layer: CanvasLayer
var _fade: ColorRect
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture="):
			capture_dir = a.substr(10)
	_setup_input()
	font_title = _font("cinzel")
	font_ui = _font("marcellus")
	_save.load(SAVE_PATH)
	touch_enabled = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	var tm: String = get_setting("touch", "auto")
	if tm == "on":
		touch_enabled = true
	elif tm == "off":
		touch_enabled = false
	_build_fade()


func _font(n: String) -> FontFile:
	var f: FontFile = load("res://assets/fonts/%s-latin.woff2" % n)
	var ext: FontFile = load("res://assets/fonts/%s-latin-ext.woff2" % n)
	f.fallbacks = [ext]
	return f


# ---------------------------------------------------------------- input

func _setup_input() -> void:
	var keys := {
		"left": [KEY_LEFT, KEY_A],
		"right": [KEY_RIGHT, KEY_D],
		"up": [KEY_UP, KEY_W],
		"down": [KEY_DOWN, KEY_S],
		"jump": [KEY_SPACE, KEY_Z, KEY_K],
		"attack": [KEY_X, KEY_J],
		"dash": [KEY_C, KEY_L, KEY_SHIFT],
		"chi": [KEY_V, KEY_I, KEY_F],
		"pause": [KEY_ESCAPE, KEY_P],
		"accept": [KEY_ENTER, KEY_SPACE, KEY_Z],
		"back": [KEY_ESCAPE, KEY_BACKSPACE],
	}
	var pads := {
		"left": [JOY_BUTTON_DPAD_LEFT],
		"right": [JOY_BUTTON_DPAD_RIGHT],
		"up": [JOY_BUTTON_DPAD_UP],
		"down": [JOY_BUTTON_DPAD_DOWN],
		"jump": [JOY_BUTTON_A],
		"attack": [JOY_BUTTON_X],
		"dash": [JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER],
		"chi": [JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER],
		"pause": [JOY_BUTTON_START],
		"accept": [JOY_BUTTON_A, JOY_BUTTON_START],
		"back": [JOY_BUTTON_B],
	}
	for action in keys:
		if InputMap.has_action(action):
			InputMap.erase_action(action)
		InputMap.add_action(action, 0.4)
		for k in keys[action]:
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
	var rt := InputEventJoypadMotion.new()
	rt.axis = JOY_AXIS_TRIGGER_RIGHT
	rt.axis_value = 1.0
	InputMap.action_add_event("dash", rt)


# ---------------------------------------------------------------- save data

func get_setting(key: String, def: Variant) -> Variant:
	return _save.get_value("settings", key, def)


func set_setting(key: String, v: Variant) -> void:
	_save.set_value("settings", key, v)
	_save.save(SAVE_PATH)


func stage_unlocked(i: int) -> bool:
	return capture_dir != "" or i <= int(_save.get_value("progress", "unlocked", 0))


func unlocked_count() -> int:
	return int(_save.get_value("progress", "unlocked", 0)) + 1


func stage_cleared(i: int, time: float, deaths: int) -> void:
	var u := int(_save.get_value("progress", "unlocked", 0))
	_save.set_value("progress", "unlocked", maxi(u, i + 1))
	var key := "s%d" % i
	var best: float = _save.get_value("best", key, 99999.0)
	if time < best:
		_save.set_value("best", key, time)
	_save.set_value("stats", "deaths", int(_save.get_value("stats", "deaths", 0)) + deaths)
	_save.save(SAVE_PATH)


func best_time(i: int) -> float:
	return float(_save.get_value("best", "s%d" % i, -1.0))


static func fmt_time(t: float) -> String:
	var m := int(t / 60.0)
	var s := int(t) % 60
	return "%d:%02d" % [m, s]


# ---------------------------------------------------------------- transitions

func _build_fade() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	add_child(_fade_layer)
	_fade = ColorRect.new()
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.color = Color(0.01, 0.01, 0.02, 0.0)
	_fade_layer.add_child(_fade)


## Fades to black, calls make() to build the next screen, fades back in.
func change(make: Callable, out_time: float = 0.45, in_time: float = 0.6) -> void:
	if _busy:
		return
	_busy = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var t := 0.0
	while t < out_time:
		await get_tree().process_frame
		t += get_process_delta_time()
		_fade.color.a = clampf(t / out_time, 0.0, 1.0)
	_fade.color.a = 1.0
	get_tree().paused = false
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0
	make.call()
	await get_tree().process_frame
	await get_tree().process_frame
	t = 0.0
	while t < in_time:
		await get_tree().process_frame
		t += get_process_delta_time()
		var k := clampf(t / in_time, 0.0, 1.0)
		_fade.color.a = 1.0 - k * k
	_fade.color.a = 0.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false


func is_changing() -> bool:
	return _busy

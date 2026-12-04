extends Node
## Global game state (autoload "Game"): input map, progress, score, save data, UI helpers.

const LevelData = preload("res://scripts/level_data.gd")
const SAVE_PATH := "user://save.cfg"

var unlocked_stage: int = 1
var current_stage: int = 1
var score: int = 0
var high_score: int = 0
var lives: int = 3
## 0 = auto, 1 = always on, 2 = always off
var touch_mode: int = 0
## Screenshot tour output folder (set with:  godot -- --capture=/dir)
var capture_dir := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	load_game()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			capture_dir = arg.substr(10)


# ---------------------------------------------------------------- input map

func _setup_input() -> void:
	_add_action("left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_add_action("right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_add_action("up", [KEY_W, KEY_UP], [JOY_BUTTON_DPAD_UP], JOY_AXIS_LEFT_Y, -1.0)
	_add_action("down", [KEY_S, KEY_DOWN], [JOY_BUTTON_DPAD_DOWN], JOY_AXIS_LEFT_Y, 1.0)
	_add_action("jump", [KEY_SPACE], [JOY_BUTTON_A])
	_add_action("punch", [KEY_J, KEY_Z], [JOY_BUTTON_X])
	_add_action("kick", [KEY_K, KEY_X], [JOY_BUTTON_B])
	_add_action("special", [KEY_L, KEY_C], [JOY_BUTTON_Y])
	_add_action("block", [KEY_SHIFT, KEY_I, KEY_V], [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_SHOULDER])
	_add_action("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START])


func _add_action(action: String, keys: Array, pad_buttons: Array, axis: int = -1, axis_value: float = 0.0) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.4)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
	for b in pad_buttons:
		var jb := InputEventJoypadButton.new()
		jb.button_index = b
		InputMap.action_add_event(action, jb)
	if axis >= 0:
		var jm := InputEventJoypadMotion.new()
		jm.axis = axis as JoyAxis
		jm.axis_value = axis_value
		InputMap.action_add_event(action, jm)


func use_touch() -> bool:
	if touch_mode == 1:
		return true
	if touch_mode == 2:
		return false
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") \
		or OS.has_feature("web_android") or OS.has_feature("web_ios")


func touch_mode_label() -> String:
	match touch_mode:
		1:
			return "TOUCH: ON"
		2:
			return "TOUCH: OFF"
	return "TOUCH: AUTO"


# ---------------------------------------------------------------- progress

func new_game() -> void:
	score = 0
	lives = 3
	current_stage = 1


func continue_game(stage: int) -> void:
	score = 0
	lives = 3
	current_stage = clampi(stage, 1, LevelData.STAGE_COUNT)


func on_stage_clear() -> void:
	current_stage += 1
	unlocked_stage = maxi(unlocked_stage, mini(current_stage, LevelData.STAGE_COUNT))
	high_score = maxi(high_score, score)
	save_game()


func on_game_over() -> void:
	high_score = maxi(high_score, score)
	save_game()


func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "unlocked_stage", unlocked_stage)
	cfg.set_value("progress", "high_score", high_score)
	cfg.set_value("settings", "touch_mode", touch_mode)
	cfg.save(SAVE_PATH)


func load_game() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	unlocked_stage = int(cfg.get_value("progress", "unlocked_stage", 1))
	high_score = int(cfg.get_value("progress", "high_score", 0))
	touch_mode = int(cfg.get_value("settings", "touch_mode", 0))


# ---------------------------------------------------------------- UI helpers

func make_button(text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(160, 22)
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_stylebox_override("normal", _box(Color(0.03, 0.04, 0.08, 0.88), Color(0.62, 0.7, 0.82)))
	b.add_theme_stylebox_override("hover", _box(Color(0.08, 0.1, 0.18, 0.92), Color(0.9, 0.95, 1.0)))
	b.add_theme_stylebox_override("pressed", _box(Color(0.02, 0.02, 0.05), Color(1.0, 0.72, 0.42)))
	b.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), Color(1, 1, 1)))
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color(0.86, 0.91, 0.97))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_color_override("font_focus_color", Color(1, 1, 1))
	b.pressed.connect(func() -> void: Sfx.play("click"))
	b.pressed.connect(callback)
	return b


func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_content_margin_all(3)
	return s

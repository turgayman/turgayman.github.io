extends Node
## Root of the game: holds the current screen (title or a stage) and swaps it with a fade.

const TitleScript = preload("res://scripts/title.gd")
const StageScript = preload("res://scripts/stage.gd")
const CaptureScript = preload("res://scripts/capture.gd")
const MapScript = preload("res://scripts/map.gd")
const DojoScript = preload("res://scripts/dojo.gd")

var screen: Node = null


func _ready() -> void:
	Game.main = self
	get_tree().paused = false
	if Game.capture_dir != "":
		add_child(CaptureScript.new())
		return
	set_screen_now(TitleScript.new())


func set_screen_now(n: Node) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	if screen != null:
		screen.queue_free()
		remove_child(screen)
	screen = n
	add_child(n)


func show_title() -> void:
	Game.change(func() -> void: set_screen_now(TitleScript.new()))


func show_map() -> void:
	Game.change(func() -> void: set_screen_now(MapScript.new()))


func show_dojo() -> void:
	Game.change(func() -> void: set_screen_now(DojoScript.new()))


func start_stage(i: int) -> void:
	Game.change(func() -> void:
		var s = StageScript.new()
		s.setup(i)
		set_screen_now(s))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Android back button: pause in a stage, back to the title from the map and Dojo, quit from the title
		if screen != null and screen.has_method("toggle_pause"):
			if not get_tree().paused:
				screen.toggle_pause()
		elif screen is MapScript or screen is DojoScript:
			show_title()
		else:
			get_tree().quit()

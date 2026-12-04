extends Node
## Root of the game: switches between title, stages and message screens.

const TitleScript = preload("res://scripts/title.gd")
const LevelScript = preload("res://scripts/level.gd")
const MessageScript = preload("res://scripts/message_screen.gd")
const LevelData = preload("res://scripts/level_data.gd")
const CaptureScript = preload("res://scripts/capture.gd")

var current: Node = null


## Test build: the game opens straight into this stage (0 = normal title screen).
const QUICK_START_STAGE := 6


func _ready() -> void:
	if QUICK_START_STAGE > 0 and Game.capture_dir == "":
		Game.continue_game(QUICK_START_STAGE)
		start_level(Game.current_stage)
	else:
		show_title()
	if Game.capture_dir != "":
		var c = CaptureScript.new()
		c.out_dir = Game.capture_dir
		c.main_node = self
		add_child(c)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if current != null and current.has_method("on_back"):
			current.call("on_back")
		elif current != null and current.get_script() == TitleScript:
			get_tree().quit()
		else:
			show_title()


func _swap(n: Node) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	if current != null:
		current.queue_free()
	current = n
	add_child(n)


func show_title() -> void:
	var t = TitleScript.new()
	t.start_game.connect(_on_start_game)
	_swap(t)


func _on_start_game(stage: int, fresh: bool) -> void:
	if fresh:
		Game.new_game()
	else:
		Game.continue_game(stage)
	start_level(Game.current_stage)


func start_level(stage: int) -> void:
	var l = LevelScript.new()
	l.stage = stage
	l.finished.connect(_on_level_finished)
	_swap(l)


func _on_level_finished(result: String) -> void:
	match result:
		"clear":
			Game.on_stage_clear()
			if Game.current_stage > LevelData.STAGE_COUNT:
				_show_message("YOU WIN!", "YOU ARE THE KUNG FU MASTER", "victory",
					[["title", "BACK TO TITLE"]], Color(1.0, 0.85, 0.2))
			else:
				start_level(Game.current_stage)
		"gameover":
			Game.on_game_over()
			_show_message("GAME OVER", "STAGE %d" % Game.current_stage, "lying",
				[["continue", "CONTINUE"], ["title", "TITLE"]], Color(1.0, 0.25, 0.2))
		_:
			show_title()


func _show_message(title: String, sub: String, pose: String, options: Array, col: Color) -> void:
	var m = MessageScript.new()
	m.title_text = title
	m.sub_text = sub
	m.pose_name = pose
	m.options = options
	m.title_color = col
	m.choice.connect(_on_message_choice)
	_swap(m)


func _on_message_choice(id: String) -> void:
	if id == "continue":
		Game.continue_game(Game.current_stage)
		start_level(Game.current_stage)
	else:
		show_title()

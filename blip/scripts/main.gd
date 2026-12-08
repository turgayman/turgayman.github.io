extends Node
## Screen router: title, level select, levels, world-clear and ending screens.

const LevelScript = preload("res://scripts/level.gd")
const TitleScript = preload("res://scripts/title.gd")
const SelectScript = preload("res://scripts/select.gd")
const StoryScript = preload("res://scripts/story.gd")
const CaptureScript = preload("res://scripts/capture.gd")
const Runs = preload("res://scripts/runs.gd")

var current: Node = null


func _ready() -> void:
	Game.main = self
	if Game.capture_dir != "":
		var cap = CaptureScript.new()
		add_child(cap)
		return
	_set_screen(TitleScript.new())


func _set_screen(n: Node) -> void:
	if current != null:
		current.queue_free()
	current = n
	add_child(n)


func show_title() -> void:
	Game.change(func(): _set_screen(TitleScript.new()))


func show_select(world: int = -1) -> void:
	Game.change(func():
		var s = SelectScript.new()
		s.world = world
		_set_screen(s))


func play_level(w: int, l: int) -> void:
	Game.change(func():
		var lv = LevelScript.new()
		lv.setup(w, l)
		_set_screen(lv))


## mode "daily" or "endless"; seed -1 picks today's level / a fresh run.
func play_run(mode: String, seed: int = -1) -> void:
	if seed < 0:
		seed = Runs.today_seed() if mode == "daily" else randi() % 1000000
	Game.change(func():
		var lv = LevelScript.new()
		lv.setup_run(mode, seed)
		_set_screen(lv))


## The Boss Tower: floor select, or a fight on one floor.
func show_tower() -> void:
	Game.change(func(): _set_screen(load("res://scripts/tower.gd").new()))


func play_tower(fl: int) -> void:
	Game.change(func():
		var lv = LevelScript.new()
		lv.setup_tower(fl)
		_set_screen(lv))


## "Devam Et": the level (and flag) where the player left off.
func play_continue() -> void:
	var c := Game.continue_target()
	Game.change(func():
		var lv = LevelScript.new()
		lv.setup(c.x, c.y)
		lv.resume_cp = Game.resume_flag(c.x, c.y)
		_set_screen(lv))


func show_story(kind: String, world: int = 0) -> void:
	Game.change(func():
		var s = StoryScript.new()
		s.kind = kind
		s.world = world
		_set_screen(s))


func show_world_clear(w: int) -> void:
	show_story("world_clear", w)


func show_ending() -> void:
	show_story("ending", 3)


## Immediate versions for the screenshot tour.
func set_screen_now(n: Node) -> void:
	_set_screen(n)

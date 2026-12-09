extends Node
## Root of the game: holds the current screen (title or a stage) and swaps it with a fade.

const TitleScript = preload("res://scripts/title.gd")
const StageScript = preload("res://scripts/stage.gd")
const CaptureScript = preload("res://scripts/capture.gd")
const MapScript = preload("res://scripts/map.gd")
const DojoScript = preload("res://scripts/dojo.gd")
const LobbyScript = preload("res://scripts/lobby.gd")
const DuelScript = preload("res://scripts/duel.gd")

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


func show_path() -> void:
	Game.change(func() -> void: set_screen_now(load("res://scripts/path.gd").new()))


func show_lobby() -> void:
	Game.change(func() -> void: set_screen_now(LobbyScript.new()))


## opts: mode (net / bot / watch), host, seed, delay, arena, epoch, look [p1, p2]
func start_duel(opts: Dictionary) -> void:
	Game.change(func() -> void: set_screen_now(make_duel(opts)))


func make_duel(opts: Dictionary) -> Node:
	var d = DuelScript.new()
	d.mode = String(opts.get("mode", "bot"))
	d.is_host = bool(opts.get("host", true))
	d.local_index = 0 if d.is_host or d.mode != "net" else 1
	d.seed = int(opts.get("seed", 1))
	d.delay = int(opts.get("delay", 3))
	d.arena = int(opts.get("arena", 0)) % 2
	d.epoch = int(opts.get("epoch", 1))
	var lk: Array = opts.get("look", [{}, {}])
	d.looks = lk
	if d.mode == "net":
		d.names = [String((lk[0] as Dictionary).get("name", "OYUNCU 1")), String((lk[1] as Dictionary).get("name", "OYUNCU 2"))]
	elif d.mode == "watch":
		d.names = ["KIZIL ATKI", "BEYAZ ATKI"]
	else:
		d.names = ["SEN", "GÖLGE USTA"]
	return d


func start_stage(i: int) -> void:
	Game.change(func() -> void:
		var s = StageScript.new()
		s.setup(i)
		set_screen_now(s))


## Hayatta Kalma alone: endless waves in the look of stage `i`.
func start_survival(i: int) -> void:
	Game.change(func() -> void:
		var s = StageScript.new()
		s.setup(i, {"survival": true})
		set_screen_now(s))


## Two phones on one Wi-Fi play a stage ("story") or the waves ("survival") side by side.
## opts: mode, stage, host, seed, delay, epoch, look [host, guest]
func start_coop(opts: Dictionary) -> void:
	Game.change(func() -> void:
		var s = StageScript.new()
		s.setup(int(opts.get("stage", 0)), {"coop": true, "survival": String(opts.get("mode", "story")) == "survival",
			"host": bool(opts.get("host", true)), "seed": int(opts.get("seed", 1)), "delay": int(opts.get("delay", 3)),
			"epoch": int(opts.get("epoch", 1)), "look": opts.get("look", [{}, {}])})
		set_screen_now(s))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Android back button: pause in a stage, back to the title from the map and Dojo, quit from the title
		if screen != null and screen.has_method("toggle_pause"):
			if not get_tree().paused:
				screen.toggle_pause()
		elif screen is MapScript or screen is DojoScript or screen is LobbyScript:
			show_title()
		else:
			get_tree().quit()

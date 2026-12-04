extends Node
## Autoload "Sfx": pooled one-shot sounds and a looping music player with crossfades.

const SOUNDS := ["jump", "walljump", "land", "spring", "death", "splat", "portal", "crystal", "star",
	"ui_move", "ui_select", "crumble", "tick", "unlock", "cannon", "switch", "clear", "world_clear", "pause"]

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _music_old: AudioStreamPlayer
var _music_name := ""
var _last_play := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for s in SOUNDS:
		_streams[s] = load("res://assets/sfx/%s.ogg" % s)
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music_old = AudioStreamPlayer.new()
	add_child(_music)
	add_child(_music_old)
	_apply_volumes()


func _apply_volumes() -> void:
	var sv: float = Game.get_setting("sfx", 0.8)
	var mv: float = Game.get_setting("music", 0.6)
	AudioServer.set_bus_volume_db(0, 0.0)
	_sfx_db = linear_to_db(maxf(sv, 0.0001))
	_music_db = linear_to_db(maxf(mv, 0.0001)) - 6.0
	if _music.playing:
		_music.volume_db = _music_db


var _sfx_db := 0.0
var _music_db := -6.0


func set_volumes(sfx_v: float, music_v: float) -> void:
	Game.set_setting("sfx", sfx_v)
	Game.set_setting("music", music_v)
	_apply_volumes()


func play(id: String, vol_db: float = 0.0, pitch: float = 1.0, pitch_rand: float = 0.0) -> void:
	if not _streams.has(id):
		return
	# avoid stacking the same sound within one frame
	var now := Time.get_ticks_msec()
	if _last_play.get(id, -1000) > now - 30:
		return
	_last_play[id] = now
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _streams[id]
	p.volume_db = _sfx_db + vol_db
	p.pitch_scale = pitch * (1.0 + randf_range(-pitch_rand, pitch_rand))
	p.play()


func music(id: String, fade: float = 0.6) -> void:
	if id == _music_name:
		return
	_music_name = id
	var old := _music
	_music = _music_old
	_music_old = old
	if _music_old.playing:
		var tw := create_tween()
		tw.tween_property(_music_old, "volume_db", -40.0, fade)
		tw.tween_callback(_music_old.stop)
	if id == "":
		return
	var st: AudioStreamOggVorbis = load("res://assets/music/%s.ogg" % id)
	st.loop = true
	_music.stream = st
	_music.volume_db = -40.0
	_music.play()
	var tw2 := create_tween()
	tw2.tween_property(_music, "volume_db", _music_db, fade)


## Lowers the music while paused or on results.
func duck(on: bool) -> void:
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", _music_db - (10.0 if on else 0.0), 0.25)

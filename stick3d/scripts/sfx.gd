extends Node
## Autoload "Sfx": pooled one-shot sounds (CC0 recordings, see assets/AUDIO_CREDITS.md, plus a
## few generated in code), a looping music player with crossfades and a quiet ambience layer.

## sound id -> [files..., pitch multiplier]
const ALIASES := {
	"swing": [["swing1", "swing2"], 1.0],
	"swing_heavy": [["swing3"], 1.0],
	"hit": [["hit1", "hit2", "hit3"], 1.0],
	"hit_heavy": [["hit_heavy"], 1.0],
	"clash": [["clash", "clash2"], 1.0],
	"land": [["land"], 1.0],
	"step": [["step1", "step2"], 1.0],
	"jump": [["jump"], 1.0],
	"djump": [["swing3"], 1.35],
	"dash": [["dash"], 1.0],
	"enemy_die": [["enemy_die"], 1.0],
	"hurt": [["hurt"], 1.0],
	"gong": [["gong"], 1.0],
	"ui_move": [["ui_move"], 1.0],
	"ui_select": [["ui_select"], 1.0],
	"chi": [["chi"], 1.0],
	"heal": [["chi"], 0.7],
	"wood": [["wood_break"], 1.0],
	"slam": [["hit_heavy"], 0.55],
}

var _streams := {}
var _gen := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _music_old: AudioStreamPlayer
var _ambience: AudioStreamPlayer
var _music_name := ""
var _amb_name := ""
var _last_play := {}
var _sfx_db := 0.0
var _music_db := -6.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id in ALIASES:
		for f in ALIASES[id][0]:
			if not _streams.has(f):
				var st = load("res://assets/sfx/%s.ogg" % f)
				if st != null:
					_streams[f] = st
	_gen["telegraph"] = _make_ting()
	_gen["roar"] = _make_roar()
	_gen["palm"] = _make_whoom()
	_gen["slowmo"] = _make_slowmo()
	_gen["boom"] = _make_boom()
	_gen["coin"] = _make_coin()
	_gen["twang"] = _make_twang()
	for i in 18:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music_old = AudioStreamPlayer.new()
	_ambience = AudioStreamPlayer.new()
	add_child(_music)
	add_child(_music_old)
	add_child(_ambience)
	_apply_volumes()


func _apply_volumes() -> void:
	var sv: float = Game.get_setting("sfx", 0.8)
	var mv: float = Game.get_setting("music", 0.6)
	_sfx_db = linear_to_db(maxf(sv, 0.0001))
	_music_db = linear_to_db(maxf(mv, 0.0001)) - 4.0
	if _music.playing:
		_music.volume_db = _music_db
	if _ambience.playing:
		_ambience.volume_db = _music_db - 6.0


func set_volumes(sfx_v: float, music_v: float) -> void:
	Game.set_setting("sfx", sfx_v)
	Game.set_setting("music", music_v)
	_apply_volumes()


func play(id: String, vol_db: float = 0.0, pitch: float = 1.0, pitch_rand: float = 0.0) -> void:
	var stream: AudioStream = null
	var pm := 1.0
	if _gen.has(id):
		stream = _gen[id]
	elif ALIASES.has(id):
		var files: Array = ALIASES[id][0]
		var f: String = files[randi() % files.size()]
		stream = _streams.get(f)
		pm = ALIASES[id][1]
	if stream == null:
		return
	var now := Time.get_ticks_msec()
	if _last_play.get(id, -1000) > now - 28:
		return
	_last_play[id] = now
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = stream
	p.volume_db = _sfx_db + vol_db
	p.pitch_scale = maxf(0.1, pitch * pm * (1.0 + randf_range(-pitch_rand, pitch_rand)))
	p.play()


func music(id: String, fade: float = 0.8) -> void:
	if id == _music_name:
		return
	_music_name = id
	var old := _music
	_music = _music_old
	_music_old = old
	if _music_old.playing:
		var tw := create_tween()
		tw.tween_property(_music_old, "volume_db", -50.0, fade)
		tw.tween_callback(_music_old.stop)
	if id == "":
		return
	var st = load("res://assets/music/%s.ogg" % id)
	if st == null:
		return
	if st is AudioStreamOggVorbis:
		st.loop = true
	_music.stream = st
	_music.volume_db = -40.0
	_music.play()
	var tw2 := create_tween()
	tw2.tween_property(_music, "volume_db", _music_db, fade)


func ambience(id: String) -> void:
	if id == _amb_name:
		return
	_amb_name = id
	if id == "":
		_ambience.stop()
		return
	var st = load("res://assets/music/%s.ogg" % id)
	if st == null:
		return
	if st is AudioStreamOggVorbis:
		st.loop = true
	_ambience.stream = st
	_ambience.volume_db = _music_db - 6.0
	_ambience.play()


## Muffles the music a bit (pause menu, boss intro).
func duck(on: bool) -> void:
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", _music_db - (10.0 if on else 0.0), 0.25)


# ---------------------------------------------------------------- generated sounds

func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	w.data = data
	return w


## A small bright coin chime: two metal partials, the second a fifth above, quick decay.
func _make_coin() -> AudioStreamWAV:
	var n := int(22050 * 0.28)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / 22050.0
		var f := 1975.0 if t < 0.06 else 2637.0
		var e := exp(-t * 18.0) * minf(1.0, t * 800.0)
		s[i] = (sin(TAU * f * t) * 0.55 + sin(TAU * f * 2.01 * t) * 0.2 + sin(TAU * f * 3.02 * t) * 0.08) * e * 0.7
	return _wav(s)


## A bow string let go: a plucked low tone that bends down, with a breath of noise.
func _make_twang() -> AudioStreamWAV:
	var n := int(22050 * 0.3)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / 22050.0
		var f := 180.0 + 220.0 * exp(-t * 30.0)
		ph += TAU * f / 22050.0
		var e := exp(-t * 16.0)
		s[i] = (sin(ph) * 0.6 + sin(ph * 2.0) * 0.25 + randf_range(-1.0, 1.0) * 0.15 * exp(-t * 60.0)) * e * 0.8
	return _wav(s)


## Bright double "ting" used as an attack warning.
func _make_ting() -> AudioStreamWAV:
	var n := int(22050 * 0.35)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / 22050.0
		var e := exp(-t * 14.0)
		s[i] = (sin(TAU * 1760.0 * t) * 0.5 + sin(TAU * 2640.0 * t) * 0.3 + sin(TAU * 3960.0 * t) * 0.15) * e * 0.8
	return _wav(s)


## Low growl: detuned saws through a crude low-pass with a noise rasp.
func _make_roar() -> AudioStreamWAV:
	var n := int(22050 * 1.2)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in n:
		var t := float(i) / 22050.0
		var env := minf(t / 0.12, 1.0) * clampf((1.2 - t) / 0.5, 0.0, 1.0)
		var f := 70.0 + 18.0 * sin(t * 9.0) - t * 12.0
		var saw := fmod(t * f, 1.0) * 2.0 - 1.0 + fmod(t * f * 1.51, 1.0) - 0.5
		var x := saw * 0.6 + r.randf_range(-1.0, 1.0) * 0.5 * (0.6 + 0.4 * sin(t * 47.0))
		lp += (x - lp) * 0.18
		s[i] = lp * env * 1.6
	return _wav(s)


## Rising airy whoom for the chi palm wave.
func _make_whoom() -> AudioStreamWAV:
	var n := int(22050 * 0.7)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var ph := 0.0
	for i in n:
		var t := float(i) / 22050.0
		var env := minf(t / 0.05, 1.0) * exp(-t * 4.0)
		ph += TAU * (180.0 + 520.0 * t) / 22050.0
		var x := r.randf_range(-1.0, 1.0)
		lp += (x - lp) * (0.05 + 0.3 * t)
		s[i] = (lp * 1.4 + sin(ph) * 0.35) * env
	return _wav(s)


## Bullet time: a breath of air sinking in pitch, with a soft low swell.
func _make_slowmo() -> AudioStreamWAV:
	var n := int(22050 * 1.1)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var r := RandomNumberGenerator.new()
	r.seed = 21
	var ph := 0.0
	for i in n:
		var t := float(i) / 22050.0
		var env := minf(t / 0.04, 1.0) * exp(-t * 2.6)
		var x := r.randf_range(-1.0, 1.0)
		var cut := 0.35 * exp(-t * 3.5) + 0.02
		lp += (x - lp) * cut
		lp2 += (lp - lp2) * cut
		ph += TAU * (420.0 * exp(-t * 2.8) + 45.0) / 22050.0
		s[i] = (lp2 * 2.2 + sin(ph) * 0.45 * minf(t / 0.15, 1.0)) * env
	return _wav(s)


## A deep thump for the big moments.
func _make_boom() -> AudioStreamWAV:
	var n := int(22050 * 1.4)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	var lp := 0.0
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in n:
		var t := float(i) / 22050.0
		ph += TAU * (38.0 + 90.0 * exp(-t * 9.0)) / 22050.0
		lp += (r.randf_range(-1.0, 1.0) - lp) * 0.04
		var env := minf(t / 0.008, 1.0) * exp(-t * 2.2)
		s[i] = (sin(ph) * 0.9 + lp * 0.8 * exp(-t * 6.0)) * env
	return _wav(s)

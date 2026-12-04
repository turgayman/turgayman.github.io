extends Node
## Retro sound effects generated in code (autoload "Sfx"). No audio files needed.

const RATE := 22050

var _streams := {}
var _players: Array[AudioStreamPlayer] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	# id: duration, start freq, end freq, noise amount, volume, square wave
	_streams["whoosh"] = _make(0.10, 900.0, 250.0, 0.9, 0.22, false)
	_streams["hit"] = _make(0.12, 170.0, 60.0, 0.5, 0.6, false)
	_streams["hit_heavy"] = _make(0.22, 130.0, 40.0, 0.55, 0.8, false)
	_streams["block"] = _make(0.08, 950.0, 700.0, 0.2, 0.3, true)
	_streams["jump"] = _make(0.12, 280.0, 620.0, 0.0, 0.18, true)
	_streams["thud"] = _make(0.16, 90.0, 40.0, 0.6, 0.55, false)
	_streams["chi"] = _make(0.35, 200.0, 900.0, 0.1, 0.28, true)
	_streams["ko"] = _make(0.7, 420.0, 60.0, 0.05, 0.4, true)
	_streams["denied"] = _make(0.12, 140.0, 140.0, 0.0, 0.2, true)
	_streams["click"] = _make(0.05, 820.0, 820.0, 0.0, 0.18, true)
	_streams["start"] = _make(0.4, 500.0, 1000.0, 0.0, 0.25, true)
	_streams["go"] = _make(0.2, 600.0, 900.0, 0.0, 0.2, true)
	_streams["boss"] = _make(0.8, 90.0, 55.0, 0.15, 0.45, true)
	_streams["dash"] = _make(0.12, 500.0, 200.0, 0.8, 0.25, false)
	_streams["burst"] = _make(0.4, 300.0, 50.0, 0.7, 0.6, false)
	_streams["coin"] = _make(0.18, 900.0, 1400.0, 0.0, 0.2, true)


func _make(dur: float, f0: float, f1: float, noise: float, vol: float, square: bool) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	for i in n:
		var t := float(i) / float(n)
		var f := lerpf(f0, f1, t)
		phase += f / RATE
		var s: float
		if square:
			s = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
		else:
			s = sin(phase * TAU)
		s = lerpf(s, rng.randf_range(-1.0, 1.0), noise)
		var attack := minf(1.0, float(i) / 60.0)
		var env := (1.0 - t) * (1.0 - t) * attack
		var v := int(clampf(s * env * vol, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


func play(id: String, pitch_var: float = 0.08) -> void:
	if not _streams.has(id):
		return
	for p in _players:
		if not p.playing:
			p.stream = _streams[id]
			p.pitch_scale = randf_range(1.0 - pitch_var, 1.0 + pitch_var)
			p.play()
			return

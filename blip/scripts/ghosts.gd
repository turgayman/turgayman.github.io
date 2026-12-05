extends Node2D
## Plays back every attempt of the level at once after a clear: a swarm of Blips, most of
## them meeting a gooey end, and the one that made it.

const FRAMES := ["idle", "walk_a", "walk_b", "jump", "duck", "hit", "front", "climb_a"]

var level
var _runs: Array = []
var _t := 0.0
var _len := 0
var _on := false
var _tex := {}
var _popped := {}


func _ready() -> void:
	z_index = 6
	for f in FRAMES:
		_tex[f] = Game.tex("chars/character_%s_%s" % [Game.skin(), f])


func start(attempts: Array) -> void:
	_runs = attempts.slice(maxi(0, attempts.size() - 80))
	_len = 0
	for a in _runs:
		_len = maxi(_len, (a[0] as PackedVector2Array).size())
	_t = 0.0
	_on = _len > 0
	_popped.clear()


func _process(dt: float) -> void:
	if not _on:
		return
	_t += dt
	var idx := int(_t * 60.0)
	if idx > _len + 60:
		_t = 0.0
		_popped.clear()
	queue_redraw()


func _draw() -> void:
	if not _on:
		return
	var idx := int(_t * 60.0)
	var n := _runs.size()
	for i in n:
		var a: Array = _runs[i]
		var pos: PackedVector2Array = a[0]
		var fr: PackedByteArray = a[1]
		var died: bool = a[2]
		if pos.is_empty():
			continue
		var winner := not died
		if idx >= pos.size():
			if died:
				if not _popped.has(i):
					_popped[i] = true
					if level != null:
						level.fx.puff(pos[pos.size() - 1], 5, Color(0.38, 0.85, 0.62, 0.9))
				continue
			idx = pos.size() - 1
		var p := pos[mini(idx, pos.size() - 1)]
		var f := fr[mini(idx, fr.size() - 1)]
		var tx: Texture2D = _tex[FRAMES[f & 0x7F]]
		var flip := -1.0 if (f & 0x80) != 0 else 1.0
		var alpha := 1.0 if winner else 0.42
		draw_set_transform(p + Vector2(0, 22), 0.0, Vector2(flip, 1.0) * 0.56)
		draw_texture(tx, Vector2(-64, -126), Color(1, 1, 1, alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		idx = int(_t * 60.0)

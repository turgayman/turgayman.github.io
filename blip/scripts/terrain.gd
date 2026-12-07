extends Node2D
## Draws the static tiles of a level (terrain auto-tiling, metal blocks, ice, one-way clouds,
## spikes, lava) plus little decorations on top of the ground. Redrawn only when built.

const T := 64.0
const TL = preload("res://scripts/tiles.gd")

var level
var deco: Array = []  # [texture_key, Rect2, flip]
var _lava_t := 0.0
var _strips: Array = []  # long levels are drawn in column strips, so off-screen parts are skipped
const STRIP := 24


class Strip extends Node2D:
	var painter
	var x0 := 0
	var x1 := 0

	func _draw() -> void:
		painter.paint(self, x0, x1)


func _ready() -> void:
	z_index = 0


func build() -> void:
	deco.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(level.level_id)
	var pool: Array = level.world["deco"]
	for y in level.h:
		for x in level.w:
			if level.cell(x, y) != TL.SOLID:
				continue
			if level.cell(x, y - 1) != TL.EMPTY or y == 0:
				continue
			if level.has_object_near(x, y - 1):
				continue
			if rng.randf() < 0.22:
				var key: String = pool[rng.randi() % pool.size()]
				var r := Rect2(x * T + rng.randf_range(-6, 6), (y - 1) * T + 4.0, T, T)
				deco.append([key, r, rng.randf() < 0.5])
	for st in _strips:
		st.queue_free()
	_strips.clear()
	if level.w > 80:
		var x := 0
		while x < level.w:
			var sp := Strip.new()
			sp.painter = self
			sp.x0 = x
			sp.x1 = mini(level.w, x + STRIP)
			add_child(sp)
			_strips.append(sp)
			x += STRIP
	queue_redraw()


func _process(dt: float) -> void:
	if level != null and level.has_lava:
		_lava_t += dt
		if fmod(_lava_t, 0.1) < dt:
			queue_redraw()
			for st in _strips:
				st.queue_redraw()


func _piece(x: int, y: int, kind: int) -> String:
	var u: bool = level.cell(x, y - 1) == kind
	var d: bool = level.cell(x, y + 1) == kind
	var l: bool = level.cell(x - 1, y) == kind
	var r: bool = level.cell(x + 1, y) == kind
	# the level's side walls continue off-screen
	if x == 0:
		l = true
	if x == level.w - 1:
		r = true
	if y >= level.h - 1:
		d = true
	if not u and not d:
		if l and r:
			return "horizontal_middle"
		if r:
			return "horizontal_left"
		if l:
			return "horizontal_right"
		return "block"
	if not l and not r:
		if d and not u:
			return "vertical_top"
		if u and d:
			return "vertical_middle"
		return "vertical_bottom"
	var row := "center"
	if not u:
		row = "top"
	elif not d:
		row = "bottom"
	var col := ""
	if not l:
		col = "left"
	elif not r:
		col = "right"
	if row == "center":
		return col if col != "" else "center"
	return row + ("_" + col if col != "" else "")


func _tile_name(terr: String, pc: String) -> String:
	if pc.begins_with("horizontal") or pc.begins_with("vertical"):
		return "tiles/terrain_%s_%s" % [terr, pc]
	if pc == "block":
		return "tiles/terrain_%s_block" % terr
	return "tiles/terrain_%s_block_%s" % [terr, pc]


func _draw() -> void:
	if level == null or not _strips.is_empty():
		return
	paint(self, 0, level.w)


func paint(ci: CanvasItem, x0: int, x1: int) -> void:
	var terr: String = level.terrain
	for d in deco:
		var dr: Rect2 = d[1]
		if dr.position.x < x0 * T - T or dr.position.x >= x1 * T:
			continue
		if d[2]:
			dr = Rect2(dr.position.x + dr.size.x, dr.position.y, -dr.size.x, dr.size.y)
		ci.draw_texture_rect(Game.tex("tiles/" + d[0]), dr, false)
	for y in level.h + 5:
		for x in range(x0, x1):
			var c: int = level.cell(x, y)
			var r := Rect2(x * T, y * T, T, T)
			if c == TL.SOLID:
				ci.draw_texture_rect(Game.tex(_tile_name(terr, _piece(x, y, c))), r, false)
			elif c == TL.ICE:
				ci.draw_texture_rect(Game.tex(_tile_name("snow", _piece(x, y, c))), r, false, Color(0.72, 0.9, 1.0))
				if level.cell(x, y - 1) != TL.ICE:
					ci.draw_rect(Rect2(r.position + Vector2(10, 16), Vector2(16, 4)), Color(1, 1, 1, 0.6))
			elif c == TL.METAL:
				ci.draw_texture_rect(Game.tex("tiles/block_strong_empty"), r, false)
			elif c == TL.ONEWAY:
				var l2: bool = level.cell(x - 1, y) == c
				var r2: bool = level.cell(x + 1, y) == c
				var n := "_middle"
				if not l2 and not r2:
					n = ""
				elif not l2:
					n = "_left"
				elif not r2:
					n = "_right"
				ci.draw_texture_rect(Game.tex("tiles/terrain_%s_cloud%s" % [terr, n]), r, false)
			elif c >= TL.SPIKE_U and c <= TL.SPIKE_L:
				var ang: float = [0.0, PI, PI * 0.5, -PI * 0.5][c - TL.SPIKE_U]
				ci.draw_set_transform(r.get_center(), ang, Vector2.ONE)
				ci.draw_texture_rect(Game.tex("tiles/spikes"), Rect2(-32, -32, 64, 64), false)
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			elif c == TL.LAVA:
				if level.cell(x, y - 1) != TL.LAVA:
					var bob := sin(_lava_t * 3.0 + float(x) * 0.9) * 3.0
					ci.draw_rect(Rect2(r.position + Vector2(0, 40), Vector2(64, 24)), Color(0.93, 0.42, 0.13))
					ci.draw_texture_rect(Game.tex("tiles/lava_top"), Rect2(r.position + Vector2(0, bob), r.size), false)
				else:
					ci.draw_texture_rect(Game.tex("tiles/lava"), r, false)

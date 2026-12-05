extends Node3D
## Visual effects. Particles are camera-facing quads (the camera looks down -z, so a quad in the
## XY plane always faces it) drawn through a few MultiMeshes that are rewritten every frame:
## additive glow, additive streaks, additive rings and alpha-blended ink/dust. Sword-less kung fu
## still gets Silk-like white crescents: every strike sweeps a glowing arc mesh.

const CAP := 500
const LAYERS := ["glow", "streak", "ring", "ink"]

var _parts := {}  # layer -> Array of Dictionaries
var _mm := {}  # layer -> MultiMesh
var _buf := {}  # layer -> PackedFloat32Array
var _slash_mesh := {}  # fx name -> ArrayMesh
var _slash_shader: Shader
var _slashes: Array = []  # [{"node", "mat", "t", "dur", "delay", "owner"}]
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var tex_soft := _tex_soft(64)
	var tex_ring := _tex_ring(128)
	var tex_streak := _tex_streak()
	var tex_ink := _tex_ink(64)
	for l in LAYERS:
		_parts[l] = []
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		mm.mesh = q
		mm.instance_count = CAP
		mm.visible_instance_count = 0
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = false
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		match l:
			"glow":
				m.albedo_texture = tex_soft
				m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			"streak":
				m.albedo_texture = tex_streak
				m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			"ring":
				m.albedo_texture = tex_ring
				m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			"ink":
				m.albedo_texture = tex_ink
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = m
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = AABB(Vector3(-5000, -5000, -100), Vector3(10000, 10000, 200))
		add_child(mmi)
		_mm[l] = mm
		var b := PackedFloat32Array()
		b.resize(CAP * 16)
		_buf[l] = b
	_slash_shader = Shader.new()
	_slash_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform vec4 col : source_color = vec4(1.0);
uniform vec4 edge : source_color = vec4(1.0);
uniform float prog = 0.0;
void fragment() {
	float head = prog * 1.6;
	float vis = (1.0 - smoothstep(head - 0.12, head, UV.x)) * smoothstep(head - 1.05, head - 0.35, UV.x);
	float across = UV.y;
	float core = smoothstep(0.0, 0.85, across);
	vec3 c = mix(col.rgb, edge.rgb * 2.2, pow(across, 3.0));
	ALBEDO = c;
	ALPHA = vis * core * col.a * (1.0 - smoothstep(0.75, 1.0, prog));
}
"""
	_build_slashes()


# ---------------------------------------------------------------- textures

func _tex_soft(n: int) -> ImageTexture:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length() / (n * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


func _tex_ring(n: int) -> ImageTexture:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length() / (n * 0.5)
			var a := exp(-pow((d - 0.86) / 0.07, 2.0))
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


func _tex_streak() -> ImageTexture:
	var w := 64
	var hh := 16
	var img := Image.create(w, hh, false, Image.FORMAT_RGBA8)
	for y in hh:
		for x in w:
			var u := (x + 0.5) / w * 2.0 - 1.0
			var v := (y + 0.5) / hh * 2.0 - 1.0
			var a := clampf(1.0 - absf(u), 0.0, 1.0) * exp(-v * v * 4.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


func _tex_ink(n: int) -> ImageTexture:
	# a blotchy brush dab
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.12
	noise.seed = 4
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5)
			var d := p.length() / (n * 0.5)
			var edge := 0.72 + noise.get_noise_2d(x, y) * 0.35
			var a := smoothstep(edge, edge - 0.18, d)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- slash crescents

func _arc_mesh(r: float, a0: float, a1: float, th: float, n: int = 28) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in n + 1:
		var t := float(i) / float(n)
		var a := deg_to_rad(lerpf(a0, a1, t))
		var taper := sin(t * PI)
		taper = pow(taper, 0.7)
		var w := th * taper
		var dir := Vector3(cos(a), sin(a), 0)
		verts.append(dir * (r - w * 0.85))
		uvs.append(Vector2(t, 0.0))
		verts.append(dir * (r + w * 0.15))
		uvs.append(Vector2(t, 1.0))
		if i > 0:
			var b := i * 2
			idx.append_array([b - 2, b - 1, b, b - 1, b + 1, b])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _build_slashes() -> void:
	# [radius, from deg, to deg, thickness, centre]
	var defs := {
		"slash_h": [1.0, 75.0, -45.0, 0.36, Vector2(0.25, 1.05)],
		"slash_h2": [1.0, -50.0, 65.0, 0.36, Vector2(0.3, 1.0)],
		"slash_big": [1.3, 110.0, -55.0, 0.5, Vector2(0.2, 0.95)],
		"slash_up": [1.15, -15.0, 195.0, 0.42, Vector2(0.0, 1.25)],
		"slash_down": [0.95, 60.0, -150.0, 0.42, Vector2(0.15, 0.55)],
		"boss_swipe": [1.4, 70.0, -40.0, 0.55, Vector2(0.5, 1.1)],
		"enemy_swipe": [1.0, 70.0, -40.0, 0.32, Vector2(0.3, 1.0)],
	}
	for k in defs:
		var d: Array = defs[k]
		_slash_mesh[k] = {"mesh": _arc_mesh(d[0], d[1], d[2], d[3]), "c": d[4]}


## Starts the crescent for an attack. It follows its owner and appears when the hit becomes active.
func swing(owner, nm: String) -> void:
	var data: Dictionary = owner.atk
	var fxn := String(data.get("fx", ""))
	if fxn == "" or not _slash_mesh.has(fxn):
		return
	var sd: Dictionary = _slash_mesh[fxn]
	var mi := MeshInstance3D.new()
	mi.mesh = sd["mesh"]
	var mat := ShaderMaterial.new()
	mat.shader = _slash_shader
	var heavy := bool(data.get("heavy", false))
	mat.set_shader_parameter("col", Color(0.85, 0.92, 1.0, 0.9) if not heavy else Color(1.0, 0.9, 0.75, 1.0))
	mat.set_shader_parameter("edge", Color(1, 1, 1, 1))
	mat.set_shader_parameter("prog", 0.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	var c: Vector2 = sd["c"]
	_slashes.append({"node": mi, "mat": mat, "t": 0.0, "dur": float(data.get("active", 0.1)) + 0.12,
		"delay": float(data.get("start", 0.05)) * 0.6, "owner": owner, "c": c, "f": owner.facing, "nm": nm})


func boss_swipe_small(owner) -> void:
	boss_swipe(owner, "enemy_swipe")


func boss_swipe(owner, which: String = "boss_swipe") -> void:
	var sd: Dictionary = _slash_mesh[which]
	var mi := MeshInstance3D.new()
	mi.mesh = sd["mesh"]
	var mat := ShaderMaterial.new()
	mat.shader = _slash_shader
	mat.set_shader_parameter("col", Color(1.0, 0.45, 0.15, 0.85))
	mat.set_shader_parameter("edge", Color(1.0, 0.8, 0.4))
	mi.material_override = mat
	mi.visible = false
	add_child(mi)
	_slashes.append({"node": mi, "mat": mat, "t": 0.0, "dur": 0.24, "delay": float(owner.atk.get("start", 0.2)) * 0.8,
		"owner": owner, "c": sd["c"], "f": owner.facing, "nm": "boss"})


func _tick_slashes(dt: float) -> void:
	var keep: Array = []
	for s in _slashes:
		var mi: MeshInstance3D = s["node"]
		var own = s["owner"]
		if s["delay"] > 0.0:
			s["delay"] -= dt
			if s["delay"] <= 0.0:
				mi.visible = true
			if is_instance_valid(own):
				s["f"] = own.facing
		else:
			s["t"] += dt
		var k: float = s["t"] / s["dur"]
		if k >= 1.0 or not is_instance_valid(own):
			mi.queue_free()
			continue
		var f: float = s["f"]
		var c: Vector2 = s["c"]
		var sz: float = own.rig.size if "size" in own.rig else 1.0
		mi.position = Vector3(own.pos.x + c.x * f * sz, own.pos.y + c.y * sz, 0.25)
		mi.scale = Vector3(f * sz, sz, 1.0)
		(s["mat"] as ShaderMaterial).set_shader_parameter("prog", k)
		keep.append(s)
	_slashes = keep


# ---------------------------------------------------------------- particles

func _add(layer: String, p: Vector3, v: Vector3, life: float, s0: float, s1: float, c: Color,
		drag: float = 0.0, grav: float = 0.0, stretch: float = 0.0, rot: float = 0.0, spin: float = 0.0) -> void:
	var arr: Array = _parts[layer]
	if arr.size() >= CAP:
		arr.pop_front()
	arr.append({"p": p, "v": v, "t": 0.0, "life": life, "s0": s0, "s1": s1, "c": c, "drag": drag,
		"g": grav, "st": stretch, "rot": rot, "spin": spin})


var _last_phys := -1


func _process(_frame_dt: float) -> void:
	# advance by game time (physics steps since the last frame), so effects stay in step with the
	# fighters even when the frame rate drops, and freeze while the game is paused
	var pf := Engine.get_physics_frames()
	if _last_phys < 0:
		_last_phys = pf
	var dt := minf(float(pf - _last_phys) / float(Engine.physics_ticks_per_second), 0.25) * Engine.time_scale
	_last_phys = pf
	_tick_slashes(dt)
	for l in LAYERS:
		var arr: Array = _parts[l]
		var keep: Array = []
		var buf: PackedFloat32Array = _buf[l]
		var n := 0
		for q in arr:
			q["t"] += dt
			var t: float = q["t"]
			var life: float = q["life"]
			if t >= life:
				continue
			var v: Vector3 = q["v"]
			v.y -= float(q["g"]) * dt
			v *= exp(-float(q["drag"]) * dt)
			q["v"] = v
			q["p"] += v * dt
			q["rot"] += float(q["spin"]) * dt
			keep.append(q)
			var k := t / life
			var sz := lerpf(q["s0"], q["s1"], k)
			var c: Color = q["c"]
			var a := c.a * (1.0 - k * k) * minf(1.0, t / 0.03 + 0.4)
			var sx := sz
			var sy := sz
			var ang: float = q["rot"]
			var st: float = q["st"]
			if st > 0.0:
				var spd := Vector2(v.x, v.y).length()
				sx = sz * (1.0 + spd * st)
				sy = sz * 0.35
				ang = atan2(v.y, v.x)
			var ca := cos(ang)
			var sa := sin(ang)
			var p: Vector3 = q["p"]
			var o := n * 16
			# basis columns: x = (ca, sa)*sx, y = (-sa, ca)*sy ; stored row-major with origin
			buf[o + 0] = ca * sx
			buf[o + 1] = -sa * sy
			buf[o + 2] = 0.0
			buf[o + 3] = p.x
			buf[o + 4] = sa * sx
			buf[o + 5] = ca * sy
			buf[o + 6] = 0.0
			buf[o + 7] = p.y
			buf[o + 8] = 0.0
			buf[o + 9] = 0.0
			buf[o + 10] = 1.0
			buf[o + 11] = p.z
			buf[o + 12] = c.r
			buf[o + 13] = c.g
			buf[o + 14] = c.b
			buf[o + 15] = a
			n += 1
			if n >= CAP:
				break
		_parts[l] = keep
		var mm: MultiMesh = _mm[l]
		mm.buffer = buf
		mm.visible_instance_count = n


# ---------------------------------------------------------------- effect recipes

func dust(p: Vector3, n: int, power: float = 1.0) -> void:
	for i in n:
		var v := Vector3(_rng.randf_range(-1.6, 1.6) * power, _rng.randf_range(0.3, 1.2) * power, _rng.randf_range(-0.3, 0.3))
		_add("ink", p + Vector3(_rng.randf_range(-0.2, 0.2), 0.08, _rng.randf_range(-0.2, 0.3)), v, _rng.randf_range(0.4, 0.8),
			_rng.randf_range(0.18, 0.3) * (0.7 + power * 0.3), _rng.randf_range(0.45, 0.8) * (0.7 + power * 0.3),
			Color(0.55, 0.6, 0.62, 0.32), 3.0, -0.4, 0.0, _rng.randf_range(0, TAU), _rng.randf_range(-2, 2))


func ring(p: Vector3, c: Color, size: float) -> void:
	_add("ring", p + Vector3(0, 0, 0.3), Vector3.ZERO, 0.32, size * 0.2, size, c)


func burst(p: Vector3, c: Color, n: int, speed: float) -> void:
	for i in n:
		var a := _rng.randf_range(0, TAU)
		var sp := _rng.randf_range(0.3, 1.0) * speed
		_add("glow", p, Vector3(cos(a) * sp, sin(a) * sp, _rng.randf_range(-0.5, 0.5)), _rng.randf_range(0.4, 0.9),
			_rng.randf_range(0.12, 0.25), 0.02, c, 2.5, -1.0)


func sparks(p: Vector3, c: Color, n: int, dir: float = 0.0) -> void:
	for i in n:
		var a := _rng.randf_range(0, TAU)
		if dir != 0.0:
			a = (0.0 if dir > 0.0 else PI) + _rng.randf_range(-0.9, 0.9)
		var sp := _rng.randf_range(5.0, 12.0)
		_add("streak", p + Vector3(0, 0, 0.3), Vector3(cos(a) * sp, sin(a) * sp, 0), _rng.randf_range(0.15, 0.32),
			_rng.randf_range(0.1, 0.16), 0.03, c, 5.0, 12.0, 0.045)


func dash_burst(p: Vector3, dir: float) -> void:
	_add("ring", p + Vector3(-dir * 0.3, 0, 0.3), Vector3.ZERO, 0.22, 0.3, 1.6, Color(1, 1, 1, 0.6))
	for i in 8:
		_add("streak", p + Vector3(0, _rng.randf_range(-0.5, 0.5), 0.2), Vector3(-dir * _rng.randf_range(6, 12), _rng.randf_range(-1, 1), 0),
			_rng.randf_range(0.12, 0.25), 0.12, 0.04, Color(0.9, 0.95, 1.0, 0.7), 6.0, 0.0, 0.05)
	dust(p + Vector3(0, -0.8, 0), 4, 1.2)


func dash_trail(p: Vector3, dir: float) -> void:
	_add("ink", p + Vector3(_rng.randf_range(-0.1, 0.1), _rng.randf_range(-0.4, 0.4), -0.05),
		Vector3(-dir * 1.5, 0, 0), 0.28, 0.5, 0.2, Color(0.02, 0.02, 0.04, 0.55), 4.0, 0.0, 0.0, _rng.randf_range(0, TAU))
	_add("streak", p + Vector3(0, _rng.randf_range(-0.3, 0.3), 0.1), Vector3(-dir * 4.0, 0, 0), 0.18, 0.2, 0.05,
		Color(0.9, 0.15, 0.15, 0.6), 5.0, 0.0, 0.08)


func heal_motes(p: Vector3, t: float) -> void:
	if _rng.randf() > 0.55:
		return
	var a := _rng.randf_range(0, TAU)
	var r := _rng.randf_range(1.0, 1.6)
	var from := p + Vector3(cos(a) * r, sin(a) * r * 0.7 + 0.4, 0.2)
	var v := (p + Vector3(0, 0.4, 0) - from) * 2.2
	_add("glow", from, v, 0.45, 0.1, 0.22 + t * 0.1, Color(1.0, 0.82, 0.45, 0.9))


## The flash and splatter when a hit connects. dir = direction the victim is knocked.
func hit(p: Vector3, dir: float, heavy: bool, c: Color = Color(1, 1, 1)) -> void:
	_add("glow", p + Vector3(0, 0, 0.4), Vector3.ZERO, 0.12, 1.3 if heavy else 0.9, 0.2, Color(c.r, c.g, c.b, 0.95))
	_add("ring", p + Vector3(0, 0, 0.4), Vector3.ZERO, 0.2, 0.2, 1.8 if heavy else 1.2, Color(1, 1, 1, 0.8))
	sparks(p, Color(1.0, 0.95, 0.8), 10 if heavy else 6, dir)
	for i in (10 if heavy else 6):
		var a := (0.0 if dir > 0.0 else PI) + _rng.randf_range(-0.8, 0.8)
		var sp := _rng.randf_range(2.0, 7.0)
		_add("ink", p, Vector3(cos(a) * sp, sin(a) * sp + 1.0, _rng.randf_range(-1, 1)), _rng.randf_range(0.35, 0.6),
			_rng.randf_range(0.08, 0.18), 0.05, Color(0.02, 0.02, 0.03, 0.9), 2.0, 9.0, 0.0, _rng.randf_range(0, TAU))


func blocked(p: Vector3, dir: float) -> void:
	_add("glow", p + Vector3(0, 0, 0.4), Vector3.ZERO, 0.1, 0.7, 0.2, Color(1.0, 0.75, 0.4, 0.9))
	sparks(p, Color(1.0, 0.7, 0.3), 12, dir)


## Ink explosion when an enemy is defeated.
func ink_death(p: Vector3, size: float, accent: Color) -> void:
	for i in int(26 * size):
		var a := _rng.randf_range(0, TAU)
		var sp := _rng.randf_range(1.0, 6.5) * size
		_add("ink", p + Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.5, 0.5), 0), Vector3(cos(a) * sp, sin(a) * sp + 1.5, _rng.randf_range(-1, 1)),
			_rng.randf_range(0.5, 1.1), _rng.randf_range(0.15, 0.4) * size, 0.05, Color(0.015, 0.015, 0.02, 0.92), 2.5, 6.0, 0.0, _rng.randf_range(0, TAU))
	for i in int(12 * size):
		var a2 := _rng.randf_range(0, TAU)
		var sp2 := _rng.randf_range(1.0, 4.0)
		_add("glow", p, Vector3(cos(a2) * sp2, sin(a2) * sp2 + 1.0, 0), _rng.randf_range(0.5, 1.2), 0.18, 0.02, Color(accent.r, accent.g, accent.b, 0.8), 1.5, -1.0)
	_add("ring", p + Vector3(0, 0, 0.3), Vector3.ZERO, 0.35, 0.3, 3.0 * size, Color(1, 1, 1, 0.6))


## A steady trail for projectiles.
func trail(p: Vector3, c: Color, size: float) -> void:
	_add("glow", p + Vector3(_rng.randf_range(-0.1, 0.1), _rng.randf_range(-0.15, 0.15), 0), Vector3(0, _rng.randf_range(0.1, 0.6), 0), 0.35, size, 0.02, c, 1.0)


func embers(p: Vector3, c: Color, n: int) -> void:
	for i in n:
		_add("glow", p + Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.3, 0.3)), Vector3(_rng.randf_range(-1, 1), _rng.randf_range(1.5, 4.0), 0),
			_rng.randf_range(0.4, 0.9), 0.1, 0.02, c, 1.0, 1.0)


func clear_all() -> void:
	for l in LAYERS:
		_parts[l] = []
	for s in _slashes:
		(s["node"] as Node).queue_free()
	_slashes = []

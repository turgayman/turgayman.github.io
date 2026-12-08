extends Node
## Cinematic moments. Once in a while the fight drops into bullet time: the camera leaves its side
## view and swings around the fighters through the real 3D forest, black bars slide in, colours
## are graded, the hero leaves afterimages and the sound sinks. Moments are rare on purpose (the
## last enemy of a fight, some heavy finishers, a flip near enemies, a perfect dodge, the boss),
## so they stay special. Everything here runs on real time, so slow motion never slows the
## cinema itself down.

## Every moment is a profile; missing keys fall back to these.
const DEFAULT := {
	"prio": 1, "scale": 1.0, "in": 0.08, "hold": 0.4, "out": 0.5, "slow_for": -1.0,
	"cam": 1.0, "yaw": 0.0, "yaw_spin": 0.0, "pitch": 6.0, "dist": 8.0, "fov": 34.0, "roll": 0.0,
	"bars": 0.0, "desat": 0.0, "tint": Color(1, 1, 1), "tint_k": 0.0, "vignette": 0.35, "chroma": 0.0,
	"hud": 1.0, "ghost": null, "a": null, "b": null, "lift": 0.15, "keep_slow": false,
}

const POST_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float desat = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tint_k = 0.0;
uniform float vignette = 0.0;
uniform float blur = 0.0;
uniform vec2 center = vec2(0.5);
uniform float chroma = 0.0;
uniform float flash = 0.0;
uniform float impact = 0.0;
uniform float bars = 0.0;
uniform float aspect = 1.78;
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - center;
	vec3 c;
	if (blur > 0.002) {
		c = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			float s = 1.0 - blur * 0.09 * float(i) / 7.0;
			c += texture(screen_tex, center + d * s).rgb;
		}
		c /= 8.0;
	} else {
		c = texture(screen_tex, uv).rgb;
	}
	if (chroma > 0.002) {
		vec2 o = d * chroma * 0.018;
		c.r = mix(c.r, texture(screen_tex, uv + o).r, 0.85);
		c.b = mix(c.b, texture(screen_tex, uv - o).b, 0.85);
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(l), desat);
	c = mix(c, c * tint.rgb, tint_k);
	if (impact > 0.0) {
		// ink impact frame: dark silhouettes on paper, red stays red
		float ink = 1.0 - smoothstep(0.035, 0.075, l);
		vec3 imp = mix(vec3(0.96, 0.93, 0.86), vec3(0.02, 0.02, 0.03), ink);
		float red = clamp((c.r - max(c.g, c.b)) * 6.0, 0.0, 1.0);
		imp = mix(imp, vec3(0.85, 0.06, 0.06), red);
		c = mix(c, imp, impact);
	}
	float v = length(d * vec2(aspect, 1.0)) / aspect * 1.6;
	c *= 1.0 - vignette * smoothstep(0.3, 1.0, v);
	c = mix(c, vec3(1.0, 0.98, 0.94), flash);
	float bar = step(uv.y, bars) + step(1.0 - bars, uv.y);
	c = mix(c, vec3(0.0), clamp(bar, 0.0, 1.0));
	COLOR = vec4(c, 1.0);
}
"""

var stage
var enabled := true
var force := false  # capture tour: optional moments always happen

# camera, read by stage._place_camera through apply_camera()
var w := 0.0
var focus := Vector3.ZERO
var yaw := 0.0
var pitch := 6.0
var dist := 8.0
var fov := 34.0
var roll := 0.0

var _m := {}
var _t := 0.0
var _yaw_extra := 0.0
var _cd := 3.0  # real seconds until the next optional moment
var _dodge_cd := 0.0
var _punch := 0.0
var _fov_kick := 0.0
var _impact := 0.0
var _flash := 0.0
var _focus_ok := false
var _ghosts: Array = []
var _ghost_t := 0.0
var _layer: CanvasLayer
var _rect: ColorRect
var _mat: ShaderMaterial
var _caption: Label
var _cap_t := -1.0
var _cap_len := 1.6
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_rng.randomize()
	enabled = bool(Game.get_setting("cinema", true))
	_layer = CanvasLayer.new()
	_layer.layer = 5
	add_child(_layer)
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = POST_SHADER
	_mat.shader = sh
	_rect.material = _mat
	_rect.visible = false
	_layer.add_child(_rect)
	_caption = Label.new()
	_caption.add_theme_font_override("font", Game.font_title)
	_caption.add_theme_font_size_override("font_size", 52)
	_caption.add_theme_color_override("font_color", Color(0.97, 0.94, 0.86))
	_caption.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_caption.add_theme_constant_override("outline_size", 10)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_caption.anchor_top = 0.2
	_caption.anchor_bottom = 0.2
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.visible = false
	_layer.add_child(_caption)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0
	if _lp != null and _lp_idx >= 0 and _lp_idx < AudioServer.get_bus_effect_count(0):
		AudioServer.remove_bus_effect(0, _lp_idx)
	_lp = null
	_lp_idx = -1


## Slow motion sounds underwater: a low-pass on the master bus follows how slow time is.
var _lp: AudioEffectLowPassFilter = null
var _lp_idx := -1


func _muffle(k: float) -> void:
	if _lp == null:
		if k <= 0.001:
			return
		_lp = AudioEffectLowPassFilter.new()
		_lp.resonance = 0.6
		AudioServer.add_bus_effect(0, _lp)
		_lp_idx = AudioServer.get_bus_effect_count(0) - 1
	var on := k > 0.01
	_lp.cutoff_hz = lerpf(20000.0, 700.0, pow(clampf(k, 0.0, 1.0), 0.6))
	if _lp_idx >= 0 and _lp_idx < AudioServer.get_bus_effect_count(0):
		AudioServer.set_bus_effect_enabled(0, _lp_idx, on)



# ---------------------------------------------------------------- running moments

func _p(key: String) -> Variant:
	return _m.get(key, DEFAULT[key])


func active() -> bool:
	return not _m.is_empty()


## Starts a moment. Returns false if a more important one is already playing.
func moment(prof: Dictionary) -> bool:
	if not enabled and not bool(prof.get("keep_slow", false)):
		return false
	if not _m.is_empty() and int(_p("prio")) > int(prof.get("prio", 1)) and _envelope() > 0.2:
		return false
	var was := _envelope()
	_m = prof.duplicate()
	if not enabled:
		# cinema switched off: keep only the slow motion
		_m["cam"] = 0.0
		_m["bars"] = 0.0
		_m["desat"] = 0.0
		_m["tint_k"] = 0.0
		_m["chroma"] = 0.0
		_m["ghost"] = null
		_m["hud"] = 1.0
	# start partway in when one moment follows another, so the camera does not snap
	_t = float(_p("in")) * was
	_yaw_extra = 0.0
	if not _focus_ok or was < 0.05:
		focus = _target_focus()
		_focus_ok = true
	return true


## Ends a held moment (boss intro, heal) smoothly.
func release() -> void:
	if _m.is_empty():
		return
	var i: float = _p("in")
	_m["hold"] = maxf(0.0, minf(float(_p("hold")), _t - i))


func stop() -> void:
	_m = {}
	_impact = 0.0
	_flash = 0.0
	_punch = 0.0
	_cap_t = -1.0
	_caption.visible = false
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0
	for g in _ghosts:
		for n in g["nodes"]:
			(n as Node).queue_free()
	_ghosts = []
	w = 0.0
	_apply_post(0.0)


func _envelope() -> float:
	if _m.is_empty():
		return 0.0
	var i: float = _p("in")
	var hold: float = _p("hold")
	var o: float = _p("out")
	# Godot's tween curves: a sharp exponential snap into the moment, a slow sine ease out of it
	if _t < i:
		return float(Tween.interpolate_value(0.0, 1.0, _t, i, Tween.TRANS_EXPO, Tween.EASE_OUT))
	if _t < i + hold:
		return 1.0
	var k2 := _t - i - hold
	if k2 >= o:
		return 0.0
	return float(Tween.interpolate_value(1.0, -1.0, k2, o, Tween.TRANS_SINE, Tween.EASE_IN_OUT))


func _target_focus() -> Vector3:
	var a = _p("a")
	var b = _p("b")
	var pa := Vector3.ZERO
	var n := 0
	if a != null and is_instance_valid(a):
		var c: Vector2 = a.center()
		pa += Vector3(c.x, c.y, 0)
		n += 1
	if b != null and is_instance_valid(b):
		var c2: Vector2 = b.center()
		pa += Vector3(c2.x, c2.y, 0)
		n += 1
	if n == 0:
		return focus
	return pa / float(n) + Vector3(0, float(_p("lift")), 0)


func _process(delta: float) -> void:
	var ts := Engine.time_scale
	var rdt := delta / ts if ts > 0.001 else delta
	rdt = minf(rdt, 0.1)
	_cd = maxf(0.0, _cd - rdt)
	_dodge_cd = maxf(0.0, _dodge_cd - rdt)
	_punch = maxf(0.0, _punch - rdt * 4.0)
	_fov_kick = move_toward(_fov_kick, 0.0, rdt * 18.0)
	_impact = maxf(0.0, _impact - rdt)
	_flash = maxf(0.0, _flash - rdt * 5.0)
	var e := 0.0
	if not _m.is_empty():
		_t += rdt
		e = _envelope()
		var past: float = float(_p("in")) + float(_p("hold")) + float(_p("out"))
		if _t >= past:
			_m = {}
			e = 0.0
	# time
	var scale := 1.0
	if not _m.is_empty():
		var te := e
		var sf: float = _p("slow_for")
		if sf >= 0.0:
			te *= 1.0 - smoothstep(sf, sf + 0.35, _t)
		scale = lerpf(1.0, float(_p("scale")), te)
	if not stage.finished:
		Engine.time_scale = scale
	AudioServer.playback_speed_scale = clampf(lerpf(1.0, sqrt(scale), 0.9), 0.55, 1.0)
	_muffle(1.0 - scale)
	# camera
	if not _m.is_empty():
		var tf := _target_focus()
		focus = focus.lerp(tf, 1.0 - exp(-rdt * 6.0))
		_yaw_extra += float(_p("yaw_spin")) * rdt * e
		yaw = float(_p("yaw")) + _yaw_extra
		pitch = _p("pitch")
		dist = _p("dist")
		fov = _p("fov")
		roll = _p("roll")
		w = e * float(_p("cam"))
	else:
		w = 0.0
		_focus_ok = false
	# afterimages
	var gh = _p("ghost") if not _m.is_empty() else null
	if gh != null and is_instance_valid(gh) and e > 0.25 and gh.alive:
		_ghost_t -= rdt
		if _ghost_t <= 0.0:
			_ghost_t = 0.05
			_spawn_ghost(gh)
	_tick_ghosts(rdt)
	# hud and caption
	if stage.hud != null and stage.hud._c != null:
		stage.hud._c.modulate.a = lerpf(1.0, float(_p("hud")), e) if not _m.is_empty() else 1.0
	_tick_caption(rdt)
	_apply_post(e)


func _apply_post(e: float) -> void:
	var on := not _m.is_empty()
	var bars := float(_p("bars")) * e if on else 0.0
	var desat := float(_p("desat")) * e if on else 0.0
	var tk := float(_p("tint_k")) * e if on else 0.0
	var vig := float(_p("vignette")) * e if on else 0.0
	var chroma := (float(_p("chroma")) * e if on else 0.0) + _punch * 0.8
	var blur := _punch
	var imp := 1.0 if _impact > 0.0 else 0.0
	var any := bars + desat + tk + vig + chroma + blur + imp + _flash > 0.003
	_rect.visible = any
	if not any:
		return
	var vs := _rect.get_viewport_rect().size
	_mat.set_shader_parameter("bars", bars)
	_mat.set_shader_parameter("desat", desat)
	_mat.set_shader_parameter("tint", _p("tint") if on else Color.WHITE)
	_mat.set_shader_parameter("tint_k", tk)
	_mat.set_shader_parameter("vignette", vig)
	_mat.set_shader_parameter("chroma", chroma)
	_mat.set_shader_parameter("blur", blur)
	_mat.set_shader_parameter("impact", imp)
	_mat.set_shader_parameter("flash", _flash)
	_mat.set_shader_parameter("aspect", vs.x / maxf(vs.y, 1.0))
	_mat.set_shader_parameter("center", _screen_center())


func _screen_center() -> Vector2:
	var cam: Camera3D = stage.cam
	if cam == null or stage.player == null:
		return Vector2(0.5, 0.5)
	var c: Vector2 = stage.player.center()
	var p := Vector3(c.x, c.y, 0)
	if cam.is_position_behind(p):
		return Vector2(0.5, 0.5)
	var sp := cam.unproject_position(p)
	var vs := _rect.get_viewport_rect().size
	return Vector2(clampf(sp.x / vs.x, 0.1, 0.9), clampf(sp.y / vs.y, 0.1, 0.9))


## Blends the gameplay camera into the cinema camera.
func apply_camera(cam: Camera3D, base_fov: float) -> void:
	cam.fov = base_fov + _fov_kick - _punch * 3.0
	if w <= 0.001:
		return
	var yr := deg_to_rad(yaw)
	var pr := deg_to_rad(pitch)
	var cpos := focus + Vector3(sin(yr) * cos(pr), sin(pr), cos(yr) * cos(pr)) * dist
	var cb := Basis.looking_at(focus - cpos, Vector3.UP)
	cb = cb * Basis(Vector3(0, 0, 1), deg_to_rad(roll))
	var k := w * w * (3.0 - 2.0 * w)
	cam.position = cam.position.lerp(cpos, k)
	cam.basis = cam.basis.orthonormalized().slerp(cb.orthonormalized(), k)
	cam.fov = lerpf(cam.fov, fov, k)


# ---------------------------------------------------------------- small touches

## A quick zoom-blur kick (heavy hits, chi palm).
func punch(k: float) -> void:
	if enabled:
		_punch = maxf(_punch, k)


func kick_fov(deg: float) -> void:
	if enabled:
		_fov_kick = maxf(_fov_kick, deg)


func impact_frame(t: float = 0.06) -> void:
	if enabled:
		_impact = maxf(_impact, t)


func flash(k: float) -> void:
	if enabled:
		_flash = maxf(_flash, k)


func caption(text: String, dur: float = 1.6) -> void:
	if not enabled:
		return
	_caption.text = text
	_cap_t = 0.0
	if stage != null and stage.hud != null:
		stage.hud._msg_t = minf(stage.hud._msg_t, 0.0)  # the caption takes the spot
	_cap_len = dur
	_caption.visible = true


func _tick_caption(rdt: float) -> void:
	if _cap_t < 0.0:
		return
	_cap_t += rdt
	var a := minf(_cap_t / 0.12, 1.0) * clampf((_cap_len - _cap_t) / 0.35, 0.0, 1.0)
	_caption.modulate.a = a
	var s := 1.0 + 0.25 * exp(-_cap_t * 10.0)
	_caption.pivot_offset = _caption.size * 0.5
	_caption.scale = Vector2(s, s)
	if _cap_t >= _cap_len:
		_cap_t = -1.0
		_caption.visible = false


# ---------------------------------------------------------------- afterimages

func _spawn_ghost(f) -> void:
	if _ghosts.size() > 9:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.disable_fog = true
	var col: Color = Color(0.55, 0.78, 1.0) if f == stage.player else Color(1.0, 0.45, 0.3)
	mat.albedo_color = Color(col, 0.32)
	var nodes: Array = []
	for mi in f.rig.ghost_meshes():
		var src := mi as MeshInstance3D
		if not src.is_visible_in_tree():
			continue
		var g := MeshInstance3D.new()
		g.mesh = src.mesh
		g.material_override = mat
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage.add_child(g)
		g.global_transform = src.global_transform
		nodes.append(g)
	_ghosts.append({"nodes": nodes, "mat": mat, "t": 0.0, "col": col})


func _tick_ghosts(rdt: float) -> void:
	var keep: Array = []
	for g in _ghosts:
		g["t"] += rdt
		var k: float = g["t"] / 0.42
		if k >= 1.0:
			for n in g["nodes"]:
				(n as Node).queue_free()
			continue
		var col: Color = g["col"]
		(g["mat"] as StandardMaterial3D).albedo_color = Color(col, 0.32 * (1.0 - k) * (1.0 - k))
		keep.append(g)
	_ghosts = keep


# ---------------------------------------------------------------- the moments

func _optional_ok() -> bool:
	if force:
		return enabled
	return enabled and _cd <= 0.0 and (_m.is_empty() or _envelope() < 0.15)


func _optional_done() -> void:
	_cd = _rng.randf_range(6.0, 10.0)


func _whoosh(big: bool) -> void:
	Sfx.play("slowmo", -2.0 if big else -5.0)
	if big:
		Sfx.play("boom", -1.0)


## The hero's double-jump flip, sometimes in bullet time. Returns true when it goes cinematic.
func flip_cam(p, enemy_near: bool) -> bool:
	if not _optional_ok():
		return false
	if not force and _rng.randf() > (0.55 if enemy_near else 0.18):
		return false
	moment({"prio": 1, "scale": 0.3, "in": 0.08, "hold": 0.5, "out": 0.45,
		"yaw": 30.0 * p.facing, "yaw_spin": -12.0 * p.facing, "pitch": 3.0, "dist": 6.6, "fov": 34.0, "roll": -3.0 * p.facing,
		"bars": 0.075, "desat": 0.2, "vignette": 0.45, "hud": 0.35, "ghost": p, "a": p, "lift": 0.0})
	_whoosh(false)
	_optional_done()
	return true


## A finishing blow. big: the last enemy of a fight (always); otherwise only now and then.
func kill_cam(p, e, big: bool, heavy: bool) -> bool:
	if big:
		if not enabled:
			return false
	else:
		if not _optional_ok() or (not force and _rng.randf() > (0.5 if heavy else 0.15)):
			return false
		_optional_done()
	var side: float = p.facing
	moment({"prio": 2, "scale": 0.12 if big else 0.2, "in": 0.05, "hold": 0.75 if big else 0.4, "out": 0.6 if big else 0.45,
		"yaw": 30.0 * side if big else 22.0 * side, "yaw_spin": 16.0 * side if big else 8.0 * side,
		"pitch": 5.0, "dist": 6.6 if big else 7.4, "fov": 33.0, "roll": -3.0 * side,
		"bars": 0.1 if big else 0.07, "desat": 0.35 if big else 0.2, "vignette": 0.6, "chroma": 0.25 if big else 0.0,
		"hud": 0.2 if big else 0.5, "ghost": p, "a": p, "b": e})
	if big:
		impact_frame(0.07)
		flash(0.35)
	_whoosh(big)
	return true


## A long drop ending in a three-point landing: a low, slow look at the impact, now and then.
func land_cam(p) -> bool:
	if not _optional_ok() or (not force and _rng.randf() > 0.6):
		return false
	_optional_done()
	moment({"prio": 1, "scale": 0.28, "in": 0.04, "hold": 0.32, "out": 0.5,
		"yaw": 24.0 * p.facing, "yaw_spin": 6.0 * p.facing, "pitch": -5.0, "dist": 5.8, "fov": 35.0, "roll": 2.0 * p.facing,
		"bars": 0.08, "desat": 0.25, "vignette": 0.55, "hud": 0.4, "a": p, "lift": -0.25})
	impact_frame(0.04)
	_whoosh(true)
	return true


## Dashing through an attack in the last instant.
func dodge_cam(p) -> bool:
	if not enabled or (_dodge_cd > 0.0 and not force):
		return false
	_dodge_cd = 2.5
	moment({"prio": 2, "scale": 0.22, "in": 0.05, "hold": 0.45, "out": 0.45,
		"yaw": -18.0 * p.facing, "pitch": 4.0, "dist": 7.6, "fov": 34.0, "roll": 2.0 * p.facing,
		"bars": 0.07, "desat": 0.45, "tint": Color(0.7, 0.88, 1.25), "tint_k": 0.55, "vignette": 0.5, "chroma": 0.6,
		"hud": 0.5, "ghost": p, "a": p})
	caption("KUSURSUZ KAÇIŞ", 1.1)
	_whoosh(false)
	return true


func boss_intro(b) -> void:
	moment({"prio": 3, "scale": 0.35, "slow_for": 0.45, "in": 0.06, "hold": 99.0, "out": 0.9,
		"yaw": 26.0 * b.facing, "yaw_spin": -3.0 * b.facing, "pitch": -3.0, "dist": 7.4, "fov": 33.0,
		"bars": 0.11, "desat": 0.15, "vignette": 0.6, "hud": 0.0, "a": b, "lift": 0.5})
	impact_frame(0.05)
	_whoosh(true)


func boss_rage(b) -> void:
	moment({"prio": 3, "scale": 0.25, "slow_for": 0.5, "in": 0.06, "hold": 1.1, "out": 0.6,
		"yaw": 22.0 * b.facing, "pitch": -2.0, "dist": 7.8, "fov": 32.0,
		"bars": 0.09, "desat": 0.1, "tint": Color(1.35, 0.6, 0.5), "tint_k": 0.4, "vignette": 0.7, "chroma": 0.5,
		"hud": 0.3, "a": b, "lift": 0.5})
	punch(0.6)
	_whoosh(true)


func boss_death(b, p) -> void:
	moment({"prio": 4, "scale": 0.1, "in": 0.05, "hold": 1.9, "out": 1.0, "keep_slow": true,
		"yaw": 32.0 * p.facing, "yaw_spin": 14.0 * p.facing, "pitch": 6.0, "dist": 8.4, "fov": 33.0, "roll": -3.0 * p.facing,
		"bars": 0.11, "desat": 0.3, "tint": Color(1.2, 0.95, 0.8), "tint_k": 0.3, "vignette": 0.7, "chroma": 0.3,
		"hud": 0.0, "ghost": p, "a": p, "b": b})
	impact_frame(0.09)
	flash(0.6)
	caption("ZAFER", 2.4)
	_whoosh(true)


func death_cam(p) -> void:
	moment({"prio": 4, "scale": 0.3, "in": 0.12, "hold": 3.0, "out": 0.4, "keep_slow": true,
		"yaw": 14.0 * p.facing, "pitch": 14.0, "dist": 6.2, "fov": 34.0,
		"bars": 0.1, "desat": 0.9, "vignette": 0.85, "hud": 0.0, "a": p, "lift": -0.2})
	Sfx.play("slowmo", -4.0, 0.8)


func heal_cam(p) -> void:
	if not enabled or (not _m.is_empty() and int(_p("prio")) > 1):
		return
	moment({"prio": 1, "scale": 1.0, "in": 0.35, "hold": 99.0, "out": 0.45,
		"yaw": -16.0 * p.facing, "pitch": 8.0, "dist": 7.2, "fov": 34.0,
		"bars": 0.06, "tint": Color(1.15, 1.0, 0.8), "tint_k": 0.25, "vignette": 0.5, "hud": 0.6, "a": p})


## The opening shot of a stage: close on the hero, then the camera sweeps out to play.
func intro_cam(p) -> void:
	moment({"prio": 1, "scale": 1.0, "in": 0.0, "hold": 1.1, "out": 2.2,
		"yaw": 38.0 * p.facing, "yaw_spin": -6.0 * p.facing, "pitch": 2.0, "dist": 4.6, "fov": 36.0,
		"bars": 0.11, "vignette": 0.6, "hud": 0.0, "a": p, "lift": 0.35})

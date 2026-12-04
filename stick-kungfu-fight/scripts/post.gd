extends CanvasLayer
## Full screen post-processing per art style (drawn above the world, below the HUD).
## ink: paper grain + vignette + slight ink wobble
## neon: fake bloom + chromatic aberration + scanlines
## pixel: pixelation + ordered dithering + scanlines
## All styles support a flash (impact frames, lightning) and a dim amount (super moves).

const COMMON := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float flash = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float dim = 0.0;
uniform float invert = 0.0;
uniform float aberration = 0.0;
uniform float time = 0.0;
uniform vec2 logical_px = vec2(0.002, 0.0037);
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec3 finish(vec3 col, vec2 uv) {
	col = mix(col, vec3(1.0) - col, invert);
	col *= 1.0 - dim;
	col = mix(col, flash_color.rgb, flash);
	return col;
}
"""

const INK := COMMON + """
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 lp = uv / logical_px;
	vec2 wob = vec2(noise(lp * 0.25), noise(lp * 0.25 + 17.0)) - 0.5;
	vec3 col = texture(screen_tex, uv + wob * logical_px * 0.7).rgb;
	float fiber = noise(lp * vec2(0.9, 0.12)) * 0.55 + noise(lp * 0.45) * 0.45;
	float grain = hash(floor(lp * 2.0));
	col *= 0.9 + fiber * 0.09 + grain * 0.035;
	float v = smoothstep(0.95, 0.3, length((uv - 0.5) * vec2(1.0, 0.85)));
	col *= mix(vec3(0.6, 0.5, 0.38), vec3(1.0), v);
	COLOR = vec4(finish(col, uv), 1.0);
}
"""

const NEON := COMMON + """
void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col;
	vec2 off = (uv - 0.5) * aberration * 0.025;
	col.r = texture(screen_tex, uv + off).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - off).b;
	vec3 glow = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785398 + 0.3;
		vec2 d = vec2(cos(a), sin(a)) * logical_px;
		glow += max(texture(screen_tex, uv + d * 2.0).rgb - 0.35, vec3(0.0));
		glow += max(texture(screen_tex, uv + d * 5.5).rgb - 0.35, vec3(0.0)) * 0.7;
	}
	col += glow * 0.16;
	col *= 0.95 + 0.05 * sin(uv.y / logical_px.y * 3.14159);
	float v = smoothstep(0.9, 0.25, length(uv - 0.5));
	col *= mix(0.55, 1.0, v);
	COLOR = vec4(finish(col, uv), 1.0);
}
"""

const PIXEL := COMMON + """
uniform vec2 grid = vec2(320.0, 180.0);
float bayer2(vec2 a) { a = floor(a); return fract(a.x / 2.0 + a.y * a.y * 0.75); }
float bayer4(vec2 a) { return bayer2(0.5 * a) * 0.25 + bayer2(a); }
void fragment() {
	vec2 cell = floor(SCREEN_UV * grid);
	vec2 uv = (cell + 0.5) / grid;
	vec3 col = texture(screen_tex, uv).rgb;
	float levels = 7.0;
	col = floor(col * levels + bayer4(cell) * 0.9) / levels;
	col *= 0.9 + 0.1 * step(0.5, fract(SCREEN_UV.y * grid.y));
	float v = smoothstep(0.95, 0.35, length(SCREEN_UV - 0.5));
	col *= mix(0.7, 1.0, v);
	COLOR = vec4(finish(col, SCREEN_UV), 1.0);
}
"""

## shadow: soft bloom, cool / warm colour grade, film grain and a heavy vignette
const SHADOW := COMMON + """
uniform vec3 tint = vec3(0.85, 0.96, 1.12);
void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col;
	vec2 off = (uv - 0.5) * (aberration * 0.02 + 0.0012);
	col.r = texture(screen_tex, uv + off).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - off).b;
	vec3 glow = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785398 + 0.2;
		vec2 d = vec2(cos(a), sin(a)) * logical_px;
		glow += max(texture(screen_tex, uv + d * 3.0).rgb - 0.42, vec3(0.0));
		glow += max(texture(screen_tex, uv + d * 7.0).rgb - 0.42, vec3(0.0)) * 0.6;
	}
	col += glow * 0.13;
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col * tint, col * vec3(1.06, 1.0, 0.92), smoothstep(0.25, 0.8, l));
	col = mix(vec3(l), col, 0.88);
	col += (hash(floor(uv / logical_px) + floor(time * 24.0) * 7.0) - 0.5) * 0.035;
	float v = smoothstep(0.85, 0.2, length((uv - 0.5) * vec2(1.0, 0.9)));
	col *= mix(0.35, 1.0, v);
	COLOR = vec4(finish(col, uv), 1.0);
}
"""

var style := "ink"
## Shadow-tone colour multiplier for the shadow style (cool by default)
var tint := Vector3(0.85, 0.96, 1.12)
var rect: ColorRect
var mat: ShaderMaterial
var flash := 0.0
var flash_color := Color(1, 1, 1)
var aberration := 0.0
var invert_t := 0.0
var dim := 0.0
var dim_target := 0.0
var time := 0.0


func _ready() -> void:
	layer = 5
	rect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(rect)
	var sh := Shader.new()
	match style:
		"ink":
			sh.code = INK
		"neon":
			sh.code = NEON
		"shadow":
			sh.code = SHADOW
		_:
			sh.code = PIXEL
	mat = ShaderMaterial.new()
	mat.shader = sh
	rect.material = mat
	if style == "shadow":
		mat.set_shader_parameter("tint", tint)
	_resize()
	get_viewport().size_changed.connect(_resize)


func _resize() -> void:
	var vs := get_viewport().get_visible_rect().size
	rect.size = vs
	mat.set_shader_parameter("logical_px", Vector2(1.0 / vs.x, 1.0 / vs.y))
	mat.set_shader_parameter("grid", (vs * 0.62).floor())


func do_flash(amount: float, col: Color = Color(1, 1, 1)) -> void:
	flash = maxf(flash, amount)
	flash_color = col


func do_aberration(amount: float) -> void:
	aberration = maxf(aberration, amount)


func do_invert(sec: float) -> void:
	invert_t = sec


func _process(delta: float) -> void:
	var real_dt := delta / maxf(Engine.time_scale, 0.01)
	real_dt = minf(real_dt, 0.1)
	time += real_dt
	flash = maxf(0.0, flash - real_dt * 6.0)
	aberration = maxf(0.0, aberration - real_dt * 3.0)
	if invert_t > 0.0:
		invert_t -= real_dt
	dim = move_toward(dim, dim_target, real_dt * 4.0)
	mat.set_shader_parameter("flash", flash)
	mat.set_shader_parameter("flash_color", flash_color)
	mat.set_shader_parameter("aberration", aberration)
	mat.set_shader_parameter("invert", 1.0 if invert_t > 0.0 else 0.0)
	mat.set_shader_parameter("dim", dim)
	mat.set_shader_parameter("time", time)

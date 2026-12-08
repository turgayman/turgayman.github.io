extends RefCounted
## Shader library for the world's look: swaying bamboo with nodes, wind in the leaves and the
## grass, layered earth, god rays through the stalks and a cheap film overlay (grain, vignette).

## Bamboo stalks (a unit cylinder per MultiMesh instance). LIT is replaced with "" or "unshaded,".
const BAMBOO := """
shader_type spatial;
render_mode LIT cull_back;
uniform vec4 base_col : source_color;
uniform vec4 tip_col : source_color;
uniform vec4 node_col : source_color;
uniform float sway = 0.25;
uniform float node_gap = 1.35;
uniform float rim_k = 0.35;
varying vec3 wpos;
varying float hgt;
varying float seed;
void vertex() {
	seed = fract(float(INSTANCE_ID) * 0.6180339);
	hgt = VERTEX.y + 0.5;
	vec3 w0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 0.8 + w0.x * 0.21 + seed * 6.28;
	float s = (sin(t) + 0.35 * sin(t * 2.7 + 1.3)) * sway * hgt * hgt;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(s, 0.0, s * 0.3);
	wpos = w0;
}
void fragment() {
	float f = fract(wpos.y / node_gap + seed * 7.0);
	float node = smoothstep(0.92, 0.955, f) * (1.0 - smoothstep(0.975, 1.0, f));
	float ridge = smoothstep(0.0, 0.03, f) * (1.0 - smoothstep(0.03, 0.09, f));
	vec3 c = mix(base_col.rgb, tip_col.rgb, clamp(hgt * 1.2 - 0.1, 0.0, 1.0));
	c *= 0.85 + 0.3 * seed;
	c *= 1.0 + 0.06 * sin(UV.x * 120.0);
	c = mix(c, node_col.rgb, node * 0.85);
	c += ridge * 0.06;
	ALBEDO = c;
	ROUGHNESS = 0.5;
	RIM = rim_k;
	RIM_TINT = 0.3;
}
"""

## Leaf sprays on quads: alpha from the leaf texture, swaying with the stalks.
const LEAVES := """
shader_type spatial;
render_mode LIT cull_disabled;
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap;
uniform vec4 col : source_color;
uniform float sway = 0.2;
varying float seed;
void vertex() {
	seed = fract(float(INSTANCE_ID) * 0.7548776);
	vec3 w0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.1 + w0.x * 0.3 + seed * 6.28;
	vec3 off = vec3(sin(t), 0.4 * sin(t * 1.7), 0.0) * sway * (0.6 + 0.4 * (UV.y));
	VERTEX += inverse(mat3(MODEL_MATRIX)) * off;
}
void fragment() {
	vec4 t = texture(leaf_tex, UV);
	ALBEDO = col.rgb * t.rgb * (0.7 + 0.6 * seed);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.8;
	BACKLIGHT = vec3(0.25, 0.3, 0.2);
}
"""

## Grass blades (prisms, local y -0.5..0.5): dark roots, light tips, a gust running through.
const GRASS := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 root_col : source_color;
uniform vec4 tip_col : source_color;
varying float hgt;
varying float seed;
void vertex() {
	seed = fract(float(INSTANCE_ID) * 0.3819660);
	hgt = VERTEX.y + 0.5;
	vec3 w0 = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float gust = 0.5 + 0.5 * sin(TIME * 1.3 - w0.x * 0.35);
	float s = (sin(TIME * 2.6 + w0.x * 1.7 + seed * 6.0) * 0.08 + gust * 0.16) * hgt * hgt;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(-s, 0.0, 0.0);
}
void fragment() {
	vec3 c = mix(root_col.rgb, tip_col.rgb * (0.8 + 0.4 * seed), hgt);
	ALBEDO = c;
	// moonlight through the blades from behind
	EMISSION = c * 0.5 * hgt * hgt;
	ROUGHNESS = 0.9;
	BACKLIGHT = vec3(0.2, 0.25, 0.15) * hgt;
}
"""

## Ground blocks: mossy tops, layered rock faces that sink into darkness below the surface.
const EARTH := """
shader_type spatial;
uniform vec4 top_col : source_color;
uniform vec4 top_col2 : source_color;
uniform vec4 rock_col : source_color;
uniform vec4 deep_col : source_color;
uniform float top_y = 0.0;
varying vec3 wpos;
varying vec3 wnorm;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.07; a *= 0.5; } return v; }
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float below = top_y - wpos.y;
	vec3 c;
	if (wnorm.y > 0.6) {
		float n = fbm(wpos.xz * 1.3);
		c = mix(top_col.rgb, top_col2.rgb, smoothstep(0.35, 0.7, n));
		c *= 0.8 + 0.4 * fbm(wpos.xz * 6.0);
	} else {
		vec2 p = vec2(wpos.x + wpos.z, wpos.y);
		float strata = fbm(vec2(p.x * 0.3, p.y * 3.0));
		float band = smoothstep(0.42, 0.5, fract(p.y * 1.4 + fbm(vec2(p.x * 0.5, 1.0)) * 0.8));
		float crack = 1.0 - smoothstep(0.0, 0.025, abs(fbm(p * 1.2) - 0.5));
		c = rock_col.rgb * (0.5 + 0.9 * strata) * (0.85 + 0.25 * band);
		c *= 1.0 - crack * 0.55;
		// moss creeping down from the lip
		float moss = smoothstep(0.55, 0.0, below + fbm(vec2(p.x * 2.0, 0.0)) * 0.5);
		c = mix(c, top_col.rgb * 0.9, moss);
		// a lit lip under the grass, then the face falls away into shadow
		float lip = 1.0 - smoothstep(0.0, 0.35, below);
		c *= 1.0 + lip * 0.8;
		float dark = smoothstep(0.35, 2.2, below);
		c = mix(c, deep_col.rgb, dark);
		// faces turned away from the moon would only get flat ambient: fake a little bounce
		EMISSION = c * 0.45 * (1.0 - dark);
	}
	ALBEDO = c;
	ROUGHNESS = 0.92;
}
"""

## Rounded boulders along the edges.
const BOULDER := """
shader_type spatial;
uniform vec4 col : source_color;
uniform vec4 moss_col : source_color;
varying vec3 wpos;
varying vec3 wnorm;
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash(i), hash(i + vec3(1, 0, 0)), u.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), u.x), u.y);
	float b = mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), u.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), u.x), u.y);
	return mix(a, b, u.z);
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	VERTEX += NORMAL * (noise(wpos * 3.0) - 0.5) * 0.18;
}
void fragment() {
	float n = noise(wpos * 4.0) * 0.6 + noise(wpos * 11.0) * 0.4;
	vec3 c = col.rgb * (0.6 + 0.8 * n);
	c = mix(c, moss_col.rgb, smoothstep(0.35, 0.8, wnorm.y) * smoothstep(0.3, 0.6, n));
	ALBEDO = c;
	ROUGHNESS = 0.85;
}
"""

## A shaft of moonlight: additive, soft at the edges, slowly breathing.
const RAY := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform vec4 col : source_color;
uniform float phase = 0.0;
void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = smoothstep(0.0, 0.25, UV.y) * (1.0 - smoothstep(0.55, 1.0, UV.y));
	float breathe = 0.75 + 0.25 * sin(TIME * 0.6 + phase) * sin(TIME * 0.23 + phase * 2.0);
	float streak = 0.8 + 0.2 * sin(UV.x * 23.0 + phase * 3.0);
	ALBEDO = col.rgb * pow(across, 1.8) * along * breathe * streak * col.a;
}
"""

## A film overlay drawn over the 3D view (no screen read, cheap): grain and vignette.
const FILM := """
shader_type canvas_item;
uniform float grain = 0.05;
uniform float vignette = 0.45;
uniform vec4 vig_col : source_color = vec4(0.0, 0.01, 0.02, 1.0);
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 d = UV - 0.5;
	float v = smoothstep(0.35, 0.85, length(d * vec2(1.25, 1.0)));
	float g = hash(floor(FRAGCOORD.xy * 0.5) + fract(TIME * 13.0) * 97.0) - 0.5;
	COLOR = vec4(mix(vec3(0.5 + g), vig_col.rgb, step(0.0001, v * vignette)), 0.0);
	float a_v = v * vignette;
	float a_g = abs(g) * grain;
	COLOR = vec4(mix(vec3(0.5 + sign(g) * 0.5), vig_col.rgb, a_v / max(a_v + a_g, 0.0001)), a_v + a_g);
}
"""


static func shader(code: String, lit: bool = true) -> Shader:
	var s := Shader.new()
	s.code = code.replace("LIT ", "" if lit else "unshaded, ")
	return s

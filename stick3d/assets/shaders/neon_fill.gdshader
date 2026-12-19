shader_type spatial;
// The neon silhouette look: an ink-black body whose edges glow in the fighter's colour.
render_mode specular_disabled, cull_back;

uniform vec3 fill : source_color = vec3(0.0);
uniform vec3 neon : source_color = vec3(0.2, 0.9, 1.0);
uniform float energy = 2.6;
uniform float rim_lo = 0.72;
uniform float rim_hi = 0.97;
uniform vec3 flash_col : source_color = vec3(0.0);
uniform float flash = 0.0;

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	float f = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
	float rim = smoothstep(rim_lo, rim_hi, f);
	ALBEDO = fill;
	ROUGHNESS = 1.0;
	EMISSION = neon * rim * energy + flash_col * flash;
}

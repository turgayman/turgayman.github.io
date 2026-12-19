shader_type spatial;
// Flat ribbons (headband tails): black, with both edges and the tip lit.
render_mode specular_disabled, cull_disabled;

uniform vec3 fill : source_color = vec3(0.0);
uniform vec3 neon : source_color = vec3(0.2, 0.9, 1.0);
uniform float energy = 2.6;
uniform vec3 flash_col : source_color = vec3(0.0);
uniform float flash = 0.0;

void fragment() {
	float e = max(smoothstep(0.3, 0.05, UV.y), smoothstep(0.7, 0.95, UV.y));
	e = max(e, smoothstep(0.9, 1.0, UV.x));
	ALBEDO = fill;
	ROUGHNESS = 1.0;
	EMISSION = neon * e * energy + flash_col * flash;
}

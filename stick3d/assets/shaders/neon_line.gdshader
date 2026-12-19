shader_type spatial;
// The glowing contour: the mesh drawn again, grown along its normals, inside out.
render_mode unshaded, cull_front, world_vertex_coords, shadows_disabled, fog_disabled;

uniform vec3 neon : source_color = vec3(0.2, 0.9, 1.0);
uniform float energy = 2.2;
uniform float width = 0.012;

void vertex() {
	VERTEX += normalize(NORMAL) * width;
}

void fragment() {
	ALBEDO = neon * energy;
}

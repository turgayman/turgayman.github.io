extends Node2D
## Parallax backdrop built from Kenney's stacked background strips: sky, drifting clouds,
## scenery with hills, then solid ground colour. Each strip scrolls at its own speed.

const S := 512.0  # strip tile size (Double textures)

var scene := "trees"
var ground := "grass"
var tint := Color(1, 1, 1)
var cam := Vector2.ZERO
var level_h := 720.0
var t := 0.0
## Recolours the green hills into snowy ones (Buzul Tepeleri).
var snow := false:
	set(v):
		snow = v
		material = _snow_material() if v else null

static var _snow_mat: ShaderMaterial = null


static func _snow_material() -> ShaderMaterial:
	if _snow_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float green = clamp((c.g - max(c.r, c.b)) * 2.2, 0.0, 1.0);
	float lum = dot(c.rgb, vec3(0.3, 0.55, 0.15));
	vec3 snowc = vec3(0.90, 0.95, 1.0) * (0.86 + lum * 0.22);
	COLOR = vec4(mix(c.rgb, snowc, green), c.a);
}
"""
		_snow_mat = ShaderMaterial.new()
		_snow_mat.shader = sh
	return _snow_mat


func _process(dt: float) -> void:
	t += dt
	queue_redraw()


func _row(key: String, y: float, offset: float, vw: float, scale_k: float) -> void:
	var tx := Game.tex("bg/background_" + key)
	var w := S * scale_k
	var x0 := -fposmod(offset, w)
	var x := x0
	while x < vw:
		draw_texture_rect(tx, Rect2(x, y, w + 1.0, w + 1.0), false, tint)
		x += w


func _draw() -> void:
	var vs := get_viewport_rect().size
	var k := maxf(1.0, vs.y / 720.0)
	var w := S * k
	# vertical placement: hills sit low on screen; follow the camera a little
	var cam_rel := cam.y - (level_h - vs.y * 0.5)
	var base := vs.y * 0.62 - w * 0.62 - cam_rel * 0.08
	var sky_y := base - w * 2.0
	draw_rect(Rect2(0, -10, vs.x, vs.y + 20), Color(0.765, 0.89, 1.0) * tint)
	_row("solid_sky", sky_y, cam.x * 0.05, vs.x, k)
	_row("clouds", base - w, cam.x * 0.08 + t * 12.0, vs.x, k)
	_row("color_" + scene, base, cam.x * 0.22, vs.x, k)
	_row("solid_" + ground, base + w, cam.x * 0.22, vs.x, k)
	if base + w * 2.0 < vs.y:
		_row("solid_" + ground, base + w * 2.0, cam.x * 0.22, vs.x, k)

extends Node3D
## Builds the 3D look of a stage from its gameplay geometry and theme: sky backdrop with the
## moon, layered mountain silhouettes and bamboo forests at real depths (so parallax comes from
## the perspective camera), mist sheets, fireflies, falling leaves, rock ground with moss and
## grass, thorn brambles, bamboo platforms, shrines, gates and the exit torii.

var theme := {}
var world  # world.gd
var data := {}
var rng := RandomNumberGenerator.new()

var env: Environment
var sky_mat: ShaderMaterial
var moon: DirectionalLight3D
var gate_nodes: Array = []  # Node3D per world gate
var shrine_nodes: Array = []  # [{"node", "light", "core_mat", "lit"}]
var exit_node: Node3D
var _mist_mats: Array[ShaderMaterial] = []
var _x0 := -60.0
var _x1 := 260.0

var _mat_rock: StandardMaterial3D
var _mat_moss: StandardMaterial3D
var _mat_grass: StandardMaterial3D
var _grass_mat: ShaderMaterial
var _mat_bamboo: StandardMaterial3D
var _mat_wood: StandardMaterial3D
var _mat_stone: StandardMaterial3D
var _mat_thorn: StandardMaterial3D
var _mat_red: StandardMaterial3D
var _leaf_tex: ImageTexture
var _mat_earth_proto: ShaderMaterial
var _mat_boulder: ShaderMaterial

const Looks = preload("res://scripts/looks.gd")
const Rig = preload("res://scripts/rig.gd")
const M_LANTERN := "res://assets/models/stone_lantern.glb"
const M_TORII := "res://assets/models/torii.glb"
const M_PAGODA := "res://assets/models/pagoda.glb"
const M_TEMPLE := "res://assets/models/temple_hall.glb"
const M_BRIDGE := "res://assets/models/bridge.glb"


func build(stage_data: Dictionary, w) -> void:
	data = stage_data
	theme = night(stage_data["theme"])
	world = w
	rng.seed = hash(String(stage_data["name"]))
	_x0 = float(stage_data["cam_min_x"]) - 70.0
	_x1 = float(stage_data["cam_max_x"]) + 70.0
	_make_materials()
	_environment()
	_lights()
	_mountains()
	_forest_layers()
	_ground()
	_platforms()
	_thorns()
	_shrines()
	_gates()
	_exit_gate()
	_mist()
	_back_floor()
	_rays()
	_lanterns()


# ---------------------------------------------------------------- night

const NIGHT := Color(0.012, 0.02, 0.05)


## Every chapter is played at night, so the fighters' neon edges carry the picture: each theme's
## hues are kept as a tint but pulled down into dark blue, the moon goes pale and the stars come out.
static func night(src: Dictionary) -> Dictionary:
	var t := src.duplicate()
	# a theme that is already night (a dark sky) is changed less
	var day := clampf((src.get("sky_mid", Color.BLACK) as Color).get_luminance() * 3.5, 0.25, 1.0)
	var dark := func(k: String, keep: float, toward: float) -> void:
		if t.has(k) and t[k] is Color:
			var c: Color = t[k]
			var k2 := day * clampf(c.get_luminance() * 3.0, 0.3, 1.0)
			t[k] = c.lerp((c * keep).lerp(NIGHT, toward), k2)
	for k in ["sky_top"]:
		dark.call(k, 0.5, 0.6)
	dark.call("sky_mid", 0.4, 0.55)
	dark.call("sky_low", 0.38, 0.4)
	for k in ["far", "bamboo_far", "leaf_far"]:
		dark.call(k, 0.42, 0.4)
	for k in ["mid", "near", "rock", "moss", "grass", "bamboo"]:
		dark.call(k, 0.55, 0.3)
	for k in ["leaf", "leaf2"]:
		dark.call(k, 0.5, 0.25)
	dark.call("fog", 0.32, 0.45)
	dark.call("mist", 0.34, 0.4)
	dark.call("ray", 0.4, 0.3)
	dark.call("ambient", 0.7, 0.35)
	if t.has("grade_lo"):
		t["grade_lo"] = (t["grade_lo"] as Color).lerp(Color(0.0, 0.01, 0.025), 0.6)
	if t.has("grade_mid"):
		t["grade_mid"] = (t["grade_mid"] as Color).lerp(Color(0.58, 0.6, 0.66), 0.6)
	# a pale moon, cool moonlight and the rim light from behind kept for the silhouettes
	t["moon"] = (t.get("moon", Color.WHITE) as Color).lerp(Color(0.9, 0.94, 1.0), 0.75)
	t["moon_light"] = (t.get("moon_light", Color.WHITE) as Color).lerp(Color(0.55, 0.68, 1.0), 0.65)
	t["rim"] = (t.get("rim", Color.WHITE) as Color).lerp(Color(0.5, 0.65, 1.0), 0.4)
	t["moon_energy"] = float(t.get("moon_energy", 1.2)) * lerpf(1.0, 0.55, day)
	t["rim_energy"] = float(t.get("rim_energy", 1.0)) * lerpf(1.0, 0.75, day)
	t["ambient_energy"] = float(t.get("ambient_energy", 0.6)) * lerpf(1.0, 0.7, day)
	if not t.has("eclipse"):
		t["stars"] = 1.0
	return t


# ---------------------------------------------------------------- helpers

func _col(k: String) -> Color:
	return theme.get(k, Color.MAGENTA)


func _std(c: Color, rough: float = 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m


func _mesh(mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = sc
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _cyl(r_top: float, r_bot: float, hgt: float, seg: int = 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = hgt
	c.radial_segments = seg
	c.rings = 1
	return c


## A model made in Blender (tools/blender/build_models.py), each named material swapped for
## one of ours; `fallback` takes any surface not listed. Null when the file is missing.
func _model(path: String, obj: String, mats: Dictionary, parent: Node3D, pos: Vector3, rot_y: float = 0.0,
		sc: float = 1.0, shadow: bool = true, fallback: Material = null) -> MeshInstance3D:
	var mm: Dictionary = Rig.model_meshes(path)
	if not mm.has(obj):
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = mm[obj]
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i)
		var nm := m.resource_name if m != null else ""
		if mats.has(nm):
			mi.set_surface_override_material(i, mats[nm])
		elif fallback != null:
			mi.set_surface_override_material(i, fallback)
	mi.position = pos
	mi.rotation.y = rot_y
	mi.scale = Vector3.ONE * sc
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _noise_tex(freq: float, seed_v: int, size: int = 256) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = freq
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.noise = n
	t.width = size
	t.height = size
	t.seamless = true
	return t


func _make_materials() -> void:
	_mat_rock = _std(_col("rock"), 0.92)
	_mat_rock.albedo_texture = _noise_tex(0.02, 7)
	_mat_rock.uv1_triplanar = true
	_mat_rock.uv1_scale = Vector3(0.18, 0.18, 0.18)
	_mat_rock.albedo_color = _col("rock") * 1.3
	var nt := _noise_tex(0.05, 11)
	nt.as_normal_map = true
	nt.bump_strength = 6.0
	_mat_rock.normal_enabled = true
	_mat_rock.normal_texture = nt
	_mat_rock.normal_scale = 0.5
	_mat_moss = _std(_col("moss"), 0.95)
	_mat_moss.albedo_texture = _noise_tex(0.06, 3)
	_mat_moss.uv1_triplanar = true
	_mat_moss.uv1_scale = Vector3(0.4, 0.4, 0.4)
	_mat_moss.albedo_color = _col("moss") * 1.4
	_mat_grass = _std(_col("grass"), 0.9)
	_mat_grass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_bamboo = _std(_col("bamboo"), 0.55)
	_mat_bamboo.rim_enabled = true
	_mat_bamboo.rim = 0.4
	_mat_wood = _std(Color(0.3, 0.22, 0.14), 0.8)
	_mat_stone = _std(Color(0.42, 0.42, 0.44), 0.85)
	_mat_stone.albedo_texture = _noise_tex(0.08, 21, 128)
	_mat_stone.uv1_triplanar = true
	_mat_thorn = _std(Color(0.08, 0.05, 0.07), 0.6)
	_mat_thorn.emission_enabled = true
	_mat_thorn.emission = Color(0.35, 0.02, 0.05)
	_mat_thorn.emission_energy_multiplier = 1.4
	_mat_thorn.rim_enabled = true
	_mat_red = _std(Color(0.55, 0.07, 0.06), 0.6)
	_leaf_tex = _make_leaf_texture()
	var gm := ShaderMaterial.new()
	gm.shader = Looks.shader(Looks.GRASS)
	gm.set_shader_parameter("root_col", _col("near") * 1.2)
	gm.set_shader_parameter("tip_col", _col("grass").lerp(Color(0.62, 0.64, 0.4), 0.4) * 1.5)
	_mat_grass = null
	_grass_mat = gm
	_mat_earth_proto = ShaderMaterial.new()
	_mat_earth_proto.shader = Looks.shader(Looks.EARTH)
	_mat_earth_proto.set_shader_parameter("top_col", _col("moss") * 0.9)
	_mat_earth_proto.set_shader_parameter("top_col2", _col("rock").lerp(Color(0.2, 0.17, 0.12), 0.5) * 1.1)
	_mat_earth_proto.set_shader_parameter("rock_col", _col("rock").lerp(Color(0.3, 0.27, 0.24), 0.4) * 1.6)
	_mat_earth_proto.set_shader_parameter("deep_col", _col("near") * 0.8)
	_mat_boulder = ShaderMaterial.new()
	_mat_boulder.shader = Looks.shader(Looks.BOULDER)
	_mat_boulder.set_shader_parameter("col", _col("rock").lerp(Color(0.32, 0.3, 0.27), 0.5) * 1.3)
	_mat_boulder.set_shader_parameter("moss_col", _col("moss") * 1.4)
	_boulder_mesh = SphereMesh.new()
	_boulder_mesh.radial_segments = 12
	_boulder_mesh.rings = 7


func _make_leaf_texture() -> ImageTexture:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in 9:
		var c := Vector2(r.randf_range(30, 98), r.randf_range(30, 98))
		var ang := r.randf_range(0.0, TAU)
		var ln := r.randf_range(30, 48)
		var wd := r.randf_range(5, 8)
		var d := Vector2(cos(ang), sin(ang))
		var shade := r.randf_range(0.75, 1.0)
		for y in 128:
			for x in 128:
				var p := Vector2(x, y) - c
				var along := p.dot(d)
				var across := p.dot(Vector2(-d.y, d.x))
				var t := along / ln
				if t < -0.5 or t > 0.5:
					continue
				var half := wd * (1.0 - (2.0 * t) * (2.0 * t))
				if absf(across) < half:
					img.set_pixel(x, y, Color(shade, shade, shade, 1.0))
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- environment & lights

func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _col("sky_top")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _col("ambient")
	env.ambient_light_energy = float(theme.get("ambient_energy", 0.6))
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.tonemap_white = 5.0
	env.fog_enabled = true
	env.fog_light_color = _col("fog")
	env.fog_density = float(theme.get("fog_density", 0.015))
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 0.92
	# a film grade by brightness: inky teal shadows, neutral mids, warm cream highlights
	var g := Gradient.new()
	g.set_color(0, Color(0.0, 0.008, 0.016))
	g.set_color(1, Color(1.0, 0.96, 0.86))
	g.set_color(0, theme.get("grade_lo", Color(0.0, 0.008, 0.016)))
	g.add_point(0.22, theme.get("grade_lo", Color(0.0, 0.008, 0.016)).lerp(Color(0.14, 0.19, 0.22), 0.75) if theme.has("grade_lo") else Color(0.14, 0.19, 0.22))
	g.add_point(0.6, theme.get("grade_mid", Color(0.62, 0.62, 0.58)))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	gt.width = 256
	env.adjustment_color_correction = gt
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _lights() -> void:
	moon = DirectionalLight3D.new()
	moon.light_color = _col("moon_light")
	moon.light_energy = float(theme.get("moon_energy", 1.2))
	moon.rotation_degrees = theme.get("sun_rot", Vector3(-52.0, -38.0, 0.0))
	moon.shadow_enabled = true
	moon.shadow_opacity = 0.85
	moon.shadow_blur = 1.5
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon.directional_shadow_max_distance = 45.0
	add_child(moon)
	var rim := DirectionalLight3D.new()
	rim.light_color = _col("rim")
	rim.light_energy = float(theme.get("rim_energy", 1.0))
	rim.rotation_degrees = Vector3(-18.0, 160.0, 0.0)  # from behind, towards the camera
	rim.shadow_enabled = false
	add_child(rim)


## The sky lives on a big quad attached to the camera, so it never parallaxes.
func make_sky(cam: Camera3D) -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never;
uniform vec4 top_col : source_color;
uniform vec4 mid_col : source_color;
uniform vec4 low_col : source_color;
uniform vec4 moon_col : source_color;
uniform vec2 moon_pos = vec2(0.72, 0.72);
uniform float aspect = 2.0;
uniform float moon_r = 1.0;
uniform float star_k = 1.0;
uniform float eclipse = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	vec3 c = mix(low_col.rgb, mid_col.rgb, smoothstep(0.0, 0.45, uv.y));
	c = mix(c, top_col.rgb, smoothstep(0.45, 1.0, uv.y));
	vec2 d = (uv - moon_pos) * vec2(aspect, 1.0) / moon_r;
	float r = length(d);
	float disc = 1.0 - smoothstep(0.047, 0.052, r);
	float halo = exp(-r * 9.0) * 0.55 + exp(-r * 3.0) * 0.18;
	// a few darker blotches on the moon
	float spots = 0.08 * (1.0 - smoothstep(0.0, 0.03, length(d - vec2(0.012, 0.01)))) + 0.06 * (1.0 - smoothstep(0.0, 0.02, length(d + vec2(0.018, -0.006))));
	c += moon_col.rgb * halo;
	// an eclipse: the disc goes black, ringed by a burning corona
	float ring = exp(-abs(r - 0.051) * 70.0) * eclipse;
	c += vec3(1.0, 0.22, 0.12) * ring * 1.6 + vec3(0.6, 0.1, 0.3) * exp(-r * 6.0) * 0.4 * eclipse;
	c = mix(c, mix(moon_col.rgb * (1.25 - spots * 3.0), vec3(0.015, 0.0, 0.02), eclipse), disc);
	// stars
	vec2 g = floor(uv * vec2(260.0 * aspect, 260.0));
	float s = step(0.9965, hash(g)) * smoothstep(0.35, 0.9, uv.y) * (0.5 + 0.5 * sin(TIME * 2.0 + hash(g + 3.0) * 30.0));
	c += vec3(s) * 0.7 * star_k;
	ALBEDO = c;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("top_col", _col("sky_top"))
	m.set_shader_parameter("mid_col", _col("sky_mid"))
	m.set_shader_parameter("low_col", _col("sky_low"))
	m.set_shader_parameter("moon_col", _col("moon") * 1.6)
	m.set_shader_parameter("moon_pos", theme.get("moon_pos", Vector2(0.72, 0.72)))
	m.set_shader_parameter("moon_r", float(theme.get("moon_r", 1.0)))
	m.set_shader_parameter("star_k", float(theme.get("stars", 1.0)))
	m.set_shader_parameter("eclipse", float(theme.get("eclipse", 0.0)))
	sky_mat = m
	var q := QuadMesh.new()
	q.size = Vector2(380.0, 150.0)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.position = Vector3(0, 6.0, -190.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.set_shader_parameter("aspect", 380.0 / 150.0)
	cam.add_child(mi)


# ---------------------------------------------------------------- far layers

func _ridge_mesh(z: float, base_y: float, amp: float, freq: float, col: Color, seed_v: int, step: float = 3.0) -> void:
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = freq
	n.fractal_octaves = 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := _x0 - absf(z) * 0.6
	var xend := _x1 + absf(z) * 0.6
	var prev_top := Vector3.ZERO
	var first := true
	while x <= xend:
		var y := base_y + (n.get_noise_1d(x) * 0.5 + 0.5) * amp + absf(n.get_noise_1d(x * 3.1)) * amp * 0.25
		var top := Vector3(x, y, z)
		if not first:
			var a := prev_top
			var b := Vector3(prev_top.x, -40.0, z)
			var c := Vector3(x, -40.0, z)
			st.add_vertex(a)
			st.add_vertex(top)
			st.add_vertex(c)
			st.add_vertex(a)
			st.add_vertex(c)
			st.add_vertex(b)
		prev_top = top
		first = false
		x += step
	var mesh := st.commit()
	var mat := _flat(col)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(mesh, mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)


func _mountains() -> void:
	var dy := float(theme.get("ridge_y", 0.0))
	_ridge_mesh(-150.0, 2.0 + dy, 42.0, 0.008, _col("far").lerp(_col("sky_low"), 0.4), 1, 6.0)
	_ridge_mesh(-105.0, -2.0 + dy * 0.8, 28.0, 0.012, _col("far"), 2, 4.0)
	_ridge_mesh(-70.0, -6.0 + dy * 0.6, 18.0, 0.018, _col("far").lerp(_col("mid"), 0.5), 3, 3.0)


func _bamboo_layer(z0: float, z1: float, spacing: float, r_min: float, r_max: float, hgt: float, mat: Material, leaf_mat: Material, shadow: bool) -> void:
	var leaves := leaf_mat != null
	var stalk := _cyl(1.0, 1.0, 1.0, 10)
	stalk.rings = 8  # so the sway bends the stalk instead of tilting it
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = stalk
	var xs: Array[Transform3D] = []
	var leaf_xf: Array[Transform3D] = []
	var x := _x0 - absf(z0) * 0.5
	var xend := _x1 + absf(z0) * 0.5
	while x < xend:
		var cluster := rng.randi_range(1, 4)
		for i in cluster:
			var px := x + rng.randf_range(-0.8, 0.8)
			var pz := rng.randf_range(z0, z1)
			var r := rng.randf_range(r_min, r_max)
			var hh := hgt * rng.randf_range(0.75, 1.15)
			var base: float = world.ground_below(px, 30.0) if absf(pz) < 5.0 else -0.6
			if base == -INF or base < -6.0:
				base = -6.0
			var lean := rng.randf_range(-0.06, 0.06)
			var b := Basis().rotated(Vector3(0, 0, 1), lean)
			b = b.scaled(Vector3(r, hh, r))
			xs.append(Transform3D(b, Vector3(px - lean * hh * 0.5, base + hh * 0.5 - 0.3, pz)))
			if leaves:
				var nl := rng.randi_range(3, 6)
				for j in nl:
					var ly := base + hh * rng.randf_range(0.45, 1.0)
					var lb := Basis().rotated(Vector3(0, 0, 1), rng.randf_range(-PI, PI))
					var sz := rng.randf_range(1.2, 2.2)
					lb = lb.scaled(Vector3(sz, sz, sz))
					leaf_xf.append(Transform3D(lb, Vector3(px + rng.randf_range(-0.9, 0.9), ly, pz + rng.randf_range(-0.3, 0.3))))
		x += spacing * rng.randf_range(0.6, 1.5)
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	if leaves and leaf_xf.size() > 0:
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		var lm := MultiMesh.new()
		lm.transform_format = MultiMesh.TRANSFORM_3D
		lm.mesh = q
		lm.instance_count = leaf_xf.size()
		for i in leaf_xf.size():
			lm.set_instance_transform(i, leaf_xf[i])
		var lmat := leaf_mat
		var lmi := MultiMeshInstance3D.new()
		lmi.multimesh = lm
		lmi.material_override = lmat
		lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lmi)


func _forest_layers() -> void:
	match String(theme.get("deco", "")):
		"maple":
			_maple_forest()
			return
		"snow":
			_snow_peaks()
			return
		"harbor":
			_harbor()
			return
		"palace":
			_palace()
			return
	if String(theme.get("deco", "")) != "bamboo":
		return
	# aerial perspective: each layer further back is paler and closer to the mist colour,
	# so the dark fighters always stand out against a lighter world behind them
	var far := _col("bamboo_far")
	var mist := _col("mist")
	var bam := _col("bamboo")
	_bamboo_layer(-48.0, -36.0, 1.5, 0.16, 0.26, 34.0, _bamboo_mat(far.lerp(mist, 0.35), false, 0.12), _leaf_mat(far.lerp(mist, 0.3), false), false)
	_bamboo_layer(-30.0, -20.0, 1.4, 0.12, 0.2, 26.0, _bamboo_mat(far.lerp(bam, 0.25).lerp(mist, 0.15), false, 0.18), _leaf_mat(far.lerp(bam, 0.3), false), false)
	_bamboo_layer(-15.0, -9.0, 2.0, 0.09, 0.15, 18.0, _bamboo_mat(bam * 1.25, true, 0.25), _leaf_mat(bam * 1.1, true), false)
	# near: just behind the path, detailed, swaying and casting shadows
	_bamboo_layer(-4.6, -2.6, 3.4, 0.08, 0.12, 14.0, _bamboo_mat(bam * 1.2, true, 0.3), _leaf_mat(bam * 1.1, true), true)


func _bamboo_mat(c: Color, lit: bool, sway: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Looks.shader(Looks.BAMBOO, lit)
	m.set_shader_parameter("base_col", c * 0.8)
	m.set_shader_parameter("tip_col", c.lerp(Color(0.75, 0.8, 0.5), 0.18) * 1.15)
	m.set_shader_parameter("node_col", c * 0.45)
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("rim_k", 0.45 if lit else 0.0)
	return m


func _leaf_mat(c: Color, lit: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Looks.shader(Looks.LEAVES, lit)
	m.set_shader_parameter("leaf_tex", _leaf_tex)
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("sway", 0.18 if lit else 0.1)
	return m


# ---------------------------------------------------------------- gameplay geometry

func _ground() -> void:
	for s in world.solids:
		var r: Rect2 = s
		var deep := r.size.y > 6.0 or r.position.y < -5.0
		var z_back := -4.5 if deep else -1.6
		var z_front := 1.5
		var w := r.size.x
		var hh := r.size.y
		var depth := z_front - z_back
		var center := Vector3(r.position.x + w * 0.5, r.position.y + hh * 0.5, (z_front + z_back) * 0.5)
		var top := r.end.y
		var em: ShaderMaterial = _mat_earth_proto.duplicate()
		em.set_shader_parameter("top_y", top)
		var bm := _box(Vector3(w, hh, depth))
		bm.subdivide_width = int(w / 2.0)
		_mesh(bm, em, center)
		# rounded boulders along the front edge break the straight line
		var n := int(w / 2.2)
		for i in n:
			var cx := r.position.x + rng.randf_range(0.3, w - 0.3)
			var rad := rng.randf_range(0.28, 0.7)
			var sc := Vector3(rng.randf_range(1.0, 1.8), rng.randf_range(0.55, 0.9), rng.randf_range(0.8, 1.2)) * rad
			_mesh(_boulder_mesh, _mat_boulder, Vector3(cx, top - sc.y * 0.5, z_front - rng.randf_range(-0.1, 0.3)),
				Vector3(0, rng.randf_range(0, TAU), rng.randf_range(-0.2, 0.2)), sc)
		_grass_strip(r.position.x, r.end.x, top, z_back, z_front)
		_cliff_face(r, top, z_front)


var _boulder_mesh: SphereMesh


## A tall step in the ground shows a broad flat face to the camera: face it with a dry-stone
## retaining wall of big fitted blocks, so it reads as temple masonry rather than a painted wall.
func _cliff_face(r: Rect2, top: float, z_front: float) -> void:
	var low := INF
	for side in [r.position.x - 0.4, r.end.x + 0.4]:
		var g: float = world.ground_below(side, top + 0.5)
		if g > -INF:
			low = minf(low, g)
	if low == INF or top - low < 2.5:
		return
	var y0 := low - 0.6
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	var y := top
	var row := 0
	while y > y0:
		var hgt := rng.randf_range(0.5, 0.75)
		if y - hgt < y0:
			hgt = y - y0
		var x := r.position.x
		if row % 2 == 1:
			x -= rng.randf_range(0.3, 0.7)
		while x < r.end.x:
			var wd := rng.randf_range(0.9, 1.9)
			var x1 := minf(x + wd, r.end.x)
			var x0 := maxf(x, r.position.x)
			if x1 - x0 > 0.15:
				var b := Basis().rotated(Vector3(0, 0, 1), rng.randf_range(-0.02, 0.02)).scaled(Vector3(x1 - x0 - 0.07, hgt - 0.07, 0.4))
				xf.append(Transform3D(b, Vector3((x0 + x1) * 0.5, y - hgt * 0.5, z_front + rng.randf_range(-0.04, 0.04))))
				var v := rng.randf_range(0.75, 1.15)
				cols.append(Color(v, v * rng.randf_range(0.95, 1.02), v * rng.randf_range(0.92, 1.0)))
			x += wd
		y -= hgt
		row += 1
	var bm := BoxMesh.new()
	mm.mesh = bm
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, cols[i])
	if _mat_wall == null:
		_mat_wall = StandardMaterial3D.new()
		_mat_wall.albedo_color = _col("rock").lerp(Color(0.42, 0.4, 0.38), 0.45) * 1.25
		_mat_wall.albedo_texture = _noise_tex(0.09, 31, 128)
		_mat_wall.uv1_triplanar = true
		_mat_wall.uv1_scale = Vector3(0.6, 0.6, 0.6)
		_mat_wall.vertex_color_use_as_albedo = true
		_mat_wall.roughness = 0.92
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _mat_wall
	add_child(mi)


var _mat_wall: StandardMaterial3D


func _grass_strip(x0: float, x1: float, y: float, z_back: float, z_front: float) -> void:
	var blade := PrismMesh.new()
	blade.size = Vector3(0.045, 1.0, 0.012)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = blade
	var xs: Array[Transform3D] = []
	var count := int((x1 - x0) * 26.0 * float(theme.get("grass_k", 1.0)))
	if count <= 0:
		return
	for i in count:
		var px := rng.randf_range(x0 + 0.05, x1 - 0.05)
		var pz := rng.randf_range(maxf(z_back, -4.0), z_front)
		# keep the walking lane mostly clear so feet read well
		if absf(pz) < 0.5 and rng.randf() < 0.75:
			continue
		var hgt := rng.randf_range(0.12, 0.5) * (1.6 if pz < -1.0 else 1.0)
		var b := Basis().rotated(Vector3(0, 1, 0), rng.randf_range(0, PI)).rotated(Vector3(0, 0, 1), rng.randf_range(-0.35, 0.35))
		b = b.scaled(Vector3(1, hgt, 1))
		xs.append(Transform3D(b, Vector3(px, y + hgt * 0.5 - 0.02, pz)))
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _grass_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _platforms() -> void:
	var pole := _cyl(0.085, 0.085, 1.0, 8)
	var stake := _cyl(0.07, 0.07, 1.0, 8)
	var rope := TorusMesh.new()
	rope.inner_radius = 0.09
	rope.outer_radius = 0.13
	for o in world.oneways:
		var r: Rect2 = o
		var w := r.size.x + 0.3
		var cx := r.position.x + r.size.x * 0.5
		var y := r.position.y - 0.09
		for zz in [-0.4, -0.13, 0.13, 0.4]:
			_mesh(pole, _mat_bamboo, Vector3(cx, y + (0.02 if absf(zz) < 0.2 else 0.0), zz), Vector3(0, 0, PI * 0.5), Vector3(1, w, 1))
		# support stakes down to the ground below
		for sx in [r.position.x + 0.2, r.end.x - 0.2]:
			var gb: float = world.ground_below(sx, r.position.y - 0.2)
			if gb == -INF:
				gb = r.position.y - 6.0
			var ln := r.position.y - gb + 0.1
			if ln > 0.3:
				_mesh(stake, _mat_bamboo, Vector3(sx, gb + ln * 0.5 - 0.15, -0.55), Vector3(0, 0, rng.randf_range(-0.05, 0.05)), Vector3(1, ln, 1))
				_mesh(stake, _mat_bamboo, Vector3(sx, gb + ln * 0.5 - 0.15, 0.55), Vector3(0, 0, rng.randf_range(-0.05, 0.05)), Vector3(1, ln, 1))
			_mesh(rope, _mat_wood, Vector3(sx, y, 0), Vector3(0, 0, PI * 0.5), Vector3(1, 1, 5.5), false)


func _thorns() -> void:
	if String(theme.get("deco", "")) == "harbor":
		_water_pits()
		return
	var cone := _cyl(0.0, 1.0, 1.0, 6)
	for hz in world.hazards:
		var r: Rect2 = hz
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cone
		var xs: Array[Transform3D] = []
		var n := int(r.size.x * 30.0)
		for i in n:
			var px := rng.randf_range(r.position.x, r.end.x)
			var pz := rng.randf_range(-3.0, 1.3)
			var hh := rng.randf_range(0.4, 1.3)
			var rad := rng.randf_range(0.04, 0.09)
			var b := Basis().rotated(Vector3(1, 0, 0), rng.randf_range(-0.5, 0.5)).rotated(Vector3(0, 0, 1), rng.randf_range(-0.6, 0.6))
			b = b.scaled(Vector3(rad, hh, rad))
			xs.append(Transform3D(b, Vector3(px, r.position.y + hh * 0.4, pz)))
		# tangled vines
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, xs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _mat_thorn
		add_child(mmi)
		var vine := _cyl(0.05, 0.05, 1.0, 6)
		for i in int(r.size.x / 1.2):
			var vx := r.position.x + float(i) * 1.2 + rng.randf_range(0, 1.0)
			_mesh(vine, _mat_thorn, Vector3(vx, r.position.y + 0.25, rng.randf_range(-2.0, 1.0)),
				Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0, PI), PI * 0.5 + rng.randf_range(-0.4, 0.4)), Vector3(1, rng.randf_range(1.0, 2.0), 1), false)


func _shrines() -> void:
	for sdef in data.get("shrines", []):
		var x: float = sdef[0]
		var y: float = sdef[1]
		var root := Node3D.new()
		root.position = Vector3(x, y, -1.2)
		add_child(root)
		# the light box
		var core_mat := StandardMaterial3D.new()
		core_mat.albedo_color = Color(0.3, 0.2, 0.1)
		core_mat.emission_enabled = true
		core_mat.emission = Color(1.0, 0.6, 0.25)
		core_mat.emission_energy_multiplier = 0.3
		if _model(M_LANTERN, "stone_lantern", {"stone": _mat_stone, "paper": core_mat}, root, Vector3.ZERO, 0.4, 1.15) != null:
			var light0 := OmniLight3D.new()
			light0.light_color = Color(1.0, 0.62, 0.3)
			light0.light_energy = 0.4
			light0.omni_range = 7.0
			light0.position = Vector3(0, 1.7, 0.8)
			root.add_child(light0)
			shrine_nodes.append({"node": root, "light": light0, "core_mat": core_mat, "lit": false, "x": x, "y": y})
			continue
		var parts := [
			[_cyl(0.55, 0.65, 0.25, 8), Vector3(0, 0.12, 0)],
			[_cyl(0.16, 0.2, 1.0, 8), Vector3(0, 0.75, 0)],
			[_cyl(0.45, 0.42, 0.14, 6), Vector3(0, 1.3, 0)],
			[_cyl(0.3, 0.6, 0.35, 4), Vector3(0, 2.0, 0)],
			[_cyl(0.0, 0.18, 0.25, 8), Vector3(0, 2.3, 0)],
		]
		for p in parts:
			var mi := MeshInstance3D.new()
			mi.mesh = p[0]
			mi.material_override = _mat_stone
			mi.position = p[1]
			root.add_child(mi)
		var core := MeshInstance3D.new()
		core.mesh = _box(Vector3(0.5, 0.42, 0.5))
		core.material_override = core_mat
		core.position = Vector3(0, 1.6, 0)
		root.add_child(core)
		for pillar in [Vector3(0.24, 1.6, 0.24), Vector3(-0.24, 1.6, 0.24), Vector3(0.24, 1.6, -0.24), Vector3(-0.24, 1.6, -0.24)]:
			var pm := MeshInstance3D.new()
			pm.mesh = _box(Vector3(0.08, 0.46, 0.08))
			pm.material_override = _mat_stone
			pm.position = pillar
			root.add_child(pm)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.62, 0.3)
		light.light_energy = 0.4
		light.omni_range = 7.0
		light.position = Vector3(0, 1.6, 0.8)
		root.add_child(light)
		# a little offering of paper charms on a rope
		var rope := _cyl(0.015, 0.015, 1.6, 4)
		var rm := MeshInstance3D.new()
		rm.mesh = rope
		rm.material_override = _mat_wood
		rm.rotation = Vector3(0, 0, PI * 0.5)
		rm.position = Vector3(0, 1.25, 0.47)
		root.add_child(rm)
		shrine_nodes.append({"node": root, "light": light, "core_mat": core_mat, "lit": false, "x": x, "y": y})


func light_shrine(i: int) -> void:
	var s: Dictionary = shrine_nodes[i]
	s["lit"] = true
	var tw := create_tween()
	tw.tween_property(s["light"], "light_energy", 2.4, 0.6)
	tw.parallel().tween_property(s["core_mat"], "emission_energy_multiplier", 3.0, 0.6)


func _gates() -> void:
	var pole := _cyl(0.1, 0.1, 1.0, 8)
	for g in world.gates:
		var r: Rect2 = g["r"]
		var root := Node3D.new()
		root.position = Vector3(r.position.x + r.size.x * 0.5, r.position.y - r.size.y - 0.3, 0)
		add_child(root)
		for i in 7:
			var zz := -0.9 + float(i) * 0.3
			var hgt := r.size.y + rng.randf_range(-0.2, 0.4)
			var mi := MeshInstance3D.new()
			mi.mesh = pole
			mi.material_override = _mat_bamboo
			mi.position = Vector3(rng.randf_range(-0.12, 0.12), hgt * 0.5, zz)
			mi.scale = Vector3(1, hgt, 1)
			root.add_child(mi)
			# sharpened tip
			var tip := MeshInstance3D.new()
			tip.mesh = _cyl(0.0, 0.1, 0.35, 8)
			tip.material_override = _mat_bamboo
			tip.position = Vector3(mi.position.x, hgt + 0.17, zz)
			root.add_child(tip)
		for yy in [0.8, r.size.y - 0.6]:
			var tie := MeshInstance3D.new()
			tie.mesh = _box(Vector3(0.12, 0.08, 2.1))
			tie.material_override = _mat_wood
			tie.position = Vector3(0, yy, 0)
			root.add_child(tie)
		root.visible = false
		gate_nodes.append({"node": root, "r": r, "k": 0.0})


func set_gate_visual(i: int, closed: bool) -> void:
	var gn: Dictionary = gate_nodes[i]
	var root: Node3D = gn["node"]
	var r: Rect2 = gn["r"]
	root.visible = true
	var y_closed := r.position.y - 0.25
	var y_open := r.position.y - r.size.y - 0.6
	var tw := create_tween()
	tw.tween_property(root, "position:y", y_closed if closed else y_open, 0.35 if closed else 0.8).set_trans(Tween.TRANS_BACK if closed else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if not closed:
		tw.tween_callback(func() -> void: root.visible = false)


func _exit_gate() -> void:
	var ex: Array = data.get("exit", [])
	if ex.is_empty():
		return
	var x: float = ex[0]
	var y: float = ex[1]
	exit_node = Node3D.new()
	exit_node.position = Vector3(x, y, -0.6)
	add_child(exit_node)
	var tor := _model(M_TORII, "torii", {"red_lacquer": _mat_red, "stone": _mat_stone, "roof": _std(Color(0.08, 0.06, 0.06), 0.7),
		"wood_dark": _mat_wood}, exit_node, Vector3.ZERO, PI * 0.5, 1.16)
	if tor != null:
		_exit_veil()
		return
	var pillar := _cyl(0.2, 0.24, 5.0, 10)
	for px in [-1.6, 1.6]:
		var p := MeshInstance3D.new()
		p.mesh = pillar
		p.material_override = _mat_red
		p.position = Vector3(px, 2.5, 0)
		exit_node.add_child(p)
	var beam := MeshInstance3D.new()
	beam.mesh = _box(Vector3(4.8, 0.3, 0.45))
	beam.material_override = _mat_red
	beam.position = Vector3(0, 5.0, 0)
	exit_node.add_child(beam)
	var top := MeshInstance3D.new()
	top.mesh = _box(Vector3(5.6, 0.22, 0.55))
	top.material_override = _std(Color(0.08, 0.06, 0.06), 0.7)
	top.position = Vector3(0, 5.35, 0)
	exit_node.add_child(top)
	var beam2 := MeshInstance3D.new()
	beam2.mesh = _box(Vector3(4.0, 0.2, 0.3))
	beam2.material_override = _mat_red
	beam2.position = Vector3(0, 4.2, 0)
	exit_node.add_child(beam2)
	_exit_veil()


## The glowing veil between the gate's pillars, shown when the way is open.
func _exit_veil() -> void:
	var veil_mat := StandardMaterial3D.new()
	veil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	veil_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	veil_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	veil_mat.albedo_color = Color(1.0, 0.8, 0.45, 0.35)
	veil_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var veil := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.0, 4.0)
	veil.mesh = q
	veil.material_override = veil_mat
	veil.position = Vector3(0, 2.0, 0)
	veil.name = "Veil"
	veil.visible = false
	exit_node.add_child(veil)


func open_exit() -> void:
	if exit_node != null:
		var v := exit_node.get_node_or_null("Veil")
		if v != null:
			v.visible = true


func _mist() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform vec4 col : source_color;
uniform float speed = 0.02;
uniform float density = 0.5;
uniform float scale = 0.08;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; } return v; }
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = vec2(wpos.x * scale + TIME * speed, wpos.y * scale * 2.5);
	float n = fbm(p) * fbm(p * 0.5 + vec2(TIME * speed * 0.6, 3.0));
	float v = smoothstep(0.0, 0.35, UV.y) * (1.0 - smoothstep(0.45, 1.0, UV.y));
	ALBEDO = col.rgb;
	ALPHA = clamp(n * 2.2 * v * density, 0.0, 1.0) * col.a;
}
"""
	# a bright band of mist right behind the path makes the fighters read as silhouettes
	var layers := [[-5.2, -0.6, 5.5, 0.85, 0.05], [-11.0, 0.0, 7.0, 0.75, 0.035], [-24.0, 2.0, 12.0, 0.85, 0.025]]
	for l in layers:
		var m := ShaderMaterial.new()
		m.shader = sh
		var c: Color = _col("mist")
		c.a = 0.55
		m.set_shader_parameter("col", c)
		m.set_shader_parameter("density", l[3])
		m.set_shader_parameter("speed", l[4] * 6.0)
		m.set_shader_parameter("scale", 0.06)
		var q := QuadMesh.new()
		q.size = Vector2(_x1 - _x0 + 80.0, l[2])
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.position = Vector3((_x0 + _x1) * 0.5, l[1], l[0])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_mist_mats.append(m)


## Paper lanterns hung along the path: warm spots of colour in the cold moonlit forest.
func _lanterns() -> void:
	if not String(theme.get("deco", "")) in ["bamboo", "maple", "snow", "harbor", "palace"]:
		return
	var many := String(theme.get("deco", "")) == "harbor"
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.75, 0.2, 0.08)
	paper.emission_enabled = true
	paper.emission = Color(1.0, 0.42, 0.12)
	paper.emission_energy_multiplier = 2.2
	paper.roughness = 0.9
	var cap := _std(Color(0.05, 0.04, 0.04), 0.6)
	var glow_sh := Shader.new()
	glow_sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform vec4 col : source_color;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float flick = 0.9 + 0.1 * sin(TIME * 7.0 + MODEL_MATRIX[3].x) * sin(TIME * 3.1);
	ALBEDO = col.rgb * pow(max(0.0, 1.0 - r), 2.2) * flick;
}
"""
	var glow := ShaderMaterial.new()
	glow.shader = glow_sh
	glow.set_shader_parameter("col", Color(1.0, 0.45, 0.15) * 0.55)
	var body := SphereMesh.new()
	body.radius = 0.5
	body.height = 1.0
	body.radial_segments = 14
	body.rings = 8
	var lid := _cyl(0.12, 0.14, 0.06, 10)
	var cord := _cyl(0.008, 0.008, 1.0, 4)
	var gq := QuadMesh.new()
	gq.size = Vector2(2.4, 2.4)
	var x := _x0 + 14.0
	while x < _x1 - 14.0:
		x += rng.randf_range(6.0, 11.0) if many else rng.randf_range(14.0, 26.0)
		var gb: float = world.ground_below(x, 30.0)
		if gb == -INF or gb < -2.0:
			continue
		var z := rng.randf_range(-3.4, -2.2)
		var y := gb + rng.randf_range(2.6, 3.6)
		var root := Node3D.new()
		root.position = Vector3(x, y, z)
		add_child(root)
		var b := MeshInstance3D.new()
		b.mesh = body
		b.material_override = paper
		b.scale = Vector3(0.32, 0.42, 0.32)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(b)
		for yy in [0.22, -0.22]:
			var l := MeshInstance3D.new()
			l.mesh = lid
			l.material_override = cap
			l.position = Vector3(0, yy, 0)
			root.add_child(l)
		var c := MeshInstance3D.new()
		c.mesh = cord
		c.material_override = cap
		c.scale = Vector3(1, 3.0, 1)
		c.position = Vector3(0, 1.75, 0)
		root.add_child(c)
		var g := MeshInstance3D.new()
		g.mesh = gq
		g.material_override = glow
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(g)
		# a soft warm pool of light on the ground and the stalks nearby
		var om := OmniLight3D.new()
		om.light_color = Color(1.0, 0.5, 0.2)
		om.light_energy = 1.3
		om.omni_range = 4.5
		om.omni_attenuation = 1.6
		root.add_child(om)


## Shafts of moonlight slanting down through the stalks behind the path.
func _rays() -> void:
	if not theme.has("ray"):
		return
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var x := _x0 + 10.0
	while x < _x1:
		x += rng.randf_range(9.0, 18.0)
		var m := ShaderMaterial.new()
		m.shader = Looks.shader(Looks.RAY)
		var c: Color = _col("ray")
		c.a = rng.randf_range(0.5, 1.0)
		m.set_shader_parameter("col", c)
		m.set_shader_parameter("phase", rng.randf_range(0, 20.0))
		var wdt := rng.randf_range(1.5, 4.5)
		var z := rng.randf_range(-12.0, -5.5)
		var mi := _mesh(q, m, Vector3(x, 7.0, z), Vector3(0, 0, deg_to_rad(rng.randf_range(24.0, 32.0))), Vector3(wdt, 26.0, 1), false)
		mi.sorting_offset = -10.0


## A dark forest floor behind the path, so the bamboo in the back stands on something.
func _back_floor() -> void:
	if String(theme.get("deco", "")) == "vista":
		return
	var p := PlaneMesh.new()
	p.size = Vector2(_x1 - _x0 + 200.0, 80.0)
	var m := _std(_col("mid") * 0.6, 1.0)
	_mesh(p, m, Vector3((_x0 + _x1) * 0.5, -0.6, -44.5), Vector3.ZERO, Vector3.ONE, false)


func _foreground() -> void:
	# a few dark bamboo stalks and leaves very close to the camera frame the action
	var mat := _flat(Color(0.012, 0.018, 0.02))
	var stalk := _cyl(0.2, 0.2, 1.0, 8)
	var x := _x0 + 20.0
	while x < _x1 - 20.0:
		x += rng.randf_range(16.0, 30.0)
		var z := rng.randf_range(4.0, 6.0)
		var mi := _mesh(stalk, mat, Vector3(x, 4.0, z), Vector3(0, 0, rng.randf_range(-0.08, 0.08)), Vector3(1, 30.0, 1), false)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var lq := QuadMesh.new()
		lq.size = Vector2(3.2, 3.2)
		var lmat := StandardMaterial3D.new()
		lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lmat.albedo_texture = _leaf_tex
		lmat.albedo_color = Color(0.01, 0.015, 0.018)
		lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		lmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		for j in 3:
			_mesh(lq, lmat, Vector3(x + rng.randf_range(-1.5, 1.5), rng.randf_range(5.0, 10.0), z + 0.2), Vector3(0, 0, rng.randf_range(0, TAU)), Vector3.ONE, false)


## Fireflies and drifting leaves that follow the camera.
func make_ambient_particles(parent: Node3D) -> void:
	var ff := CPUParticles3D.new()
	ff.amount = 60
	ff.lifetime = 6.0
	ff.preprocess = 6.0
	ff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ff.emission_box_extents = Vector3(18.0, 7.0, 6.0)
	ff.direction = Vector3(0, 1, 0)
	ff.spread = 180.0
	ff.initial_velocity_min = 0.1
	ff.initial_velocity_max = 0.4
	ff.gravity = Vector3(0, 0.02, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = _col("firefly") * 2.5
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	q.material = m
	ff.mesh = q
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0))
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.2, Color(1, 1, 1, 1))
	grad.add_point(0.8, Color(1, 1, 1, 1))
	ff.color_ramp = grad
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ff.position = Vector3(0, 3.0, -2.0)
	parent.add_child(ff)
	var lv := CPUParticles3D.new()
	lv.amount = 24
	lv.lifetime = 7.0
	lv.preprocess = 7.0
	lv.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	lv.emission_box_extents = Vector3(20.0, 1.0, 5.0)
	lv.direction = Vector3(-1, -0.4, 0)
	lv.spread = 25.0
	lv.initial_velocity_min = 0.6
	lv.initial_velocity_max = 1.4
	lv.gravity = Vector3(-0.2, -0.5, 0)
	lv.angular_velocity_min = -90.0
	lv.angular_velocity_max = 90.0
	lv.angle_min = 0.0
	lv.angle_max = 360.0
	var lq := QuadMesh.new()
	lq.size = Vector2(0.22, 0.22)
	var lm := StandardMaterial3D.new()
	lm.albedo_texture = _leaf_tex
	lm.albedo_color = theme.get("leaf", _col("bamboo").lerp(Color(0.6, 0.55, 0.3), 0.4))
	if theme.has("leaf"):
		lm.albedo_texture = _maple_tex()
		lv.amount = 46
		lq.size = Vector2(0.3, 0.3)
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	lm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	lq.material = lm
	lv.mesh = lq
	lv.position = Vector3(4.0, 9.0, -1.0)
	parent.add_child(lv)
	match String(theme.get("deco", "")):
		"snow":
			lv.visible = false
			_weather(parent, 220, Vector2(0.09, 0.09), Vector3(-0.6, -1.6, 0), 0.6, Color(0.95, 0.97, 1.0, 0.9), 0.0)
		"harbor":
			lv.visible = false
			_weather(parent, 420, Vector2(0.025, 0.7), Vector3(-2.0, -22.0, 0), 0.15, Color(0.7, 0.8, 0.9, 0.35), 0.09)
		"palace":
			lv.visible = false
			_weather(parent, 70, Vector2(0.07, 0.07), Vector3(0.3, 0.9, 0), 0.4, Color(0.8, 0.3, 1.0, 0.8), 0.0)


## Snow, rain or embers: quads falling (or rising) through a box around the camera.
func _weather(parent: Node3D, n: int, sz: Vector2, vel: Vector3, spread_v: float, col: Color, tilt: float) -> void:
	var w := CPUParticles3D.new()
	w.amount = n
	w.lifetime = 2.5 if vel.length() > 5.0 else 8.0
	w.preprocess = w.lifetime
	w.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	w.emission_box_extents = Vector3(22.0, 0.5, 8.0)
	w.direction = vel.normalized()
	w.spread = 8.0
	w.initial_velocity_min = vel.length() * (1.0 - spread_v)
	w.initial_velocity_max = vel.length() * (1.0 + spread_v)
	w.gravity = Vector3.ZERO
	var q := QuadMesh.new()
	q.size = sz
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if sz.y > sz.x * 3.0 else BaseMaterial3D.BILLBOARD_ENABLED
	m.disable_fog = true
	q.material = m
	w.mesh = q
	w.position = Vector3(0, 12.0 if vel.y < 0.0 else -3.0, 0.0)
	if vel.y > 0.0:
		w.emission_box_extents = Vector3(22.0, 6.0, 8.0)
		w.position = Vector3(0, 2.0, -1.0)
	parent.add_child(w)


# ---------------------------------------------------------------- autumn maple temple

var _maple_texture: ImageTexture


## A clump of small five-pointed maple leaves (white, tinted by the material).
func _maple_tex() -> ImageTexture:
	if _maple_texture != null:
		return _maple_texture
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var leaves: Array = []
	for i in 16:
		var a := r.randf_range(0.0, TAU)
		var d := sqrt(r.randf()) * 40.0
		leaves.append([Vector2(64, 64) + Vector2(cos(a), sin(a)) * d, r.randf_range(9.0, 15.0), r.randf_range(0.0, TAU), r.randf_range(0.7, 1.0)])
	for y in n:
		for x in n:
			for lf in leaves:
				var p: Vector2 = Vector2(x, y) - lf[0]
				var rad: float = lf[1]
				var dist := p.length()
				if dist > rad:
					continue
				var th := atan2(p.y, p.x) + float(lf[2])
				# five pointed lobes with notches between them
				var lobe := pow(absf(cos(th * 2.5)), 0.7)
				if dist < rad * (0.42 + 0.58 * lobe):
					var sh: float = lf[3] * (0.85 + 0.15 * (1.0 - dist / rad))
					img.set_pixel(x, y, Color(sh, sh, sh, 1.0))
					break
	img.generate_mipmaps()
	_maple_texture = ImageTexture.create_from_image(img)
	return _maple_texture


func _maple_leaf_mat(c: Color, lit: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Looks.shader(Looks.LEAVES, lit)
	m.set_shader_parameter("leaf_tex", _maple_tex())
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("sway", 0.12 if lit else 0.06)
	return m


## Maple trees: a dark trunk with a few branches and a wide crown of red and orange clumps.
func _tree_layer(z0: float, z1: float, spacing: float, hgt: float, trunk_mat: Material, leaf_a: Material, leaf_b: Material, shadow: bool) -> void:
	var trunk := _cyl(0.55, 1.0, 1.0, 8)
	var tm := MultiMesh.new()
	tm.transform_format = MultiMesh.TRANSFORM_3D
	tm.mesh = trunk
	var txf: Array[Transform3D] = []
	var la: Array[Transform3D] = []
	var lb: Array[Transform3D] = []
	var x := _x0 - absf(z0) * 0.5
	var xend := _x1 + absf(z0) * 0.5
	while x < xend:
		var px := x + rng.randf_range(-1.0, 1.0)
		var pz := rng.randf_range(z0, z1)
		var hh := hgt * rng.randf_range(0.7, 1.15)
		var r := hh * rng.randf_range(0.035, 0.05)
		var base: float = world.ground_below(px, 30.0) if absf(pz) < 5.0 else -0.6
		if base == -INF or base < -6.0:
			base = -6.0
		var lean := rng.randf_range(-0.12, 0.12)
		var b := Basis().rotated(Vector3(0, 0, 1), lean).scaled(Vector3(r, hh, r))
		var top := Vector3(px - lean * hh, base + hh, pz)
		txf.append(Transform3D(b, Vector3(px - lean * hh * 0.5, base + hh * 0.5 - 0.2, pz)))
		# two branches reaching out of the upper trunk
		for side in [-1.0, 1.0]:
			var bl := hh * rng.randf_range(0.25, 0.4)
			var ang: float = float(side) * rng.randf_range(0.7, 1.1) + lean
			var bb := Basis().rotated(Vector3(0, 0, 1), ang).scaled(Vector3(r * 0.45, bl, r * 0.45))
			var at := Vector3(px - lean * hh * 0.7, base + hh * 0.7, pz)
			txf.append(Transform3D(bb, at + Vector3(-sin(ang), cos(ang), 0) * bl * 0.5))
		# the crown: a wide, slightly flat dome of leaf clumps
		var cr := hh * rng.randf_range(0.32, 0.45)
		var nl := int(cr * 7.0) + 8
		for j in nl:
			var a := rng.randf_range(0.0, TAU)
			var rr := sqrt(rng.randf())
			var off := Vector3(cos(a) * rr * cr * 1.25, sin(a) * rr * cr * 0.6 + cr * 0.1, rng.randf_range(-0.6, 0.6))
			var sz := rng.randf_range(1.6, 2.8) * (hh / 10.0 + 0.5)
			var lbz := Basis().rotated(Vector3(0, 0, 1), rng.randf_range(-PI, PI)).scaled(Vector3(sz, sz, sz))
			var xf := Transform3D(lbz, top + off)
			if rng.randf() < 0.62:
				la.append(xf)
			else:
				lb.append(xf)
		x += spacing * rng.randf_range(0.7, 1.4)
	tm.instance_count = txf.size()
	for i in txf.size():
		tm.set_instance_transform(i, txf[i])
	var ti := MultiMeshInstance3D.new()
	ti.multimesh = tm
	ti.material_override = trunk_mat
	ti.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ti)
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	for pair in [[la, leaf_a], [lb, leaf_b]]:
		var list: Array = pair[0]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = q
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = pair[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _maple_forest() -> void:
	var mist := _col("mist")
	var leaf: Color = theme.get("leaf", Color(0.85, 0.2, 0.08))
	var leaf2: Color = theme.get("leaf2", Color(0.95, 0.5, 0.1))
	var lfar: Color = theme.get("leaf_far", leaf.lerp(mist, 0.4))
	var bark := _col("bamboo")
	_pagodas()
	_temple_halls()
	_tree_layer(-46.0, -34.0, 5.0, 16.0, _std(bark.lerp(mist, 0.55), 1.0), _maple_leaf_mat(lfar.lerp(mist, 0.3), false), _maple_leaf_mat(lfar.lerp(mist, 0.45), false), false)
	_tree_layer(-28.0, -18.0, 6.0, 12.0, _std(bark.lerp(mist, 0.3), 1.0), _maple_leaf_mat(lfar, false), _maple_leaf_mat(leaf2.lerp(lfar, 0.5), false), false)
	_tree_layer(-14.0, -8.0, 9.0, 9.0, _std(bark * 1.2, 0.9), _maple_leaf_mat(leaf, true), _maple_leaf_mat(leaf2, true), false)
	_tree_layer(-4.8, -3.0, 13.0, 7.0, _std(bark, 0.9), _maple_leaf_mat(leaf * 1.05, true), _maple_leaf_mat(leaf2 * 0.95, true), true)


## Temple halls on a terrace behind the path, hazy with distance (the Blender model).
func _temple_halls(z_min: float = -36.0, z_max: float = -26.0) -> void:
	if not Rig.model_meshes(M_TEMPLE).has("temple_hall"):
		return
	var mid := _col("mid").lerp(_col("mist"), 0.25)
	var wall := _std(mid, 1.0)
	var roof := _std(_col("far") * 0.45, 0.8)
	var lacq := _std(mid.lerp(Color(0.45, 0.06, 0.06), 0.45), 0.9)
	var paper := _std(mid.lerp(Color(0.95, 0.85, 0.6), 0.35), 1.0)
	paper.emission_enabled = true
	paper.emission = Color(1.0, 0.7, 0.35)
	paper.emission_energy_multiplier = 0.25
	var gold := _std(Color(0.8, 0.58, 0.22), 0.4)
	var x := _x0 + rng.randf_range(30.0, 50.0)
	while x < _x1:
		_model(M_TEMPLE, "temple_hall", {"roof": roof, "red_lacquer": lacq, "paper": paper, "gold": gold}, self,
			Vector3(x, -1.2, rng.randf_range(z_min, z_max)), rng.randf_range(-0.25, 0.25) + (PI if rng.randf() < 0.5 else 0.0),
			rng.randf_range(1.5, 1.9), false, wall)
		x += rng.randf_range(60.0, 95.0)


## Temple pagodas in the haze: stacked halls with flaring roofs, a gold finial on top.
func _pagodas() -> void:
	var far := _col("far")
	var wall := _std(far.lerp(_col("mist"), 0.25), 1.0)
	var roof := _std(far * 0.55, 0.8)
	var gold := _std(Color(0.9, 0.6, 0.2), 0.4)
	var x := _x0 + 20.0
	var has_model := Rig.model_meshes(M_PAGODA).has("pagoda")
	while x < _x1:
		x += rng.randf_range(55.0, 90.0)
		var z := rng.randf_range(-62.0, -50.0)
		if has_model:
			_model(M_PAGODA, "pagoda", {"roof": roof, "gold": gold}, self, Vector3(x, -2.0, z), rng.randf_range(-0.3, 0.3),
				rng.randf_range(1.6, 2.0), false, wall)
			continue
		var levels := rng.randi_range(3, 5)
		var w := rng.randf_range(7.0, 9.0)
		var y := -2.0
		for i in levels:
			var k := 1.0 - float(i) * 0.15
			var hgt := 3.2 * k
			_mesh(_box(Vector3(w * k * 0.7, hgt, w * k * 0.7)), wall, Vector3(x, y + hgt * 0.5, z), Vector3.ZERO, Vector3.ONE, false)
			y += hgt
			# the roof: a wide flat slab with upturned ends
			var rw := w * k * 1.25
			_mesh(_box(Vector3(rw, 0.5, rw * 0.9)), roof, Vector3(x, y + 0.2, z), Vector3.ZERO, Vector3.ONE, false)
			for side in [-1.0, 1.0]:
				_mesh(_box(Vector3(1.2, 0.35, rw * 0.9)), roof, Vector3(x + side * rw * 0.5, y + 0.45, z), Vector3(0, 0, side * 0.35), Vector3.ONE, false)
			y += 0.6
		_mesh(_cyl(0.05, 0.25, 3.0, 6), gold, Vector3(x, y + 1.4, z), Vector3.ZERO, Vector3.ONE, false)


# ---------------------------------------------------------------- III: the snowy peak monastery

## Pine trees on the slopes: three tiers of dark needles, each with a cap of snow.
func _pine_layer(z0: float, z1: float, spacing: float, hgt: float, needle: Material, snow: Material, shadow: bool) -> void:
	var cone := _cyl(0.0, 1.0, 1.0, 8)
	var trunk := _cyl(0.5, 0.8, 1.0, 6)
	var nx: Array[Transform3D] = []
	var sx: Array[Transform3D] = []
	var tx: Array[Transform3D] = []
	var x := _x0 - absf(z0) * 0.5
	var xend := _x1 + absf(z0) * 0.5
	while x < xend:
		var px := x + rng.randf_range(-1.0, 1.0)
		var pz := rng.randf_range(z0, z1)
		var hh := hgt * rng.randf_range(0.65, 1.2)
		var base: float = world.ground_below(px, 30.0) if absf(pz) < 5.0 else -0.6
		if base == -INF or base < -6.0:
			base = -6.0
		var rr := hh * 0.24
		tx.append(Transform3D(Basis().scaled(Vector3(rr * 0.12, hh * 0.3, rr * 0.12)), Vector3(px, base + hh * 0.15, pz)))
		for i in 3:
			var k := 1.0 - float(i) * 0.27
			var th := hh * 0.42 * k
			var cy := base + hh * 0.22 + float(i) * hh * 0.24 + th * 0.5
			nx.append(Transform3D(Basis().scaled(Vector3(rr * k, th, rr * k)), Vector3(px, cy, pz)))
			sx.append(Transform3D(Basis().scaled(Vector3(rr * k * 0.62, th * 0.42, rr * k * 0.62)), Vector3(px, cy + th * 0.3, pz + 0.02)))
		x += spacing * rng.randf_range(0.6, 1.4)
	for pair in [[tx, trunk, _std(Color(0.12, 0.09, 0.08), 1.0)], [nx, cone, needle], [sx, cone, snow]]:
		var list: Array = pair[0]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pair[1]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = pair[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _snow_peaks() -> void:
	var mist := _col("mist")
	var pine := _col("bamboo")
	var snow := Color(0.86, 0.9, 0.96)
	_pagodas()
	_temple_halls()
	_pine_layer(-46.0, -34.0, 2.4, 15.0, _std(pine.lerp(mist, 0.6), 1.0), _std(snow.lerp(mist, 0.4), 1.0), false)
	_pine_layer(-28.0, -18.0, 3.0, 12.0, _std(pine.lerp(mist, 0.35), 1.0), _std(snow.lerp(mist, 0.2), 1.0), false)
	_pine_layer(-14.0, -8.0, 5.0, 9.0, _std(pine * 1.1, 0.95), _std(snow, 0.9), false)
	_pine_layer(-4.8, -3.0, 9.0, 7.0, _std(pine, 0.95), _std(snow, 0.85), true)
	# prayer flags strung between poles near the path
	var flag_cols := [Color(0.85, 0.15, 0.1), Color(0.95, 0.8, 0.2), Color(0.2, 0.5, 0.85), Color(0.9, 0.9, 0.9), Color(0.2, 0.65, 0.35)]
	var q := QuadMesh.new()
	q.size = Vector2(0.38, 0.5)
	var pole := _cyl(0.05, 0.06, 1.0, 6)
	var x := _x0 + 30.0
	while x < _x1 - 30.0:
		x += rng.randf_range(30.0, 55.0)
		var gb: float = world.ground_below(x, 30.0)
		if gb == -INF or gb < -2.0:
			continue
		var z := -2.6
		var span := rng.randf_range(7.0, 10.0)
		var hh := 4.2
		_mesh(pole, _mat_wood, Vector3(x, gb + hh * 0.5, z), Vector3.ZERO, Vector3(1, hh, 1))
		_mesh(pole, _mat_wood, Vector3(x + span, gb + hh * 0.5, z), Vector3.ZERO, Vector3(1, hh, 1))
		var n := int(span / 0.55)
		for i in n:
			var t := (float(i) + 0.5) / float(n)
			var y := gb + hh - 0.15 - sin(t * PI) * 1.1
			var fm := _std(flag_cols[i % flag_cols.size()], 1.0)
			fm.cull_mode = BaseMaterial3D.CULL_DISABLED
			_mesh(q, fm, Vector3(x + span * t, y - 0.25, z), Vector3(0, 0, rng.randf_range(-0.15, 0.15)), Vector3.ONE, false)


# ---------------------------------------------------------------- IV: the rainy lantern harbour

func _water_pits() -> void:
	var wm := StandardMaterial3D.new()
	wm.albedo_color = _col("mid") * 0.7
	wm.roughness = 0.05
	wm.metallic = 0.7
	wm.rim_enabled = true
	wm.rim = 0.6
	for hz in world.hazards:
		var r: Rect2 = hz
		var p := PlaneMesh.new()
		p.size = Vector2(r.size.x + 0.4, 6.0)
		_mesh(p, wm, Vector3(r.get_center().x, r.end.y - 0.15, -1.2), Vector3.ZERO, Vector3.ONE, false)


func _harbor() -> void:
	# red arched bridges over the canals behind the quay
	if Rig.model_meshes(M_BRIDGE).has("bridge"):
		var bm := _col("mid").lerp(Color(0.5, 0.08, 0.06), 0.4)
		var bx := _x0 + rng.randf_range(20.0, 40.0)
		while bx < _x1:
			_model(M_BRIDGE, "bridge", {"red_lacquer": _std(bm, 0.8), "gold": _std(Color(0.75, 0.55, 0.2), 0.4)}, self,
				Vector3(bx, -1.0, rng.randf_range(-15.0, -12.5)), 0.0, 1.8, false, _std(_col("mid").lerp(_col("mist"), 0.2), 1.0))
			bx += rng.randf_range(45.0, 70.0)
	var mist := _col("mist")
	var far := _col("far")
	var mid := _col("mid")
	# the sea behind the quay, catching the lantern light
	var sea := StandardMaterial3D.new()
	sea.albedo_color = mid * 0.55
	sea.roughness = 0.08
	sea.metallic = 0.75
	var p := PlaneMesh.new()
	p.size = Vector2(_x1 - _x0 + 260.0, 140.0)
	_mesh(p, sea, Vector3((_x0 + _x1) * 0.5, -2.4, -76.0), Vector3.ZERO, Vector3.ONE, false)
	var wood := _std(Color(0.16, 0.12, 0.1), 0.9)
	var wood_far := _std(far.lerp(mist, 0.2), 1.0)
	var pile := _cyl(0.16, 0.18, 1.0, 6)
	# piers on piles running out behind the path
	var x := _x0
	while x < _x1:
		x += rng.randf_range(12.0, 20.0)
		var z := rng.randf_range(-9.0, -6.0)
		var ln := rng.randf_range(5.0, 9.0)
		_mesh(_box(Vector3(ln, 0.18, 2.2)), wood, Vector3(x, -0.4, z), Vector3.ZERO, Vector3.ONE, false)
		for i in int(ln / 1.6) + 1:
			_mesh(pile, wood, Vector3(x - ln * 0.5 + float(i) * 1.6, -1.6, z + 1.0), Vector3.ZERO, Vector3(1, 2.6, 1), false)
			_mesh(pile, wood, Vector3(x - ln * 0.5 + float(i) * 1.6, -1.6, z - 1.0), Vector3.ZERO, Vector3(1, 2.6, 1), false)
	# junks at anchor: a hull, a mast and a battened sail
	var sail := _std(far.lerp(Color(0.55, 0.3, 0.2), 0.35), 1.0)
	sail.cull_mode = BaseMaterial3D.CULL_DISABLED
	x = _x0
	while x < _x1:
		x += rng.randf_range(24.0, 40.0)
		var z2 := rng.randf_range(-42.0, -22.0)
		var k := rng.randf_range(0.8, 1.3)
		var hull := _mesh(_box(Vector3(7.0 * k, 1.4 * k, 2.2 * k)), wood_far, Vector3(x, -1.8, z2), Vector3.ZERO, Vector3.ONE, false)
		hull.rotation.z = rng.randf_range(-0.03, 0.03)
		_mesh(_box(Vector3(1.6 * k, 0.9 * k, 2.3 * k)), wood_far, Vector3(x + 3.2 * k, -1.2, z2), Vector3(0, 0, 0.35), Vector3.ONE, false)
		_mesh(_cyl(0.08, 0.1, 1.0, 5), wood_far, Vector3(x, 2.6 * k, z2), Vector3.ZERO, Vector3(1, 8.0 * k, 1), false)
		var sq := QuadMesh.new()
		sq.size = Vector2(3.6 * k, 5.0 * k)
		_mesh(sq, sail, Vector3(x - 0.2, 3.4 * k, z2 + 0.15), Vector3(0, 0.25, 0), Vector3.ONE, false)
	# warehouses along the far quay, their windows lit
	var wall := _std(far.lerp(mist, 0.15), 1.0)
	var roof := _std(far * 0.45, 0.8)
	var win := StandardMaterial3D.new()
	win.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	win.albedo_color = Color(1.0, 0.65, 0.3)
	var wq := QuadMesh.new()
	wq.size = Vector2(0.7, 0.9)
	x = _x0
	while x < _x1:
		x += rng.randf_range(9.0, 15.0)
		var z3 := rng.randf_range(-30.0, -18.0)
		var w := rng.randf_range(6.0, 9.0)
		var hh := rng.randf_range(4.0, 7.0)
		_mesh(_box(Vector3(w, hh, 4.0)), wall, Vector3(x, hh * 0.5 - 1.0, z3), Vector3.ZERO, Vector3.ONE, false)
		_mesh(_box(Vector3(w * 1.2, 0.4, 4.8)), roof, Vector3(x, hh - 0.8, z3), Vector3.ZERO, Vector3.ONE, false)
		for side in [-1.0, 1.0]:
			_mesh(_box(Vector3(1.0, 0.3, 4.8)), roof, Vector3(x + side * w * 0.6, hh - 0.55, z3), Vector3(0, 0, side * 0.35), Vector3.ONE, false)
		for i in 3:
			if rng.randf() < 0.7:
				_mesh(wq, win, Vector3(x - w * 0.3 + float(i) * w * 0.3, hh * 0.45, z3 + 2.02), Vector3.ZERO, Vector3.ONE, false)


# ---------------------------------------------------------------- V: the shadow emperor's palace

func _palace() -> void:
	_temple_halls(-58.0, -48.0)
	var mist := _col("mist")
	var red := _std(Color(0.42, 0.05, 0.07), 0.7)
	var red_far := _std(_col("far").lerp(Color(0.35, 0.05, 0.1), 0.4), 1.0)
	var roof := _std(Color(0.06, 0.04, 0.08), 0.6)
	var gold := _std(Color(0.85, 0.6, 0.25), 0.35)
	gold.metallic = 0.8
	var col := _cyl(0.32, 0.36, 1.0, 10)
	# colonnades: rows of lacquered pillars under long roofs, paler with distance
	for layer in [[-40.0, 7.0, 16.0, red_far, false], [-22.0, 6.0, 12.0, red_far, false], [-9.0, 5.0, 9.0, red, true]]:
		var z: float = layer[0]
		var gap: float = layer[1]
		var hh: float = layer[2]
		var m: Material = layer[3]
		var x := _x0
		while x < _x1:
			x += gap
			var gb: float = world.ground_below(x, 30.0) if absf(z) < 10.0 else -0.6
			if gb == -INF or gb < -6.0:
				gb = -1.0
			_mesh(col, m, Vector3(x, gb + hh * 0.5, z), Vector3.ZERO, Vector3(1, hh, 1), bool(layer[4]))
		_mesh(_box(Vector3(_x1 - _x0 + 40.0, 0.9, 3.4)), roof, Vector3((_x0 + _x1) * 0.5, hh + 0.2, z), Vector3.ZERO, Vector3.ONE, false)
		_mesh(_box(Vector3(_x1 - _x0 + 40.0, 0.25, 3.0)), gold if bool(layer[4]) else roof, Vector3((_x0 + _x1) * 0.5, hh - 0.4, z), Vector3.ZERO, Vector3.ONE, false)
	# banners of the emperor between the near pillars
	var bq := QuadMesh.new()
	bq.size = Vector2(1.3, 4.2)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.25, 0.05, 0.3)
	bm.emission_enabled = true
	bm.emission = Color(0.35, 0.05, 0.4)
	bm.emission_energy_multiplier = 0.4
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var x2 := _x0 + 2.5
	while x2 < _x1:
		x2 += 10.0
		_mesh(bq, bm, Vector3(x2, 5.2, -8.6), Vector3.ZERO, Vector3.ONE, false)
	# the throne hall far behind: a tiered silhouette against the eclipse
	var x3 := _x0 + 40.0
	while x3 < _x1:
		x3 += rng.randf_range(70.0, 110.0)
		var z3 := rng.randf_range(-70.0, -58.0)
		var w := 30.0
		var y := -1.0
		for i in 4:
			var k := 1.0 - float(i) * 0.2
			_mesh(_box(Vector3(w * k, 4.0, 12.0 * k)), red_far, Vector3(x3, y + 2.0, z3), Vector3.ZERO, Vector3.ONE, false)
			y += 4.0
			_mesh(_box(Vector3(w * k * 1.25, 0.7, 14.0 * k)), roof, Vector3(x3, y + 0.2, z3), Vector3.ZERO, Vector3.ONE, false)
			y += 0.8
	# braziers of violet fire along the path
	var bowl := _cyl(0.45, 0.2, 0.4, 10)
	var x4 := _x0 + 12.0
	while x4 < _x1:
		x4 += rng.randf_range(16.0, 24.0)
		var gb2: float = world.ground_below(x4, 30.0)
		if gb2 == -INF or gb2 < -2.0:
			continue
		_mesh(_cyl(0.06, 0.08, 1.0, 6), gold, Vector3(x4, gb2 + 0.6, -2.8), Vector3.ZERO, Vector3(1, 1.2, 1))
		_mesh(bowl, gold, Vector3(x4, gb2 + 1.3, -2.8))
		var fire := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.35
		fm.height = 0.9
		fire.mesh = fm
		var fmat := StandardMaterial3D.new()
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fmat.albedo_color = Color(0.85, 0.4, 1.0)
		fire.material_override = fmat
		fire.position = Vector3(x4, gb2 + 1.75, -2.8)
		add_child(fire)
		var om := OmniLight3D.new()
		om.light_color = Color(0.8, 0.35, 1.0)
		om.light_energy = 1.6
		om.omni_range = 6.0
		om.position = fire.position
		add_child(om)

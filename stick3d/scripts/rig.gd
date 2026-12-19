extends Node3D
## The stick fighter's body. Every frame it is a set of 22 joint positions in the rig's local
## space (x forward, y up, z towards the body's right side, which faces the camera when the
## fighter faces right), and the body is drawn from them: tapered limbs between joints, round
## joints, a head that looks where the chest points.
##
## Two sources of joints, crossfaded:
##   * motion capture clips (CMU mocap retargeted onto this body by tools/mocap_build.py),
##     played with play() or driven frame by frame with drive();
##   * the procedural poses (joint angles, see poses.gd) for anything without a clip,
##     set with set_pose() and solved here by forward kinematics.
## On top: an upper-body recoil and a squash, for hits. The whole rig turns about Y when the
## fighter changes direction, so it swings through the depth like a real 3D character.

const BLEND_KEYS := ["lean", "head", "ua_f", "la_f", "ua_b", "la_b", "th_f", "sh_f", "th_b", "sh_b",
	"ft_f", "ft_b", "hip_y", "hip_x", "twist", "spin", "roll", "yaw", "sq"]
const WRAP_KEYS := ["spin", "roll", "yaw"]
## Follow-through: the ends of the limbs settle a little after the body leads.
const LAG := {"la_f": 0.72, "la_b": 0.72, "sh_f": 0.8, "sh_b": 0.8, "ft_f": 0.65, "ft_b": 0.65, "head": 0.6}

const SCARF_N := 12
const SCARF_SEG := 0.11

# joints (same order as tools/bvh.py)
const HIPS := 0
const SPINE := 1
const CHEST := 2
const NECK := 3
const HEAD := 4
const HEAD_TOP := 5
const L_SH := 6
const L_EL := 7
const L_WR := 8
const L_HA := 9
const R_SH := 10
const R_EL := 11
const R_WR := 12
const R_HA := 13
const L_HIP := 14
const L_KN := 15
const L_AN := 16
const L_TO := 17
const R_HIP := 18
const R_KN := 19
const R_AN := 20
const R_TO := 21
const NJ := 22
## The body: parent, child, rest length (body height ~1.8). Must match tools/mocap_build.py.
const BONES := [
	[HIPS, SPINE, 0.20], [SPINE, CHEST, 0.22], [CHEST, NECK, 0.08], [NECK, HEAD, 0.07], [HEAD, HEAD_TOP, 0.26],
	[CHEST, L_SH, 0.17], [L_SH, L_EL, 0.29], [L_EL, L_WR, 0.25], [L_WR, L_HA, 0.07],
	[CHEST, R_SH, 0.17], [R_SH, R_EL, 0.29], [R_EL, R_WR, 0.25], [R_WR, R_HA, 0.07],
	[HIPS, L_HIP, 0.11], [L_HIP, L_KN, 0.44], [L_KN, L_AN, 0.44], [L_AN, L_TO, 0.14],
	[HIPS, R_HIP, 0.11], [R_HIP, R_KN, 0.44], [R_KN, R_AN, 0.44], [R_AN, R_TO, 0.14],
]
## Drawn limbs: from, to, radius at from, radius at to (x size x bulk).
const LIMBS := [
	[HIPS, SPINE, 0.082, 0.088], [SPINE, CHEST, 0.088, 0.1], [CHEST, HEAD, 0.038, 0.034],
	[CHEST, L_SH, 0.06, 0.052], [L_SH, L_EL, 0.05, 0.04], [L_EL, L_WR, 0.04, 0.031],
	[CHEST, R_SH, 0.06, 0.052], [R_SH, R_EL, 0.05, 0.04], [R_EL, R_WR, 0.04, 0.031],
	[HIPS, L_HIP, 0.075, 0.064], [L_HIP, L_KN, 0.064, 0.048], [L_KN, L_AN, 0.048, 0.034], [L_AN, L_TO, 0.036, 0.026],
	[HIPS, R_HIP, 0.075, 0.064], [R_HIP, R_KN, 0.064, 0.048], [R_KN, R_AN, 0.048, 0.034], [R_AN, R_TO, 0.036, 0.026],
]
## Round joints: joint, radius.
const KNOBS := [[HIPS, 0.085], [SPINE, 0.088], [CHEST, 0.1], [L_SH, 0.054], [R_SH, 0.054], [L_EL, 0.041],
	[R_EL, 0.041], [L_HIP, 0.066], [R_HIP, 0.066], [L_KN, 0.049], [R_KN, 0.049], [L_AN, 0.036], [R_AN, 0.036],
	[L_TO, 0.027], [R_TO, 0.027]]
const UPPER := [SPINE, CHEST, NECK, HEAD, HEAD_TOP, L_SH, L_EL, L_WR, L_HA, R_SH, R_EL, R_WR, R_HA]

# ---- body parts modelled in Blender (tools/blender/build_models.py), shared by every rig
const PARTS_PATH := "res://assets/models/ninja_parts.glb"
const KATANA_PATH := "res://assets/models/katana.glb"
## The other fighters' outfits, by rig style: the same part names, tailored to each.
const OUTFITS := {"bandit": "res://assets/models/bandit_parts.glb", "guard": "res://assets/models/guard_parts.glb",
	"boss": "res://assets/models/monk_parts.glb", "lotus": "res://assets/models/lotus_parts.glb"}
## Helmets, hats and mantles the bosses wear over the hood: <name>_head, <name>_chest.
const GEAR_PATH := "res://assets/models/boss_gear.glb"
const PART_OF := {"0-1": "abdomen", "1-2": "chest", "2-4": "neck", "2-6": "shoulder", "2-10": "shoulder",
	"6-7": "upper_arm", "10-11": "upper_arm", "7-8": "forearm", "11-12": "forearm",
	"0-14": "hip", "0-18": "hip", "14-15": "thigh", "18-19": "thigh", "15-16": "shin", "19-20": "shin",
	"16-17": "foot", "20-21": "foot"}
static var _models := {}  # path -> {mesh name: Mesh}
## How much fuller each modelled part is drawn than the bone's own thickness: the neon look wants
## smooth, chunky limbs rather than sticks.
const PART_BULK := {"upper_arm": 1.35, "forearm": 1.35, "thigh": 1.3, "shin": 1.35, "foot": 1.2, "abdomen": 1.08,
	"chest": 1.08, "shoulder": 1.3, "hip": 1.15, "neck": 1.1}

# ---- the neon silhouette look: every surface ink black, its edges and contour lit in one colour
const NEON_FILL := preload("res://assets/shaders/neon_fill.gdshader")
const NEON_LINE := preload("res://assets/shaders/neon_line.gdshader")
const NEON_RIBBON := preload("res://assets/shaders/neon_ribbon.gdshader")
var neon := Color(0.15, 0.85, 1.0)
var _neon_mats: Array[ShaderMaterial] = []
var _neon_of := {}  # source material -> its neon stand-in
var _line_mat: ShaderMaterial
var _ribbon_mat: ShaderMaterial
var _eye_own := false


## The meshes of a glTF file by object name (loaded once).
static func model_meshes(path: String) -> Dictionary:
	if _models.has(path):
		return _models[path]
	var out := {}
	if ResourceLoader.exists(path):
		var ps = load(path)
		if ps is PackedScene:
			var root: Node = (ps as PackedScene).instantiate()
			for c in root.find_children("*", "MeshInstance3D", true, false):
				out[String(c.name)] = (c as MeshInstance3D).mesh
			root.free()
	_models[path] = out
	return out


var _parts_on := false
var _pm := {}  # this rig's modelled parts, by name
var _belt_mat: StandardMaterial3D
var _mat_armor: StandardMaterial3D


## Gives each surface of a modelled mesh this rig's material of the same name.
func _skin(mi: MeshInstance3D, extra: Dictionary = {}) -> void:
	var by := {"body": _mat_body, "head": _mat_head, "accent": _mat_acc, "eye": _mat_eye, "metal": _mat_metal, "belt": _belt_mat,
		"armor": _mat_armor}
	by.merge(extra)
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i)
		var nm := m.resource_name if m != null else ""
		if by.has(nm):
			mi.set_surface_override_material(i, by[nm])

# ---- the clip library, shared by every rig
static var _db := {}
static var _data := PackedFloat32Array()
static var _db_ok := false

var size := 1.0
var bulk := 1.0  # limb thickness multiplier
var grip_hand := false  # the weapon hand aims along wrist->hand instead of the forearm
var facing := 1.0
var body_color := Color(0.05, 0.05, 0.07)
var head_color := Color(0.92, 0.9, 0.84)
var accent := Color(0.78, 0.08, 0.1)
var eye_color := Color(0.05, 0.05, 0.05)
var style := "hero"
var cast_shadows := true

# procedural pose (joint angles)
var cur := {}
var target := {}
var blend := 18.0

# clip playback
var clip := ""  # "" = procedural pose
var clip_t := 0.0
var clip_speed := 1.0
var _driven := false
var _snap := PackedVector3Array()
var _fade := 1.0
var _fade_len := 0.12
# additive layers
var _recoil := 0.0
var _recoil_v := 0.0
var _sq := 0.0
var _sq_v := 0.0
var lean_add := 0.0  # degrees, forward; set by the owner every frame if wanted

var _p := PackedVector3Array()  # final joints, rig space
var _tmp := PackedVector3Array()

var _mat_body: StandardMaterial3D
var _mat_head: StandardMaterial3D
var _mat_acc: StandardMaterial3D
var _mat_eye: StandardMaterial3D
var _mat_metal: StandardMaterial3D
var _all_mats: Array[StandardMaterial3D] = []
var _flash := 0.0
var _flash_col := Color.WHITE
var _glow := 0.0
var _turn := 0.0  # current yaw in radians

var _pivot: Node3D
var _pelvis: Node3D
var _chest: Node3D
var _neck: Node3D
var _head: Node3D
var _limbs: Array = []  # [MeshInstance3D, a, b, rest length]
var _knobs: Array = []  # [MeshInstance3D, joint]
var _fists: Array = []  # [MeshInstance3D, wrist, hand]
var _ends := {}  # hand / foot end nodes

# scarf
var _scarf_on := false
var _sp: PackedVector3Array = PackedVector3Array()
var _sp_old: PackedVector3Array = PackedVector3Array()
var _scarf_mesh: ImmediateMesh
var _scarf_inst: MeshInstance3D
var _scarf_anchor: Node3D
var _wind_t := 0.0
var _ghost_list: Array = []
var wind := 0.0


# ---------------------------------------------------------------- clip library

static func _load_db() -> void:
	if _db_ok:
		return
	_db_ok = true
	var js := FileAccess.get_file_as_string("res://assets/mocap/clips.json")
	var parsed = JSON.parse_string(js)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("mocap clips missing")
		return
	_data = FileAccess.get_file_as_bytes("res://assets/mocap/clips.bin").to_float32_array()
	var clips: Dictionary = parsed["clips"]
	for k in clips:
		var c: Dictionary = clips[k]
		_db[k] = {"off": int(c["offset"]), "n": int(c["frames"]), "loop": bool(c["loop"]),
			"hit": float(c.get("hit", -1.0)), "fps": float(c["fps"])}


static func has_clip(nm: String) -> bool:
	_load_db()
	return _db.has(nm)


## Length in seconds (a loop's period).
static func clip_len(nm: String) -> float:
	_load_db()
	if not _db.has(nm):
		return 0.0
	var c: Dictionary = _db[nm]
	return float(int(c["n"]) - (0 if bool(c["loop"]) else 1)) / float(c["fps"])


## When the strike lands, in seconds into the clip (-1 when it has none).
static func clip_hit(nm: String) -> float:
	_load_db()
	return float(_db[nm]["hit"]) if _db.has(nm) else -1.0


func _sample(nm: String, t: float, out: PackedVector3Array) -> void:
	var c: Dictionary = _db[nm]
	var n: int = c["n"]
	var f := t * float(c["fps"])
	var i0: int
	var i1: int
	var w: float
	if bool(c["loop"]):
		f = fposmod(f, float(n))
		i0 = int(f)
		i1 = (i0 + 1) % n
		w = f - float(i0)
	else:
		f = clampf(f, 0.0, float(n - 1))
		i0 = int(f)
		i1 = mini(i0 + 1, n - 1)
		w = f - float(i0)
	var b0: int = (int(c["off"]) + i0) * NJ * 3
	var b1: int = (int(c["off"]) + i1) * NJ * 3
	var s := size
	for j in NJ:
		var k0 := b0 + j * 3
		var k1 := b1 + j * 3
		out[j] = Vector3(lerpf(_data[k0], _data[k1], w), lerpf(_data[k0 + 1], _data[k1 + 1], w),
			lerpf(_data[k0 + 2], _data[k1 + 2], w)) * s


# ---------------------------------------------------------------- setup

func setup(opts: Dictionary) -> void:
	_load_db()
	size = float(opts.get("size", 1.0))
	bulk = float(opts.get("bulk", 1.0))
	grip_hand = bool(opts.get("grip_hand", false))
	body_color = opts.get("body", body_color)
	head_color = opts.get("head", head_color)
	accent = opts.get("accent", accent)
	eye_color = opts.get("eye", eye_color)
	style = String(opts.get("style", "hero"))
	neon = opts.get("neon", accent if style == "hero" else eye_color)
	_eye_own = Color(opts.get("eye", Color(0, 0, 0, 0))).a > 0.5
	_mat_body = _mat(body_color, 0.5, 0.0)
	_mat_body.rim_enabled = true
	_mat_body.rim = 1.0
	_mat_body.rim_tint = 0.55
	if style == "hero":
		# a flat ink silhouette with only a thin cold edge
		_mat_body.roughness = 1.0
		_mat_body.metallic_specular = 0.08
		_mat_body.rim = 0.35
		_mat_body.rim_tint = 0.2
	_mat_head = _mat(head_color, 0.45, 0.0)
	_mat_head.rim_enabled = true
	_mat_head.rim = 0.4
	if style == "hero" and head_color.get_luminance() < 0.2:
		_mat_head.roughness = 1.0
		_mat_head.metallic_specular = 0.08
		_mat_head.rim = 0.35
	_mat_acc = _mat(accent, 0.6, 0.0)
	_mat_acc.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_eye = _mat(eye_color, 0.3, 0.0)
	_mat_eye.emission_enabled = true
	_mat_eye.emission = eye_color
	_mat_eye.emission_energy_multiplier = 0.0
	_mat_metal = _mat(Color(0.38, 0.4, 0.44), 0.3, 0.85)
	_mat_metal.rim_enabled = true
	_mat_metal.rim = 0.5
	_belt_mat = _mat(accent, 0.7, 0.0)
	# lacquered armour plates: the fighter's colour warmed by the accent
	_mat_armor = _mat(body_color.lerp(accent, 0.45) * 1.25, 0.32, 0.15)
	_mat_armor.rim_enabled = true
	_mat_armor.rim = 0.5
	var outfit := PARTS_PATH if style == "hero" else String(OUTFITS.get(style, ""))
	_parts_on = outfit != "" and not bool(opts.get("sticks", false)) and not model_meshes(outfit).is_empty()
	_pm = model_meshes(outfit) if _parts_on else {}
	_p.resize(NJ)
	_tmp.resize(NJ)
	_snap.resize(NJ)
	_build()
	if opts.has("gear"):
		_build_gear(String(opts["gear"]))
	var wpn := String(opts.get("weapon", ""))
	if wpn != "":
		_build_weapon(wpn)
	cur = pose_default()
	target = cur.duplicate()
	_apply()
	if bool(opts.get("scarf", false)):
		_build_scarf()
	if opts.has("belt"):
		set_belt(opts["belt"])
	_neonify()


## Swaps every material on the fighter for the neon look (eyes stay solid glowing light).
func _neonify() -> void:
	_line_mat = ShaderMaterial.new()
	_line_mat.shader = NEON_LINE
	_line_mat.set_shader_parameter("neon", neon)
	_line_mat.set_shader_parameter("width", 0.014 * size)
	_ribbon_mat = ShaderMaterial.new()
	_ribbon_mat.shader = NEON_RIBBON
	_ribbon_mat.set_shader_parameter("neon", neon)
	_neon_mats.append(_ribbon_mat)
	# eyes glow in the fighter's colour, unless a hero picked an eye colour of their own
	if not (style == "hero" and _eye_own):
		eye_color = neon.lerp(Color.WHITE, 0.25)
	_mat_eye.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_eye.albedo_color = eye_color
	_mat_eye.emission = eye_color
	_mat_eye.emission_energy_multiplier = 2.4
	_neon_walk(self)


func _neon_walk(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and not ((c as MeshInstance3D).mesh is ImmediateMesh):
			var mi := c as MeshInstance3D
			if mi.material_override != null:
				if mi.material_override != _mat_eye:
					mi.material_override = _neon_for(mi.material_override)
			else:
				for i in mi.mesh.get_surface_count():
					var m := mi.get_active_material(i)
					if m != null and m != _mat_eye:
						mi.set_surface_override_material(i, _neon_for(m))
		_neon_walk(c)


func _neon_for(m: Material) -> Material:
	if m is ShaderMaterial:
		return m
	if _neon_of.has(m):
		return _neon_of[m]
	var col := neon
	var energy := 2.6
	var lo := 0.72
	var sm := m as StandardMaterial3D
	if m == _belt_mat:
		col = sm.albedo_color  # the rank belt glows in the rank's colour
	elif sm != null and sm.metallic > 0.8 and sm.albedo_color.get_luminance() > 0.6:
		lo = 0.25  # a blade: lit almost all over, a streak of the fighter's light
		energy = 3.2
	var nm := ShaderMaterial.new()
	nm.shader = NEON_FILL
	nm.set_shader_parameter("neon", col)
	nm.set_shader_parameter("energy", energy)
	nm.set_shader_parameter("rim_lo", lo)
	nm.next_pass = _line_mat
	_neon_mats.append(nm)
	_neon_of[m] = nm
	return nm


var _belt: Node3D


## The rank belt round the hero's waist, knotted at the front with two short tails.
func set_belt(c: Color) -> void:
	if _parts_on:
		_belt_mat.albedo_color = c  # the modelled obi takes the rank colour
		if _neon_of.has(_belt_mat):
			(_neon_of[_belt_mat] as ShaderMaterial).set_shader_parameter("neon", c)
		return
	if _belt != null:
		_belt.queue_free()
	_belt = Node3D.new()
	_pelvis.add_child(_belt)
	var s := size
	var m := _mat(c, 0.7, 0.0)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.082 * s * bulk
	tm.outer_radius = tm.inner_radius + 0.026 * s
	tm.rings = 18
	tm.ring_segments = 6
	var band := MeshInstance3D.new()
	band.mesh = tm
	band.material_override = m
	band.position = Vector3(0, 0.06 * s, 0)
	band.scale = Vector3(1.0, 1.7, 1.0)
	_belt.add_child(band)
	_sphere(_belt, 0.026 * s, m, Vector3(0.1 * s * bulk, 0.06 * s, 0.0), Vector3(0.7, 1.0, 1.4))
	for zz in [-0.025, 0.025]:
		var tail := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.012 * s, 0.13 * s, 0.03 * s)
		tail.mesh = bm
		tail.material_override = m
		tail.position = Vector3(0.105 * s * bulk, -0.01 * s, zz * s)
		tail.rotation = Vector3(zz * 6.0, 0.0, 0.25)
		_belt.add_child(tail)


func _mat(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.emission_enabled = true
	m.emission = Color.BLACK
	_all_mats.append(m)
	return m


static func pose_default() -> Dictionary:
	return {"lean": 4.0, "head": 0.0, "ua_f": 10.0, "la_f": 20.0, "ua_b": -8.0, "la_b": 20.0,
		"th_f": 8.0, "sh_f": -10.0, "th_b": -6.0, "sh_b": -8.0, "ft_f": 90.0, "ft_b": 90.0,
		"hip_y": 0.0, "hip_x": 0.0, "twist": 0.0, "spin": 0.0, "roll": 0.0, "yaw": 0.0, "sq": 0.0}


# ---------------------------------------------------------------- construction

func _shadow(mi: GeometryInstance3D) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _sphere(parent: Node3D, r: float, mat: Material, pos: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = sc
	_shadow(mi)
	parent.add_child(mi)
	return mi


func _build() -> void:
	var s := size
	var thick := s * bulk
	var boss := style == "boss"
	_pivot = Node3D.new()
	add_child(_pivot)
	var pm: Dictionary = _pm
	for l in LIMBS:
		var a: int = l[0]
		var b: int = l[1]
		var rest := _rest(a, b) * s
		var part := String(PART_OF.get("%d-%d" % [a, b], ""))
		if pm.has(part):
			# a modelled piece of clothing, stretched along the bone, as thick as the fighter
			var pmi := MeshInstance3D.new()
			pmi.mesh = pm[part]
			_skin(pmi)
			_shadow(pmi)
			_pivot.add_child(pmi)
			_limbs.append([pmi, a, b, _rest(a, b), thick * float(PART_BULK.get(part, 1.0))])
			continue
		var r0: float = float(l[2]) * thick
		var r1: float = float(l[3]) * thick
		if style == "hero" and not (b == SPINE or b == CHEST or b == HEAD):
			# lean, quick limbs
			r0 *= 0.8
			r1 *= 0.8
		if boss and (b == SPINE or b == CHEST or b == L_SH or b == R_SH):
			r0 *= 1.35
			r1 *= 1.35
		var mi := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.bottom_radius = r0
		cy.top_radius = r1
		cy.height = rest
		cy.radial_segments = 12
		cy.rings = 1
		cy.cap_top = false
		cy.cap_bottom = false
		mi.mesh = cy
		mi.material_override = _mat_body
		_shadow(mi)
		_pivot.add_child(mi)
		_limbs.append([mi, a, b, rest, 1.0])
	for k in KNOBS:
		var r: float = float(k[1]) * thick
		if style == "hero" and not (int(k[0]) in [HIPS, SPINE, CHEST]):
			r *= 0.8
		if _parts_on:
			r *= 1.25  # round joints between the fuller parts
		if boss and (int(k[0]) == CHEST or int(k[0]) == SPINE):
			r *= 1.35
		_knobs.append([_sphere(_pivot, r, _mat_body), int(k[0])])
	# fists
	for side in [[L_WR, L_HA], [R_WR, R_HA]]:
		if pm.has("hand"):
			# an open modelled hand
			var hmi := MeshInstance3D.new()
			hmi.mesh = pm["hand"]
			_skin(hmi)
			_shadow(hmi)
			_pivot.add_child(hmi)
			_fists.append([hmi, side[0], side[1], thick * 1.2])
			continue
		var fist := _sphere(_pivot, 0.05 * thick, _mat_body, Vector3.ZERO, Vector3(1.0, 1.15, 0.9))
		_fists.append([fist, side[0], side[1], 0.0])
	# frames that follow the body (head, neck, chest, pelvis, hands, feet)
	_pelvis = Node3D.new()
	_pivot.add_child(_pelvis)
	_chest = Node3D.new()
	_pivot.add_child(_chest)
	_neck = Node3D.new()
	_pivot.add_child(_neck)
	_head = Node3D.new()
	_pivot.add_child(_head)
	_build_head(s)
	for nm in ["hand_f", "hand_b", "foot_f", "foot_b"]:
		var e := Node3D.new()
		_pivot.add_child(e)
		_ends[nm] = e
	if boss:
		_sphere(_ends["hand_f"], 0.11 * s, _mat_metal)
		_sphere(_ends["hand_b"], 0.11 * s, _mat_metal)
	if style != "hero" and not pm.has("abdomen"):
		# a sash
		var belt := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.078 * thick * (1.35 if boss else 1.0)
		tm.outer_radius = tm.inner_radius + 0.035 * s
		belt.mesh = tm
		belt.material_override = _mat_acc
		belt.position = Vector3(0, 0.05 * s, 0)
		_pelvis.add_child(belt)
	if style == "guard":
		var sh_mi := MeshInstance3D.new()
		var cy2 := CylinderMesh.new()
		cy2.top_radius = 0.3 * s
		cy2.bottom_radius = 0.3 * s
		cy2.height = 0.05 * s
		cy2.radial_segments = 18
		sh_mi.mesh = cy2
		sh_mi.material_override = _mat_metal
		sh_mi.rotation = Vector3(0, 0, PI * 0.5)
		sh_mi.position = Vector3(0.09 * s, 0.12 * s, 0.05 * s)
		_ends["hand_f"].add_child(sh_mi)
		var knob := _sphere(sh_mi, 0.07 * s, _mat_acc, Vector3(0, 0.03 * s, 0))
		knob.scale = Vector3(1, 0.5, 1)


static func _rest(a: int, b: int) -> float:
	for bn in BONES:
		if int(bn[0]) == a and int(bn[1]) == b:
			return float(bn[2])
	# chest -> head skips the neck
	if a == CHEST and b == HEAD:
		return 0.15
	return 0.1


func _build_head(s: float) -> void:
	var hr := 0.145 * s
	if style == "boss":
		hr = 0.16 * s
	if style == "hero":
		hr = 0.178 * s  # a big hooded head reads well at a distance
	if _pm.has("head"):
		# the modelled head: the hero's hood with its glowing eye slit, or a foe's face and hat
		var pm: Dictionary = _pm
		var hood := MeshInstance3D.new()
		hood.mesh = pm["head"]
		hood.scale = Vector3.ONE * s
		_skin(hood)
		_shadow(hood)
		_head.add_child(hood)
		if pm.has("eyes"):
			var ey := MeshInstance3D.new()
			ey.mesh = pm["eyes"]
			ey.scale = Vector3.ONE * s
			ey.material_override = _mat_eye
			if style == "hero":
				_mat_eye.emission_energy_multiplier = 2.2
				_mat_eye.emission = eye_color
			_head.add_child(ey)
		if style == "boss":
			_beads(s)
		return
	_sphere(_head, hr, _mat_head, Vector3.ZERO, Vector3(0.95, 1.08, 0.95))
	if style == "hero":
		var dark := head_color.get_luminance() < 0.2
		if dark:
			# a shadow hood: one thin, glowing slit for the eyes
			var slit := MeshInstance3D.new()
			var sm := CapsuleMesh.new()
			sm.radius = 0.014 * s
			sm.height = 0.15 * s
			slit.mesh = sm
			slit.material_override = _mat_eye
			_mat_eye.emission_energy_multiplier = 2.2
			_mat_eye.emission = eye_color
			slit.position = Vector3(hr * 0.86, 0.012 * s, 0.0)
			slit.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			slit.scale = Vector3(1.0, 1.0, 0.55)
			_head.add_child(slit)
		else:
			# a carved mask: two slanted eye slits facing forward (+x)
			for zz in [0.055, -0.055]:
				var eye := MeshInstance3D.new()
				var cm := CapsuleMesh.new()
				cm.radius = 0.018 * s
				cm.height = 0.075 * s
				eye.mesh = cm
				eye.material_override = _mat_eye
				eye.position = Vector3(hr * 0.84, 0.012 * s, zz * s)
				eye.rotation_degrees = Vector3(90.0 - 22.0 * signf(zz), 0.0, 0.0)
				_head.add_child(eye)
		# the headband: a band round the brow, its knot at the back (the tails fly from there)
		var band := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = hr * 0.93
		tm.outer_radius = hr * 1.07
		tm.rings = 24
		tm.ring_segments = 6
		band.mesh = tm
		band.material_override = _mat_acc
		band.position = Vector3(0.0, 0.045 * s, 0.0)
		band.rotation_degrees = Vector3(0.0, 0.0, -12.0)
		band.scale = Vector3(1.0, 1.6, 1.0)
		_head.add_child(band)
		_sphere(_head, 0.034 * s, _mat_acc, Vector3(-hr * 1.02, 0.07 * s, 0.0), Vector3(0.8, 1.0, 1.5))
	else:
		for zz in [0.05, -0.05]:
			_sphere(_head, 0.024 * s, _mat_eye, Vector3(hr * 0.88, 0.01 * s, zz * s), Vector3(0.6, 1.0, 1.0))
	if style == "lotus":
		# a porcelain face with crimson war paint under the eyes and a high black hair knot
		var hair := _mat(Color(0.03, 0.02, 0.03), 0.5, 0.0)
		_sphere(_head, hr * 0.62, hair, Vector3(-hr * 0.35, hr * 0.8, 0), Vector3(1.0, 0.8, 0.8))
		_sphere(_head, hr * 1.02, hair, Vector3(-hr * 0.12, hr * 0.12, 0), Vector3(0.95, 0.95, 1.0))
		var pin := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = 0.008 * s
		pc.bottom_radius = 0.008 * s
		pc.height = 0.34 * s
		pin.mesh = pc
		pin.material_override = _mat_acc
		pin.position = Vector3(-hr * 0.35, hr * 0.95, 0)
		pin.rotation_degrees = Vector3(90.0, 0.0, 20.0)
		_head.add_child(pin)
		for zz in [0.055, -0.055]:
			var paint := MeshInstance3D.new()
			var cm2 := CapsuleMesh.new()
			cm2.radius = 0.012 * s
			cm2.height = 0.09 * s
			paint.mesh = cm2
			paint.material_override = _mat_acc
			paint.position = Vector3(hr * 0.9, -0.035 * s, zz * s)
			_head.add_child(paint)
	if style == "bandit" or style == "guard":
		var hat := MeshInstance3D.new()
		var cy2 := CylinderMesh.new()
		cy2.top_radius = 0.02 * s
		cy2.bottom_radius = (0.34 if style == "bandit" else 0.24) * s
		cy2.height = (0.15 if style == "bandit" else 0.2) * s
		cy2.radial_segments = 16
		hat.mesh = cy2
		hat.material_override = _mat_acc if style == "bandit" else _mat_metal
		hat.position = Vector3(0, hr * 0.75, 0)
		_head.add_child(hat)
	if style == "boss":
		_beads(s)


## Prayer beads around a monk's neck.
func _beads(s: float) -> void:
	for i in 14:
		var a := float(i) / 14.0 * TAU
		_sphere(_chest, 0.035 * s, _mat_acc, Vector3(cos(a) * 0.13 * s, -0.04 * s + sin(a) * 0.02 * s, sin(a) * 0.13 * s))


## A boss's helmet or hat over the hood, and a mantle on the shoulders when the set has one.
func _build_gear(nm: String) -> void:
	var gm := model_meshes(GEAR_PATH)
	for slot in [["_head", _head], ["_chest", _chest]]:
		if not gm.has(nm + String(slot[0])):
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = gm[nm + String(slot[0])]
		mi.scale = Vector3.ONE * size
		_skin(mi)
		_shadow(mi)
		(slot[1] as Node3D).add_child(mi)

func _build_scarf() -> void:
	_scarf_on = true
	_scarf_anchor = Node3D.new()
	if style == "hero":
		# the hero's tails fly from the headband knot
		_scarf_anchor.position = Vector3(-0.19 * size, 0.08 * size, 0)
		_head.add_child(_scarf_anchor)
	else:
		_scarf_anchor.position = Vector3(-0.06 * size, -0.03 * size, 0)
		_neck.add_child(_scarf_anchor)
	_scarf_mesh = ImmediateMesh.new()
	_scarf_inst = MeshInstance3D.new()
	_scarf_inst.mesh = _scarf_mesh
	_scarf_inst.material_override = _mat_acc
	_scarf_inst.top_level = true
	_scarf_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_scarf_inst)
	if style != "hero":
		# a knot at the neck
		var knot := _sphere(_neck, 0.062 * size, _mat_acc, Vector3(-0.03 * size, -0.03 * size, 0), Vector3(1.0, 0.7, 1.3))
		knot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reset_scarf()


func reset_scarf() -> void:
	if not _scarf_on:
		return
	_sp.resize(SCARF_N)
	_sp_old.resize(SCARF_N)
	var a := _scarf_anchor.global_position if _scarf_anchor.is_inside_tree() else global_position + Vector3(0, 1.5 * size, 0)
	for i in SCARF_N:
		var p := a + Vector3(-facing * float(i) * SCARF_SEG, 0, 0)
		_sp[i] = p
		_sp_old[i] = p


# ---------------------------------------------------------------- control

## Procedural pose to blend towards. `rate` is how fast (1/s, exponential).
func set_pose(p: Dictionary, rate: float = 18.0) -> void:
	if clip != "":
		_begin_fade(0.14)
		clip = ""
		# start the angles at the new pose; the crossfade hides the jump
		for k in BLEND_KEYS:
			cur[k] = float(p.get(k, 90.0 if k.begins_with("ft") else 0.0))
	target = p
	blend = rate


func snap_pose(p: Dictionary) -> void:
	clip = ""
	_fade = 1.0
	target = p
	for k in BLEND_KEYS:
		cur[k] = float(p.get(k, 90.0 if k.begins_with("ft") else 0.0))


## Plays a clip at its own pace (looping clips loop). Calling it again with the clip that is
## already playing just keeps it going; `restart` starts it over.
func play(nm: String, fade: float = 0.12, speed: float = 1.0, restart: bool = false) -> void:
	if not _db.has(nm):
		return
	clip_speed = speed
	_driven = false
	if nm != clip or restart:
		_begin_fade(fade)
		clip = nm
		clip_t = 0.0


## Shows a clip at a chosen time (the owner keeps the clock, e.g. to time a strike).
func drive(nm: String, t: float, fade: float = 0.1) -> void:
	if not _db.has(nm):
		return
	_driven = true
	if nm != clip:
		_begin_fade(fade)
		clip = nm
	clip_t = t


func _begin_fade(t: float) -> void:
	for j in NJ:
		_snap[j] = _p[j]
	_fade = 0.0 if t > 0.0 else 1.0
	_fade_len = maxf(t, 0.001)


## Upper body snaps back (degrees) and springs home: a blow landing.
func recoil(deg: float) -> void:
	_recoil_v += deg * 22.0


## Squash (<0) or stretch (>0) of the whole body, springing back.
func squash(v: float) -> void:
	_sq_v += v * 30.0


func face(f: float, instant: bool = false) -> void:
	facing = f
	if instant:
		_turn = 0.0 if f > 0.0 else PI
		rotation.y = _turn


func flash(c: Color = Color.WHITE, t: float = 0.08) -> void:
	_flash = t
	_flash_col = c


## Eye glow used to telegraph an attack (0..1).
func glow(v: float) -> void:
	_glow = v


# ---------------------------------------------------------------- per-frame

func tick(dt: float) -> void:
	if clip == "":
		var k0 := 1.0 - exp(-dt * blend)
		for key in BLEND_KEYS:
			var k := k0 if not LAG.has(key) else 1.0 - exp(-dt * blend * float(LAG[key]))
			var a: float = cur.get(key, 0.0)
			var b: float = target.get(key, 90.0 if key.begins_with("ft") else 0.0)
			if key in WRAP_KEYS:
				cur[key] = wrapf(a + wrapf(b - a, -180.0, 180.0) * k, -180.0, 180.0)
			else:
				cur[key] = lerpf(a, b, k)
	elif not _driven:
		clip_t += dt * clip_speed
	if _fade < 1.0:
		_fade = minf(1.0, _fade + dt / _fade_len)
	# springs: recoil and squash
	_recoil_v += (-_recoil * 260.0 - _recoil_v * 22.0) * dt
	_recoil += _recoil_v * dt
	_sq_v += (-_sq * 300.0 - _sq_v * 20.0) * dt
	_sq += _sq_v * dt
	# turn around Y through the depth
	var want := 0.0 if facing > 0.0 else PI
	_turn = lerp_angle(_turn, want, 1.0 - exp(-dt * 16.0))
	rotation.y = _turn
	_apply()
	# hit flash
	if _flash > 0.0:
		_flash -= dt
		var on := _flash > 0.0
		for m in _neon_mats:
			m.set_shader_parameter("flash_col", _flash_col)
			m.set_shader_parameter("flash", 1.6 if on else 0.0)
		if not on:
			_mat_eye.emission = eye_color
	_mat_eye.emission_energy_multiplier = 2.4 + _glow * 4.0
	if _glow > 0.0 and style != "hero":
		_mat_eye.emission = Color(1.0, 0.25, 0.1)
	elif _flash <= 0.0:
		_mat_eye.emission = eye_color
	if _scarf_on:
		_tick_scarf(dt)


## Solves the joints and moves the body's meshes onto them.
func _apply() -> void:
	if clip != "" and _db.has(clip):
		_sample(clip, clip_t, _tmp)
	else:
		_fk(cur, _tmp)
	if _fade < 1.0:
		var w := smoothstep(0.0, 1.0, _fade)
		for j in NJ:
			_tmp[j] = _snap[j].lerp(_tmp[j], w)
	# keep the bones their length (blends shorten them)
	_p[HIPS] = _tmp[HIPS]
	var s := size
	for bn in BONES:
		var a: int = bn[0]
		var b: int = bn[1]
		var d := _tmp[b] - _tmp[a]
		var ln := d.length()
		_p[b] = _p[a] + (d / ln if ln > 0.0001 else Vector3.UP) * float(bn[2]) * s
	# additive: upper body lean / recoil about the hips
	var ang := deg_to_rad(lean_add - _recoil)
	if absf(ang) > 0.0005:
		var rb := Basis(Vector3(0, 0, 1), -ang)
		var h := _p[HIPS]
		for j in UPPER:
			_p[j] = h + rb * (_p[j] - h)
	# squash about the feet
	var sq := clampf(_sq, -0.3, 0.3)
	if absf(sq) > 0.001:
		var hx := _p[HIPS].x
		var hz := _p[HIPS].z
		for j in NJ:
			var q := _p[j]
			_p[j] = Vector3(hx + (q.x - hx) * (1.0 - sq * 0.45), q.y * (1.0 + sq), hz + (q.z - hz) * (1.0 - sq * 0.45))
	_place()


func _place() -> void:
	for l in _limbs:
		var mi: MeshInstance3D = l[0]
		var a := _p[int(l[1])]
		var b := _p[int(l[2])]
		var d := b - a
		var ln := d.length()
		if ln < 0.0001:
			continue
		var y := d / ln
		var hint := Vector3(0, 0, 1) if absf(y.z) < 0.9 else Vector3(1, 0, 0)
		var x := y.cross(hint).normalized()
		var z := x.cross(y)
		var c: float = l[4]
		mi.transform = Transform3D(Basis(x * c, y * (ln / float(l[3])), z * c), (a + b) * 0.5)
	for k in _knobs:
		(k[0] as MeshInstance3D).position = _p[int(k[1])]
	# the body's frame: up the spine, right across the shoulders
	var right := _p[R_SH] - _p[L_SH]
	var up := (_p[CHEST] - _p[HIPS]).normalized()
	var fwd := up.cross(right).normalized()
	if fwd.length() < 0.5:
		fwd = Vector3(1, 0, 0)
	var torso := Basis(fwd, up, fwd.cross(up)).orthonormalized()
	_chest.transform = Transform3D(torso, _p[CHEST])
	var hip_right := _p[R_HIP] - _p[L_HIP]
	var pf := Vector3.UP.cross(hip_right).normalized()
	var up2 := (_p[SPINE] - _p[HIPS]).normalized()
	if pf.length() < 0.5:
		pf = fwd
	_pelvis.transform = Transform3D(Basis(pf, up2, pf.cross(up2)).orthonormalized(), _p[HIPS])
	# head: looks along the chest, tilted with the neck
	var hup := (_p[HEAD_TOP] - _p[HEAD]).normalized()
	var hf := (fwd - hup * fwd.dot(hup)).normalized()
	if hf.length() < 0.5:
		hf = fwd
	var hb := Basis(hf, hup, hf.cross(hup))
	_head.transform = Transform3D(hb, _p[HEAD] + hup * 0.12 * size)
	_neck.transform = Transform3D(hb, _p[NECK])
	# fists and hands (a hand's -Y runs along the forearm, for weapons)
	for f in _fists:
		var w0 := _p[int(f[1])]
		var w1 := _p[int(f[2])]
		var fm: MeshInstance3D = f[0]
		var fy := (w0 - w1).normalized()
		var fx := fy.cross(Vector3(0, 0, 1)).normalized()
		if fx.length() < 0.5:
			fx = Vector3(1, 0, 0)
		var hk: float = f[3]
		if hk > 0.0:
			# a modelled hand: palm just past the wrist, fingers toward the hand joint
			fm.transform = Transform3D(Basis(fx, fy, fx.cross(fy)) * Basis.from_scale(Vector3.ONE * hk), w0.lerp(w1, 0.3))
		else:
			fm.transform = Transform3D(Basis(fx, fy * 1.15, fx.cross(fy) * 0.9), w0.lerp(w1, 0.55))
	_set_hand(_ends["hand_f"], R_EL, R_WR, R_HA)
	_set_hand(_ends["hand_b"], L_EL, L_WR, L_HA)
	(_ends["foot_f"] as Node3D).position = _p[R_TO]
	(_ends["foot_b"] as Node3D).position = _p[L_TO]


func _set_hand(n: Node3D, el: int, wr: int, ha: int) -> void:
	var y := (_p[el] - _p[wr]).normalized()
	if grip_hand and ha == R_HA:
		# the blade follows the hand (keyed clips aim it), not the forearm
		y = (_p[wr] - _p[ha]).normalized()
	var x := y.cross(Vector3(0, 0, 1)).normalized()
	if x.length() < 0.5:
		x = Vector3(1, 0, 0)
	n.transform = Transform3D(Basis(x, y, x.cross(y)), _p[wr].lerp(_p[ha], 0.5))


## Forward kinematics of a procedural pose (joint angles in degrees, side view).
## "f" limbs are the body's right side (+z), "b" the left.
func _fk(c: Dictionary, out: PackedVector3Array) -> void:
	var s := size
	var sq := clampf(float(c.get("sq", 0.0)), -0.3, 0.3)
	var rb := Basis.from_euler(Vector3(deg_to_rad(float(c["roll"])), deg_to_rad(float(c["yaw"])), -deg_to_rad(float(c["spin"]))))
	rb = rb * Basis.from_scale(Vector3(1.0 - sq * 0.45, 1.0 + sq, 1.0 - sq * 0.45))
	var root := Transform3D(rb, Vector3(float(c["hip_x"]) * s, (0.99 + float(c["hip_y"])) * s, 0))
	var lean := float(c["lean"])
	var spine := root * Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(float(c["twist"])), -deg_to_rad(lean))), Vector3.ZERO)
	out[HIPS] = root.origin
	out[SPINE] = spine * Vector3(0, 0.2 * s, 0)
	out[CHEST] = spine * Vector3(0, 0.42 * s, 0)
	out[NECK] = spine * Vector3(0, 0.5 * s, 0)
	out[HEAD] = spine * Vector3(0, 0.57 * s, 0)
	var hb := spine.basis * Basis(Vector3(0, 0, 1), -deg_to_rad(float(c["head"])))
	out[HEAD_TOP] = out[HEAD] + hb * Vector3(0, 0.26 * s, 0)
	for side in 2:
		var sd := "f" if side == 0 else "b"
		var zz := 1.0 if side == 0 else -1.0
		var i_sh := R_SH if side == 0 else L_SH
		var sh := spine * Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(float(c["ua_" + sd]) + lean)), Vector3(0, 0.38 * s, 0.165 * s * zz))
		var el := sh * Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(float(c["la_" + sd]))), Vector3(0, -0.29 * s, 0))
		out[i_sh] = sh.origin
		out[i_sh + 1] = el.origin
		out[i_sh + 2] = el * Vector3(0, -0.25 * s, 0)
		out[i_sh + 3] = el * Vector3(0, -0.32 * s, 0)
		var i_hip := R_HIP if side == 0 else L_HIP
		var th := float(c["th_" + sd])
		var shn := float(c["sh_" + sd])
		var hp := root * Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(th)), Vector3(0, -0.04 * s, 0.1 * s * zz))
		var kn := hp * Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(shn)), Vector3(0, -0.44 * s, 0))
		var an := kn * Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(float(c["ft_" + sd]) - th - shn)), Vector3(0, -0.44 * s, 0))
		out[i_hip] = hp.origin
		out[i_hip + 1] = kn.origin
		out[i_hip + 2] = an.origin
		out[i_hip + 3] = an * Vector3(0, -0.14 * s, 0)


func _tick_scarf(dt: float) -> void:
	_wind_t += dt
	var anchor := _scarf_anchor.global_position
	var g := Vector3(0, -6.5, 0)
	var flutter := sin(_wind_t * 9.0) * 1.6 + sin(_wind_t * 23.0) * 0.8
	var w := Vector3(wind - facing * 0.6, flutter * 0.25, sin(_wind_t * 5.0) * 0.6)
	var steps := 2
	var h := dt / float(steps)
	for _s in steps:
		_sp[0] = anchor
		_sp_old[0] = anchor
		for i in range(1, SCARF_N):
			var p := _sp[i]
			var v := (p - _sp_old[i]) * 0.965
			_sp_old[i] = p
			var fi := float(i) / float(SCARF_N)
			_sp[i] = p + v + (g + w * (0.5 + fi)) * h * h
		for _it in 3:
			for i in range(1, SCARF_N):
				var a := _sp[i - 1]
				var b := _sp[i]
				var d := b - a
				var ln := d.length()
				if ln > 0.0001:
					_sp[i] = a + d * (SCARF_SEG * size / ln)
	# keep it behind the body plane-ish so it never pokes through the camera
	for i in SCARF_N:
		var p2 := _sp[i]
		p2.z = clampf(p2.z, global_position.z - 0.35, global_position.z + 0.25)
		_sp[i] = p2
	_scarf_mesh.clear_surfaces()
	_scarf_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _ribbon_mat if _ribbon_mat != null else _mat_acc)
	for i in SCARF_N:
		var p3 := _sp[i]
		var dir := Vector3.RIGHT
		if i < SCARF_N - 1:
			dir = (_sp[i + 1] - p3)
		else:
			dir = (p3 - _sp[i - 1])
		var side := dir.cross(Vector3(0, 0, 1)).normalized()
		if side.length() < 0.1:
			side = Vector3.UP
		var wdt := (0.045 if style == "hero" else 0.075) * size * (1.0 - float(i) / float(SCARF_N) * 0.45)
		var nrm := Vector3(0, 0, 1)
		var u := float(i) / float(SCARF_N - 1)
		_scarf_mesh.surface_set_normal(nrm)
		_scarf_mesh.surface_set_uv(Vector2(u, 0.0))
		_scarf_mesh.surface_add_vertex(p3 + side * wdt)
		_scarf_mesh.surface_set_normal(nrm)
		_scarf_mesh.surface_set_uv(Vector2(u, 1.0))
		_scarf_mesh.surface_add_vertex(p3 - side * wdt)
	_scarf_mesh.surface_end()

func end_pos(key: String) -> Vector3:
	var n: Node3D = _ends.get(key)
	if n == null:
		return global_position
	return n.global_position


## Rig-space joint position (see the joint constants).
func joint(j: int) -> Vector3:
	return _p[j]


## The body's meshes (not the scarf), for afterimages.
func ghost_meshes() -> Array:
	if _ghost_list.is_empty():
		_collect(_pivot)
	return _ghost_list


func _collect(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and not ((c as MeshInstance3D).mesh is ImmediateMesh):
			_ghost_list.append(c)
		_collect(c)


func head_pos() -> Vector3:
	return _head.global_position


func scarf_tip() -> Vector3:
	if _scarf_on and _sp.size() > 0:
		return _sp[SCARF_N - 1]
	return global_position


func set_visible_body(v: bool) -> void:
	visible = v
	if _scarf_inst != null:
		_scarf_inst.visible = v


## A weapon in the lead hand. The hand node's -Y runs along the forearm, so a spear or a
## sword held "in line" becomes a reach of the arm: a thrust puts the point straight ahead.
func _build_weapon(kind: String) -> void:
	var hand: Node3D = _ends.get("hand_f")
	if hand == null:
		return
	var s := size
	var wood := _mat(Color(0.32, 0.2, 0.11), 0.7, 0.0)
	var steel := _mat(Color(0.75, 0.77, 0.8), 0.25, 0.9)
	steel.rim_enabled = true
	steel.rim = 0.7
	match kind:
		"spear":
			var shaft := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.top_radius = 0.022 * s
			cy.bottom_radius = 0.022 * s
			cy.height = 2.1 * s
			cy.radial_segments = 6
			shaft.mesh = cy
			shaft.material_override = wood
			shaft.position = Vector3(0, -0.55 * s, 0)
			hand.add_child(shaft)
			var tip := MeshInstance3D.new()
			var cn := CylinderMesh.new()
			cn.top_radius = 0.0
			cn.bottom_radius = 0.06 * s
			cn.height = 0.32 * s
			cn.radial_segments = 4
			tip.mesh = cn
			tip.material_override = steel
			tip.rotation_degrees = Vector3(180.0, 0.0, 0.0)
			tip.position = Vector3(0, -1.75 * s, 0)
			tip.scale = Vector3(1.0, 1.0, 0.35)
			hand.add_child(tip)
			# a red tassel under the blade
			var ts := _sphere(hand, 0.05 * s, _mat_acc, Vector3(0, -1.52 * s, 0), Vector3(1.0, 1.6, 1.0))
			ts.name = "tassel"
		"sword":
			var blade := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.06 * s, 1.05 * s, 0.012 * s)
			blade.mesh = bm
			var glow := _mat(Color(0.85, 0.86, 0.9), 0.15, 0.95)
			glow.rim_enabled = true
			glow.rim = 1.0
			blade.material_override = glow
			blade.position = Vector3(0, -0.62 * s, 0)
			hand.add_child(blade)
			var guard := MeshInstance3D.new()
			var gm := BoxMesh.new()
			gm.size = Vector3(0.2 * s, 0.035 * s, 0.05 * s)
			guard.mesh = gm
			guard.material_override = _mat_acc
			guard.position = Vector3(0, -0.08 * s, 0)
			hand.add_child(guard)
			_ends["blade"] = blade
		"katana" when not model_meshes(KATANA_PATH).is_empty():
			var km := MeshInstance3D.new()
			km.mesh = model_meshes(KATANA_PATH)["katana"]
			km.scale = Vector3.ONE * s
			var bl2 := _mat(Color(0.82, 0.84, 0.88), 0.18, 0.95)
			bl2.rim_enabled = true
			bl2.rim = 1.0
			bl2.emission_enabled = true
			bl2.emission = Color(0.25, 0.27, 0.32)
			_skin(km, {"blade": bl2, "wrap": _mat(Color(0.06, 0.05, 0.05), 0.8, 0.0), "gold": _mat(Color(0.8, 0.6, 0.2), 0.35, 0.9)})
			hand.add_child(km)
			var guard_pt := Node3D.new()
			guard_pt.position = Vector3(0, -0.085 * s, 0)
			hand.add_child(guard_pt)
			_ends["blade"] = guard_pt
		"katana":
			# a slightly curved blade continuing the forearm, a round guard and a wrapped grip
			var bl := _mat(Color(0.82, 0.84, 0.88), 0.18, 0.95)
			bl.rim_enabled = true
			bl.rim = 1.0
			bl.emission = Color(0.25, 0.27, 0.32)
			var n_seg := 5
			var seg_len := 0.95 * s / float(n_seg)
			var at := Vector3(0, -0.09 * s, 0)
			var ang := 0.0
			for i in n_seg:
				var piece := MeshInstance3D.new()
				var pb := BoxMesh.new()
				var wdt := lerpf(0.05, 0.034, float(i) / float(n_seg)) * s
				pb.size = Vector3(wdt, seg_len * 1.04, 0.01 * s)
				piece.mesh = pb
				piece.material_override = bl
				var dir := Vector3(sin(ang), -cos(ang), 0)
				piece.position = at + dir * seg_len * 0.5
				piece.rotation.z = ang
				hand.add_child(piece)
				at += dir * seg_len
				ang -= 0.045
			var tip := MeshInstance3D.new()
			var tp := PrismMesh.new()
			tp.size = Vector3(0.034 * s, 0.08 * s, 0.01 * s)
			tip.mesh = tp
			tip.material_override = bl
			tip.position = at + Vector3(sin(ang), -cos(ang), 0) * 0.04 * s
			tip.rotation.z = ang + PI
			hand.add_child(tip)
			var tsuba := MeshInstance3D.new()
			var tc := CylinderMesh.new()
			tc.top_radius = 0.055 * s
			tc.bottom_radius = 0.055 * s
			tc.height = 0.016 * s
			tc.radial_segments = 12
			tsuba.mesh = tc
			tsuba.material_override = _mat(Color(0.05, 0.05, 0.06), 0.4, 0.6)
			tsuba.position = Vector3(0, -0.085 * s, 0)
			hand.add_child(tsuba)
			var grip := MeshInstance3D.new()
			var gc := CylinderMesh.new()
			gc.top_radius = 0.022 * s
			gc.bottom_radius = 0.022 * s
			gc.height = 0.24 * s
			gc.radial_segments = 6
			grip.mesh = gc
			grip.material_override = _mat_acc
			grip.position = Vector3(0, 0.02 * s, 0)
			hand.add_child(grip)
			_ends["blade"] = tsuba
		"bow":
			var pts: Array[Vector3] = []
			for i in 9:
				var t := float(i) / 8.0 * 2.0 - 1.0
				pts.append(Vector3(t * 0.62 * s, -(1.0 - t * t) * 0.2 * s - 0.02 * s, 0))
			for i in pts.size() - 1:
				var a: Vector3 = pts[i]
				var b: Vector3 = pts[i + 1]
				var seg := MeshInstance3D.new()
				var sc := CylinderMesh.new()
				var th := 0.022 * s * (1.0 - absf(float(i) - 3.5) / 6.0)
				sc.top_radius = th
				sc.bottom_radius = th
				sc.height = a.distance_to(b) + 0.01
				sc.radial_segments = 5
				seg.mesh = sc
				seg.material_override = wood
				seg.position = (a + b) * 0.5
				var d := (b - a).normalized()
				seg.rotation.z = atan2(-d.x, d.y)
				hand.add_child(seg)
			var string := MeshInstance3D.new()
			var st := CylinderMesh.new()
			st.top_radius = 0.004 * s
			st.bottom_radius = 0.004 * s
			st.height = 1.24 * s
			string.mesh = st
			string.material_override = _mat(Color(0.85, 0.8, 0.7), 0.6, 0.0)
			string.rotation.z = PI * 0.5
			string.position = Vector3(0, -0.02 * s, 0)
			hand.add_child(string)

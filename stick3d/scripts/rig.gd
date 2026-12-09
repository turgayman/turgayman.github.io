extends Node3D
## A 3D stickman built from capsules and spheres. Poses are joint angles in the side view
## (degrees around Z); the whole body turns around Y when the fighter changes direction, so it
## swings through the depth like a real 3D character. Optional extras: a cloth scarf (verlet
## ribbon), straw hat, shield, iron gauntlets, prayer beads.

const BLEND_KEYS := ["lean", "head", "ua_f", "la_f", "ua_b", "la_b", "th_f", "sh_f", "th_b", "sh_b",
	"ft_f", "ft_b", "hip_y", "hip_x", "twist", "spin", "roll", "yaw", "sq"]
const WRAP_KEYS := ["spin", "roll", "yaw"]
## Follow-through: the ends of the limbs settle a little after the body leads.
const LAG := {"la_f": 0.72, "la_b": 0.72, "sh_f": 0.8, "sh_b": 0.8, "ft_f": 0.65, "ft_b": 0.65, "head": 0.6}  # full turns: blend the short way round

const SCARF_N := 12
const SCARF_SEG := 0.11

var size := 1.0
var bulk := 1.0  # limb thickness multiplier
var facing := 1.0
var body_color := Color(0.05, 0.05, 0.07)
var head_color := Color(0.92, 0.9, 0.84)
var accent := Color(0.78, 0.08, 0.1)
var eye_color := Color(0.05, 0.05, 0.05)
var style := "hero"
var cast_shadows := true

var cur := {}
var target := {}
var blend := 18.0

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
var _hips: Node3D
var _spine: Node3D
var _chest: Node3D
var _neck: Node3D
var _head: Node3D
var _j := {}  # joint nodes by key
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


func setup(opts: Dictionary) -> void:
	size = float(opts.get("size", 1.0))
	bulk = float(opts.get("bulk", 1.0))
	body_color = opts.get("body", body_color)
	head_color = opts.get("head", head_color)
	accent = opts.get("accent", accent)
	eye_color = opts.get("eye", eye_color)
	style = String(opts.get("style", "hero"))
	_mat_body = _mat(body_color, 0.55, 0.0)
	_mat_body.rim_enabled = true
	_mat_body.rim = 1.0
	_mat_body.rim_tint = 0.55
	_mat_head = _mat(head_color, 0.45, 0.0)
	_mat_head.rim_enabled = true
	_mat_head.rim = 0.4
	_mat_acc = _mat(accent, 0.6, 0.0)
	_mat_acc.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_eye = _mat(eye_color, 0.3, 0.0)
	_mat_eye.emission_enabled = true
	_mat_eye.emission = eye_color
	_mat_eye.emission_energy_multiplier = 0.0
	_mat_metal = _mat(Color(0.38, 0.4, 0.44), 0.3, 0.85)
	_mat_metal.rim_enabled = true
	_mat_metal.rim = 0.5
	_build()
	var wpn := String(opts.get("weapon", ""))
	if wpn != "":
		_build_weapon(wpn)
	cur = pose_default()
	target = cur.duplicate()
	_apply()
	if bool(opts.get("scarf", false)):
		_build_scarf()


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
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## A bone hanging down from the joint node: capsule from 0 to -len along local Y.
func _bone(parent: Node3D, length: float, r: float, mat: Material) -> Node3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = length + r * 2.0
	cm.radial_segments = 10
	cm.rings = 2
	mi.mesh = cm
	mi.material_override = mat
	mi.position = Vector3(0, -length * 0.5, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var e := Node3D.new()
	e.position = Vector3(0, -length, 0)
	parent.add_child(e)
	return e


func _joint(parent: Node3D, pos: Vector3, key: String) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	if key != "":
		_j[key] = n
	return n


func _build() -> void:
	var s := size
	var lr := 0.045 * s * bulk  # limb radius
	_pivot = Node3D.new()
	_pivot.position = Vector3(0, 0.95 * s, 0)
	add_child(_pivot)
	_hips = Node3D.new()
	_pivot.add_child(_hips)
	# torso
	_spine = _joint(_hips, Vector3.ZERO, "")
	var torso_len := 0.5 * s
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.062 * s * bulk * (1.35 if style == "boss" else 1.0)
	cm.height = torso_len + cm.radius * 2.0
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = _mat_body
	mi.position = Vector3(0, torso_len * 0.5, 0)
	_spine.add_child(mi)
	_chest = _joint(_spine, Vector3(0, torso_len, 0), "")
	_neck = _joint(_chest, Vector3(0, 0.06 * s, 0), "")
	_head = _joint(_neck, Vector3(0, 0.15 * s, 0), "")
	_build_head(s)
	# sash / belt
	if style != "hero":
		var belt := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.05 * s * bulk * (1.35 if style == "boss" else 1.0)
		tm.outer_radius = tm.inner_radius + 0.035 * s
		belt.mesh = tm
		belt.material_override = _mat_acc
		belt.position = Vector3(0, 0.06 * s, 0)
		_spine.add_child(belt)
	# arms (front = +z towards the camera when facing right)
	var sh_off := 0.07 * s * bulk * (1.4 if style == "boss" else 1.0)
	for side in ["f", "b"]:
		var z := sh_off if side == "f" else -sh_off
		var sh := _joint(_chest, Vector3(0, -0.02 * s, z), "ua_" + side)
		_sphere(sh, lr * 1.15, _mat_body)
		var el := _bone(sh, 0.3 * s, lr, _mat_body)
		var elj := _joint(el, Vector3.ZERO, "la_" + side)
		_sphere(elj, lr, _mat_body)
		var hand := _bone(elj, 0.28 * s, lr * 0.92, _mat_body)
		_ends["hand_" + side] = hand
		if style == "boss":
			_sphere(hand, 0.11 * s, _mat_metal)
		else:
			_sphere(hand, lr * 1.35, _mat_body)
		if style == "guard" and side == "f":
			var sh_mi := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.top_radius = 0.3 * s
			cy.bottom_radius = 0.3 * s
			cy.height = 0.05 * s
			cy.radial_segments = 18
			sh_mi.mesh = cy
			sh_mi.material_override = _mat_metal
			sh_mi.rotation = Vector3(0, 0, PI * 0.5)
			sh_mi.position = Vector3(0.09 * s, 0.12 * s, 0.05 * s)
			hand.add_child(sh_mi)
			var boss_knob := _sphere(sh_mi, 0.07 * s, _mat_acc, Vector3(0, 0.03 * s, 0))
			boss_knob.scale = Vector3(1, 0.5, 1)
	# legs
	var hip_off := 0.06 * s * bulk
	for side in ["f", "b"]:
		var z2 := hip_off if side == "f" else -hip_off
		var hp := _joint(_hips, Vector3(0, 0, z2), "th_" + side)
		_sphere(hp, lr * 1.2, _mat_body)
		var kn := _bone(hp, 0.46 * s, lr * 1.05, _mat_body)
		var knj := _joint(kn, Vector3.ZERO, "sh_" + side)
		_sphere(knj, lr * 1.05, _mat_body)
		var ank := _bone(knj, 0.44 * s, lr, _mat_body)
		var ftj := _joint(ank, Vector3.ZERO, "ft_" + side)
		var toe := _bone(ftj, 0.13 * s, lr * 0.9, _mat_body)
		_ends["foot_" + side] = toe


func _build_head(s: float) -> void:
	var hr := 0.145 * s
	if style == "boss":
		hr = 0.16 * s
	_sphere(_head, hr, _mat_head, Vector3.ZERO, Vector3(0.95, 1.08, 0.95))
	if style == "hero":
		# a carved mask: two slanted eye slits facing forward (+x)
		for zz in [0.055, -0.055]:
			var eye := MeshInstance3D.new()
			var cm := CapsuleMesh.new()
			cm.radius = 0.018 * s
			cm.height = 0.075 * s
			eye.mesh = cm
			eye.material_override = _mat_eye
			eye.position = Vector3(hr * 0.84, 0.012 * s, zz * s)
			# lay the capsule across the face (along Z), slanted like a frown
			eye.rotation_degrees = Vector3(90.0 - 22.0 * signf(zz), 0.0, 0.0)
			_head.add_child(eye)
		# two short horns of the mask, swept back
		for zz2 in [0.07, -0.07]:
			var horn := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.top_radius = 0.0
			cy.bottom_radius = 0.03 * s
			cy.height = 0.2 * s
			cy.radial_segments = 8
			horn.mesh = cy
			horn.material_override = _mat_head
			horn.position = Vector3(-0.04 * s, hr * 0.95, zz2 * s)
			horn.rotation_degrees = Vector3(signf(zz2) * 12.0, 0.0, 38.0)
			_head.add_child(horn)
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
		# prayer beads around the neck
		for i in 14:
			var a := float(i) / 14.0 * TAU
			_sphere(_chest, 0.035 * s, _mat_acc, Vector3(cos(a) * 0.13 * s, -0.04 * s + sin(a) * 0.02 * s, sin(a) * 0.13 * s))


func _build_scarf() -> void:
	_scarf_on = true
	_scarf_anchor = Node3D.new()
	_scarf_anchor.position = Vector3(-0.05 * size, -0.02 * size, 0)
	_neck.add_child(_scarf_anchor)
	_scarf_mesh = ImmediateMesh.new()
	_scarf_inst = MeshInstance3D.new()
	_scarf_inst.mesh = _scarf_mesh
	_scarf_inst.material_override = _mat_acc
	_scarf_inst.top_level = true
	_scarf_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_scarf_inst)
	# a knot at the neck
	var knot := _sphere(_neck, 0.06 * size, _mat_acc, Vector3(-0.02 * size, -0.03 * size, 0), Vector3(1.0, 0.7, 1.25))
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


# ---------------------------------------------------------------- per-frame

## Sets the pose to blend towards. `rate` is how fast (1/s, exponential).
func set_pose(p: Dictionary, rate: float = 18.0) -> void:
	target = p
	blend = rate


func snap_pose(p: Dictionary) -> void:
	target = p
	for k in BLEND_KEYS:
		cur[k] = float(p.get(k, 0.0))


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


func tick(dt: float) -> void:
	var k0 := 1.0 - exp(-dt * blend)
	for key in BLEND_KEYS:
		var k := k0 if not LAG.has(key) else 1.0 - exp(-dt * blend * float(LAG[key]))
		var a: float = cur.get(key, 0.0)
		var b: float = target.get(key, 90.0 if key.begins_with("ft") else 0.0)
		if key in WRAP_KEYS:
			cur[key] = wrapf(a + wrapf(b - a, -180.0, 180.0) * k, -180.0, 180.0)
		else:
			cur[key] = lerpf(a, b, k)
	# turn around Y through the depth
	var want := 0.0 if facing > 0.0 else PI
	_turn = lerp_angle(_turn, want, 1.0 - exp(-dt * 16.0))
	rotation.y = _turn
	_apply()
	# hit flash
	if _flash > 0.0:
		_flash -= dt
		var e := _flash_col if _flash > 0.0 else Color.BLACK
		for m in _all_mats:
			m.emission = e
			m.emission_energy_multiplier = 1.6 if _flash > 0.0 else 0.0
		if _flash <= 0.0:
			_mat_eye.emission = eye_color
	_mat_eye.emission_energy_multiplier = 0.4 + _glow * 5.0 if style != "hero" else 0.0
	if _glow > 0.0 and style != "hero":
		_mat_eye.emission = Color(1.0, 0.25, 0.1)
	if _scarf_on:
		_tick_scarf(dt)


func _apply() -> void:
	var s := size
	_pivot.position = Vector3(float(cur["hip_x"]) * s, (0.95 + float(cur["hip_y"])) * s, 0)
	_pivot.rotation = Vector3(deg_to_rad(float(cur["roll"])), deg_to_rad(float(cur["yaw"])), -deg_to_rad(float(cur["spin"])))
	# squash and stretch along the body
	var sq := clampf(float(cur["sq"]), -0.3, 0.3)
	_pivot.scale = Vector3(1.0 - sq * 0.45, 1.0 + sq, 1.0 - sq * 0.45)
	_spine.rotation = Vector3(0, deg_to_rad(float(cur["twist"])), -deg_to_rad(float(cur["lean"])))
	_head.rotation.z = -deg_to_rad(float(cur["head"]))
	for key in ["ua_f", "la_f", "ua_b", "la_b", "th_f", "sh_f", "th_b", "sh_b"]:
		var n: Node3D = _j[key]
		var ang: float = cur[key]
		if key.begins_with("ua"):
			# arms hang from the (leaning) chest; keep the authored angle in hip space
			ang += float(cur["lean"])
		n.rotation.z = deg_to_rad(ang)
	for side in ["f", "b"]:
		var world_ang: float = cur["ft_" + side]
		var leg: float = float(cur["th_" + side]) + float(cur["sh_" + side])
		var fj: Node3D = _j["ft_" + side]
		fj.rotation.z = deg_to_rad(world_ang - leg)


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
	_scarf_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _mat_acc)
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
		var wdt := 0.075 * size * (1.0 - float(i) / float(SCARF_N) * 0.45)
		var nrm := Vector3(0, 0, 1)
		_scarf_mesh.surface_set_normal(nrm)
		_scarf_mesh.surface_add_vertex(p3 + side * wdt)
		_scarf_mesh.surface_set_normal(nrm)
		_scarf_mesh.surface_add_vertex(p3 - side * wdt)
	_scarf_mesh.surface_end()


func end_pos(key: String) -> Vector3:
	var n: Node3D = _ends.get(key)
	if n == null:
		return global_position
	return n.global_position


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

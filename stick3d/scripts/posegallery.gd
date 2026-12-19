extends Node3D
## Pose contact sheet for checking animation by eye (run with -- --capture=DIR --only=poses).
## Each row is a sequence of poses; shot once from the side and once from three quarters.

const RigScript = preload("res://scripts/rig.gd")
const EnemyScript = preload("res://scripts/enemy.gd")
const KINDS := {"haydut": "bandit", "okçu": "archer", "muhafız": "guard", "mızrakçı": "spear", "keşiş": "monk", "tao": "tao",
	"lotus": "lotus", "gölge": "shade", "buz": "frost", "fırtına": "storm", "imparator": "emperor"}
const Poses = preload("res://scripts/poses.gd")

var cam: Camera3D
var mode := "poses"  # or "clips": the motion capture clips, a row each; "ninja": the hero's keyed clips
const NINJA_ROWS := ["n_idle", "n_run", "n_walk", "n_air", "n_flip", "n_land", "n_dash", "n_slash1", "n_slash2",
	"n_slash3", "n_air_slash", "n_up_slash", "n_pogo", "n_palm", "n_hurt", "n_wall", "n_skid"]
const CLIP_ROWS := ["guard_box", "ready", "walk", "spin_kick", "fall_face", "getup_face", "straight", "lunge_punch", "box_hook", "flip_back"]


func _rows() -> Array:
	var rows := []
	var air := []
	for i in 7:
		var vy := lerpf(14.0, -18.0, float(i) / 6.0)
		air.append(["air %d" % int(vy), Poses.air(vy, 0.0, 0.25 * i)])
	rows.append(air)
	var leap := []
	for i in 7:
		var vy2 := lerpf(14.0, -18.0, float(i) / 6.0)
		leap.append(["leap %d" % int(vy2), Poses.air(vy2, 1.0, 0.25 * i)])
	rows.append(leap)
	for kind in ["front", "twist", "tornado"]:
		var r := []
		for i in 7:
			var k := float(i) / 6.0
			r.append(["%s %.2f" % [kind, k], Poses.flip(kind, k)])
		rows.append(r)
	rows.append([["b idle", Poses.boss_idle(0.0)], ["b walk", Poses.boss_walk(0.9)], ["pound", Poses.chest_pound(0.1)],
		["roar", Poses.roar(0.0)], ["kneel", Poses.boss_kneel()], ["fallen", Poses.boss_fallen()], ["getup", Poses.getup(0.4)]])
	rows.append([["high", Poses.hurt_high(false)], ["gut", Poses.hurt_gut()], ["tumble", Poses.tumble(0.3)],
		["down", Poses.down(0.0)], ["stalk", Poses.stalk(0.8, 0.5)], ["brawl", Poses.brawl_idle(0.4)], ["slam_w", Poses.boss_slam_wind()]])
	rows.append([["idle", Poses.idle(0.0)], ["run", Poses.run(0.8, 1.0)], ["run2", Poses.run(2.4, 1.0)],
		["land", Poses.land(1.0)], ["hero", Poses.hero_land(1.0)], ["dash", Poses.dash()], ["wall", Poses.wall()]])
	return rows


func _clip_rows() -> Array:
	var rows := []
	for nm in (NINJA_ROWS if mode == "ninja" else CLIP_ROWS):
		var r := []
		var ln: float = RigScript.clip_len(nm)
		for i in 7:
			var t := ln * float(i) / 6.0
			r.append(["%s %.2f" % [nm, t], {"clip": nm, "t": t}])
		rows.append(r)
	return rows


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.075, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.32, 0.36)
	env.ambient_light_energy = 0.6
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 1.2
	add_child(sun)
	if mode == "roster":
		_roster()
		return
	var rows := _clip_rows() if mode == "clips" or mode == "ninja" else _rows()
	for ri in rows.size():
		var row: Array = rows[ri]
		for ci in row.size():
			var rig = RigScript.new()
			rig.cast_shadows = false
			add_child(rig)
			if mode == "ninja":
				rig.setup({"style": "hero", "body": Color(0.022, 0.022, 0.028), "head": Color(0.03, 0.03, 0.038),
					"eye": Color(0.95, 0.97, 1.0), "accent": Color(0.8, 0.06, 0.09), "weapon": "katana", "grip_hand": true})
			else:
				rig.setup({"style": "hero", "body": Color(0.06, 0.06, 0.08), "head": Color(0.93, 0.91, 0.86),
					"accent": Color(0.8, 0.06, 0.09)})
			rig.position = Vector3(ci * 2.3, -ri * 2.6, 0)
			rig.face(1.0, true)
			var spec: Dictionary = row[ci][1]
			if spec.has("clip"):
				rig.drive(String(spec["clip"]), float(spec["t"]), 0.0)
			else:
				rig.snap_pose(spec)
			rig._apply()
			var lb := Label3D.new()
			lb.text = String(row[ci][0])
			lb.font_size = 40
			lb.pixel_size = 0.006
			lb.modulate = Color(0.1, 0.1, 0.15)
			lb.position = rig.position + Vector3(0, -0.35, 0.6)
			add_child(lb)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = rows.size() * 2.6 + 0.4
	cam.position = Vector3(6.9, -rows.size() * 1.3 + 2.4, 20)
	add_child(cam)
	cam.current = true


## Every fighter's look side by side (enemy kinds, bosses and the hero), for checking outfits.
const ROSTER := [
	[["haydut", {"style": "bandit", "body": Color(0.16, 0.13, 0.11), "head": Color(0.2, 0.17, 0.15),
		"accent": Color(0.62, 0.48, 0.24), "eye": Color(0.9, 0.3, 0.1)}],
	["okçu", {"style": "bandit", "size": 0.96, "bulk": 0.9, "body": Color(0.14, 0.1, 0.12), "head": Color(0.24, 0.14, 0.16),
		"accent": Color(0.45, 0.32, 0.2), "eye": Color(1.0, 0.75, 0.25), "weapon": "bow"}],
	["muhafız", {"style": "guard", "size": 1.1, "bulk": 1.3, "body": Color(0.12, 0.13, 0.17),
		"head": Color(0.18, 0.18, 0.22), "accent": Color(0.55, 0.12, 0.1), "eye": Color(1.0, 0.35, 0.1)}],
	["mızrakçı", {"style": "guard", "size": 1.05, "bulk": 1.05, "body": Color(0.1, 0.12, 0.1),
		"head": Color(0.16, 0.18, 0.15), "accent": Color(0.7, 0.14, 0.1), "eye": Color(1.0, 0.45, 0.15), "weapon": "spear"}],
	["keşiş", {"style": "boss", "size": 1.1, "bulk": 1.25, "body": Color(0.5, 0.2, 0.05),
		"head": Color(0.55, 0.38, 0.27), "accent": Color(0.25, 0.08, 0.04), "eye": Color(1.0, 0.5, 0.15)}],
	["tao", {"style": "boss", "size": 1.45, "bulk": 1.65, "body": Color(0.42, 0.24, 0.14),
		"head": Color(0.62, 0.42, 0.3), "accent": Color(0.85, 0.62, 0.18), "eye": Color(1.0, 0.4, 0.1)}]],
	[["lotus", {"style": "lotus", "size": 1.14, "bulk": 0.85, "body": Color(0.2, 0.04, 0.06),
		"head": Color(0.94, 0.91, 0.87), "accent": Color(0.95, 0.18, 0.14), "eye": Color(0.08, 0.02, 0.02),
		"scarf": true, "weapon": "sword"}],
	["gölge", {"style": "hero", "body": Color(0.03, 0.022, 0.04), "head": Color(0.03, 0.022, 0.04),
		"accent": Color(0.42, 0.12, 0.7), "eye": Color(0.85, 0.45, 1.0), "weapon": "katana", "grip_hand": true, "scarf": true}],
	["buz", {"style": "hero", "size": 1.3, "body": Color(0.12, 0.24, 0.4), "head": Color(0.88, 0.93, 0.98),
		"accent": Color(0.3, 0.65, 1.0), "eye": Color(0.25, 0.7, 1.0), "scarf": true, "gear": "frost"}],
	["fırtına", {"style": "hero", "size": 1.3, "body": Color(0.04, 0.1, 0.11), "head": Color(0.78, 0.62, 0.22),
		"accent": Color(0.1, 0.8, 0.75), "eye": Color(0.45, 1.0, 0.95), "weapon": "spear", "scarf": true, "gear": "storm"}],
	["imparator", {"style": "hero", "size": 1.36, "body": Color(0.02, 0.012, 0.03), "head": Color(0.02, 0.012, 0.03),
		"accent": Color(0.6, 0.08, 0.85), "eye": Color(0.95, 0.35, 1.0), "weapon": "katana", "grip_hand": true,
		"scarf": true, "gear": "emperor"}],
	["kahraman", {"style": "hero", "body": Color(0.022, 0.022, 0.028), "head": Color(0.03, 0.03, 0.038),
		"eye": Color(0.95, 0.97, 1.0), "accent": Color(0.8, 0.06, 0.09), "weapon": "katana", "grip_hand": true,
		"scarf": true, "belt": Color(0.1, 0.1, 0.1)}]],
]


func _roster() -> void:
	for ri in ROSTER.size():
		var row: Array = ROSTER[ri]
		for ci in row.size():
			var rig = RigScript.new()
			rig.cast_shadows = false
			add_child(rig)
			var opts: Dictionary = (row[ci][1] as Dictionary).duplicate()
			var kind := String(KINDS.get(String(row[ci][0]), ""))
			if kind != "":
				opts["neon"] = EnemyScript.NEON[kind]
			else:
				opts["neon"] = Meta.scarf_color()
				opts.erase("eye")
			rig.setup(opts)
			rig.position = Vector3(ci * 2.3, -ri * 4.0, 0)
			rig.face(1.0, true)
			if String(opts["style"]) == "hero":
				rig.drive("n_idle", 0.0, 0.0)
			elif String(opts["style"]) == "boss":
				rig.snap_pose(Poses.boss_idle(0.0))
			else:
				rig.snap_pose(Poses.brawl_idle(0.4))
			rig._apply()
			var lb := Label3D.new()
			lb.text = String(row[ci][0])
			lb.font_size = 40
			lb.pixel_size = 0.006
			lb.modulate = Color(0.75, 0.78, 0.85)
			lb.position = rig.position + Vector3(0, -0.35, 0.6)
			add_child(lb)
	cam = Camera3D.new()
	cam.position = Vector3(5.75, 1.0, 9.0)
	add_child(cam)
	cam.current = true

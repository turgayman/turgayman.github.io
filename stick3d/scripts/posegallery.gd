extends Node3D
## Pose contact sheet for checking animation by eye (run with -- --capture=DIR --only=poses).
## Each row is a sequence of poses; shot once from the side and once from three quarters.

const RigScript = preload("res://scripts/rig.gd")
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
	env.background_color = Color(0.62, 0.68, 0.72)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.72, 0.78)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 1.2
	add_child(sun)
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

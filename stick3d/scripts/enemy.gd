extends "res://scripts/fighter.gd"
## Enemies. Every attack is telegraphed (glowing eyes, a clear wind-up pose) and leaves a
## window to punish. Kinds: bandit (lunging punch), guard (blocks hits from the front, shield
## bash and overhead slam), lantern (flying spirit that swoops), boss "tao" (Iron Fist Tao).

var kind := "bandit"
var ai := "idle"
var ai_t := 0.0
var cd := 0.0
var home := Vector2.ZERO
var aggro := false
var spawn_t := 0.0
var dead_t := 0.0
var phase2 := false
var move_plan := ""
var _swoop_dir := Vector2.ZERO
var _leap_x := 0.0
var _combo_left := 0
var _hits_recent := 0.0
var _hit_t := 9.0  # since the last blow taken
var _hit_kind := ""  # high / gut / launch
var _hit_alt := false
var _down_t := -1.0  # time lying on the ground after a launch, -1 when standing
var _air_t := 0.0
const DOWN_T := 0.6
const GETUP_T := 0.42
var _rng := RandomNumberGenerator.new()
var _bob := 0.0
var _step := 0.0
var _gravity := 40.0
var speed := 3.6
var boss_name := ""


class LanternVisual extends Node3D:
	var _body: MeshInstance3D
	var _core: MeshInstance3D
	var _mat: StandardMaterial3D
	var _core_mat: StandardMaterial3D
	var _flash := 0.0
	var _glow := 0.0
	var _t := 0.0
	var _tassel: Node3D

	func build() -> void:
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color(0.95, 0.42, 0.12)
		_mat.emission_enabled = true
		_mat.emission = Color(1.0, 0.45, 0.12)
		_mat.emission_energy_multiplier = 1.4
		_mat.roughness = 0.6
		_body = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.36
		sm.height = 0.9
		sm.radial_segments = 14
		sm.rings = 8
		_body.mesh = sm
		_body.material_override = _mat
		add_child(_body)
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.06, 0.04, 0.05)
		dark.roughness = 0.8
		for yy in [0.42, -0.42]:
			var cap := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.top_radius = 0.2
			cy.bottom_radius = 0.2
			cy.height = 0.1
			cap.mesh = cy
			cap.material_override = dark
			cap.position = Vector3(0, yy, 0)
			add_child(cap)
		for i in 4:
			var rib := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.355
			tm.outer_radius = 0.375
			rib.mesh = tm
			rib.material_override = dark
			rib.position = Vector3(0, -0.24 + float(i) * 0.16, 0)
			rib.scale = Vector3(1.0 - absf(float(i) - 1.5) * 0.12, 1.0, 1.0 - absf(float(i) - 1.5) * 0.12)
			add_child(rib)
		# ghostly face: two dark eyes and a mouth on the front
		for zz in [0.12, -0.12]:
			var eye := MeshInstance3D.new()
			var es := SphereMesh.new()
			es.radius = 0.06
			es.height = 0.12
			eye.mesh = es
			eye.material_override = dark
			eye.position = Vector3(0.3, 0.08, zz)
			eye.scale = Vector3(0.5, 1.3, 1.0)
			add_child(eye)
		_core_mat = StandardMaterial3D.new()
		_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_core_mat.albedo_color = Color(1.0, 0.95, 0.7)
		_core = MeshInstance3D.new()
		var cs := SphereMesh.new()
		cs.radius = 0.12
		cs.height = 0.24
		_core.mesh = cs
		_core.material_override = _core_mat
		_core.position = Vector3(0.0, -0.1, 0.25)
		add_child(_core)
		_tassel = Node3D.new()
		_tassel.position = Vector3(0, -0.47, 0)
		add_child(_tassel)
		var ts := MeshInstance3D.new()
		var tc := CylinderMesh.new()
		tc.top_radius = 0.03
		tc.bottom_radius = 0.07
		tc.height = 0.35
		ts.mesh = tc
		var tmat := StandardMaterial3D.new()
		tmat.albedo_color = Color(0.7, 0.08, 0.08)
		ts.material_override = tmat
		ts.position = Vector3(0, -0.18, 0)
		_tassel.add_child(ts)

	func face(_f: float, _instant: bool = false) -> void:
		pass

	func flash(_c: Color = Color.WHITE, t: float = 0.08) -> void:
		_flash = t

	func glow(v: float) -> void:
		_glow = v

	func set_pose(_p: Dictionary, _r: float = 18.0) -> void:
		pass

	func snap_pose(_p: Dictionary) -> void:
		pass

	func set_visible_body(v: bool) -> void:
		visible = v

	func tick(dt: float) -> void:
		_t += dt
		_flash -= dt
		var e := 1.4 + _glow * 3.0 + sin(_t * 13.0) * 0.15
		if _flash > 0.0:
			_mat.emission = Color(1, 1, 1)
			e = 4.0
		else:
			_mat.emission = Color(1.0, 0.45, 0.12).lerp(Color(1.0, 0.15, 0.05), _glow)
		_mat.emission_energy_multiplier = e
		_tassel.rotation.z = sin(_t * 3.0) * 0.25
		rotation.z = sin(_t * 1.7) * 0.08


func setup_kind(k: String, at: Vector2, opts: Dictionary = {}) -> void:
	kind = k
	pos = at
	home = at
	team = 1
	_rng.seed = hash(at) + hash(k)
	facing = -1.0
	match kind:
		"bandit":
			max_hp = 5
			speed = 3.8
			hw = 0.22
			h = 1.5
			_init_rig({"style": "bandit", "body": Color(0.16, 0.13, 0.11), "head": Color(0.2, 0.17, 0.15),
				"accent": Color(0.62, 0.48, 0.24), "eye": Color(0.9, 0.3, 0.1)})
		"guard":
			max_hp = 8
			speed = 2.6
			hw = 0.28
			h = 1.65
			weight = 1.8
			_init_rig({"style": "guard", "size": 1.1, "bulk": 1.3, "body": Color(0.12, 0.13, 0.17),
				"head": Color(0.18, 0.18, 0.22), "accent": Color(0.55, 0.12, 0.1), "eye": Color(1.0, 0.35, 0.1)})
		"lantern":
			max_hp = 2
			speed = 2.0
			hw = 0.36
			h = 0.9
			flies = true
			weight = 0.8
			var lv := LanternVisual.new()
			add_child(lv)
			lv.build()
			lv.position = Vector3(0, 0.45, 0)
			rig = lv
		"tao":
			max_hp = int(opts.get("hp", 60))
			speed = 3.0
			hw = 0.45
			h = 2.35
			weight = 7.0
			boss_name = "DEMİR YUMRUK TAO"
			_init_rig({"style": "boss", "size": 1.45, "bulk": 1.65, "body": Color(0.42, 0.24, 0.14),
				"head": Color(0.62, 0.42, 0.3), "accent": Color(0.85, 0.62, 0.18), "eye": Color(1.0, 0.4, 0.1)})
	hp = max_hp
	ai = "spawn" if bool(opts.get("spawn_fx", false)) else "idle"
	spawn_t = 0.0
	position = Vector3(pos.x, pos.y, 0)
	if kind != "lantern":
		rig.face(facing, true)
		rig.snap_pose(Poses.brawl_idle(0.0))


func is_boss() -> bool:
	return kind == "tao"


# ---------------------------------------------------------------- tick

func tick(dt: float) -> void:
	state_t += dt
	anim_t += dt
	ai_t += dt
	cd = maxf(0.0, cd - dt)
	invuln = maxf(0.0, invuln - dt)
	_hits_recent = maxf(0.0, _hits_recent - dt * 2.0)
	var pl = stage.player
	if not alive:
		dead_t += dt
		if not flies:
			vel.y = maxf(vel.y - _gravity * dt, -20.0)
			vel.x = move_toward(vel.x, 0.0, 6.0 * dt)
			move(dt)
		else:
			vel.y -= 12.0 * dt
			pos += vel * dt
		_animate(dt)
		return
	if ai == "spawn":
		spawn_t += dt
		if spawn_t > 0.7:
			ai = "idle"
			aggro = true
		_animate(dt)
		return
	if stun > 0.0:
		stun -= dt
		if _hit_kind == "launch":
			if _down_t < 0.0:
				_air_t += dt
				stun = maxf(stun, 0.2)  # never stand up mid-air
				if on_floor and _air_t > 0.08:
					_down_t = 0.0
					stun = DOWN_T + GETUP_T
					stage.fx.dust(Vector3(pos.x, pos.y, 0), 10, 1.4)
					stage.shake(0.25)
					Sfx.play("land", -4.0, 0.8, 0.1)
					Sfx.play("slam", -10.0, 1.1, 0.1)
			else:
				_down_t += dt
		if not flies:
			vel.y = maxf(vel.y - _gravity * dt, -20.0)
			vel.x = move_toward(vel.x, 0.0, 10.0 * dt)
			move(dt)
		else:
			vel = vel.move_toward(Vector2.ZERO, 12.0 * dt)
			pos += vel * dt
		if stun <= 0.0:
			end_attack()
			_hit_kind = ""
			_down_t = -1.0
			_go("chase")
		_animate(dt)
		return
	var to: Vector2 = pl.pos - pos
	var dist := absf(to.x)
	if not aggro and pl.alive and absf(to.x) < 9.0 and absf(to.y) < 4.0:
		aggro = true
	match kind:
		"bandit":
			_ai_bandit(dt, pl, to, dist)
		"guard":
			_ai_guard(dt, pl, to, dist)
		"lantern":
			_ai_lantern(dt, pl, to)
		"tao":
			_ai_tao(dt, pl, to, dist)
	if not flies:
		vel.y = maxf(vel.y - _gravity * dt, -20.0)
		move(dt)
		# don't walk off ledges into pits
		if on_floor and ai == "chase":
			var ahead := pos.x + signf(vel.x) * (hw + 0.3)
			if world.ground_below(ahead, pos.y + 0.1) < pos.y - 1.0:
				pos.x -= vel.x * dt
				vel.x = 0.0
	_animate(dt)


func _go(s: String) -> void:
	ai = s
	ai_t = 0.0


func _face_player(to: Vector2) -> void:
	if absf(to.x) > 0.1:
		facing = signf(to.x)


# ---------------------------------------------------------------- bandit

func _ai_bandit(dt: float, pl, to: Vector2, dist: float) -> void:
	match ai:
		"idle":
			vel.x = move_toward(vel.x, 0.0, 20.0 * dt)
			if aggro:
				_go("chase")
		"chase":
			_face_player(to)
			if not pl.alive:
				vel.x = move_toward(vel.x, 0.0, 20.0 * dt)
				return
			if dist > 1.7:
				vel.x = move_toward(vel.x, facing * speed, 25.0 * dt)
			elif dist < 1.0:
				vel.x = move_toward(vel.x, -facing * speed * 0.6, 25.0 * dt)
			else:
				vel.x = move_toward(vel.x, 0.0, 25.0 * dt)
			if dist < 2.3 and cd <= 0.0 and absf(to.y) < 1.4:
				_go("wind")
				rig.glow(1.0)
				Sfx.play("telegraph", -10.0, 1.2, 0.1)
		"wind":
			vel.x = move_toward(vel.x, -facing * 0.8, 20.0 * dt)
			if ai_t > 0.42:
				_go("strike")
				start_attack("lunge", {"start": 0.0, "active": 0.14, "recover": 0.5, "box": Rect2(0.05, 0.75, 1.25, 0.6),
					"dmg": 1, "kb": Vector2(7.0, 5.0), "stop": 0.08})
				vel.x = facing * 9.5
				rig.glow(0.0)
				Sfx.play("swing", -5.0, 0.85, 0.1)
		"strike":
			atk_t += dt
			vel.x = move_toward(vel.x, 0.0, 26.0 * dt)
			if atk_t >= atk_total():
				end_attack()
				cd = _rng.randf_range(0.6, 1.3)
				_go("chase")


# ---------------------------------------------------------------- guard

func _ai_guard(dt: float, pl, to: Vector2, dist: float) -> void:
	match ai:
		"idle":
			vel.x = move_toward(vel.x, 0.0, 20.0 * dt)
			if aggro:
				_go("chase")
		"chase":
			_face_player(to)
			if not pl.alive:
				vel.x = 0.0
				return
			if dist > 1.9:
				vel.x = move_toward(vel.x, facing * speed, 18.0 * dt)
			else:
				vel.x = move_toward(vel.x, 0.0, 18.0 * dt)
			if dist < 2.6 and cd <= 0.0 and absf(to.y) < 2.0:
				move_plan = "slam" if _rng.randf() < 0.4 else "bash"
				_go("wind")
				rig.glow(1.0)
				Sfx.play("telegraph", -10.0, 0.9, 0.1)
		"wind":
			vel.x = move_toward(vel.x, 0.0, 20.0 * dt)
			var wt := 0.7 if move_plan == "slam" else 0.48
			if ai_t > wt:
				_go("strike")
				rig.glow(0.0)
				if move_plan == "slam":
					start_attack("slam", {"start": 0.0, "active": 0.14, "recover": 0.85, "box": Rect2(0.1, 0.0, 1.8, 1.9),
						"dmg": 1, "kb": Vector2(6.0, 7.0), "stop": 0.1})
					stage.shake(0.25)
					stage.fx.dust(Vector3(pos.x + facing * 1.2, pos.y, 0), 10, 1.4)
					Sfx.play("slam", -3.0, 1.1, 0.05)
				else:
					start_attack("bash", {"start": 0.0, "active": 0.16, "recover": 0.55, "box": Rect2(0.1, 0.3, 1.2, 1.2),
						"dmg": 1, "kb": Vector2(9.0, 4.0), "stop": 0.08})
					vel.x = facing * 7.0
					Sfx.play("swing", -4.0, 0.7, 0.1)
		"strike":
			atk_t += dt
			vel.x = move_toward(vel.x, 0.0, 22.0 * dt)
			if atk_t >= atk_total():
				end_attack()
				cd = _rng.randf_range(0.8, 1.5)
				_go("chase")


## The guard's shield stops hits from the front unless he is busy attacking.
func blocks(attacker, info: Dictionary) -> bool:
	if kind != "guard" or not alive:
		return false
	if ai == "strike" or ai == "wind" or stun > 0.0:
		return false
	var from := signf(attacker.pos.x - pos.x)
	if from != facing:
		return false
	var nm := String(info.get("atk", ""))
	if nm == "pogo" or nm == "up" or nm == "airup" or nm == "palm":
		return false
	return true


# ---------------------------------------------------------------- lantern

func _ai_lantern(dt: float, pl, to: Vector2) -> void:
	_bob += dt
	match ai:
		"idle", "chase":
			var hover := home + Vector2(sin(_bob * 0.7) * 1.2, sin(_bob * 1.9) * 0.35)
			if aggro and pl.alive:
				hover = Vector2(lerpf(home.x, pl.pos.x, 0.3), maxf(home.y, pl.pos.y + 2.6)) + Vector2(sin(_bob * 1.3) * 0.8, sin(_bob * 2.3) * 0.3)
			vel = vel.lerp((hover - pos) * 2.2, 1.0 - exp(-dt * 3.0))
			pos += vel * dt
			_face_player(to)
			if aggro and pl.alive and cd <= 0.0 and to.length() < 7.5:
				_go("wind")
				rig.glow(1.0)
				Sfx.play("telegraph", -9.0, 1.5, 0.1)
		"wind":
			vel = vel.move_toward(Vector2.ZERO, 10.0 * dt)
			pos += vel * dt + Vector2(sin(ai_t * 60.0) * 0.01, 0)
			if ai_t > 0.55:
				var target: Vector2 = pl.pos + Vector2(0, 0.8)
				_swoop_dir = (target - center()).normalized()
				_go("strike")
				rig.glow(0.6)
				Sfx.play("dash", -6.0, 1.4, 0.1)
		"strike":
			vel = _swoop_dir * 11.0
			pos += vel * dt
			if ai_t > 0.6 or world.point_solid(center()):
				_go("chase")
				cd = _rng.randf_range(1.2, 2.0)
				rig.glow(0.0)


## Lanterns hurt on touch; the boss's body hurts while charging or landing.
func contact_box() -> Rect2:
	if not alive or ai == "spawn":
		return Rect2()
	if kind == "lantern":
		return rect().grow(-0.08)
	if kind == "tao" and (ai == "charge" or (ai == "leap" and vel.y < 0.0)):
		return rect().grow(-0.05)
	return Rect2()


# ---------------------------------------------------------------- boss: Iron Fist Tao

func _ai_tao(dt: float, pl, to: Vector2, dist: float) -> void:
	var sp := 0.75 if phase2 else 1.0  # wind-up time scale
	match ai:
		"idle":
			vel.x = move_toward(vel.x, 0.0, 20.0 * dt)
		"intro":
			vel.x = 0.0
			if ai_t > 2.4:
				_go("chase")
				cd = 0.4
		"roar":
			vel.x = 0.0
			if ai_t > 1.4:
				_go("chase")
				cd = 0.3
		"chase":
			_face_player(to)
			if not pl.alive:
				vel.x = move_toward(vel.x, 0.0, 20.0 * dt)
				return
			if dist > 3.0:
				vel.x = move_toward(vel.x, facing * speed * (1.3 if phase2 else 1.0), 14.0 * dt)
			else:
				vel.x = move_toward(vel.x, 0.0, 14.0 * dt)
			if cd <= 0.0:
				var r := _rng.randf()
				if dist < 3.4:
					move_plan = "combo" if r < 0.6 else "slam"
				elif dist > 7.0:
					move_plan = "charge" if r < 0.55 else "leap"
				else:
					move_plan = ["leap", "slam", "charge", "combo"][_rng.randi() % 4]
				_combo_left = 4 if phase2 else 3
				_go("wind")
				rig.glow(1.0)
				Sfx.play("telegraph", -6.0, 0.7, 0.05)
		"wind":
			vel.x = move_toward(vel.x, 0.0, 20.0 * dt)
			var wt := 0.45
			match move_plan:
				"slam":
					wt = 0.8
				"charge":
					wt = 0.7
					if int(ai_t * 20.0) % 3 == 0:
						stage.fx.dust(Vector3(pos.x - facing * 0.4, pos.y, 0), 1, 0.8)
				"leap":
					wt = 0.4
			if ai_t > wt * sp:
				rig.glow(0.0)
				_start_move(pl)
		"combo":
			atk_t += dt
			vel.x = move_toward(vel.x, 0.0, 18.0 * dt)
			if atk_t >= atk_total():
				_combo_left -= 1
				if _combo_left > 0:
					_face_player(to)
					start_attack("punch", _punch_data())
					atk["start"] = 0.26 * sp
					vel.x = facing * 4.5
					Sfx.play("swing", -2.0, 0.7, 0.1)
				else:
					end_attack()
					cd = _rng.randf_range(0.7, 1.2) * sp
					_go("chase")
		"slam":
			atk_t += dt
			if atk_t >= atk_total():
				end_attack()
				cd = _rng.randf_range(0.7, 1.1) * sp
				_go("chase")
		"charge":
			vel.x = facing * (16.0 if phase2 else 14.0)
			if int(ai_t * 30.0) % 2 == 0:
				stage.fx.dust(Vector3(pos.x - facing * 0.5, pos.y, 0), 1, 1.0)
			if hit_wall != 0 or ai_t > 2.2:
				vel.x = -facing * 3.0
				vel.y = 5.0
				stage.shake(0.6)
				stage.fx.dust(Vector3(pos.x + facing * 0.6, pos.y + 1.2, 0), 16, 2.0)
				Sfx.play("slam", 0.0, 0.8, 0.05)
				_go("dazed")
		"dazed":
			vel.x = move_toward(vel.x, 0.0, 10.0 * dt)
			if ai_t > 1.3:
				_go("chase")
				cd = 0.4
		"leap":
			if ai_t < 0.05 and on_floor:
				pass
			_face_player(to)
			if not on_floor:
				vel.x = clampf((_leap_x - pos.x) * 2.2, -11.0, 11.0)
			elif ai_t > 0.2:
				# landed: shockwave both ways
				_land_slam()
				_go("recover")
		"recover":
			vel.x = move_toward(vel.x, 0.0, 18.0 * dt)
			if ai_t > 0.85 * sp:
				_go("chase")
				cd = _rng.randf_range(0.4, 0.9)
	if ai == "combo" or ai == "slam":
		pass


func _punch_data() -> Dictionary:
	return {"start": 0.3, "active": 0.1, "recover": 0.22, "box": Rect2(0.2, 1.1, 1.9, 0.9),
		"dmg": 1, "kb": Vector2(8.0, 5.0), "stop": 0.1}


func _start_move(pl) -> void:
	match move_plan:
		"combo":
			_go("combo")
			start_attack("punch", _punch_data())
			vel.x = facing * 4.5
			Sfx.play("swing", -2.0, 0.7, 0.1)
		"slam":
			_go("slam")
			start_attack("slam", {"start": 0.12, "active": 0.12, "recover": 0.9, "box": Rect2(-0.4, 0.0, 2.8, 1.8),
				"dmg": 1, "kb": Vector2(8.0, 8.0), "stop": 0.12})
			stage.boss_slam_fx(self, 0.12)
		"charge":
			_go("charge")
			Sfx.play("roar", -4.0, 1.1, 0.05)
		"leap":
			_go("leap")
			_leap_x = clampf(pl.pos.x, stage.arena_x0 + 1.5, stage.arena_x1 - 1.5)
			vel.y = 17.0
			vel.x = 0.0
			on_floor = false
			Sfx.play("jump", -2.0, 0.6, 0.05)


func _land_slam() -> void:
	stage.shake(0.7)
	stage.spawn_shockwave(self, 1.0)
	stage.spawn_shockwave(self, -1.0)
	stage.fx.dust(Vector3(pos.x, pos.y, 0), 22, 2.4)
	Sfx.play("slam", 0.0, 0.75, 0.05)
	if phase2:
		stage.drop_debris(self)


## Called by the stage when the slam's fist hits the ground.
func slam_impact() -> void:
	stage.shake(0.55)
	stage.spawn_shockwave(self, facing)
	if phase2:
		stage.spawn_shockwave(self, -facing)
	stage.fx.dust(Vector3(pos.x + facing * 1.4, pos.y, 0), 18, 2.0)
	Sfx.play("slam", 0.0, 0.85, 0.05)


func start_intro() -> void:
	_go("intro")
	aggro = true


# ---------------------------------------------------------------- getting hit

func take_hit(dmg: int, kb: Vector2, info: Dictionary) -> bool:
	if not alive or ai == "spawn":
		return false
	hp -= dmg
	rig.flash(Color(1, 1, 1), 0.08)
	_hits_recent += 1.0
	_hit_t = 0.0
	if kind == "tao":
		# super armour: no flinch, tiny push
		vel.x += kb.x * 0.1
		if not phase2 and hp <= max_hp / 2:
			phase2 = true
			end_attack()
			_go("roar")
			stage.boss_phase2(self)
	else:
		var interrupt := ai != "strike" or kind == "lantern"
		if interrupt:
			end_attack()
			rig.glow(0.0)
			stun = 0.32 if kind != "guard" else 0.2
			ai = "hurt"
		vel = kb / weight
		# how the blow lands decides the reaction
		var nm := String(info.get("atk", ""))
		_hit_t = 0.0
		_hit_alt = not _hit_alt
		if _down_t >= 0.0:
			_down_t = minf(_down_t, DOWN_T * 0.5)  # hit on the ground: stays down a moment longer
			stun = maxf(stun, DOWN_T + GETUP_T - _down_t)
			vel = Vector2(kb.x * 0.3, 0.0) / weight
		elif interrupt and not flies and kind != "guard" and (kb.y > 6.0 or (bool(info.get("heavy", false)) and hp <= 1)):
			_hit_kind = "launch"
			_air_t = 0.0
			vel = Vector2(kb.x * 0.8, maxf(kb.y, 7.5)) / weight
			stun = 0.6
		elif nm in ["kick", "palm", "cross"] and _hit_alt:
			_hit_kind = "gut"
		else:
			_hit_kind = "high"
		if flies:
			vel *= 0.8
	if hp <= 0:
		hp = 0
		die(info)
	return true


## During hitstop the struck body trembles in place.
func hit_jitter(on: bool) -> void:
	if rig == null:
		return
	rig.position.x = randf_range(-0.06, 0.06) if on and _hit_t < 0.05 else 0.0


func die(info: Dictionary) -> void:
	alive = false
	end_attack()
	rig.glow(0.0)
	dead_t = 0.0
	var dir := float(info.get("dir", 1.0))
	vel = Vector2(dir * (5.0 if kind != "tao" else 2.0), 6.0 if kind != "tao" else 3.0)
	stage.on_enemy_died(self)


func gone() -> bool:
	return not alive and dead_t > (1.4 if kind != "tao" else 4.0)


# ---------------------------------------------------------------- animation

func _animate(dt: float) -> void:
	if kind == "lantern":
		position = Vector3(pos.x, pos.y, 0)
		rig.tick(dt)
		if not alive:
			rig.scale = Vector3.ONE * maxf(0.01, 1.0 - dead_t * 1.5)
		return
	var p: Dictionary
	var rate := 16.0
	_hit_t += dt
	if not alive and kind == "tao":
		# the beaten boss sinks to one knee, holds, then falls on his face
		if dead_t < 1.8:
			p = Poses.boss_kneel()
			rate = 10.0
		else:
			p = Poses.boss_fallen()
			rate = 5.0
			if dead_t - get_physics_process_delta_time() < 1.8:
				stage.shake(0.4)
				stage.fx.dust(Vector3(pos.x + facing * 0.8, pos.y, 0), 18, 2.0)
				Sfx.play("slam", -2.0, 0.7)
	elif not alive:
		if not on_floor and dead_t < 1.2:
			p = Poses.tumble(dead_t)
			rate = 30.0
		else:
			p = Poses.dead()
			rate = 12.0
		# sink and fade out after a moment
		if dead_t > 0.9 and kind != "tao":
			rig.position.y = -(dead_t - 0.9) * 0.6
	elif ai == "spawn":
		p = Poses.land(1.0 - spawn_t / 0.7)
		rate = 20.0
		rig.scale = Vector3.ONE * clampf(spawn_t / 0.35, 0.05, 1.0)
	elif stun > 0.0 and _hit_kind == "launch":
		if _down_t < 0.0:
			p = Poses.tumble(_air_t)
			rate = 30.0
		elif _down_t < DOWN_T:
			p = Poses.down(_down_t)
			rate = 22.0
		else:
			p = Poses.getup((_down_t - DOWN_T) / GETUP_T)
			rate = 26.0
	elif stun > 0.0 and _hit_kind == "gut":
		p = Poses.hurt_gut()
		rate = 40.0
	elif stun > 0.0 and _hit_kind == "high":
		p = Poses.hurt_high(_hit_alt)
		rate = 45.0
	elif stun > 0.0 or ai == "hurt" or ai == "dazed":
		p = Poses.hurt()
		rate = 28.0
	else:
		rig.scale = Vector3.ONE
		match kind:
			"bandit":
				if ai == "wind":
					# the wind-up builds: sinking into the stance, trembling with intent
					var k := Poses._ease(clampf(ai_t / 0.4, 0.0, 1.0))
					p = Poses.mix(Poses.brawl_idle(anim_t), Poses.lunge_wind(), k)
					p["lean"] += sin(anim_t * 55.0) * 1.8 * k
					p["hip_y"] -= 0.04 * k
					rate = 24.0
				elif ai == "strike":
					p = _strike_pose(Poses.lunge(), Poses.brawl_idle(anim_t))
					rate = 55.0 if atk_phase() == "active" else 24.0
				else:
					p = _walk_or_idle(dt)
			"guard":
				if ai == "wind":
					p = Poses.shield_raise() if move_plan == "slam" else Poses.lunge_wind()
					rate = 14.0
				elif ai == "strike":
					p = _strike_pose(Poses.shield_slam() if move_plan == "slam" else Poses.lunge(), Poses.shield_idle(anim_t))
					rate = 45.0 if atk_phase() == "active" else 22.0
				else:
					p = Poses.shield_idle(anim_t) if absf(vel.x) < 0.4 else _walk_or_idle(dt)
					if absf(vel.x) >= 0.4:
						p["ua_f"] = 72.0
						p["la_f"] = 25.0
			"tao":
				p = _tao_pose(dt)
				rate = 20.0
	# the blow squashes the body for an instant, then it springs back
	if _hit_t < 0.3 and alive:
		p = p.duplicate()
		p["sq"] = -0.16 * exp(-_hit_t * 14.0)
	rig.set_pose(p, rate)
	sync_visual(dt)


## A strike that snaps out a little past its pose, then eases back to the guard.
func _strike_pose(hit: Dictionary, guard: Dictionary) -> Dictionary:
	var ph := atk_phase()
	var st_t: float = atk.get("start", 0.1)
	var ac_t: float = atk.get("active", 0.1)
	var rc_t: float = atk.get("recover", 0.2)
	if ph == "active":
		var d := hit.duplicate()
		var over := sin(clampf((atk_t - st_t) / ac_t, 0.0, 1.0) * PI)
		d["lean"] += 6.0 * over
		d["sq"] = 0.06 * over
		return d
	if ph == "recover":
		var k := clampf((atk_t - st_t - ac_t) / rc_t, 0.0, 1.0)
		return Poses.mix(hit, guard, Poses._ease(clampf((k - 0.3) / 0.7, 0.0, 1.0)) * 0.9)
	return hit


func _walk_or_idle(dt: float) -> Dictionary:
	var spd := absf(vel.x)
	if spd > 0.4:
		_step += dt * (5.0 + spd * 1.2)
		return Poses.stalk(_step, clampf(spd / 7.0, 0.25, 0.7))
	return Poses.brawl_idle(anim_t)


func _tao_pose(dt: float) -> Dictionary:
	var sp := 0.75 if phase2 else 1.0
	var d: Dictionary
	match ai:
		"intro":
			# beat the chest, then a roar
			d = Poses.chest_pound(anim_t) if ai_t < 1.4 else Poses.roar(anim_t)
		"roar":
			d = Poses.roar(anim_t)
		"wind":
			var wt: float = float({"slam": 0.8, "charge": 0.7, "leap": 0.4}.get(move_plan, 0.45)) * sp
			var k := Poses._ease(clampf(ai_t / wt, 0.0, 1.0))
			var target: Dictionary
			match move_plan:
				"slam":
					target = Poses.boss_slam_wind()
					target["sq"] = 0.08 * k
					target["hip_y"] = 0.04 * k
				"charge":
					target = Poses.charge()
					target["hip_y"] = -0.22
				"leap":
					target = Poses.land(1.0)
					target["sq"] = -0.12
				_:
					target = Poses.lunge_wind()
			d = Poses.mix(Poses.boss_idle(anim_t), target, k)
			d["lean"] += sin(anim_t * 50.0) * 2.5 * k  # straining
		"combo":
			var alt := _combo_left % 2 == 1
			var hit: Dictionary = Poses.jab() if alt else Poses.cross()
			hit["twist"] = float(hit["twist"]) * 1.3
			if atk_phase() == "start":
				d = Poses.jab_wind() if alt else Poses.lunge_wind()
			else:
				d = _strike_pose(hit, Poses.boss_idle(anim_t))
		"slam":
			if atk_phase() == "start":
				d = Poses.boss_slam_wind()
			else:
				d = _strike_pose(Poses.boss_slam(), Poses.boss_idle(anim_t))
				if atk_phase() == "active":
					d["sq"] = -0.14
		"charge":
			# a shoulder charge on pounding legs
			var legs := Poses.run(anim_t * 16.0, 1.0)
			d = Poses.charge()
			for key in ["th_f", "sh_f", "th_b", "sh_b", "ft_f", "ft_b"]:
				d[key] = legs[key]
		"dazed":
			d = Poses.hurt_high(true)
			d["head"] = -30.0 + sin(anim_t * 4.0) * 12.0
			d["twist"] = sin(anim_t * 3.0) * 20.0
		"leap":
			# tucked on the way up, both fists raised over the head on the way down
			d = Poses.tuck() if vel.y > 0.0 else Poses.boss_slam_wind()
		"recover":
			# rising slowly out of the crater
			var k2 := Poses._ease(clampf((ai_t - 0.25) / (0.6 * sp), 0.0, 1.0))
			d = Poses.mix(Poses.boss_slam(), Poses.boss_idle(anim_t), k2)
			if ai_t < 0.12:
				d["sq"] = -0.16
		_:
			d = Poses.boss_idle(anim_t) if absf(vel.x) < 0.4 else _boss_walk(dt)
	# super armour: blows still jolt the head and chest a little
	if _hit_t < 0.25:
		var j := exp(-_hit_t * 12.0)
		d = d.duplicate()
		d["lean"] = float(d["lean"]) - 10.0 * j
		d["head"] = float(d["head"]) - 16.0 * j
	return d


var _stomp_side := 0


func _boss_walk(dt: float) -> Dictionary:
	_step += dt * (3.2 + absf(vel.x) * 0.6)
	# every footfall: dust and a faint tremor
	var side := 1 if sin(_step) > 0.0 else -1
	if side != _stomp_side:
		_stomp_side = side
		stage.fx.dust(Vector3(pos.x - facing * 0.2, pos.y, 0), 3, 1.0)
		stage.shake(0.08)
		Sfx.play("step", -6.0, 0.6, 0.1)
	return Poses.boss_walk(_step)

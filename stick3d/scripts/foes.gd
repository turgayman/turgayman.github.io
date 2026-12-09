extends "res://scripts/enemy.gd"
## The foes of chapters III to V.
##   shade    Gölge Ninja: a black ninja like the hero. Vanishes in smoke and reappears behind
##            you, cuts, throws shuriken.
##   monk     Zincirli Keşiş: a heavy monk swinging an iron ball on a chain. A long low sweep
##            (jump it) and an overhead smash.
## Bosses:
##   frost    Buz Keşişi: ice spikes racing along the floor, icicle rain, an ice slide, palms.
##   storm    Fırtına Ejderi: a dragon-masked spearman. Lightning columns, a spinning charge,
##            long thrusts and a leaping slam.
##   emperor  Gölge İmparator: the final master. Sword combos, crescents of shadow, blinking
##            into a plunge from above, and shadow ninja clones.
## The ninja-shaped ones move with the hero's own hand-keyed clips, so they are as agile as he is.
## Every attack is still telegraphed: the eyes flare and the wind-up is readable.

const SHADOW := Color(0.7, 0.25, 1.0, 0.85)
const ICE := Color(0.5, 0.82, 1.0, 0.7)
const BOLT := Color(0.55, 0.9, 1.0, 0.85)

var _wind_t := 0.4  # wind-up of the planned move
var _clip := "n_slash1"  # the clip the current strike drives
var _lead := 0.12
var _tail := 0.42
var _dash_speed := 18.0
var _dash_clip := "n_dash"
var _hidden := false
var _wave_col := Color(1.0, 0.5, 0.15, 0.7)
var _cast_at := 0.3  # when in the cast the effect goes off
var _rec_t := 0.55
var _shards := 0  # icicles left to drop in a rain

# the monk's chain and ball
var _ball: MeshInstance3D
var _links: Array[MeshInstance3D] = []
var _ball_at := Vector3.ZERO
var _spin := 0.0
var _smashed := false


func _setup_more(opts: Dictionary) -> void:
	match kind:
		"shade":
			max_hp = 4
			speed = 5.4
			hw = 0.22
			h = 1.5
			_init_rig({"style": "hero", "body": Color(0.03, 0.022, 0.04), "head": Color(0.03, 0.022, 0.04),
				"accent": Color(0.42, 0.12, 0.7), "eye": Color(0.85, 0.45, 1.0), "weapon": "katana", "grip_hand": true,
				"scarf": true})
		"monk":
			max_hp = 7
			speed = 2.4
			hw = 0.3
			h = 1.65
			weight = 1.7
			_init_rig({"style": "boss", "size": 1.1, "bulk": 1.25, "body": Color(0.5, 0.2, 0.05),
				"head": Color(0.55, 0.38, 0.27), "accent": Color(0.25, 0.08, 0.04), "eye": Color(1.0, 0.5, 0.15)})
			_build_chain()
		"frost":
			max_hp = int(opts.get("hp", 80))
			speed = 3.8
			hw = 0.34
			h = 1.95
			weight = 6.0
			boss_name = "BUZ KEŞİŞİ"
			_wave_col = ICE
			_init_rig({"style": "hero", "size": 1.3, "body": Color(0.12, 0.24, 0.4), "head": Color(0.88, 0.93, 0.98),
				"accent": Color(0.3, 0.65, 1.0), "eye": Color(0.25, 0.7, 1.0), "scarf": true, "gear": "frost"})
		"storm":
			max_hp = int(opts.get("hp", 90))
			speed = 4.4
			hw = 0.34
			h = 1.95
			weight = 6.0
			boss_name = "FIRTINA EJDERİ"
			_wave_col = BOLT
			_init_rig({"style": "hero", "size": 1.3, "body": Color(0.04, 0.1, 0.11), "head": Color(0.78, 0.62, 0.22),
				"accent": Color(0.1, 0.8, 0.75), "eye": Color(0.45, 1.0, 0.95), "weapon": "spear", "scarf": true, "gear": "storm"})
		"emperor":
			max_hp = int(opts.get("hp", 110))
			speed = 5.0
			hw = 0.34
			h = 2.0
			weight = 7.0
			boss_name = "GÖLGE İMPARATOR"
			_wave_col = SHADOW
			_init_rig({"style": "hero", "size": 1.36, "body": Color(0.02, 0.012, 0.03), "head": Color(0.02, 0.012, 0.03),
				"accent": Color(0.6, 0.08, 0.85), "eye": Color(0.95, 0.35, 1.0), "weapon": "katana", "grip_hand": true,
				"scarf": true, "gear": "emperor"})


func _ninja() -> bool:
	return kind != "monk"


# ---------------------------------------------------------------- hits while vanished

func take_hit(dmg: int, kb: Vector2, info: Dictionary) -> bool:
	if _hidden:
		return false
	return super(dmg, kb, info)


func hurtbox() -> Rect2:
	if _hidden:
		return Rect2(Vector2(-99999.0, -99999.0), Vector2.ZERO)
	return super()


func die(info: Dictionary) -> void:
	_show(true)
	super(info)


func _show(v: bool) -> void:
	_hidden = not v
	rig.set_visible_body(v)


# ---------------------------------------------------------------- AI

func _ai_more(dt: float, pl, to: Vector2, dist: float) -> void:
	var sp := 0.74 if phase2 else 1.0
	_ghost_t -= dt
	match ai:
		"idle":
			vel.x = move_toward(vel.x, 0.0, 20.0 * dt)
			if aggro and not is_boss():
				_go("chase")
		"intro":
			vel.x = 0.0
			if ai_t > 2.4:
				_go("chase")
				cd = 0.5
		"roar":
			vel.x = 0.0
			if ai_t > 0.5 and not _fired:
				_fired = true
				_rage(pl)
			if ai_t > 1.5:
				_go("chase")
				cd = 0.4
		"chase":
			_face_player(to)
			if not pl.alive:
				vel.x = move_toward(vel.x, 0.0, 20.0 * dt)
				return
			var want := _keep_at()
			if dist > want + 0.6:
				vel.x = move_toward(vel.x, facing * speed, 25.0 * dt)
			elif dist < want - 0.8:
				vel.x = move_toward(vel.x, -facing * speed * 0.6, 25.0 * dt)
			else:
				vel.x = move_toward(vel.x, 0.0, 25.0 * dt)
			if cd <= 0.0 and dist < 13.0 and absf(to.y) < 3.5:
				_plan(pl, dist)
				_fired = false
				_go("wind")
				rig.glow(1.0)
				Sfx.play("telegraph", -6.0, 1.0 if is_boss() else 1.3, 0.05)
		"wind":
			vel.x = move_toward(vel.x, 0.0, 24.0 * dt)
			if move_plan != "smash":
				_face_player(to)
			if ai_t > _wind_t * sp:
				rig.glow(0.0)
				_act(pl, sp)
		"strike":
			atk_t += dt
			vel.x = move_toward(vel.x, 0.0, 22.0 * dt)
			if kind == "monk" and atk_name == "smash" and not _smashed and atk_phase() == "active":
				_smashed = true
				var bx := pos.x + facing * 2.5
				stage.shake(0.35)
				stage.fx.dust(Vector3(bx, pos.y, 0), 14, 1.8)
				stage.fx.sparks(Vector3(bx, pos.y + 0.2, 0.2), Color(1.0, 0.8, 0.5), 8)
				Sfx.play("slam", -3.0, 1.1, 0.05)
			if atk_t >= atk_total():
				end_attack()
				_combo_left -= 1
				if _combo_left > 0:
					_face_player(to)
					_melee_next(sp)
				else:
					_go("recover")
		"throw", "cast":
			atk_t += dt
			vel.x = move_toward(vel.x, 0.0, 22.0 * dt)
			if not _fired and atk_t >= _cast_at:
				_fired = true
				_release(pl)
			if _shards > 0 and int(atk_t * 8.0) > int((atk_t - dt) * 8.0):
				_shards -= 1
				stage.drop_debris(self, "ice", 1)
			if atk_t >= atk_total():
				end_attack()
				_go("recover")
		"dash":
			vel.x = facing * _dash_speed
			if _ghost_t <= 0.0:
				_ghost_t = 0.04
				stage.cinema._spawn_ghost(self)
			if kind == "frost" and int(ai_t * 30.0) % 2 == 0:
				stage.fx.sparks(Vector3(pos.x - facing * 0.4, pos.y + 0.05, 0.2), Color(0.8, 0.95, 1.0), 2)
			if kind == "storm" and int(ai_t * 20.0) % 3 == 0:
				stage.fx.sparks(Vector3(pos.x, pos.y + 1.0, 0.3), Color(0.6, 0.95, 1.0), 3)
			if hit_wall != 0 or ai_t > 0.95 or (pos.x - _dash_to) * facing >= 0.0:
				vel.x = facing * 4.0
				end_attack()
				stage.fx.dust(Vector3(pos.x, pos.y, 0), 10, 1.4)
				Sfx.play("land", -6.0, 1.1, 0.1)
				if _dash_left > 0:
					_dash_left -= 1
					_go("dash_turn")
				else:
					_go("recover")
		"dash_turn":
			vel.x = move_toward(vel.x, 0.0, 40.0 * dt)
			if ai_t > 0.18:
				_face_player(to)
				rig.glow(1.0)
			if ai_t > 0.42 * sp:
				rig.glow(0.0)
				_begin_dash(pl)
		"vanish":
			vel.x = 0.0
			if ai_t > 0.38:
				_blink_behind(pl)
				_show(true)
				stage.fx.ink_death(Vector3(pos.x, pos.y + 0.9, 0), 0.6, Color(0.6, 0.2, 0.9))
				Sfx.play("dash", -6.0, 1.4, 0.1)
				_face_player(pl.pos - pos)
				_go("appear")
				rig.glow(1.0)
				Sfx.play("telegraph", -6.0, 1.4, 0.05)
		"appear":
			vel.x = 0.0
			_face_player(to)
			if ai_t > (0.3 if not is_boss() else 0.34) * sp:
				rig.glow(0.0)
				move_plan = "slash"
				_combo_left = 1
				_melee_next(sp)
		"rise":
			vel.x = clampf((_leap_x - pos.x) * 2.5, -12.0, 12.0)
			if vel.y <= 0.0:
				_go("hang")
				Sfx.play("telegraph", -4.0, 1.4, 0.05)
				rig.glow(1.0)
		"hang":
			vel = Vector2(0.0, _gravity * dt)
			_leap_x = clampf(pl.pos.x, stage.arena_x0 + 1.2, stage.arena_x1 - 1.2)
			pos.x = lerpf(pos.x, _leap_x, 1.0 - exp(-dt * 4.0))
			if ai_t > 0.4 * sp:
				_show(true)
				rig.glow(0.0)
				vel.y = -21.0
				_go("dive")
				Sfx.play("dash", -2.0, 0.8, 0.05)
		"dive":
			vel.x = clampf((_leap_x - pos.x) * 3.0, -6.0, 6.0)
			if _ghost_t <= 0.0:
				_ghost_t = 0.05
				stage.cinema._spawn_ghost(self)
			if on_floor:
				start_attack("dive", {"start": 0.0, "active": 0.1, "recover": 0.6 * sp, "box": Rect2(-1.3, 0.0, 2.6, 1.1),
					"dmg": 1, "kb": Vector2(8.0, 8.0), "stop": 0.1})
				stage.shake(0.6)
				stage.spawn_shockwave(self, 1.0, _wave_col)
				stage.spawn_shockwave(self, -1.0, _wave_col)
				stage.fx.dust(Vector3(pos.x, pos.y, 0), 20, 2.2)
				stage.fx.ring(Vector3(pos.x, pos.y + 0.2, 0), Color(_wave_col.r, _wave_col.g, _wave_col.b), 4.0)
				Sfx.play("slam", 0.0, 1.0, 0.05)
				_go("land")
		"land":
			atk_t += dt
			vel.x = move_toward(vel.x, 0.0, 30.0 * dt)
			if atk_t >= atk_total():
				end_attack()
				_go("chase")
				cd = _rng.randf_range(0.4, 0.8) * sp
		"recover":
			vel.x = move_toward(vel.x, 0.0, 18.0 * dt)
			if ai_t > _rec_t * sp:
				_go("chase")
				cd = maxf(cd, _cooldown() * sp)
		_:
			_go("chase")


func _keep_at() -> float:
	match kind:
		"shade":
			return 2.0
		"monk":
			return 2.7
		"storm":
			return 3.0
	return 2.4


func _cooldown() -> float:
	if is_boss():
		return _rng.randf_range(0.3, 0.7)
	return _rng.randf_range(0.9, 1.6)


## Chooses the next move and its wind-up.
func _plan(pl, dist: float) -> void:
	var r := _rng.randf()
	_combo_left = 1
	_dash_left = 0
	match kind:
		"shade":
			if dist < 2.8:
				move_plan = "slash" if r < 0.7 else "vanish"
			elif dist > 4.5:
				move_plan = "star" if r < 0.55 else "vanish"
			else:
				move_plan = ["slash", "star", "vanish"][_rng.randi() % 3]
			_wind_t = {"slash": 0.36, "star": 0.34, "vanish": 0.22}[move_plan]
		"monk":
			move_plan = "sweep" if r < 0.6 else "smash"
			_wind_t = 0.62 if move_plan == "sweep" else 0.78
		"frost":
			if dist < 2.6:
				move_plan = "palm" if r < 0.6 else "slide"
			else:
				move_plan = ["spikes", "spikes", "icicles", "slide"][_rng.randi() % 4]
			_combo_left = (4 if phase2 else 3) if move_plan == "palm" else 1
			_dash_left = 1 if phase2 and move_plan == "slide" else 0
			_wind_t = {"palm": 0.3, "slide": 0.55, "spikes": 0.5, "icicles": 0.5}[move_plan]
		"storm":
			if dist < 3.6:
				move_plan = "thrust" if r < 0.55 else ("spin" if r < 0.8 else "leap")
			else:
				move_plan = ["bolts", "bolts", "spin", "leap"][_rng.randi() % 4]
			_combo_left = (3 if phase2 else 2) if move_plan == "thrust" else 1
			_dash_left = 1 if phase2 and move_plan == "spin" else 0
			_wind_t = {"thrust": 0.36, "spin": 0.55, "bolts": 0.5, "leap": 0.32}[move_plan]
		"emperor":
			var shades := 0
			for e in stage.enemies:
				if e.alive and e.kind == "shade":
					shades += 1
			if dist < 2.8:
				move_plan = "combo" if r < 0.6 else "blink"
			elif shades == 0 and r < 0.22:
				move_plan = "clones"
			else:
				move_plan = ["crescent", "crescent", "blink", "combo"][_rng.randi() % 4]
			_combo_left = (4 if phase2 else 3) if move_plan == "combo" else 1
			_wind_t = {"combo": 0.3, "blink": 0.3, "crescent": 0.42, "clones": 0.5}[move_plan]


func _act(pl, sp: float) -> void:
	match move_plan:
		"slash", "palm", "thrust", "combo", "sweep", "smash":
			_melee_next(sp)
		"star":
			_go("throw")
			_clip = "n_palm"
			_lead = 0.16
			_tail = 0.4
			_cast_at = 0.16
			start_attack("throw", {"start": 0.16, "active": 0.05, "recover": 0.35, "box": Rect2()})
		"crescent":
			_go("throw")
			_clip = "n_slash2"
			_lead = 0.14
			_tail = 0.42
			_cast_at = 0.16
			start_attack("throw", {"start": 0.16, "active": 0.06, "recover": 0.45, "box": Rect2()})
			Sfx.play("swing", -2.0, 1.1, 0.1)
		"spikes", "icicles", "bolts", "clones":
			_go("cast")
			_clip = "n_palm" if move_plan == "spikes" else "n_up_slash"
			_lead = 0.2
			_tail = 0.5
			_cast_at = 0.22
			start_attack("cast", {"start": 0.22, "active": 0.1, "recover": 0.75 if move_plan != "clones" else 0.5, "box": Rect2()})
		"slide", "spin":
			_dash_speed = 17.0 if move_plan == "slide" else 19.0
			_dash_clip = "n_dash" if move_plan == "slide" else "n_flip"
			_begin_dash(pl)
		"vanish", "blink":
			_go("vanish")
			stage.fx.ink_death(Vector3(pos.x, pos.y + 0.9, 0), 0.7 if not is_boss() else 1.1, Color(0.6, 0.2, 0.9))
			Sfx.play("dash", -4.0, 0.9, 0.1)
			_show(false)
			if move_plan == "blink":
				# straight up into the dark, then down onto the hero
				_go("rise")
				_leap_x = clampf(pl.pos.x, stage.arena_x0 + 1.2, stage.arena_x1 - 1.2)
				vel.y = 20.0
				on_floor = false
		"leap":
			_go("rise")
			_leap_x = clampf(pl.pos.x, stage.arena_x0 + 1.2, stage.arena_x1 - 1.2)
			vel.y = 19.0
			on_floor = false
			Sfx.play("jump", -2.0, 0.8, 0.05)


## Starts one blow of a melee move (combos call it again for each blow).
func _melee_next(sp: float) -> void:
	_go("strike")
	var d := {}
	match move_plan:
		"slash":
			_clip = "n_slash1" if kind == "shade" else "n_slash3"
			d = {"start": 0.14, "active": 0.1, "recover": 0.38, "box": Rect2(0.1, 0.3, 1.6, 1.2), "dmg": 1,
				"kb": Vector2(7.0, 4.5), "stop": 0.07}
			vel.x = facing * 7.0
		"palm":
			_clip = "n_palm"
			d = {"start": 0.18 * sp, "active": 0.1, "recover": 0.2, "box": Rect2(0.1, 0.6, 1.9, 1.1), "dmg": 1,
				"kb": Vector2(8.0, 5.0), "stop": 0.08}
			vel.x = facing * 6.0
		"thrust":
			_clip = "n_slash1" if _combo_left % 2 == 1 else "n_slash2"
			d = {"start": 0.3 * sp, "active": 0.12, "recover": 0.3, "box": Rect2(0.2, 0.6, 3.0, 0.8), "dmg": 1,
				"kb": Vector2(9.0, 4.0), "stop": 0.08}
			vel.x = facing * 8.0
		"combo":
			_clip = ["n_slash3", "n_slash1", "n_slash2"][_combo_left % 3]
			d = {"start": 0.2 * sp, "active": 0.1, "recover": 0.18, "box": Rect2(0.1, 0.35, 2.1, 1.5), "dmg": 1,
				"kb": Vector2(8.0, 5.0), "stop": 0.08}
			vel.x = facing * 6.5
		"sweep":
			d = {"start": 0.06, "active": 0.16, "recover": 0.7, "box": Rect2(0.3, 0.1, 3.1, 0.85), "dmg": 1,
				"kb": Vector2(8.0, 4.0), "stop": 0.08}
			Sfx.play("swing", -1.0, 0.6, 0.1)
		"smash":
			_smashed = false
			d = {"start": 0.1, "active": 0.12, "recover": 0.85, "box": Rect2(1.5, 0.0, 1.9, 1.6), "dmg": 1,
				"kb": Vector2(7.0, 8.0), "stop": 0.1}
			Sfx.play("swing", -1.0, 0.5, 0.1)
	_lead = minf(0.12, float(d["start"]))
	_tail = 0.4
	start_attack(move_plan if move_plan != "combo" else "slash", d)
	if _ninja():
		Sfx.play("swing", -2.0, 1.0 if is_boss() else 1.25, 0.1)


func _begin_dash(pl) -> void:
	_go("dash")
	var far := clampf(pl.pos.x + facing * 3.2, stage.arena_x0 + 1.0, stage.arena_x1 - 1.0)
	if absf(far - pos.x) < 5.0:
		far = clampf(pos.x + facing * 5.5, stage.arena_x0 + 1.0, stage.arena_x1 - 1.0)
	_dash_to = far
	start_attack("dash", {"start": 0.0, "active": 0.95, "recover": 0.0, "box": Rect2(-0.4, 0.1, 1.7, 1.5),
		"dmg": 1, "kb": Vector2(9.0, 5.0), "stop": 0.08})
	stage.fx.dash_burst(Vector3(pos.x, pos.y + 0.9, 0), facing)
	Sfx.play("dash", 0.0, 0.9, 0.05)


## The cast or throw lets go.
func _release(pl) -> void:
	var gy := pos.y
	match move_plan:
		"star":
			var from := pos + Vector2(facing * 0.6, 1.1)
			stage.spawn_shuriken(from, pl.center())
		"crescent":
			stage.spawn_blades(self, pl.center(), Color(0.7, 0.2, 1.0, 0.9))
		"spikes":
			stage.shake(0.25)
			Sfx.play("slam", -6.0, 1.4, 0.05)
			_spike_line(facing, 7 if phase2 else 6, gy)
			if phase2:
				_spike_line(-facing, 4, gy)
		"icicles":
			Sfx.play("roar", -10.0, 1.6, 0.05)
			stage.drop_debris(self, "ice", 3)
			_shards = 4 if phase2 else 2
		"bolts":
			var n := 5 if phase2 else 3
			var xs: Array = [clampf(pl.pos.x, stage.arena_x0 + 1.0, stage.arena_x1 - 1.0)]
			for i in n - 1:
				xs.append(_rng.randf_range(stage.arena_x0 + 1.0, stage.arena_x1 - 1.0) if stage.arena_x0 > -INF else pl.pos.x + _rng.randf_range(-6.0, 6.0))
			for i in xs.size():
				var gb: float = world.ground_below(xs[i], pos.y + 6.0)
				stage.spawn_zone(xs[i], gb, 1.0, 14.0, 0.75 + float(i) * 0.2, 0.22, "bolt", BOLT)
			Sfx.play("roar", -8.0, 1.3, 0.05)
		"clones":
			for s in [-1.0, 1.0]:
				var x := clampf(pos.x + s * 3.0, stage.arena_x0 + 1.0, stage.arena_x1 - 1.0)
				var c = stage.spawn_enemy("shade", Vector2(x, world.ground_below(x, pos.y + 2.0)), true)
				c.aggro = true
				c.max_hp = 2
				c.hp = 2
			Sfx.play("gong", -6.0, 1.4, 0.05)


func _spike_line(dir: float, n: int, gy: float) -> void:
	for i in n:
		var x := pos.x + dir * (1.4 + float(i) * 1.25)
		if stage.arena_x0 > -INF and (x < stage.arena_x0 + 0.4 or x > stage.arena_x1 - 0.4):
			break
		var gb: float = world.ground_below(x, gy + 1.5)
		if absf(gb - gy) > 1.2:
			break
		stage.spawn_zone(x, gb, 1.0, 1.8, 0.22 + float(i) * 0.09, 0.42, "ice", ICE)


## The second phase begins with a show of power.
func _rage(pl) -> void:
	match kind:
		"frost":
			stage.fx.ring(Vector3(pos.x, pos.y + 1.0, 0), Color(0.6, 0.9, 1.0), 8.0)
			_spike_line(1.0, 5, pos.y)
			_spike_line(-1.0, 5, pos.y)
			stage.drop_debris(self, "ice", 4)
		"storm":
			for i in 6:
				var x := lerpf(stage.arena_x0 + 2.0, stage.arena_x1 - 2.0, (float(i) + 0.5) / 6.0)
				stage.spawn_zone(x, world.ground_below(x, pos.y + 6.0), 1.0, 14.0, 0.8 + float(i % 3) * 0.3, 0.22, "bolt", BOLT)
		"emperor":
			stage.set_eclipse(1.0)
			move_plan = "clones"
			_release(pl)
			for i in 5:
				var x := lerpf(stage.arena_x0 + 2.0, stage.arena_x1 - 2.0, (float(i) + 0.5) / 5.0)
				stage.spawn_zone(x, world.ground_below(x, pos.y + 6.0), 1.2, 6.0, 0.9 + float(i % 2) * 0.35, 0.3, "shadow", SHADOW)


## Steps out of the smoke behind the hero (or in front, if there is no floor behind).
func _blink_behind(pl) -> void:
	for side in [-pl.facing, pl.facing]:
		var x: float = pl.pos.x + float(side) * 1.7
		if stage.arena_x0 > -INF:
			x = clampf(x, stage.arena_x0 + 0.8, stage.arena_x1 - 0.8)
		var gb: float = world.ground_below(x, pl.pos.y + 1.5)
		if gb != -INF and absf(gb - pl.pos.y) < 1.6 and world.solids_in(Rect2(x - hw, gb + 0.05, hw * 2.0, h)).is_empty():
			pos = Vector2(x, gb)
			vel = Vector2.ZERO
			return


func _contact_more() -> Rect2:
	if ai == "dive" and vel.y < -2.0:
		return rect().grow(-0.05)
	return Rect2()


# ---------------------------------------------------------------- looks

func _animate(dt: float) -> void:
	super(dt)
	if kind == "monk":
		_tick_chain(dt)


func _pose_more(dt: float) -> Dictionary:
	if kind == "monk":
		return _monk_pose(dt)
	_ninja_anim()
	return {}


func _ninja_anim() -> void:
	var spd := absf(vel.x)
	match ai:
		"wind":
			var k := clampf(ai_t / maxf(0.01, _wind_t), 0.0, 1.0)
			var c := _wind_clip()
			rig.drive(c, lerpf(0.0, maxf(0.0, RigScript.clip_hit(c) - _lead), k * k), 0.12)
			rig.lean_add = sin(anim_t * 55.0) * 1.5 * k
		"strike", "throw", "cast":
			drive_strike(_clip, _lead, _tail)
		"dash":
			if _dash_clip == "n_flip":
				rig.drive("n_flip", fmod(ai_t * 1.8, RigScript.clip_len("n_flip")), 0.06)
			else:
				rig.play("n_dash", 0.08)
		"dash_turn":
			rig.play("n_skid", 0.08)
		"rise":
			rig.drive("n_flip_b" if move_plan == "blink" else "n_air", 0.15, 0.12)
		"hang":
			rig.drive("n_air", 0.45, 0.15)
		"dive":
			rig.drive("n_pogo", RigScript.clip_hit("n_pogo"), 0.08)
		"land":
			rig.drive("n_land", clampf(atk_t / 0.6, 0.0, 1.0) * RigScript.clip_len("n_land"), 0.08)
		"intro":
			if ai_t < 1.2:
				rig.play("n_idle", 0.2)
			else:
				rig.drive("n_slash3", minf((ai_t - 1.2) * 0.8, RigScript.clip_len("n_slash3")), 0.12)
		"roar":
			rig.drive("n_up_slash", RigScript.clip_hit("n_up_slash"), 0.15)
		"vanish", "appear":
			rig.play("n_guard", 0.1)
		_:
			if not on_floor:
				rig.drive("n_air", clampf(0.5 - vel.y / 22.0, 0.0, 1.0), 0.12)
			elif spd > 3.0:
				rig.play("n_run", 0.15, clampf(spd / 7.0, 0.7, 1.3))
			elif spd > 0.4:
				rig.play("n_walk", 0.18, clampf(spd / 2.5, 0.7, 1.6))
			else:
				rig.play("n_idle", 0.2, _idle_speed)


func _wind_clip() -> String:
	match move_plan:
		"star":
			return "n_palm"
		"crescent":
			return "n_slash2"
		"palm", "spikes":
			return "n_palm"
		"icicles", "bolts", "clones":
			return "n_up_slash"
		"thrust":
			return "n_slash1"
		"slash", "combo":
			return "n_slash3" if kind != "shade" else "n_slash1"
	return "n_guard"


func _monk_idle() -> Dictionary:
	var b := sin(anim_t * 1.8)
	return Poses.P({"lean": 10.0 + b, "head": -6.0, "ua_f": 30.0, "la_f": 70.0, "ua_b": 20.0, "la_b": 90.0,
		"th_f": 30.0, "sh_f": -40.0 - b * 2.0, "th_b": -26.0, "sh_b": -14.0, "hip_y": -0.1 + b * 0.01, "twist": -20.0})


func _monk_pose(dt: float) -> Dictionary:
	var idle := _monk_idle()
	match ai:
		"wind":
			var k := Poses._ease(clampf(ai_t / _wind_t, 0.0, 1.0))
			var w: Dictionary
			if move_plan == "sweep":
				w = Poses.P({"lean": -4.0, "head": -10.0, "ua_f": 120.0, "la_f": 20.0, "ua_b": 40.0, "la_b": 80.0,
					"th_f": 36.0, "sh_f": -50.0, "th_b": -30.0, "sh_b": -14.0, "hip_y": -0.16, "twist": -45.0})
			else:
				w = Poses.P({"lean": -12.0, "head": -20.0, "ua_f": 172.0, "la_f": 10.0, "ua_b": 150.0, "la_b": 20.0,
					"th_f": 24.0, "sh_f": -20.0, "th_b": -20.0, "sh_b": -8.0, "hip_y": 0.0})
			var d := Poses.mix(idle, w, k)
			d["lean"] = float(d["lean"]) + sin(anim_t * 55.0) * 1.5 * k
			return d
		"strike":
			var hit: Dictionary
			if move_plan == "sweep":
				hit = Poses.P({"lean": 18.0, "head": -6.0, "ua_f": 80.0, "la_f": 0.0, "ua_b": -30.0, "la_b": 40.0,
					"th_f": 44.0, "sh_f": -50.0, "th_b": -36.0, "sh_b": -8.0, "hip_y": -0.2, "twist": 50.0})
			else:
				hit = Poses.P({"lean": 40.0, "head": -16.0, "ua_f": 55.0, "la_f": 0.0, "ua_b": 50.0, "la_b": 10.0,
					"th_f": 56.0, "sh_f": -80.0, "th_b": -40.0, "sh_b": -24.0, "hip_y": -0.36})
			return _strike_pose(hit, idle)
		"recover":
			return Poses.mix(Poses.P({"lean": 24.0, "ua_f": 60.0, "la_f": 10.0, "th_f": 44.0, "sh_f": -50.0, "th_b": -36.0,
				"sh_b": -10.0, "hip_y": -0.22}), idle, Poses._ease(clampf(ai_t / 0.5, 0.0, 1.0)))
	if absf(vel.x) > 0.4:
		_step += dt * (5.0 + absf(vel.x) * 1.2)
		var s := Poses.stalk(_step, clampf(absf(vel.x) / 7.0, 0.25, 0.7))
		s["ua_f"] = 40.0
		s["la_f"] = 70.0
		return s
	return idle


## An iron ball on a chain of links that hangs, whirls and flies from the monk's hand.
func _build_chain() -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.2, 0.2, 0.22)
	iron.metallic = 0.85
	iron.roughness = 0.35
	iron.rim_enabled = true
	iron.rim = 0.6
	_ball = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.26
	sm.height = 0.52
	sm.radial_segments = 12
	sm.rings = 6
	_ball.mesh = sm
	_ball.material_override = iron
	_ball.top_level = true
	add_child(_ball)
	# a few studs make the spin readable
	var stud := SphereMesh.new()
	stud.radius = 0.07
	stud.height = 0.14
	for i in 6:
		var st := MeshInstance3D.new()
		st.mesh = stud
		st.material_override = iron
		var a := float(i) / 6.0 * TAU
		st.position = Vector3(cos(a), sin(a), 0.0) * 0.25 if i < 4 else Vector3(0, 0, 0.25 if i == 4 else -0.25)
		_ball.add_child(st)
	var lm := SphereMesh.new()
	lm.radius = 0.04
	lm.height = 0.08
	lm.radial_segments = 6
	lm.rings = 3
	for i in 9:
		var l := MeshInstance3D.new()
		l.mesh = lm
		l.material_override = iron
		l.top_level = true
		add_child(l)
		_links.append(l)
	_ball_at = global_position + Vector3(0.4, 0.3, 0)


func _tick_chain(dt: float) -> void:
	if _ball == null:
		return
	var hand: Vector3 = rig.end_pos("hand_f")
	var want: Vector3
	var follow := 14.0
	var f := facing
	_spin += dt * 6.0
	if not alive:
		want = Vector3(hand.x, pos.y + 0.26, 0.2)
		follow = 6.0
		_ball.visible = dead_t < 1.3
		for l in _links:
			l.visible = _ball.visible
	elif ai == "wind":
		# whirling: faster and wider as the blow gathers
		_spin += dt * (6.0 + ai_t * 22.0)
		var r := 0.9 + ai_t * 0.3
		if move_plan == "sweep":
			want = hand + Vector3(cos(_spin) * r, 0.1, sin(_spin) * r)
		else:
			want = hand + Vector3(cos(_spin) * r * 0.8, 0.5 + sin(_spin) * r * 0.8, 0.0)
		follow = 30.0
	elif ai == "strike" and attacking():
		var st: float = atk["start"]
		var ac: float = atk["active"]
		var k := clampf((atk_t - st * 0.3) / (st * 0.7 + ac), 0.0, 1.0)
		if move_plan == "sweep":
			want = Vector3(pos.x + f * lerpf(-0.6, 3.2, k), pos.y + 0.5, lerpf(-1.0, 0.0, k))
		else:
			var a := lerpf(PI * 0.6, -0.05, k * k)
			want = Vector3(pos.x + f * (0.6 + cos(a) * 2.0), pos.y + 0.26 + maxf(0.0, sin(a)) * 2.4, 0.0)
		if atk_phase() == "recover":
			var kr := clampf((atk_t - st - ac) / float(atk["recover"]), 0.0, 1.0)
			want = want.lerp(hand + Vector3(f * 0.2, -0.7, 0.0), Poses._ease(clampf(kr * 1.4 - 0.3, 0.0, 1.0)))
			follow = 8.0
		else:
			follow = 60.0
	else:
		want = hand + Vector3(sin(anim_t * 2.0) * 0.1, -0.72, 0.12)
		want.y = maxf(want.y, pos.y + 0.26)
	_ball_at = _ball_at.lerp(want, 1.0 - exp(-dt * follow))
	_ball.global_position = _ball_at
	_ball.rotation.z = -_spin * f
	var n := _links.size()
	for i in n:
		var t := (float(i) + 1.0) / float(n + 1)
		var p := hand.lerp(_ball_at, t)
		var slack := clampf(1.3 - hand.distance_to(_ball_at) / 2.4, 0.0, 1.0)
		p.y -= sin(t * PI) * 0.35 * slack
		_links[i].global_position = p

extends "res://scripts/fighter.gd"
## The hero. Agile movement (variable jump, apex hang, double jump with a somersault, wall
## slide / wall jump, ground and air dash) and kung fu attacks: a three-hit combo, rising palm,
## flying kick, a diving pogo kick that bounces off enemies and thorns, a chi palm wave and a
## meditation heal that spends a full chi meter.

const RUN := 8.2
const ACC_G := 85.0
const DEC_G := 100.0
const ACC_A := 70.0
const DEC_A := 38.0
const GRAV := 44.0
const FALL_MULT := 1.25
const CUT_MULT := 2.6
const APEX_MULT := 0.55
const JUMP_V := 14.5
const DJUMP_V := 12.8
const MAX_FALL := 22.0
const FAST_FALL := 27.0
const WALL_SLIDE := 3.2
const WALL_JUMP := Vector2(8.0, 14.0)
const WALL_LOCK := 0.16
const COYOTE := 0.1
const BUFFER := 0.13
const DASH_V := 20.0
const DASH_T := 0.16
const DASH_CD := 0.32
const POGO_V := 13.8
const CHI_MAX := 9
const CHI_PALM := 3
const HEAL_T := 0.95
const FLIP_T := 0.5
const FLIPS := ["front", "front", "twist"]

## Attacks played from motion capture: clip, wind-up taken from before the impact (s),
## follow-through kept after it (s).
const STRIKE_CLIPS := {"jab": ["n_slash1", 0.08, 0.42], "cross": ["n_slash2", 0.14, 0.42],
	"kick": ["n_slash3", 0.3, 0.5], "air": ["n_air_slash", 0.08, 0.26], "up": ["n_up_slash", 0.12, 0.36],
	"airup": ["n_up_slash", 0.12, 0.3], "pogo": ["n_pogo", 0.06, 0.3], "palm": ["n_palm", 0.2, 0.42],
	"star": ["n_palm", 0.1, 0.3], "dive": ["n_pogo", 0.06, 0.3], "dive_land": ["n_slash3", 0.06, 0.4]}
const FLIP_CLIPS := {"front": "n_flip", "twist": "n_flip_b", "tornado": "n_flip"}
const IDLE_CLIP := "n_idle"

const ATTACKS := {
	"jab": {"start": 0.05, "active": 0.07, "recover": 0.17, "box": Rect2(0.1, 0.7, 1.4, 0.85), "dmg": 1,
		"kb": Vector2(3.5, 2.0), "stop": 0.05, "lunge": 2.6, "next": "cross", "fx": "slash_h"},
	"cross": {"start": 0.05, "active": 0.07, "recover": 0.18, "box": Rect2(0.1, 0.7, 1.45, 0.9), "dmg": 1,
		"kb": Vector2(4.0, 2.0), "stop": 0.05, "lunge": 3.0, "next": "kick", "fx": "slash_h2"},
	"kick": {"start": 0.09, "active": 0.09, "recover": 0.28, "box": Rect2(0.05, 0.6, 1.45, 0.75), "dmg": 2,
		"kb": Vector2(9.0, 4.5), "stop": 0.09, "lunge": 3.6, "next": "", "fx": "slash_big", "heavy": true},
	"up": {"start": 0.07, "active": 0.1, "recover": 0.2, "box": Rect2(-0.6, 1.2, 1.3, 1.6), "dmg": 1,
		"kb": Vector2(1.5, 9.0), "stop": 0.06, "lunge": 0.0, "next": "", "fx": "slash_up"},
	"air": {"start": 0.05, "active": 0.12, "recover": 0.14, "box": Rect2(0.05, 0.35, 1.35, 0.75), "dmg": 1,
		"kb": Vector2(5.0, 3.0), "stop": 0.05, "lunge": 0.0, "next": "", "fx": "slash_h", "air": true},
	"airup": {"start": 0.05, "active": 0.1, "recover": 0.14, "box": Rect2(-0.6, 1.1, 1.3, 1.5), "dmg": 1,
		"kb": Vector2(1.0, 8.0), "stop": 0.05, "lunge": 0.0, "next": "", "fx": "slash_up", "air": true},
	"pogo": {"start": 0.04, "active": 0.34, "recover": 0.1, "box": Rect2(-0.15, -0.7, 1.15, 1.0), "dmg": 1,
		"kb": Vector2(2.0, -6.0), "stop": 0.05, "lunge": 0.0, "next": "", "fx": "slash_down", "air": true, "pogo": true},
	"palm": {"start": 0.17, "active": 0.08, "recover": 0.28, "box": Rect2(0.1, 0.7, 1.0, 0.8), "dmg": 2,
		"kb": Vector2(8.0, 3.0), "stop": 0.08, "lunge": 0.0, "next": "", "fx": "", "palm": true},
	# moves learnt in the Dojo
	"star": {"start": 0.06, "active": 0.02, "recover": 0.2, "box": Rect2(), "dmg": 0,
		"kb": Vector2.ZERO, "stop": 0.0, "lunge": 0.0, "next": "", "fx": "", "air": true},
	"dive": {"start": 0.0, "active": 1.4, "recover": 0.0, "box": Rect2(-0.3, -0.2, 1.5, 1.3), "dmg": 2,
		"kb": Vector2(7.0, 6.0), "stop": 0.06, "lunge": 0.0, "next": "", "fx": "", "air": true, "heavy": true},
	"dive_land": {"start": 0.0, "active": 0.08, "recover": 0.26, "box": Rect2(-1.3, 0.0, 2.6, 1.0), "dmg": 1,
		"kb": Vector2(6.0, 8.0), "stop": 0.06, "lunge": 0.0, "next": "", "fx": "", "heavy": true},
}
const WALLRUN_T := 0.42
const WALLRUN_V := 9.5
const DIVE_V := Vector2(13.0, -19.0)

var chi := 0
var air_jumps := 1
var air_dash := true
var controls := true

var _coyote := 0.0
var _buffer := 0.0
var _atk_buffer := 0.0
var _jumping := false
var _wall_lock := 0.0
var _wall_coyote := 0.0
var _last_wall := 0
var _dash_t := 0.0
var _dash_cd := 0.0
var _dash_dir := 1.0
var _flip_t := 0.0
var _land_t := 0.0
var _land_k := 0.0
var _run_ph := 0.0
var _step_side := 0
var _heal_t := 0.0
var _chi_hold := 0.0
var _prev := {}
var _safe_t := 0.0
var last_safe := Vector2.ZERO
var sliding := false
var _recoil_t := 0.0
var _flip_kind := "front"
var _flip_len := FLIP_T
var _air_t := 0.0  # seconds since leaving the ground
var _air_run := 0.0  # how much the jump is a running leap
var _land_hero := false
var dash_age := 9.0
var _was_heal := false
var _wallrun := 0.0  # wall running time left before landing again
var wallrunning := false
var _wr_tilt := 0.0
## Duel: inputs come as bits each step (-1 = read the local controls), a seeded random
## source (so both phones flip the same way), and the costume to wear.
var net_in := -1
var rng: RandomNumberGenerator = null
var look := {}
const IN_BITS := {"left": 1, "right": 2, "up": 4, "down": 8, "jump": 16, "attack": 32, "dash": 64, "chi": 128}


func _ready() -> void:
	team = 0
	max_hp = Meta.max_hp()
	hp = max_hp
	hw = 0.21
	h = 1.55
	# the costume chosen in the Dojo: mask and eye colours, scarf colour
	var mk: Dictionary = Meta.mask()
	if look.is_empty():
		look = {"head": mk["col"], "eye": mk["eye"], "scarf": Meta.scarf_color()}
	var opts := {"style": "hero", "body": Color(0.022, 0.022, 0.028), "head": look["head"], "eye": look["eye"],
		"accent": look["scarf"], "scarf": true, "weapon": "katana", "grip_hand": true}
	if rng == null:
		opts["belt"] = Meta.belt()["col"]
	_init_rig(opts)
	last_safe = pos


## A move learnt in the Dojo. Off in duels, where both sides must play by the same rules.
func knows(id: String) -> bool:
	return rng == null and Meta.level(id) > 0


func spawn_at(p: Vector2) -> void:
	pos = p
	vel = Vector2.ZERO
	alive = true
	hp = max_hp
	chi = Meta.start_chi() if rng == null else 3
	invuln = 0.6
	stun = 0.0
	end_attack()
	set_state("move")
	last_safe = p
	position = Vector3(pos.x, pos.y, 0)
	rig.snap_pose(Poses.idle(0.0))
	rig.reset_scarf()
	rig.set_visible_body(true)


# ---------------------------------------------------------------- input helpers

func _down(a: String) -> bool:
	return controls and _raw(a)


func _raw(a: String) -> bool:
	if net_in >= 0:
		return (net_in & int(IN_BITS[a])) != 0
	return Input.is_action_pressed(a)


## The local controls packed into bits, for sending.
static func sample_bits() -> int:
	var b := 0
	for a in IN_BITS:
		if Input.is_action_pressed(a):
			b |= int(IN_BITS[a])
	return b


func _edge(a: String) -> bool:
	var now := controls and _raw(a)
	var was: bool = _prev.get(a, false)
	_prev[a] = now
	return now and not was


func _axis() -> float:
	var x := 0.0
	if _down("left"):
		x -= 1.0
	if _down("right"):
		x += 1.0
	return x


func any_input() -> bool:
	return absf(_axis()) > 0.0 or _down("jump") or _down("attack") or _down("dash")


# ---------------------------------------------------------------- tick

func tick(dt: float) -> void:
	state_t += dt
	anim_t += dt
	invuln = maxf(0.0, invuln - dt)
	drop_t = maxf(0.0, drop_t - dt)
	_dash_cd = maxf(0.0, _dash_cd - dt)
	_wall_lock = maxf(0.0, _wall_lock - dt)
	_recoil_t = maxf(0.0, _recoil_t - dt)
	dash_age += dt
	var e_jump := _edge("jump")
	var e_atk := _edge("attack")
	var e_dash := _edge("dash")
	var e_chi := _edge("chi")
	var chi_held := _down("chi")
	if e_jump:
		_buffer = BUFFER
	else:
		_buffer = maxf(0.0, _buffer - dt)
	if e_atk:
		_atk_buffer = 0.14
	else:
		_atk_buffer = maxf(0.0, _atk_buffer - dt)

	if not alive:
		vel.x = move_toward(vel.x, 0.0, 20.0 * dt)
		vel.y = maxf(vel.y - GRAV * dt, -MAX_FALL)
		move(dt)
		_animate(dt)
		return

	match state:
		"hurt":
			stun -= dt
			vel.y = maxf(vel.y - GRAV * dt, -MAX_FALL)
			vel.x = move_toward(vel.x, 0.0, 14.0 * dt)
			move(dt)
			if stun <= 0.0:
				set_state("move")
		"heal":
			_tick_heal(dt, chi_held)
			move(dt)
		"dash":
			_tick_dash(dt, e_atk)
		"dive":
			_tick_dive(dt)
		_:
			_tick_move(dt, e_dash, e_chi, chi_held)
	# the meditation gets a calm close-up
	var healing := state == "heal"
	if healing != _was_heal:
		_was_heal = healing
		if healing:
			stage.cinema.heal_cam(self)
		else:
			stage.cinema.release()
	_track_safe(dt)
	_animate(dt)


func _tick_move(dt: float, e_dash: bool, e_chi: bool, chi_held: bool) -> void:
	var ax := _axis()
	var up := _down("up")
	var dn := _down("down")
	var in_atk := attacking()
	if in_atk:
		atk_t += dt
		if atk_phase() == "recover" and _atk_buffer > 0.0 and String(atk.get("next", "")) != "" and on_floor:
			_atk_buffer = 0.0
			_begin_attack(String(atk["next"]))
		elif atk_t >= atk_total():
			end_attack()
		in_atk = attacking()

	# --- horizontal
	var ground_atk := in_atk and not bool(atk.get("air", false)) and on_floor
	var target := ax * RUN
	var accel := 0.0
	if ground_atk:
		target = 0.0
		accel = 40.0
	elif on_floor:
		accel = ACC_G if ax != 0.0 else DEC_G
		if ax != 0.0 and signf(vel.x) != ax and absf(vel.x) > 2.0:
			accel *= 1.7
	else:
		accel = ACC_A if ax != 0.0 else DEC_A
		if _wall_lock > 0.0 and ax != 0.0 and signf(vel.x) != ax:
			accel *= 0.2
	if _recoil_t <= 0.0:
		vel.x = move_toward(vel.x, target, accel * dt)

	# facing
	if not in_atk and ax != 0.0 and _wall_lock <= 0.0:
		facing = ax

	# --- vertical
	var g := GRAV
	if vel.y < 0.0:
		g *= FALL_MULT
	elif not _down("jump") or not _jumping:
		g *= CUT_MULT
	if absf(vel.y) < 2.2 and _down("jump") and _jumping:
		g *= APEX_MULT
	vel.y -= g * dt
	var max_fall := FAST_FALL if dn and not on_floor else MAX_FALL
	sliding = false
	if wall_dir != 0 and not on_floor and vel.y < 0.0 and ax == float(wall_dir) and not in_atk:
		max_fall = WALL_SLIDE
		sliding = true
		facing = -float(wall_dir)
	vel.y = maxf(vel.y, -max_fall)
	# wall run: pressing into a wall in the air runs up it for a moment
	wallrunning = false
	if on_floor:
		_wallrun = WALLRUN_T
	elif wall_dir != 0 and ax == float(wall_dir) and _wallrun > 0.0 and vel.y > -6.0 and not in_atk and knows("wallrun"):
		_wallrun -= dt
		vel.y = WALLRUN_V
		wallrunning = true
		sliding = false
		facing = float(wall_dir)
		if int(_wallrun * 30.0) % 3 == 0:
			stage.fx.dust(Vector3(pos.x + float(wall_dir) * hw, pos.y + 0.2, 0), 1, 0.6)
		if _wallrun <= 0.0:
			# kicks off the top of the run
			vel.y = 6.0
	if vel.y <= 0.0 and not wallrunning:
		_jumping = false

	# timers
	if on_floor:
		_coyote = COYOTE
		air_jumps = 1
		air_dash = true
	else:
		_coyote = maxf(0.0, _coyote - dt)
	if wall_dir != 0 and not on_floor:
		_wall_coyote = 0.1
		_last_wall = wall_dir
		air_dash = true
	else:
		_wall_coyote = maxf(0.0, _wall_coyote - dt)

	# drop through bamboo platforms
	if on_floor and on_oneway and dn and _buffer > 0.0:
		_buffer = 0.0
		drop_t = 0.25
		on_floor = false
		pos.y -= 0.05

	# --- jumps
	if _buffer > 0.0 and (not in_atk or bool(atk.get("air", false)) or atk_phase() == "recover"):
		if on_floor or _coyote > 0.0:
			_jump(JUMP_V)
		elif _wall_coyote > 0.0:
			_wall_jump(_last_wall)
		elif air_jumps > 0:
			air_jumps -= 1
			_jump(DJUMP_V)
			if stage.cinema.flip_cam(self, stage.enemy_near(pos, 8.0)):
				_flip_kind = "tornado"
			else:
				_flip_kind = FLIPS[(rng.randi() if rng != null else randi()) % FLIPS.size()]
			_flip_len = FLIP_T * (1.35 if _flip_kind == "tornado" else (1.15 if _flip_kind == "twist" else 1.0))
			_flip_t = _flip_len
			Sfx.play("djump", -4.0)
			stage.fx.ring(Vector3(pos.x, pos.y + 0.2, 0), Color(1, 1, 1, 0.8), 0.9)

	# --- attacks
	if _atk_buffer > 0.0 and not in_atk:
		_atk_buffer = 0.0
		if not on_floor and dn:
			_begin_attack("pogo")
		elif up:
			_begin_attack("airup" if not on_floor else "up")
		elif not on_floor:
			_begin_attack("air")
		else:
			_begin_attack("jab")
	in_atk = attacking()

	# --- dash
	if e_dash and not on_floor and dn and knows("dive") and (not in_atk or atk_phase() == "recover"):
		end_attack()
		_start_dive()
		return
	if e_dash and _dash_cd <= 0.0 and (on_floor or air_dash) and (not in_atk or atk_phase() == "recover"):
		end_attack()
		_start_dash(ax)
		return

	# --- chi: tap for the palm wave, hold on the ground to heal
	if e_chi:
		_chi_hold = 0.001
	if chi_held and _chi_hold > 0.0:
		_chi_hold += dt
		if _chi_hold > 0.24 and on_floor and not in_atk and chi >= CHI_MAX and hp < max_hp:
			_chi_hold = 0.0
			set_state("heal")
			if rng == null:
				Meta.track("heals")
			_heal_t = 0.0
			vel.x = 0.0
			Sfx.play("chi", -2.0)
			return
	elif _chi_hold > 0.0:
		# released quickly: chi palm wave (in the air, shuriken once learnt)
		if _chi_hold <= 0.24 and not in_atk:
			if not on_floor and knows("star"):
				_throw_stars()
			else:
				_try_palm()
		_chi_hold = 0.0

	var was_air := not on_floor
	move(dt)
	if was_air and on_floor:
		_flip_t = 0.0
	# pogo keeps falling fast
	if in_atk and bool(atk.get("pogo", false)) and on_floor:
		end_attack()
	_check_hazard()


func _jump(v: float) -> void:
	vel.y = v
	_jumping = true
	_buffer = 0.0
	_coyote = 0.0
	on_floor = false
	if attacking() and not bool(atk.get("air", false)):
		end_attack()
	Sfx.play("jump", -6.0, 1.0, 0.08)
	stage.fx.dust(Vector3(pos.x, pos.y, 0), 5, 1.0)


func _wall_jump(dir: int) -> void:
	vel = Vector2(-float(dir) * WALL_JUMP.x, WALL_JUMP.y)
	facing = -float(dir)
	_jumping = true
	_buffer = 0.0
	_wall_coyote = 0.0
	_wall_lock = WALL_LOCK
	air_jumps = 1
	Sfx.play("jump", -5.0, 1.1, 0.08)
	stage.fx.dust(Vector3(pos.x + float(dir) * hw, pos.y + 0.8, 0), 6, 0.8)


func _start_dash(ax: float) -> void:
	set_state("dash")
	_dash_dir = ax if ax != 0.0 else facing
	facing = _dash_dir
	_dash_t = DASH_T
	_dash_cd = DASH_CD
	if not on_floor:
		air_dash = false
	vel = Vector2(_dash_dir * DASH_V, 0.0)
	invuln = maxf(invuln, 0.16)
	dash_age = 0.0
	stage.cinema.kick_fov(3.5)
	Sfx.play("dash", -3.0, 1.0, 0.06)
	stage.fx.dash_burst(Vector3(pos.x, pos.y + 0.8, 0), _dash_dir)


func _tick_dash(dt: float, e_atk: bool) -> void:
	_dash_t -= dt
	vel = Vector2(_dash_dir * DASH_V, 0.0)
	move(dt)
	stage.fx.dash_trail(Vector3(pos.x, pos.y + 0.85, 0), _dash_dir)
	if e_atk:
		_atk_buffer = 0.14
	if _dash_t <= 0.0 or hit_wall != 0:
		set_state("move")
		vel.x = _dash_dir * RUN * 0.85
	_check_hazard()


func _begin_attack(nm: String) -> void:
	var d: Dictionary = ATTACKS[nm]
	start_attack(nm, d)
	var lunge: float = d.get("lunge", 0.0)
	if lunge > 0.0 and on_floor:
		vel.x = facing * lunge
	if nm == "pogo":
		vel.y = minf(vel.y, -2.0)
	if nm == "air" or nm == "airup":
		vel.y = maxf(vel.y, -1.0) if vel.y < 0.0 else vel.y
	Sfx.play("swing", -4.0 if nm != "kick" else -1.0, 1.08 if nm == "jab" else 0.95, 0.1)
	stage.fx.swing(self, nm)


func _try_palm() -> void:
	if chi < CHI_PALM:
		if stage.player == self:
			stage.hud.flash_chi()
		return
	chi -= CHI_PALM
	if rng == null:
		Meta.track("palms")
	_begin_attack("palm")
	vel.x = 0.0
	if not on_floor:
		vel.y = maxf(vel.y, 2.0)
	stage.spawn_palm_wave(self)


func _throw_stars() -> void:
	if chi < 1:
		if stage.player == self:
			stage.hud.flash_chi()
		return
	chi -= 1
	Meta.track("stars_thrown", 3)
	_begin_attack("star")
	vel.y = maxf(vel.y, 2.5)
	var from := pos + Vector2(facing * 0.5, 1.0)
	for a in [-0.16, 0.0, 0.16]:
		var dir := Vector2(facing * cos(a), sin(a) - 0.08)
		stage.spawn_shuriken(from, from + dir * 5.0, 0, Color(1.0, 0.85, 0.6, 0.9))
	stage.fx.sparks(Vector3(from.x, from.y, 0.3), Color(1.0, 0.9, 0.7), 5, facing)


func _start_dive() -> void:
	set_state("dive")
	Meta.track("dives")
	_dash_dir = facing
	start_attack("dive", ATTACKS["dive"])
	vel = Vector2(facing * DIVE_V.x, DIVE_V.y)
	invuln = maxf(invuln, 0.2)
	_flip_t = 0.0
	Sfx.play("dash", -2.0, 0.8, 0.05)
	Sfx.play("swing", -2.0, 0.8, 0.05)
	stage.fx.dash_burst(Vector3(pos.x, pos.y + 0.8, 0), facing)
	stage.cinema.kick_fov(4.0)


func _tick_dive(dt: float) -> void:
	atk_t = minf(atk_t + dt, 0.5)
	vel = Vector2(_dash_dir * DIVE_V.x, DIVE_V.y)
	move(dt)
	stage.fx.dash_trail(Vector3(pos.x, pos.y + 0.8, 0), _dash_dir)
	if on_floor:
		end_attack()
		set_state("move")
		vel.x = _dash_dir * 3.0
		start_attack("dive_land", ATTACKS["dive_land"])
		stage.shake(0.4)
		stage.fx.dust(Vector3(pos.x, pos.y, 0), 16, 2.0)
		stage.fx.ring(Vector3(pos.x, pos.y + 0.2, 0), Color(1.0, 0.9, 0.75), 3.0)
		Sfx.play("slam", -4.0, 1.2, 0.05)
		_land_t = 0.32
		_land_hero = true
	elif hit_wall != 0 or state_t > 1.4:
		end_attack()
		set_state("move")
	_check_hazard()


func _tick_heal(dt: float, held: bool) -> void:
	_heal_t += dt
	vel.x = 0.0
	vel.y = maxf(vel.y - GRAV * dt, -MAX_FALL)
	stage.fx.heal_motes(Vector3(pos.x, pos.y + 0.6, 0), _heal_t)
	if not held:
		set_state("move")
		return
	if _heal_t >= HEAL_T:
		chi = 0
		hp = mini(max_hp, hp + 3)
		set_state("move")
		Sfx.play("heal", -1.0)
		stage.fx.ring(Vector3(pos.x, pos.y + 0.9, 0), Color(1.0, 0.9, 0.6), 2.2)
		stage.fx.burst(Vector3(pos.x, pos.y + 0.9, 0), Color(1.0, 0.85, 0.5), 24, 4.0)
		if stage.player == self:
			stage.hud.flash_hp()
		rig.flash(Color(1.0, 0.85, 0.5), 0.25)


## True right after a dash starts, while the dash still protects: a hit now is a perfect dodge.
func dodging() -> bool:
	return alive and dash_age < 0.2 and invuln > 0.0


func _landed(impact: float, _was_floor: bool) -> void:
	if _was_floor:
		return  # still standing: gravity presses into the ground every frame
	_land_hero = false
	if impact < -19.0 and state != "hurt":
		# a long fall ends in a three-point landing
		_land_hero = true
		_land_t = 0.32
		_land_k = 1.0
		Sfx.play("land", -2.0, 0.85)
		Sfx.play("slam", -10.0, 1.2)
		stage.fx.dust(Vector3(pos.x, pos.y, 0), 14, 2.0)
		stage.fx.ring(Vector3(pos.x, pos.y + 0.1, 0), Color(1, 1, 1, 0.7), 2.6)
		stage.shake(0.3)
		if not stage.cinema.land_cam(self):
			stage.cinema.punch(0.3)
		return
	if impact < -8.0:
		_land_t = 0.16
		_land_k = clampf((-impact - 8.0) / 12.0, 0.25, 1.0)
		Sfx.play("land", -8.0 + _land_k * 4.0, 1.0, 0.1)
		stage.fx.dust(Vector3(pos.x, pos.y, 0), 4 + int(_land_k * 6.0), 0.8 + _land_k)


func _check_hazard() -> void:
	if not alive:
		return
	var r := rect()
	r = r.grow(-0.06)
	if world.hazard_hit(r):
		# a pogo kick bounces off thorns instead of getting hurt
		if attacking() and bool(atk.get("pogo", false)):
			pogo_bounce()
			stage.fx.sparks(Vector3(pos.x, pos.y, 0), Color(1.0, 0.85, 0.6), 8)
			Sfx.play("clash", -6.0, 1.3, 0.1)
			return
		stage.player_hazard(self)


func pogo_bounce() -> void:
	vel.y = POGO_V
	_jumping = false
	air_jumps = 1
	air_dash = true
	end_attack()
	_flip_t = 0.0


func _track_safe(dt: float) -> void:
	_safe_t -= dt
	if on_floor and not on_oneway and _safe_t <= 0.0 and state == "move":
		var probe := Rect2(pos.x - 1.0, pos.y - 1.5, 2.0, 1.4)
		if not world.hazard_hit(probe):
			last_safe = pos
			_safe_t = 0.2


# ---------------------------------------------------------------- combat callbacks

func on_hit_landed(victim, info: Dictionary) -> void:
	if bool(atk.get("pogo", false)):
		pogo_bounce()
	elif on_floor and atk_name != "kick":
		_recoil_t = 0.08
		vel.x = -facing * 2.2
	elif not on_floor and atk_name == "air":
		vel.x = -facing * 1.5
	if not bool(info.get("blocked", false)) and victim != null:
		chi = mini(CHI_MAX, chi + 1)


func take_hit(dmg: int, kb: Vector2, info: Dictionary) -> bool:
	if not can_be_hit() or not alive:
		return false
	hp -= dmg
	end_attack()
	invuln = 1.3
	stun = 0.3
	vel = Vector2(kb.x, maxf(kb.y, 6.5))
	set_state("hurt")
	rig.flash(Color(1, 0.3, 0.25), 0.12)
	rig.recoil(18.0)
	rig.squash(-0.1)
	stage.on_player_hurt(info, self)
	if hp <= 0:
		hp = 0
		die(info)
	return true


func die(_info: Dictionary) -> void:
	alive = false
	set_state("dead")
	stage.on_player_died(self)


# ---------------------------------------------------------------- animation

func _animate(dt: float) -> void:
	_land_t = maxf(0.0, _land_t - dt)
	_flip_t = maxf(0.0, _flip_t - dt)
	if on_floor:
		_air_t = 0.0
		_air_run = clampf((absf(vel.x) - 3.5) / (RUN - 3.5), 0.0, 1.0)
	else:
		_air_t += dt
	rig.lean_add = 0.0
	if not alive:
		rig.play("knockdown", 0.1)
		sync_visual(dt)
		return
	var p: Dictionary = {}
	var rate := 18.0
	if state == "hurt":
		rig.drive("n_hurt", minf(state_t, 0.3), 0.05)
	elif state == "heal":
		p = Poses.heal(_heal_t)
		rate = 12.0
	elif state == "dash":
		rig.play("n_dash", 0.04)
	elif attacking() and STRIKE_CLIPS.has(atk_name):
		var sc: Array = STRIKE_CLIPS[atk_name]
		drive_strike(String(sc[0]), float(sc[1]), float(sc[2]))
	elif attacking():
		p = _attack_pose(atk_name, atk_phase())
		rate = 40.0
	elif not on_floor:
		if wallrunning:
			rig.play("n_run", 0.06, 1.5)
		elif sliding:
			rig.play("n_wall", 0.08)
		elif _flip_t > 0.0 and FLIP_CLIPS.has(_flip_kind):
			var fk := 1.0 - _flip_t / _flip_len
			rig.drive(String(FLIP_CLIPS[_flip_kind]), fk * RigScript.clip_len(String(FLIP_CLIPS[_flip_kind])), 0.06)
		else:
			# rising -> top -> falling, by vertical speed
			var k := clampf(0.5 - vel.y / 22.0, 0.0, 1.0)
			rig.drive("n_air", k * RigScript.clip_len("n_air"), 0.12)
	else:
		var spd := absf(vel.x)
		if _land_t > 0.0:
			var ln := 0.32 if _land_hero else 0.16
			if _land_hero:
				vel.x = move_toward(vel.x, 0.0, 60.0 * dt)
			rig.drive("n_land", (1.0 - _land_t / ln) * RigScript.clip_len("n_land"), 0.04)
		elif spd > 0.6:
			_run_ph += dt * (6.0 + spd * 1.05)
			if signf(vel.x) != facing and spd > 3.0:
				rig.play("n_skid", 0.08)
			elif spd < 2.6:
				rig.play("n_walk", 0.16, clampf(spd / 1.8, 0.6, 1.5))
			else:
				rig.play("n_run", 0.1, clampf(spd / 7.0, 0.75, 1.35))
			# footstep dust
			var side := 1 if sin(_run_ph) > 0.0 else -1
			if side != _step_side:
				_step_side = side
				if spd > 5.0:
					stage.fx.dust(Vector3(pos.x - facing * 0.2, pos.y, 0), 1, 0.6)
					Sfx.play("step", -16.0, 1.0, 0.15)
		else:
			rig.play(IDLE_CLIP, 0.18)
	if not p.is_empty():
		rig.set_pose(p, rate)
	# running up a wall tips the whole body toward it
	_wr_tilt = move_toward(_wr_tilt, 1.0 if wallrunning else 0.0, dt * 8.0)
	rig.rotation.z = deg_to_rad(62.0) * _wr_tilt
	rig.position.y = 0.35 * _wr_tilt
	# invulnerability blink
	if invuln > 0.0 and state != "dash":
		rig.visible = int(invuln * 16.0) % 2 == 0
	else:
		rig.visible = true
	sync_visual(dt)


func _attack_pose(nm: String, ph: String) -> Dictionary:
	var wind := ph == "start"
	match nm:
		"jab":
			return Poses.jab_wind() if wind else Poses.jab()
		"cross":
			return Poses.jab() if wind else Poses.cross()
		"kick":
			return Poses.kick_wind() if wind else Poses.kick()
		"up", "airup":
			return Poses.up_wind() if wind else Poses.up_strike()
		"air":
			return Poses.kick_wind() if wind else Poses.air_kick()
		"pogo":
			return Poses.tuck() if wind else Poses.pogo()
		"palm":
			return Poses.palm_wind() if wind else Poses.palm()
	return Poses.idle(anim_t)

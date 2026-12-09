extends Node2D
## Blip, the player. Hand-written kinematic movement on the level grid, tuned for precision:
## coyote time, jump buffering, variable jump height, apex hang, wall slide / wall jump,
## corner correction and ledge assist. Runs at the physics tick rate (120 Hz).

const Cosmetics = preload("res://scripts/cosmetics.gd")
const HW := 15.0  # half width of the hitbox
const HH := 22.0  # half height
const RUN := 540.0
const ACC_GROUND := 6200.0
const DEC_GROUND := 7600.0
const ACC_AIR := 4300.0
const DEC_AIR := 1500.0
const ACC_ICE := 1100.0
const DEC_ICE := 260.0
const GRAV := 3200.0
const FALL_MULT := 1.25
const CUT_MULT := 2.5
const APEX_MULT := 0.55
const JUMP_V := 1080.0
const MAX_FALL := 1150.0
const FAST_FALL := 1500.0
const WALL_SLIDE := 230.0
const WALL_JUMP_X := 600.0
const WALL_JUMP_Y := 1000.0
const WALL_LOCK := 0.14
const CLIMB_X := 260.0  # wall jump while holding toward the wall: small kick, comes back to it
const CLIMB_Y := 1020.0
const CLIMB_LOCK := 0.05
const COYOTE := 0.1
const BUFFER := 0.13
const WALL_COYOTE := 0.1
const WALL_STICK := 0.09
const CORNER := 18.0
const LEDGE := 14.0
const SPRITE_SCALE := 0.56

var level
var vel := Vector2.ZERO
var facing := 1.0
var alive := true
var on_floor := false
var on_ice := false
var platform = null
var wall_dir := 0  # -1 wall on the left, 1 on the right, 0 none
var sliding := false
var input_enabled := true
var frozen := false

var _coyote := 0.0
var _buffer := 0.0
var _wall_coyote := 0.0
var _last_wall := 0
var _wall_lock := 0.0
var _wall_stick := 0.0
var _jumping := false
var _boost := false
var _drop := 0.0
var _anim_t := 0.0
var _sq := Vector2.ONE
var _frame := "idle"
var _dust_t := 0.0
var _spawn_t := 0.0
var _was_floor := false
var _fall_peak := 0.0
var _skin := "green"
var _trail := "trail_none"
var _hat := "hat_none"
var _trail_t := 0.0
var _tex := {}

## Replay recording of the current life: positions and packed frame/flip/scale per 1/60 s.
var rec_pos := PackedVector2Array()
var rec_frame := PackedByteArray()
var _rec_tick := 0

const FRAMES := ["idle", "walk_a", "walk_b", "jump", "duck", "hit", "front", "climb_a"]


func _ready() -> void:
	_skin = Game.skin()
	_trail = Game.trail()
	_hat = Game.hat()
	for f in FRAMES:
		_tex[f] = Game.tex("chars/character_%s_%s" % [_skin, f])
	z_index = 5


func spawn(at: Vector2) -> void:
	position = at
	vel = Vector2.ZERO
	alive = true
	visible = true
	on_floor = false
	platform = null
	_jumping = false
	_boost = false
	_coyote = 0.0
	_buffer = 0.0
	_wall_coyote = 0.0
	_wall_lock = 0.0
	_spawn_t = 0.28
	_sq = Vector2(0.4, 1.6)
	facing = 1.0
	rec_pos = PackedVector2Array()
	rec_frame = PackedByteArray()
	_rec_tick = 0
	queue_redraw()


func skin() -> String:
	return _skin


func rect() -> Rect2:
	return Rect2(position.x - HW, position.y - HH, HW * 2.0, HH * 2.0)


func _rect_at(p: Vector2) -> Rect2:
	return Rect2(p.x - HW, p.y - HH, HW * 2.0, HH * 2.0)


func _free_at(p: Vector2) -> bool:
	return level.solids_in(_rect_at(p)).is_empty()


func any_input() -> bool:
	return absf(_axis()) > 0.0 or Input.is_action_pressed("jump")


func _axis() -> float:
	if not input_enabled:
		return 0.0
	var a := Input.get_axis("left", "right")
	if absf(a) < 0.3:
		return 0.0
	return signf(a)


func tick(dt: float) -> void:
	if not alive or frozen:
		return
	_tick_trail(dt)
	var ax := _axis()
	var down := input_enabled and Input.is_action_pressed("down")
	var jump_held := input_enabled and Input.is_action_pressed("jump")
	if input_enabled and Input.is_action_just_pressed("jump"):
		_buffer = BUFFER
	else:
		_buffer = maxf(0.0, _buffer - dt)

	# ride a moving platform
	if platform != null and on_floor:
		var d: Vector2 = platform.delta
		_move_x(d.x)
		_move_y(d.y, false)

	# --- horizontal
	var accel := 0.0
	var target := ax * RUN
	if on_floor:
		if on_ice:
			accel = ACC_ICE if ax != 0.0 else DEC_ICE
		else:
			accel = ACC_GROUND if ax != 0.0 else DEC_GROUND
			if ax != 0.0 and signf(vel.x) != ax and absf(vel.x) > 60.0:
				accel *= 1.6
				if absf(vel.x) > 300.0:
					_dust_t -= dt * 4.0
	else:
		accel = ACC_AIR if ax != 0.0 else DEC_AIR
		if _wall_lock > 0.0 and ax != 0.0 and signf(vel.x) != ax:
			accel *= 0.25
	# wall stick: pressing away from a wall keeps you on it for a moment (so wall jumps are easy)
	if not on_floor and wall_dir != 0 and ax == -float(wall_dir) and vel.y > 0.0:
		if _wall_stick > 0.0:
			_wall_stick -= dt
			target = 0.0
			accel = 0.0
	elif wall_dir != 0:
		_wall_stick = WALL_STICK
	vel.x = move_toward(vel.x, target, accel * dt)
	_wall_lock = maxf(0.0, _wall_lock - dt)

	# --- vertical
	var g := GRAV
	if vel.y > 0.0:
		g *= FALL_MULT
	elif not _boost and (not jump_held or not _jumping):
		g *= CUT_MULT
	if absf(vel.y) < 110.0 and jump_held and _jumping:
		g *= APEX_MULT
	vel.y += g * dt
	var max_fall := FAST_FALL if down and not on_floor else MAX_FALL
	sliding = false
	if wall_dir != 0 and not on_floor and vel.y > 0.0 and ax != -float(wall_dir):
		if ax == float(wall_dir) or ax == 0.0:
			max_fall = WALL_SLIDE if ax == float(wall_dir) else WALL_SLIDE * 1.6
			sliding = true
	vel.y = minf(vel.y, max_fall)
	if vel.y >= 0.0:
		_boost = false
		_jumping = false

	# timers
	if on_floor:
		_coyote = COYOTE
	else:
		_coyote = maxf(0.0, _coyote - dt)
	if wall_dir != 0 and not on_floor:
		_wall_coyote = WALL_COYOTE
		_last_wall = wall_dir
	else:
		_wall_coyote = maxf(0.0, _wall_coyote - dt)
	_drop = maxf(0.0, _drop - dt)

	# drop through one-way platforms
	if on_floor and down and _buffer > 0.0 and _standing_on_oneway():
		_drop = 0.22
		_buffer = 0.0
		on_floor = false
		position.y += 2.0

	# --- jumps
	if _buffer > 0.0:
		if on_floor or _coyote > 0.0:
			_do_jump()
		elif _wall_coyote > 0.0:
			_do_wall_jump(_last_wall, ax == float(_last_wall) and _inner_wall(_last_wall))
	elif jump_held and not on_floor and wall_dir != 0 and ax == float(wall_dir) and vel.y > -40.0 and _inner_wall(wall_dir):
		# holding toward a wall with jump held keeps climbing it, no timing needed
		_do_wall_jump(wall_dir, true)

	# --- move & collide
	_was_floor = on_floor
	var pre_vy := vel.y
	_move_x(vel.x * dt)
	_move_y(vel.y * dt, true)
	_update_wall()

	if on_floor and not _was_floor:
		_on_land(pre_vy)
	if not on_floor:
		_fall_peak = maxf(_fall_peak, vel.y)

	# springs
	var sp = level.spring_at(rect(), vel.y)
	if sp != null:
		vel.y = -sp.power
		_boost = true
		_jumping = false
		on_floor = false
		_coyote = 0.0
		_sq = Vector2(0.6, 1.45)
		sp.fire()
		Sfx.play("spring", -2.0, 1.0, 0.05)
		level.fx.puff(position + Vector2(0, HH), 6, Color(1, 1, 1, 0.9))

	if absf(vel.x) > 1.0 and (on_floor or absf(_axis()) > 0.0):
		facing = signf(vel.x) if absf(vel.x) > 20.0 else facing
	if ax != 0.0 and on_floor:
		facing = ax
	if sliding and wall_dir != 0:
		facing = -float(wall_dir)
	if facing == 0.0:
		facing = 1.0  # never draw Blip zero pixels wide

	# effects while moving
	_dust_t -= dt
	if on_floor and absf(vel.x) > 380.0 and _dust_t <= 0.0:
		_dust_t = 0.09
		level.fx.dust(position + Vector2(-facing * 10.0, HH), Vector2(-facing * 40.0, -20.0), 0.7)
	if sliding and _dust_t <= 0.0:
		_dust_t = 0.06
		level.fx.dust(position + Vector2(float(wall_dir) * HW, HH * 0.3), Vector2(-float(wall_dir) * 30.0, -60.0), 0.6)

	# hazards and falling out of the level
	if position.y > level.height_px + 120.0 or (level.hazard_at(rect().grow(-3.0)) and not level.shield_saves()):
		level.player_died()
		return

	_animate(dt)
	_record()
	queue_redraw()


## Jumped on something (a boss or one of its minions): fly back up like off a spring.
func bounce(v: float) -> void:
	vel.y = -v
	_boost = true
	_jumping = false
	on_floor = false
	platform = null
	_coyote = 0.0
	_sq = Vector2(0.62, 1.4)
	level.fx.puff(position + Vector2(0, HH), 6, Color(1, 1, 1, 0.9))


func _standing_on_oneway() -> bool:
	var r := rect()
	if not level.solids_in(Rect2(r.position.x, r.end.y, r.size.x, 2.0)).is_empty():
		return false
	return level.oneway_below(r) != null


func _do_jump() -> void:
	vel.y = -JUMP_V
	if platform != null and on_floor:
		vel.x += platform.delta.x * 60.0
		if platform.delta.y < 0.0:
			vel.y += platform.delta.y * 60.0
	_jumping = true
	_buffer = 0.0
	_coyote = 0.0
	on_floor = false
	platform = null
	_sq = Vector2(0.68, 1.36)
	Sfx.play("jump", -3.0, 1.0, 0.06)
	level.fx.jump_puff(position + Vector2(0, HH))


## The level's outer edges are not climbable (Blip would climb out of the picture).
func _inner_wall(dir: int) -> bool:
	var cx := int(floorf((position.x + float(dir) * (HW + 2.0)) / 64.0))
	return cx >= 0 and cx < level.w


func _do_wall_jump(dir: int, climb: bool = false) -> void:
	vel.x = -float(dir) * (CLIMB_X if climb else WALL_JUMP_X)
	vel.y = -(CLIMB_Y if climb else WALL_JUMP_Y)
	_jumping = true
	_boost = climb  # a climb is always a full hop, even from a short tap
	_buffer = 0.0
	_wall_coyote = 0.0
	_wall_lock = CLIMB_LOCK if climb else WALL_LOCK
	facing = -float(dir)
	_sq = Vector2(0.72, 1.3)
	Sfx.play("walljump", -3.0, 1.05, 0.06)
	level.fx.wall_puff(position + Vector2(float(dir) * HW, 0), dir)


func _on_land(impact: float) -> void:
	var k := clampf((maxf(impact, _fall_peak) - 300.0) / 900.0, 0.0, 1.0)
	_sq = Vector2(1.0 + 0.4 * k + 0.1, 1.0 - 0.32 * k - 0.06)
	_fall_peak = 0.0
	if k > 0.15:
		Sfx.play("land", -6.0 + k * 4.0, 1.0, 0.08)
		level.fx.land_puff(position + Vector2(0, HH), k)


func _move_x(dx: float) -> void:
	if dx == 0.0:
		return
	var old := position.x
	position.x += dx
	var hits: Array = level.solids_in(rect())
	if hits.is_empty():
		return
	# ledge assist: barely clipping a ledge with the feet while in the air lifts you over it
	if not on_floor and vel.y > -200.0:
		var top := INF
		for h in hits:
			top = minf(top, h.r.position.y)
		var clip := rect().end.y - top
		if clip > 0.0 and clip <= LEDGE and _free_at(Vector2(position.x, top - HH - 0.01)):
			position.y = top - HH - 0.01
			return
	if dx > 0.0:
		var m := INF
		for h in hits:
			m = minf(m, h.r.position.x)
		position.x = minf(old, m - HW)
	else:
		var m2 := -INF
		for h in hits:
			m2 = maxf(m2, h.r.end.x)
		position.x = maxf(old, m2 + HW)
	if absf(vel.x) > 0.0 and signf(vel.x) == signf(dx):
		vel.x = 0.0


func _move_y(dy: float, physics: bool) -> void:
	if dy == 0.0:
		return
	var old_bottom := position.y + HH
	position.y += dy
	var hits: Array = level.solids_in(rect())
	if physics:
		on_floor = false
		on_ice = false
		platform = null
	if not hits.is_empty():
		if dy > 0.0:
			var top := INF
			for h in hits:
				top = minf(top, h.r.position.y)
			position.y = top - HH
			if physics:
				vel.y = 0.0
				on_floor = true
				for h in hits:
					if absf(h.r.position.y - top) < 0.5:
						if h.ice:
							on_ice = true
						if h.o != null and h.o.has_method("touch"):
							h.o.touch()
			return
		# moving up: corner correction
		if physics and vel.y < 0.0:
			for s in range(1, int(CORNER) + 1):
				for sgn in [-1.0, 1.0]:
					var p := Vector2(position.x + sgn * float(s), position.y)
					if _free_at(p):
						position.x = p.x
						return
		var bot := -INF
		for h in hits:
			bot = maxf(bot, h.r.end.y)
		position.y = bot + HH
		if physics:
			vel.y = maxf(vel.y, 0.0) * 0.0 + 30.0
			_jumping = false
			_sq = Vector2(1.2, 0.85)
		return
	if dy > 0.0 and _drop <= 0.0:
		var ow = level.oneway_hit(rect(), old_bottom)
		if ow != null:
			position.y = ow.top - HH
			if physics:
				vel.y = 0.0
				on_floor = true
				platform = ow.p


func _update_wall() -> void:
	wall_dir = 0
	if on_floor:
		return
	var r := rect()
	var lr := Rect2(r.position.x - 2.0, r.position.y + 6.0, 2.0, r.size.y - 14.0)
	var rr := Rect2(r.end.x, r.position.y + 6.0, 2.0, r.size.y - 14.0)
	var left: bool = not level.solids_in(lr).is_empty()
	var right: bool = not level.solids_in(rr).is_empty()
	if right and not left:
		wall_dir = 1
	elif left and not right:
		wall_dir = -1
	elif left and right:
		wall_dir = int(facing)


func _animate(dt: float) -> void:
	_anim_t += dt
	_sq = _sq.lerp(Vector2.ONE, 1.0 - exp(-dt * 14.0))
	if _spawn_t > 0.0:
		_spawn_t -= dt
	if not on_floor:
		if sliding:
			_frame = "hit"
		else:
			_frame = "jump"
	else:
		if absf(vel.x) > 40.0:
			var rate := lerpf(0.16, 0.085, clampf(absf(vel.x) / RUN, 0.0, 1.0))
			_frame = "walk_a" if int(_anim_t / rate) % 2 == 0 else "walk_b"
		elif input_enabled and Input.is_action_pressed("down"):
			_frame = "duck"
		else:
			_frame = "idle"


func _record() -> void:
	_rec_tick += 1
	if _rec_tick % 2 != 0:
		return
	if rec_pos.size() > 60 * 120:
		return
	rec_pos.append(position)
	var fi := FRAMES.find(_frame)
	rec_frame.append(fi | (0x80 if facing < 0.0 else 0))


func _draw() -> void:
	if not alive:
		return
	var tx: Texture2D = _tex[_frame]
	var sc := SPRITE_SCALE
	var feet := Vector2(0, HH)
	var rot := 0.0
	var sq := _sq
	if not on_floor and not sliding:
		rot = clampf(vel.x / RUN, -1.0, 1.0) * 0.12
		var st := clampf(absf(vel.y) / 1400.0, 0.0, 1.0) * 0.12
		sq *= Vector2(1.0 - st, 1.0 + st)
	elif on_floor and _frame == "idle":
		var b := sin(_anim_t * 3.2) * 0.025
		sq *= Vector2(1.0 - b, 1.0 + b)
	if sliding:
		feet.x = float(wall_dir) * 3.0
	draw_set_transform(feet, rot, Vector2(sq.x * facing, sq.y) * sc)
	draw_texture(tx, Vector2(-64, -126))
	if _hat != "hat_none":
		Cosmetics.draw_hat(self, _hat, Vector2(0, float(Cosmetics.HEAD_TOP.get(_frame, 31.0)) - 126.0), _anim_t)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Costume trail behind a moving Blip (bought in the shop or unlocked with stars).
func _tick_trail(dt: float) -> void:
	if _trail == "trail_none" or level == null or level.fx == null:
		return
	if vel.length() < 120.0:
		return
	_trail_t -= dt
	if _trail_t > 0.0:
		return
	var at := position + Vector2(randf_range(-10, 10), randf_range(-6, 16))
	match _trail:
		"trail_bubbles":
			_trail_t = 0.07
			level.fx.bubble(at)
		"trail_hearts":
			_trail_t = 0.09
			level.fx.heart(at, Color(1.0, 0.45, 0.6))
		"trail_fire":
			_trail_t = 0.025
			level.fx.flame(at + Vector2(0, 6))
		"trail_rainbow":
			_trail_t = 0.035
			level.fx.sparkle(at, Color.from_hsv(fmod(Time.get_ticks_msec() / 900.0, 1.0), 0.65, 1.0))
		_:
			_trail_t = 0.035
			level.fx.sparkle(at, Color(1.0, 0.92, 0.45))

extends CharacterBody2D
## Base stickman fighter: physics, state machine, attacks, hit detection and drawing.
## Player and enemies extend this script.

signal died(fighter)
signal damaged(fighter)

const Poses = preload("res://scripts/poses.gd")
const Style = preload("res://scripts/style.gd")

enum S { IDLE, WALK, JUMP, CROUCH, BLOCK, ATTACK, HURT, LAUNCHED, DOWN, GETUP, DASH, DEAD, VICTORY, INTRO, WALL }

## Attack table. Boxes are relative to the feet, facing right, before scaling.
## w / h = wind-up / hit pose. chain = which attack follows on punch / kick.
const ATTACKS = {
	"jab": {"limb": "hand_f", "w": "jab_w", "h": "jab_h", "startup": 0.05, "active": 0.06, "recovery": 0.13,
		"dmg": 5.0, "kb": Vector2(70, 0), "stun": 0.32, "box": Rect2(4, -42, 21, 12), "lunge": 50.0,
		"chain": {"punch": "cross", "kick": "kick"}},
	"cross": {"limb": "hand_b", "w": "cross_w", "h": "cross_h", "startup": 0.07, "active": 0.07, "recovery": 0.16,
		"dmg": 7.0, "kb": Vector2(90, 0), "stun": 0.36, "box": Rect2(4, -42, 24, 12), "lunge": 70.0,
		"chain": {"punch": "uppercut", "kick": "round"}},
	"uppercut": {"limb": "hand_f", "w": "upper_w", "h": "upper_h", "startup": 0.09, "active": 0.1, "recovery": 0.26,
		"dmg": 10.0, "kb": Vector2(70, -300), "launch": true, "box": Rect2(2, -60, 18, 40), "lunge": 40.0,
		"chain": {}},
	"kick": {"limb": "foot_f", "w": "kick_w", "h": "kick_h", "startup": 0.08, "active": 0.08, "recovery": 0.16,
		"dmg": 7.0, "kb": Vector2(100, 0), "stun": 0.34, "box": Rect2(6, -34, 22, 14), "lunge": 40.0,
		"chain": {"kick": "round", "punch": "cross"}},
	"round": {"limb": "foot_f", "w": "round_w", "h": "round_h", "startup": 0.1, "active": 0.09, "recovery": 0.28,
		"dmg": 11.0, "kb": Vector2(260, -140), "launch": true, "box": Rect2(6, -46, 24, 18), "lunge": 50.0,
		"chain": {}},
	"sweep": {"limb": "foot_f", "w": "crouch", "h": "sweep_h", "startup": 0.08, "active": 0.1, "recovery": 0.28,
		"dmg": 8.0, "kb": Vector2(50, -150), "launch": true, "low": true, "box": Rect2(2, -10, 26, 10),
		"lunge": 30.0, "chain": {}},
	"airkick": {"limb": "foot_f", "w": "jump", "h": "air_h", "startup": 0.06, "active": 0.4, "recovery": 0.1,
		"dmg": 9.0, "kb": Vector2(150, -80), "stun": 0.36, "air": true, "box": Rect2(4, -26, 22, 16),
		"chain": {}},
	"airpunch": {"limb": "hand_f", "w": "jump", "h": "airp_h", "startup": 0.04, "active": 0.12, "recovery": 0.12,
		"dmg": 6.0, "kb": Vector2(80, -40), "stun": 0.3, "air": true, "box": Rect2(4, -44, 20, 12),
		"chain": {}},
	"pogo": {"limb": "foot_f", "w": "jump", "h": "pogo_h", "startup": 0.05, "active": 0.45, "recovery": 0.08,
		"dmg": 8.0, "kb": Vector2(40, -60), "stun": 0.35, "air": true, "pogo": true, "box": Rect2(-10, -8, 22, 22),
		"chain": {}},
	"palm": {"limb": "hand_f", "w": "palm_w", "h": "palm_h", "startup": 0.12, "active": 0.14, "recovery": 0.3,
		"dmg": 14.0, "kb": Vector2(320, -120), "launch": true, "box": Rect2(4, -40, 24, 16), "lunge": 260.0,
		"chain": {}},
	"chi": {"w": "palm_w", "h": "palm_h", "startup": 0.16, "active": 0.06, "recovery": 0.3,
		"dmg": 12.0, "kb": Vector2(200, -110), "launch": true, "projectile": true, "cost": 35.0,
		"box": Rect2(0, 0, 0, 0), "chain": {}},
	"hundred": {"limb": "hand_f", "w": "palm_w", "h": "jab_h", "alt": "cross_h", "startup": 0.15, "active": 0.9,
		"recovery": 0.05, "multi": 0.075, "dmg": 2.5, "kb": Vector2(20, 0), "stun": 0.28,
		"box": Rect2(2, -46, 28, 22), "cost": 100.0, "invuln": 0.45, "finisher": "hundred_end",
		"chain": {}},
	"hundred_end": {"limb": "hand_f", "w": "upper_w", "h": "upper_h", "startup": 0.03, "active": 0.1, "recovery": 0.35,
		"dmg": 12.0, "kb": Vector2(180, -320), "launch": true, "box": Rect2(0, -62, 26, 46), "chain": {}},
	"heavy": {"limb": "hand_b", "w": "heavy_w", "h": "heavy_h", "startup": 0.32, "active": 0.1, "recovery": 0.4,
		"dmg": 16.0, "kb": Vector2(240, -140), "launch": true, "box": Rect2(4, -44, 28, 16), "lunge": 90.0,
		"chain": {}},
	"burst": {"w": "burst_w", "h": "burst_h", "startup": 0.18, "active": 0.12, "recovery": 0.3,
		"dmg": 6.0, "kb": Vector2(260, -180), "launch": true, "unblockable": true, "radial": true,
		"any": true, "box": Rect2(-34, -56, 68, 56), "invuln": 0.5, "chain": {}},
}

var team := 0
var max_hp := 100.0
var hp := 100.0
var facing := 1.0
var move_speed := 90.0
var jump_speed := 330.0
var gravity_force := 900.0
var body_scale := 1.0
var color := Color.WHITE
var band_color := Color(0.9, 0.1, 0.1)
var hitstun_mult := 1.0
var damage_mult := 1.0
var knockback_resist := 0.0
var turn_with_move := true
var show_aura := false
## Art style of the current stage: "ink", "neon" or "pixel"
var style := "pixel"
var ink_color := Color(0.25, 0.24, 0.26)
var neon_color := Color(0.8, 0.6, 1.0)
var shadow_color := Color(0.04, 0.04, 0.06)
var ghosts: Array = []
var ghost_t := 0.0
var limb_trail: Array = []

var state: int = S.IDLE
var state_time := 0.0
var anim_t := 0.0
var attack: Dictionary = {}
var attack_name := ""
var attack_phase := 0
var attack_serial := 0
var attack_hit_ids := {}
var queued_attack := ""
var chain_checked := false
var multi_t := 0.0
var multi_count := 0
var stun_time := 0.0
var block_stun := 0.0
var invuln := 0.0
var flash := 0.0
var juggle := 0
var combo_taken := 0
var energy := 0.0
var dead := false
var intro_dir := 0.0
var level = null
var pose: Dictionary = {}
## Acrobatics (used by the player): wall slide / jump, air dash, pogo bounce, parry
var wall_dir := 0.0
var air_dash_ready := true
var dash_air := false
var wall_lock := 0.0
var parry_window := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 4.0
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(12.0, 40.0) * body_scale
	cs.shape = shape
	cs.position = Vector2(0.0, -20.0 * body_scale)
	add_child(cs)
	pose = Poses.get_pose("idle")
	if level != null:
		style = level.style
	if style == "neon":
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m


func _physics_process(delta: float) -> void:
	state_time += delta
	anim_t += delta
	if invuln > 0.0:
		invuln -= delta
	if flash > 0.0:
		flash -= delta
	if parry_window > 0.0:
		parry_window -= delta
	if wall_lock > 0.0:
		wall_lock -= delta
	if is_on_floor():
		air_dash_ready = true
	if not is_on_floor():
		var g := gravity_force
		if state == S.ATTACK and attack.get("air", false):
			g *= 0.6
		velocity.y = minf(velocity.y + g * delta, 520.0)
	_think(delta)
	_update_state(delta)
	move_and_slide()
	_update_pose(delta)
	_update_trails(delta)
	queue_redraw()


# ------------------------------------------------------------ virtual hooks

func _think(_delta: float) -> void:
	pass


func _auto_chain() -> String:
	return ""


func _on_hit_landed(_target, _res: int, _a: Dictionary) -> void:
	energy = minf(100.0, energy + 3.0)


func _on_recovered() -> void:
	combo_taken = 0
	juggle = 0


# ------------------------------------------------------------ state helpers

func set_state(s: int) -> void:
	if state == s:
		return
	var prev := state
	state = s
	state_time = 0.0
	if s != S.ATTACK:
		attack = {}
		attack_name = ""
		queued_attack = ""
	if s == S.IDLE and (prev == S.HURT or prev == S.GETUP):
		_on_recovered()


func can_act() -> bool:
	if dead:
		return false
	return state == S.IDLE or state == S.WALK or state == S.JUMP or state == S.CROUCH \
		or state == S.BLOCK or state == S.DASH or state == S.WALL


func is_down() -> bool:
	return dead or state == S.DOWN or state == S.GETUP


func is_attacking() -> bool:
	return state == S.ATTACK


func can_be_hit() -> bool:
	if dead or invuln > 0.0:
		return false
	if state == S.DOWN or state == S.GETUP or state == S.INTRO:
		return false
	if state == S.LAUNCHED and juggle >= 4:
		return false
	return true


func stop() -> void:
	velocity.x = 0.0
	if can_act():
		set_state(S.IDLE if is_on_floor() else S.JUMP)


func start_intro(dir: float) -> void:
	intro_dir = dir
	facing = dir if dir != 0.0 else facing
	set_state(S.INTRO)


func end_intro() -> void:
	if state == S.INTRO:
		set_state(S.IDLE)


func win_pose() -> void:
	if not dead:
		velocity.x = 0.0
		set_state(S.VICTORY)


func launch(vel: Vector2) -> void:
	if dead:
		return
	set_state(S.LAUNCHED)
	velocity = vel


func revive() -> void:
	dead = false
	hp = max_hp
	energy = maxf(energy, 50.0)
	invuln = 2.5
	combo_taken = 0
	juggle = 0
	state = S.JUMP
	state_time = 0.0
	attack = {}
	velocity = Vector2(0.0, -220.0)


func world_rect(r: Rect2) -> Rect2:
	var x := r.position.x * body_scale
	var w := r.size.x * body_scale
	if facing < 0.0:
		x = -x - w
	return Rect2(global_position + Vector2(x, r.position.y * body_scale), Vector2(w, r.size.y * body_scale))


func hurt_rect() -> Rect2:
	var r := Rect2(-7, -46, 14, 46)
	if state == S.CROUCH or (state == S.ATTACK and attack_name == "sweep"):
		r = Rect2(-8, -30, 16, 30)
	elif state == S.LAUNCHED:
		r = Rect2(-14, -28, 28, 24)
	return world_rect(r)


# ------------------------------------------------------------ actions

func do_move(x: float) -> void:
	if not can_act() or state == S.DASH:
		return
	if state == S.BLOCK or state == S.CROUCH:
		velocity.x = 0.0
		return
	if is_on_floor():
		velocity.x = x * move_speed
		if absf(x) > 0.1:
			set_state(S.WALK)
		else:
			set_state(S.IDLE)
	elif wall_lock <= 0.0:
		velocity.x = move_toward(velocity.x, x * move_speed, 700.0 * get_physics_process_delta_time())
	if turn_with_move and absf(x) > 0.1 and state != S.WALL:
		facing = signf(x)


func do_jump() -> void:
	if state == S.WALL:
		velocity = Vector2(-wall_dir * 175.0, -jump_speed * 0.95)
		facing = -wall_dir
		wall_lock = 0.16
		air_dash_ready = true
		set_state(S.JUMP)
		Sfx.play("jump")
		if level:
			level.spawn_fx("dust", global_position + Vector2(wall_dir * 6.0, -20.0))
		return
	if not can_act() or not is_on_floor() or state == S.BLOCK:
		return
	velocity.y = -jump_speed
	set_state(S.JUMP)
	Sfx.play("jump")
	if level:
		level.spawn_fx("dust", global_position)


func do_crouch(on: bool) -> void:
	if not can_act() or not is_on_floor():
		return
	if on:
		velocity.x = 0.0
		set_state(S.CROUCH)
	elif state == S.CROUCH:
		set_state(S.IDLE)


func set_block(on: bool) -> void:
	if on:
		if can_act() and is_on_floor():
			velocity.x = 0.0
			set_state(S.BLOCK)
	elif state == S.BLOCK and block_stun <= 0.0:
		set_state(S.IDLE)


func do_dash(dir: float) -> void:
	if not can_act() or state == S.DASH:
		return
	if not is_on_floor():
		if not air_dash_ready:
			return
		air_dash_ready = false
		dash_air = true
		facing = dir
		set_state(S.DASH)
		velocity = Vector2(dir * 310.0, 0.0)
		Sfx.play("dash")
		return
	dash_air = false
	facing = dir
	set_state(S.DASH)
	velocity.x = dir * 270.0
	Sfx.play("dash")
	if level:
		level.spawn_fx("dust", global_position)


func start_attack(attack_id: String, from_chain: bool = false) -> bool:
	if dead or not ATTACKS.has(attack_id):
		return false
	if not from_chain and not can_act():
		return false
	var a: Dictionary = ATTACKS[attack_id]
	var cost: float = a.get("cost", 0.0)
	if energy < cost:
		return false
	var air: bool = a.get("air", false)
	var any: bool = a.get("any", false)
	if not any:
		if air and is_on_floor():
			return false
		if not air and not is_on_floor():
			return false
	energy -= cost
	state = S.ATTACK
	state_time = 0.0
	attack = a
	attack_name = attack_id
	attack_phase = 0
	attack_hit_ids = {}
	queued_attack = ""
	chain_checked = false
	multi_t = 0.0
	multi_count = 0
	attack_serial += 1
	if a.has("invuln"):
		invuln = maxf(invuln, float(a["invuln"]))
	if is_on_floor():
		velocity.x = 0.0
	return true


func _end_attack() -> void:
	set_state(S.IDLE if is_on_floor() else S.JUMP)


# ------------------------------------------------------------ state machine

func _update_state(delta: float) -> void:
	match state:
		S.IDLE, S.WALK:
			if not is_on_floor():
				set_state(S.JUMP)
		S.JUMP:
			if is_on_floor() and state_time > 0.05:
				set_state(S.IDLE)
				if level:
					level.spawn_fx("dust", global_position)
		S.CROUCH, S.BLOCK:
			velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
			if block_stun > 0.0:
				block_stun -= delta
			if not is_on_floor():
				set_state(S.JUMP)
		S.DASH:
			if dash_air:
				velocity.y = 0.0
				if state_time > 0.17:
					velocity.x *= 0.45
					set_state(S.JUMP)
			elif state_time > 0.22:
				velocity.x = 0.0
				set_state(S.IDLE)
		S.WALL:
			facing = -wall_dir if wall_dir != 0.0 else facing
			velocity.y = minf(velocity.y, 55.0)
			velocity.x = wall_dir * 20.0
			if is_on_floor():
				set_state(S.IDLE)
			elif wall_dir == 0.0:
				set_state(S.JUMP)
		S.ATTACK:
			_update_attack(delta)
		S.HURT:
			velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
			stun_time -= delta
			if stun_time <= 0.0:
				set_state(S.IDLE)
		S.LAUNCHED:
			if is_on_floor() and state_time > 0.08:
				velocity.x *= 0.3
				set_state(S.DOWN)
				if level:
					level.on_land_hard(self)
		S.DOWN:
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
			if state_time > 0.55:
				set_state(S.GETUP)
		S.GETUP:
			velocity.x = 0.0
			if state_time > 0.25:
				invuln = maxf(invuln, 0.35)
				set_state(S.IDLE)
		S.DEAD:
			if is_on_floor():
				velocity.x = move_toward(velocity.x, 0.0, 400.0 * delta)
		S.INTRO:
			if state_time < 1.0:
				velocity.x = intro_dir * move_speed * 0.5
			else:
				velocity.x = 0.0
		S.VICTORY:
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)


func _update_attack(delta: float) -> void:
	var a: Dictionary = attack
	if a.is_empty():
		set_state(S.IDLE)
		return
	if a.get("air", false) and is_on_floor() and state_time > 0.02:
		_end_attack()
		return
	if is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
	match attack_phase:
		0:
			if state_time >= float(a["startup"]):
				attack_phase = 1
				state_time = 0.0
				_on_active_start(a)
		1:
			if a.has("multi"):
				velocity.x = facing * 22.0
				multi_t += delta
				if multi_t >= float(a["multi"]):
					multi_t = 0.0
					multi_count += 1
					attack_hit_ids = {}
					Sfx.play("whoosh", 0.3)
			if not a.get("projectile", false):
				_check_hits(a)
			if state_time >= float(a["active"]):
				attack_phase = 2
				state_time = 0.0
				if a.has("finisher"):
					start_attack(str(a["finisher"]), true)
					return
		2:
			if not chain_checked:
				chain_checked = true
				if queued_attack == "":
					queued_attack = _auto_chain()
			if queued_attack != "" and state_time >= 0.03:
				var q := queued_attack
				queued_attack = ""
				if start_attack(q, true):
					return
			if state_time >= float(a["recovery"]):
				_end_attack()


func _on_active_start(a: Dictionary) -> void:
	var lunge: float = a.get("lunge", 0.0)
	if lunge > 0.0 and is_on_floor():
		velocity.x = facing * lunge
	if a.get("projectile", false):
		if level:
			level.spawn_projectile(self, a)
	else:
		Sfx.play("burst" if attack_name == "burst" else "whoosh")
		if level and style == "shadow" and a.has("box"):
			level.slash_fx(self, a)


func _check_hits(a: Dictionary) -> void:
	if level == null:
		return
	var box := world_rect(a["box"])
	for t in level.get_opponents(self):
		var id: int = t.get_instance_id()
		if attack_hit_ids.has(id):
			continue
		if not t.can_be_hit():
			continue
		var hr: Rect2 = t.hurt_rect()
		if box.intersects(hr):
			attack_hit_ids[id] = true
			var dir := facing
			if a.get("radial", false):
				dir = 1.0 if t.global_position.x >= global_position.x else -1.0
			var res: int = t.receive_hit(a, dir, self)
			var center := (box.get_center() + hr.get_center()) * 0.5
			level.on_hit(self, t, a, res, center)
			if res == 1 or res == 2:
				_on_hit_landed(t, res, a)
				if a.get("pogo", false):
					_pogo_bounce()
				return


## Bounce up after a downward strike connects.
func _pogo_bounce() -> void:
	velocity.y = -jump_speed * 0.9
	air_dash_ready = true
	set_state(S.JUMP)
	Sfx.play("jump")


## Stunned after the opponent parried this attack.
func parried(dir: float) -> void:
	if dead:
		return
	set_state(S.HURT)
	stun_time = 0.85
	velocity.x = dir * 140.0
	flash = 0.15


## Returns 0 = blocked, 1 = clean hit, 2 = hit while already stunned (combo), 3 = parried.
func receive_hit(a: Dictionary, dir: float, attacker) -> int:
	var mult := 1.0
	if attacker != null and is_instance_valid(attacker):
		mult = attacker.damage_mult
	var dmg: float = float(a.get("dmg", 5.0)) * mult
	var was_stunned := state == S.HURT or state == S.LAUNCHED
	var blockable: bool = not a.get("unblockable", false) and not a.get("low", false)
	if state == S.BLOCK and facing == -dir and blockable and parry_window > 0.0:
		parry_window = 0.0
		energy = minf(100.0, energy + 15.0)
		invuln = 0.25
		return 3
	if state == S.BLOCK and facing == -dir and blockable:
		hp = maxf(1.0, hp - dmg * 0.1)
		velocity.x = dir * 90.0 * (1.0 - knockback_resist)
		block_stun = 0.15
		energy = minf(100.0, energy + 3.0)
		return 0
	hp -= dmg
	flash = 0.1
	energy = minf(100.0, energy + dmg * 0.5)
	combo_taken += 1
	if state == S.LAUNCHED:
		juggle += 1
	damaged.emit(self)
	var kb: Vector2 = a.get("kb", Vector2(60, 0))
	kb = Vector2(kb.x * dir * (1.0 - knockback_resist), kb.y * (1.0 - knockback_resist * 0.5))
	facing = -dir
	if hp <= 0.0:
		hp = 0.0
		_die(kb, dir)
		return 2 if was_stunned else 1
	if a.get("launch", false) or state == S.LAUNCHED or not is_on_floor():
		set_state(S.LAUNCHED)
		state_time = 0.0
		velocity = Vector2(kb.x, minf(kb.y, -120.0))
	else:
		set_state(S.HURT)
		state_time = 0.0
		stun_time = float(a.get("stun", 0.3)) * hitstun_mult
		velocity.x = kb.x
	return 2 if was_stunned else 1


func _die(kb: Vector2, dir: float) -> void:
	if dead:
		return
	dead = true
	set_state(S.DEAD)
	var vx := kb.x * 1.4
	if absf(vx) < 60.0:
		vx = dir * 150.0
	velocity = Vector2(vx, -230.0)
	died.emit(self)


func kill() -> void:
	if not dead:
		hp = 0.0
		_die(Vector2(-facing * 120.0, -200.0), -facing)


# ------------------------------------------------------------ animation / drawing

func _pose_name() -> String:
	match state:
		S.IDLE:
			return "idle" if fmod(anim_t, 1.2) < 0.6 else "idle2"
		S.WALK:
			return "walk_a" if fmod(anim_t, 0.36) < 0.18 else "walk_b"
		S.JUMP:
			return "jump" if velocity.y < 0.0 else "fall"
		S.CROUCH:
			return "crouch"
		S.BLOCK:
			return "block"
		S.DASH:
			return "airdash" if dash_air else "dash"
		S.WALL:
			return "wallslide"
		S.ATTACK:
			if attack.is_empty():
				return "idle"
			if attack_phase == 0:
				return str(attack["w"])
			if attack_phase == 1:
				if attack.has("alt") and multi_count % 2 == 1:
					return str(attack["alt"])
				return str(attack["h"])
			if state_time < float(attack["recovery"]) * 0.45:
				return str(attack["h"])
			return "idle" if is_on_floor() else "fall"
		S.HURT:
			return "hurt"
		S.LAUNCHED:
			return "launched"
		S.DOWN:
			return "lying"
		S.GETUP:
			return "crouch"
		S.DEAD:
			return "lying" if is_on_floor() and state_time > 0.15 else "launched"
		S.VICTORY:
			return "victory"
		S.INTRO:
			if absf(velocity.x) > 1.0:
				return "walk_a" if fmod(anim_t, 0.36) < 0.18 else "walk_b"
			return "idle"
	return "idle"


func _update_pose(delta: float) -> void:
	var target: Dictionary = Poses.get_pose(_pose_name())
	var spd := 22.0
	if state == S.ATTACK and attack_phase == 1:
		spd = 45.0
	elif state == S.HURT or state == S.LAUNCHED or state == S.DEAD:
		spd = 30.0
	pose = Poses.blend(pose, target, clampf(delta * spd, 0.0, 1.0))


func _update_trails(delta: float) -> void:
	var fast := state == S.DASH or (state == S.LAUNCHED and velocity.length() > 150.0) \
		or (state == S.ATTACK and attack_phase == 1)
	ghost_t -= delta
	if fast and ghost_t <= 0.0:
		ghost_t = 0.035
		ghosts.push_front({"p": global_position, "pose": pose, "f": facing, "a": 1.0})
		if ghosts.size() > 6:
			ghosts.pop_back()
	for g in ghosts:
		g["a"] = float(g["a"]) - delta * 4.5
	while ghosts.size() > 0 and float(ghosts[ghosts.size() - 1]["a"]) <= 0.0:
		ghosts.pop_back()
	if state == S.ATTACK and attack_phase == 1 and attack.has("limb"):
		var limb: String = attack["limb"]
		if attack.has("alt") and multi_count % 2 == 1:
			limb = "hand_b"
		var lp: Vector2 = global_position + (pose[limb] as Vector2) * Vector2(facing * body_scale, body_scale)
		limb_trail.push_front({"p": lp, "a": 1.0})
		if limb_trail.size() > 9:
			limb_trail.pop_back()
	for q in limb_trail:
		q["a"] = float(q["a"]) - delta * 7.0
	while limb_trail.size() > 0 and float(limb_trail[limb_trail.size() - 1]["a"]) <= 0.0:
		limb_trail.pop_back()


func body_color() -> Color:
	match style:
		"ink":
			return ink_color
		"neon":
			return neon_color
		"shadow":
			return shadow_color
	return color


func _draw() -> void:
	var col := body_color()
	var accent := band_color
	if flash > 0.0:
		match style:
			"ink":
				col = Color(0.8, 0.1, 0.06)
			_:
				col = Color(1, 1, 1)
	var alpha := 1.0
	if invuln > 0.0 and not dead and state != S.DOWN and state != S.ATTACK and fmod(invuln, 0.12) < 0.06:
		alpha = 0.35
	var sc := body_scale
	# shadow
	if is_on_floor() and state != S.DOWN and not (dead and state_time > 0.15):
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.22))
		match style:
			"ink":
				draw_circle(Vector2.ZERO, 12.0 * sc, Color(0.1, 0.08, 0.06, 0.22 * alpha))
			"neon":
				draw_circle(Vector2.ZERO, 14.0 * sc, Color(col, 0.18 * alpha))
			_:
				draw_circle(Vector2.ZERO, 11.0 * sc, Color(0, 0, 0, 0.35 * alpha))
		draw_set_transform(Vector2.ZERO)
	# neon floor reflection
	if style == "neon" and level != null:
		var dy: float = float(level.ground_y) - global_position.y
		if dy >= -1.0 and dy < 70.0:
			draw_set_transform(Vector2(0.0, 2.0 * dy), 0.0, Vector2(1.0, -1.0))
			Style.draw_fighter(self, pose, facing, sc, style, col, accent, anim_t, 0.22 * alpha, true)
			draw_set_transform(Vector2.ZERO)
	# afterimages
	var gcol := col
	match style:
		"ink":
			gcol = Color(0.3, 0.27, 0.25)
		"neon":
			gcol = accent if accent.a > 0.0 else col
		"shadow":
			gcol = Color(0.25, 0.35, 0.5)
	for g in ghosts:
		var off: Vector2 = (g["p"] as Vector2) - global_position
		draw_set_transform(off)
		Style.draw_fighter(self, g["pose"], float(g["f"]), sc, style, gcol, accent, anim_t, float(g["a"]) * 0.55 * alpha, true)
	draw_set_transform(Vector2.ZERO)
	# energy aura
	if show_aura and energy >= 100.0 and not dead:
		var pulse := 0.5 + 0.5 * sin(anim_t * 10.0)
		match style:
			"ink":
				for k in 5:
					var a2 := anim_t * 3.0 + float(k) * TAU / 5.0
					var pp := Vector2(cos(a2) * 14.0, -24.0 + sin(a2) * 20.0) * sc
					Style.brush(self, pp, pp + Vector2(cos(a2 + 1.4), sin(a2 + 1.4)) * 7.0 * sc, 2.4 * sc, 0.3, Color(0.75, 0.1, 0.06, 0.6))
			"shadow":
				for k in 6:
					var a4 := fmod(anim_t * 0.8 + float(k) / 6.0, 1.0)
					var px := sin(float(k) * 2.3 + anim_t * 2.0) * 10.0 * sc
					draw_circle(Vector2(px, -6.0 * sc - a4 * 46.0 * sc), (2.6 - a4 * 2.0) * sc, Color(neon_color, 0.5 * (1.0 - a4)))
				draw_circle(Vector2(0, -24.0 * sc), 20.0 * sc, Color(neon_color, 0.04 + 0.03 * pulse))
			"neon":
				draw_circle(Vector2(0, -24.0 * sc), 22.0 * sc, Color(col, 0.06 + 0.05 * pulse))
				draw_arc(Vector2(0, -24.0 * sc), 20.0 * sc + pulse * 3.0, 0.0, TAU, 32, Color(col, 0.5), 1.2)
			_:
				for k in 8:
					var a3 := anim_t * 4.0 + float(k) * TAU / 8.0
					draw_rect(Rect2(Vector2(cos(a3) * 16.0, -24.0 + sin(a3) * 22.0) * sc, Vector2(2.5, 2.5)), Color(1.0, 0.9, 0.3, 0.9))
	# striking limb trail
	if limb_trail.size() >= 2:
		var pts := PackedVector2Array()
		for q in limb_trail:
			pts.append((q["p"] as Vector2) - global_position)
		var a0: float = float(limb_trail[0]["a"])
		match style:
			"ink":
				Style.ribbon(self, pts, 4.0 * sc, 0.4, Color(0.08, 0.07, 0.07, 0.55 * a0))
			"shadow":
				draw_polyline(pts, Color(0.85, 0.92, 1.0, 0.35 * a0), 2.0 * sc, true)
			"neon":
				var tc := accent if accent.a > 0.0 else col
				draw_polyline(pts, Color(tc, 0.18 * a0), 7.0 * sc, true)
				draw_polyline(pts, Color(tc, 0.8 * a0), 2.0 * sc, true)
				draw_polyline(pts, Color(1, 1, 1, 0.9 * a0), 0.8 * sc, true)
			_:
				draw_polyline(pts, Color(1, 1, 1, 0.75 * a0), 3.0 * sc)
	Style.draw_fighter(self, pose, facing, sc, style, col, accent, anim_t, alpha, false, neon_color)

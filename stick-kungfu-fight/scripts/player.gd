extends "res://scripts/fighter.gd"
## Player controlled stickman: keyboard / gamepad / touch input, combos and special moves.

signal combo_changed(count: int)

var controls_enabled := true
var combo := 0
var combo_t := 0.0
var time := 0.0
var drop_t := 0.0
var dash_time := -10.0
var dir_history: Array = []
var last_tok := ""
var last_tap_tok := ""
var last_tap_time := -10.0
var _prev := {}


func _ready() -> void:
	team = 0
	max_hp = 150.0
	hp = max_hp
	color = Color(0.96, 0.96, 0.96)
	band_color = Color(0.9, 0.12, 0.12)
	ink_color = Color(0.06, 0.05, 0.05)
	neon_color = Color(0.45, 0.95, 1.0)
	shadow_color = Color(0.03, 0.03, 0.045)
	move_speed = 105.0
	energy = 30.0
	show_aura = true
	super._ready()


## Edge detection done by polling so it also works with touch buttons.
func _edge(action: String) -> bool:
	var now := Input.is_action_pressed(action)
	var was: bool = _prev.get(action, false)
	_prev[action] = now
	return now and not was


func _think(delta: float) -> void:
	time += delta
	if combo_t > 0.0:
		combo_t -= delta
		if combo_t <= 0.0:
			combo = 0
			combo_changed.emit(0)
	var e_jump := _edge("jump")
	var e_up := _edge("up")
	var e_punch := _edge("punch")
	var e_kick := _edge("kick")
	var e_special := _edge("special")
	var e_block := _edge("block")
	if e_block:
		parry_window = 0.2
	_update_wall()
	if drop_t > 0.0:
		drop_t -= delta
		if drop_t <= 0.0:
			collision_mask = 1
	if not controls_enabled or dead:
		if can_act() and is_on_floor() and state != S.IDLE:
			velocity.x = 0.0
			set_state(S.IDLE)
		return
	var x := Input.get_axis("left", "right")
	var down := Input.is_action_pressed("down")
	_record_dir(x, down)
	if e_punch:
		_attack_input("punch", x, down)
	if e_kick:
		_attack_input("kick", x, down)
	if e_special:
		_special_input()
	if not can_act():
		return
	# wall slide: falling while pushing into a wall
	if state == S.JUMP and velocity.y > 0.0 and wall_dir != 0.0 and signf(x) == wall_dir and wall_lock <= 0.0:
		set_state(S.WALL)
		facing = -wall_dir
	elif state == S.WALL and absf(x) > 0.5 and signf(x) == -wall_dir and not (e_jump or e_up):
		set_state(S.JUMP)
	if Input.is_action_pressed("block") and is_on_floor():
		set_block(true)
		return
	if state == S.BLOCK:
		set_block(false)
	var want_jump := e_jump or e_up
	if want_jump and down and is_on_floor() and _on_platform():
		_drop()
		return
	if want_jump:
		do_jump()
	if down and is_on_floor() and state != S.JUMP:
		do_crouch(true)
	else:
		if state == S.CROUCH:
			do_crouch(false)
		do_move(x)


## Which side a wall is touching (stage edge, locked screen edge or a solid pillar): -1, 0 or 1.
func _update_wall() -> void:
	wall_dir = 0.0
	if is_on_floor():
		return
	if is_on_wall():
		wall_dir = -signf(get_wall_normal().x)
	elif level != null:
		wall_dir = level.bound_side(self)


func _on_platform() -> bool:
	return level != null and global_position.y < level.ground_y - 4.0


func _drop() -> void:
	collision_mask = 0
	drop_t = 0.2
	velocity.y = 40.0
	set_state(S.JUMP)


func _attack_input(btn: String, x: float, down: bool) -> void:
	if btn == "punch":
		var q := _qcf_dir()
		if q != 0.0 and energy >= 35.0:
			if state == S.ATTACK and attack_phase >= 1:
				queued_attack = "chi"
				dir_history.clear()
				return
			if can_act() and is_on_floor():
				facing = q
				start_attack("chi")
				dir_history.clear()
				return
		if state == S.DASH or (time - dash_time < 0.15):
			if start_attack("palm"):
				return
	if state == S.ATTACK:
		var chain: Dictionary = attack.get("chain", {})
		if chain.has(btn):
			queued_attack = str(chain[btn])
		return
	if not can_act():
		return
	if absf(x) > 0.5:
		facing = signf(x)
	if not is_on_floor():
		if down:
			if start_attack("pogo"):
				velocity.y = maxf(velocity.y, 160.0)
			return
		start_attack("airkick" if btn == "kick" else "airpunch")
		return
	if down:
		start_attack("uppercut" if btn == "punch" else "sweep")
		return
	start_attack("jab" if btn == "punch" else "kick")


func _special_input() -> void:
	var move := ""
	if energy >= 100.0:
		move = "hundred"
	elif energy >= 35.0:
		move = "chi"
	else:
		Sfx.play("denied")
		return
	if state == S.ATTACK:
		if attack_phase >= 1:
			queued_attack = move
	elif can_act() and is_on_floor():
		start_attack(move)


## Direction history for motion inputs (quarter circle) and double-tap dash.
func _record_dir(x: float, down: bool) -> void:
	var tok := ""
	if down:
		tok = "D"
	if x > 0.5:
		tok += "R"
	elif x < -0.5:
		tok += "L"
	if tok == last_tok:
		return
	if (tok == "R" or tok == "L") and last_tok == "":
		if tok == last_tap_tok and time - last_tap_time < 0.25:
			do_dash(1.0 if tok == "R" else -1.0)
			dash_time = time
			last_tap_tok = ""
		else:
			last_tap_tok = tok
			last_tap_time = time
	last_tok = tok
	dir_history.append({"d": tok, "t": time})
	while dir_history.size() > 0 and time - float(dir_history[0]["t"]) > 0.6:
		dir_history.pop_front()


## Down, down-forward, forward within 0.5 s. Returns the forward direction or 0.
func _qcf_dir() -> float:
	for side in [1.0, -1.0]:
		var s := "R" if side > 0.0 else "L"
		var seq := ["D", "D" + s, s]
		var i := 0
		for h in dir_history:
			if time - float(h["t"]) > 0.5:
				continue
			if h["d"] == seq[i]:
				i += 1
				if i == seq.size():
					return side
	return 0.0


func _on_hit_landed(target, res: int, a: Dictionary) -> void:
	super._on_hit_landed(target, res, a)
	if res == 2 and combo_t > 0.0:
		combo += 1
	else:
		combo = 1
	combo_t = 1.0
	var dmg: float = a.get("dmg", 5.0)
	Game.score += int(dmg * 10.0) * maxi(1, combo)
	energy = minf(100.0, energy + 2.0)
	combo_changed.emit(combo)


func start_attack(attack_id: String, from_chain: bool = false) -> bool:
	var ok: bool = super.start_attack(attack_id, from_chain)
	if ok and attack_id == "hundred" and level != null:
		level.on_super(self)
	return ok

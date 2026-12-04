extends "res://scripts/fighter.gd"
## AI controlled stickman. Used for regular enemies and stage bosses.

var kind := "grunt"
var is_boss := false
var boss_name := ""
var moves: Array = [["jab"]]
var specials: Array = []
var aggression := 0.4
var reaction := 0.5
var block_chance := 0.1
var pref_range := 22.0
var score_value := 100
var burst_threshold := 99
var summon := false
var jumpy := 0.0

var think_cd := 0.3
var attack_cd := 0.8
var block_t := 0.0
var intent := 0.0
var combo_seq: Array = []
var pending_air := false
var last_seen_attack := -1
var phase2 := false
var fade_t := 0.0


func setup(cfg: Dictionary) -> void:
	kind = str(cfg.get("kind", "grunt"))
	max_hp = float(cfg.get("hp", 30.0))
	hp = max_hp
	move_speed = float(cfg.get("speed", 60.0))
	color = cfg.get("color", Color(0.6, 0.6, 0.6))
	band_color = cfg.get("band", Color(0, 0, 0, 0))
	ink_color = color.darkened(0.62)
	neon_color = cfg.get("neon", color)
	shadow_color = color.darkened(0.84)
	moves = cfg.get("moves", [["jab"]])
	specials = cfg.get("specials", [])
	aggression = float(cfg.get("aggr", 0.4))
	reaction = float(cfg.get("react", 0.5))
	block_chance = float(cfg.get("block", 0.1))
	pref_range = float(cfg.get("range", 22.0))
	score_value = int(cfg.get("score", 100))
	body_scale = float(cfg.get("scale", 1.0))
	damage_mult = float(cfg.get("dmg", 1.0))
	knockback_resist = float(cfg.get("kbres", 0.0))
	hitstun_mult = float(cfg.get("stunmult", 1.0))
	burst_threshold = int(cfg.get("burst", 99))
	summon = bool(cfg.get("summon", false))
	jumpy = float(cfg.get("jumpy", 0.0))
	team = 1
	turn_with_move = false
	attack_cd = randf_range(0.5, 1.2)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if dead and is_on_floor() and state_time > 0.9:
		fade_t += delta
		modulate.a = clampf(1.0 - fade_t / 0.6, 0.0, 1.0)
		if fade_t >= 0.6:
			queue_free()


func _think(delta: float) -> void:
	if dead or level == null:
		return
	if is_boss:
		energy = minf(100.0, energy + 6.0 * delta)
	var tgt = level.player
	var active: bool = level.phase == "play" or level.phase == "boss"
	if tgt == null or not is_instance_valid(tgt) or tgt.dead or not active:
		if can_act() and is_on_floor():
			do_move(0.0)
			if state == S.BLOCK:
				set_block(false)
		return
	attack_cd -= delta
	think_cd -= delta
	var dx: float = tgt.global_position.x - global_position.x
	var dy: float = tgt.global_position.y - global_position.y
	var adx := absf(dx)
	var toward := signf(dx) if dx != 0.0 else facing

	if pending_air:
		if not is_on_floor() and velocity.y > -140.0 and state == S.JUMP:
			pending_air = false
			start_attack("airkick")
		elif is_on_floor() and state_time > 0.2:
			pending_air = false
		return

	if not can_act():
		return
	if state != S.DASH:
		facing = toward

	# react to the player's attacks with a block
	if tgt.state == S.ATTACK and tgt.attack_serial != last_seen_attack and adx < 60.0:
		last_seen_attack = tgt.attack_serial
		if randf() < block_chance and is_on_floor():
			block_t = 0.45
	if block_t > 0.0:
		block_t -= delta
		set_block(true)
		return
	elif state == S.BLOCK:
		set_block(false)

	if think_cd <= 0.0:
		think_cd = reaction * randf_range(0.6, 1.3)
		_decide(adx, dy, toward)

	if state == S.IDLE or state == S.WALK or state == S.JUMP:
		do_move(intent * toward)
		facing = toward


func _decide(adx: float, dy: float, toward: float) -> void:
	intent = 0.0
	var can_attack: bool = attack_cd <= 0.0 and level.can_enemy_attack(self)
	if can_attack:
		if specials.has("hundred") and energy >= 100.0 and adx < 34.0 and randf() < 0.5:
			_attack(["hundred"])
			return
		if specials.has("chi") and adx > 90.0 and energy >= 35.0 and absf(dy) < 30.0 and randf() < 0.45:
			_attack(["chi"])
			return
		if specials.has("palm") and adx > 45.0 and adx < 120.0 and absf(dy) < 20.0 and randf() < 0.3:
			_attack(["palm"])
			return
	if specials.has("dash") and adx > 110.0 and is_on_floor() and randf() < 0.3:
		do_dash(toward)
		return
	# player is on a platform above: jump after them
	if dy < -35.0 and adx < 90.0 and is_on_floor() and randf() < 0.6:
		do_jump()
		velocity.x = toward * move_speed
		intent = 1.0
		return
	# player is below: walk off the platform
	if dy > 35.0:
		intent = 1.0
		return
	var reach := pref_range * body_scale + 6.0
	if adx <= reach:
		if can_attack and randf() < aggression + 0.25:
			var seq: Array = moves[randi() % moves.size()]
			_attack(seq)
		else:
			intent = -0.5 if randf() < 0.3 else 0.0
	else:
		intent = 1.0
		if can_attack and jumpy > 0.0 and adx < 110.0 and is_on_floor() and randf() < jumpy:
			_attack(["airkick"])


func _attack(seq: Array) -> void:
	if seq.is_empty():
		return
	var first: String = seq[0]
	attack_cd = lerpf(1.6, 0.5, aggression) + randf() * 0.6
	if first == "airkick":
		if is_on_floor():
			do_jump()
			velocity.x = facing * move_speed * 1.5
			pending_air = true
		return
	if start_attack(first):
		combo_seq = seq.slice(1).duplicate()


func _auto_chain() -> String:
	if combo_seq.is_empty():
		return ""
	if attack_hit_ids.is_empty() and randf() < 0.6:
		combo_seq.clear()
		return ""
	return str(combo_seq.pop_front())


func _on_recovered() -> void:
	var taken := combo_taken
	super._on_recovered()
	if taken >= burst_threshold and not dead:
		invuln = 0.3
		start_attack("burst")


func receive_hit(a: Dictionary, dir: float, attacker) -> int:
	var r: int = super.receive_hit(a, dir, attacker)
	if r > 0:
		block_t = 0.0
		pending_air = false
	if is_boss and not phase2 and not dead and hp < max_hp * 0.5:
		phase2 = true
		aggression = minf(1.0, aggression + 0.2)
		move_speed *= 1.2
		reaction *= 0.8
		energy = 100.0
		combo_taken = 99
		if level:
			level.on_boss_rage(self)
	return r

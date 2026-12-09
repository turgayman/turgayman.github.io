extends Node3D
## Shared base for the player and enemies: side-view physics against the stage's world,
## health, attacks with timed hitboxes, getting hit, and the 3D rig that draws the body.

const RigScript = preload("res://scripts/rig.gd")
const Poses = preload("res://scripts/poses.gd")

var stage  # stage.gd
var world  # world.gd
var rig  # rig.gd (or another visual with the same methods)

var pos := Vector2.ZERO  # feet centre
var vel := Vector2.ZERO
var facing := 1.0
var hw := 0.22
var h := 1.5
var on_floor := false
var on_oneway := false
var wall_dir := 0  # -1 wall on the left, 1 on the right
var hit_wall := 0
var team := 1
var hp := 1
var max_hp := 1
var alive := true
var weight := 1.0  # knockback divisor
var flies := false
var z_depth := 0.0

var state := "idle"
var state_t := 0.0
var invuln := 0.0
var stun := 0.0
var drop_t := 0.0

# current attack
var atk := {}
var atk_name := ""
var atk_t := 0.0
var atk_hits: Array = []
var anim_t := 0.0


func _init_rig(opts: Dictionary) -> void:
	rig = RigScript.new()
	add_child(rig)
	rig.setup(opts)
	rig.face(facing, true)


func set_state(s: String) -> void:
	if state != s:
		state = s
		state_t = 0.0


func rect() -> Rect2:
	return Rect2(pos.x - hw, pos.y, hw * 2.0, h)


func hurtbox() -> Rect2:
	return Rect2(pos.x - hw - 0.05, pos.y, hw * 2.0 + 0.1, h + 0.12)


func center() -> Vector2:
	return pos + Vector2(0, h * 0.55)


func can_be_hit() -> bool:
	return alive and invuln <= 0.0


# ---------------------------------------------------------------- physics

func move(dt: float) -> void:
	hit_wall = 0
	_move_x(vel.x * dt)
	_move_y(vel.y * dt)
	_update_wall()


func _move_x(dx: float) -> void:
	if dx == 0.0:
		return
	var old := pos.x
	pos.x += dx
	var hits: Array[Rect2] = world.solids_in(rect())
	if hits.is_empty():
		return
	# step-up assist: barely clipping a ledge with the feet lifts you on top
	var top := -INF
	for s in hits:
		top = maxf(top, s.end.y)
	if not flies and top - pos.y > 0.0 and top - pos.y < 0.12 and vel.y <= 0.5:
		var up := Rect2(pos.x - hw, top + 0.001, hw * 2.0, h)
		if world.solids_in(up).is_empty():
			pos.y = top + 0.001
			return
	if dx > 0.0:
		var m := INF
		for s in hits:
			m = minf(m, s.position.x)
		pos.x = minf(old, m - hw - 0.0005)
		hit_wall = 1
	else:
		var m2 := -INF
		for s in hits:
			m2 = maxf(m2, s.end.x)
		pos.x = maxf(old, m2 + hw + 0.0005)
		hit_wall = -1
	vel.x = 0.0


func _move_y(dy: float) -> void:
	var was_floor := on_floor
	on_floor = false
	on_oneway = false
	if dy == 0.0:
		dy = -0.0001
	var old_bottom := pos.y
	pos.y += dy
	var hits: Array[Rect2] = world.solids_in(rect())
	if not hits.is_empty():
		if dy < 0.0:
			var top := -INF
			for s in hits:
				top = maxf(top, s.end.y)
			pos.y = top
			if vel.y < 0.0:
				_landed(vel.y, was_floor)
			vel.y = 0.0
			on_floor = true
		else:
			# head bump: try nudging sideways around a corner first
			for step in [0.06, 0.12, 0.18]:
				for sg in [-1.0, 1.0]:
					var r2 := rect()
					r2.position.x += sg * step
					if world.solids_in(r2).is_empty():
						pos.x += sg * step
						return
			var bot := INF
			for s in hits:
				bot = minf(bot, s.position.y)
			pos.y = bot - h - 0.0005
			vel.y = minf(vel.y, 0.0)
		return
	if dy < 0.0 and drop_t <= 0.0 and not flies:
		var top2: float = world.oneway_land(rect(), old_bottom)
		if top2 > -INF:
			pos.y = top2
			if vel.y < 0.0:
				_landed(vel.y, was_floor)
			vel.y = 0.0
			on_floor = true
			on_oneway = true


func _landed(_impact: float, _was_floor: bool) -> void:
	pass


func _update_wall() -> void:
	wall_dir = 0
	if on_floor:
		return
	var r := rect()
	var lr := Rect2(r.position.x - 0.06, r.position.y + 0.3, 0.06, r.size.y - 0.5)
	var rr := Rect2(r.end.x, r.position.y + 0.3, 0.06, r.size.y - 0.5)
	var left: bool = not world.solids_in(lr).is_empty()
	var right: bool = not world.solids_in(rr).is_empty()
	if right and not left:
		wall_dir = 1
	elif left and not right:
		wall_dir = -1


# ---------------------------------------------------------------- attacks

func start_attack(nm: String, data: Dictionary) -> void:
	atk = data
	atk_name = nm
	atk_t = 0.0
	atk_hits.clear()


func attacking() -> bool:
	return not atk.is_empty()


func atk_phase() -> String:
	if atk.is_empty():
		return ""
	var s: float = atk.get("start", 0.1)
	var a: float = atk.get("active", 0.1)
	if atk_t < s:
		return "start"
	if atk_t < s + a:
		return "active"
	return "recover"


func atk_total() -> float:
	return float(atk.get("start", 0.1)) + float(atk.get("active", 0.1)) + float(atk.get("recover", 0.2))


func end_attack() -> void:
	atk = {}
	atk_name = ""


## The attack's hitbox in world space, or an empty Rect2 when not active.
func hitbox() -> Rect2:
	if atk_phase() != "active":
		return Rect2()
	var b: Rect2 = atk["box"]
	if facing > 0.0:
		return Rect2(pos.x + b.position.x, pos.y + b.position.y, b.size.x, b.size.y)
	return Rect2(pos.x - b.position.x - b.size.x, pos.y + b.position.y, b.size.x, b.size.y)


## Called by the stage when this fighter's attack connects.
func on_hit_landed(_victim, _info: Dictionary) -> void:
	pass


## Returns true if the hit was taken (false when blocked / ignored).
func take_hit(dmg: int, kb: Vector2, info: Dictionary) -> bool:
	if not can_be_hit():
		return false
	hp -= dmg
	vel = kb / weight
	rig.flash(Color(1, 1, 1), 0.09)
	if hp <= 0:
		hp = 0
		die(info)
	return true


func die(_info: Dictionary) -> void:
	alive = false


# ---------------------------------------------------------------- render sync

func sync_visual(dt: float) -> void:
	position = Vector3(pos.x, pos.y, z_depth)
	rig.face(facing)
	rig.tick(dt)


## Drives a motion capture strike so that its impact lands on the attack's active window:
## the wind-up is squeezed into the start phase, the impact is held through the active
## phase, and the follow-through plays out over the recovery.
func drive_strike(nm: String, lead: float = 0.3, tail: float = 0.45) -> void:
	var hit: float = RigScript.clip_hit(nm)
	var ln: float = RigScript.clip_len(nm)
	var st: float = atk.get("start", 0.1)
	var ac: float = atk.get("active", 0.1)
	var rc: float = atk.get("recover", 0.2)
	var t0 := maxf(0.0, hit - lead)
	var t: float
	if atk_t < st:
		var k := clampf(atk_t / st, 0.0, 1.0)
		t = lerpf(t0, hit, k * k * (3.0 - 2.0 * k) * 0.35 + k * 0.65)
	elif atk_t < st + ac:
		t = lerpf(hit, hit + 0.05, (atk_t - st) / ac)
	else:
		t = lerpf(hit + 0.05, minf(ln, hit + tail), clampf((atk_t - st - ac) / rc, 0.0, 1.0))
	rig.drive(nm, t, 0.05)

extends RefCounted
## World bosses. Each boss is one node that draws itself, its attacks and its minions in level
## coordinates (the node stays at the origin). Blip beats a boss by jumping on its head while it
## is tired; touching it anywhere else (or its attacks) is deadly. The level asks `hits(rect)`
## every tick like any other hazard, and that is also where stomps are detected.

const Geom = preload("res://scripts/geom.gd")
const BossArt = preload("res://scripts/boss_art.gd")
const INK := Color(0.16, 0.16, 0.23)
const BossDefsRef = preload("res://scripts/boss_defs.gd")


static func make(kind: String) -> Node2D:
	var d := BossDefsRef.get_def(kind)
	var b: Node2D = _make_classic(String(d.get("classic", kind))) if d.is_empty() or d.has("classic") else null
	if b == null:
		var m := Monster.new()
		m.set_def(kind)
		return m
	if d.has("name"):
		b.set_meta("title", d["name"])
		b.set_meta("subtitle", d["sub"])
	return b


static func _make_classic(kind: String) -> Node2D:
	match kind:
		"worm":
			return SandWorm.new()
		"bee":
			return QueenBee.new()
		"lava":
			return LavaLord.new()
	return KingSlime.new()


# ====================================================================== base

class Boss extends Node2D:
	var level
	var home := Vector2.ZERO  # where it stands at the start (feet)
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var max_hp := 3
	var hp := 3
	var title := "BOSS"
	var subtitle := ""
	var state := "intro"
	var st := 0.0
	var t := 0.0
	var flash := 0.0
	var inv := 0.0
	var defeated := false
	var face := -1.0
	var minions: Array = []
	var arena := Rect2()  # x range and floor for movement

	func setup(lv, p: Vector2, _d: Dictionary) -> void:
		level = lv
		home = p
		z_index = 4
		arena = Rect2(96.0, 0.0, lv.width_px - 192.0, p.y)
		hp = max_hp
		pos = home
		_init_boss()
		if has_meta("title"):
			title = String(get_meta("title"))
			subtitle = String(get_meta("subtitle"))
		go("intro")

	func _init_boss() -> void:
		pass

	## Player died: back to the start. The damage done so far stays (kind to the player).
	func reset() -> void:
		if defeated or state == "intro":
			return
		_go_home()

	## Level restarted from the menu: the fight starts over.
	func full_reset() -> void:
		defeated = false
		hp = max_hp
		_go_home()

	func _go_home() -> void:
		pos = home
		vel = Vector2.ZERO
		minions.clear()
		inv = 0.0
		go("wait")

	func go(s: String) -> void:
		state = s
		st = 0.0

	func ground() -> float:
		return home.y

	func player_pos() -> Vector2:
		return level.player_pos()

	func intro_len() -> float:
		return 2.6

	func health_frac() -> float:
		return float(hp) / float(max_hp)

	# --- override points
	func stomp_rect() -> Rect2:
		return Rect2()

	func body_hits(_r: Rect2) -> bool:
		return false

	func vulnerable() -> bool:
		return false

	func _think(_dt: float) -> void:
		pass

	func tick(dt: float) -> void:
		t += dt
		st += dt
		flash = maxf(0.0, flash - dt * 4.0)
		inv = maxf(0.0, inv - dt)
		if state == "wait":
			# after a respawn give Blip a moment
			if st > 1.0:
				go("idle")
		elif state == "dying":
			_tick_dying(dt)
		elif state != "gone":
			_think(dt)
		_tick_minions(dt)
		queue_redraw()

	func _tick_dying(dt: float) -> void:
		flash = 0.5 + 0.5 * sin(st * 40.0)
		if int(st * 20.0) != int((st - dt) * 20.0):
			var c := stomp_rect().get_center() + Vector2(randf_range(-80, 80), randf_range(-40, 80))
			level.fx.ring(c, Color(1, 1, 1), 70.0)
			level.fx.puff(c, 6, Color(1.0, 0.9, 0.6, 0.9))
			Sfx.play("splat", -6.0, randf_range(0.7, 1.2))
		if st > 1.5:
			go("gone")
			_explode()
			level.boss_defeated(self)

	func _explode() -> void:
		var c := stomp_rect().get_center() + Vector2(0, 40)
		level.fx.ring(c, Color(1, 1, 1), 240.0)
		level.fx.ring(c, level.gem_color, 170.0)
		level.fx.death_effect("death_confetti", c, Vector2(0, -300))
		level.fx.death_effect("death_stars", c, Vector2.ZERO)
		Sfx.play("crystal", 0.0, 0.8)
		Sfx.play("death", -2.0, 0.6)

	func hits(r: Rect2) -> bool:
		if defeated or state in ["intro", "dying", "gone"]:
			return _minion_hits(r)
		var pl = level.player
		var sr := stomp_rect()
		if sr.size.x > 0.0 and pl.vel.y > 0.0 and r.intersects(sr) and r.end.y < sr.position.y + 34.0:
			if vulnerable() and inv <= 0.0:
				_take_hit()
				pl.bounce(1150.0)
			else:
				pl.bounce(900.0)
				_bonk()
			return false
		if _minion_hits(r):
			return true
		return body_hits(r)

	func _bonk() -> void:
		Sfx.play("spring", -6.0, 1.3)
		flash = 0.3

	func _take_hit() -> void:
		hp -= 1
		flash = 1.0
		inv = 0.9
		level.boss_hit(self, stomp_rect().get_center())
		if hp <= 0:
			defeated = true
			minions.clear()
			go("dying")
		else:
			_on_hit()

	func _on_hit() -> void:
		go("hurt")

	# --- minions: small dictionaries {k, p, v, r, life, ...}
	func _minion_hits(r: Rect2) -> bool:
		var pl = level.player
		for m in minions:
			if m.get("dead", false):
				continue
			if m.get("stompable", false) and pl.vel.y > 0.0 and r.end.y < float(m["p"].y) - float(m["r"]) * 0.2 \
					and Geom.circle_hits_rect(m["p"], float(m["r"]) + 6.0, r):
				m["dead"] = true
				pl.bounce(850.0)
				level.fx.splat(m["p"], Vector2(0, -200)) if m.get("goo", false) else level.fx.puff(m["p"], 10, Color(1, 1, 1, 0.9))
				Sfx.play("splat", -4.0, 1.4)
				continue
			if _minion_rect_hit(m, r):
				return true
		return false

	func _minion_rect_hit(m: Dictionary, r: Rect2) -> bool:
		match String(m["k"]):
			"wave":
				var h := float(m.get("h", 40.0))
				return Rect2(m["p"] - Vector2(16, h), Vector2(32, h)).intersects(r)
		return Geom.circle_hits_rect(m["p"], float(m["r"]), r)

	func _tick_minions(dt: float) -> void:
		var i := 0
		while i < minions.size():
			var m: Dictionary = minions[i]
			m["age"] = float(m.get("age", 0.0)) + dt
			if m.get("dead", false) or float(m.get("age", 0.0)) > float(m["life"]):
				minions.remove_at(i)
				continue
			_tick_minion(m, dt)
			i += 1

	func _tick_minion(m: Dictionary, dt: float) -> void:
		var v: Vector2 = m["v"]
		v.y += float(m.get("g", 0.0)) * dt
		m["v"] = v
		m["p"] = m["p"] + v * dt
		if m["k"] == "wave":
			var x: float = m["p"].x
			if x < 64.0 or x > level.width_px - 64.0:
				m["dead"] = true
			if int(float(m.get("age", 0.0)) * 30.0) % 2 == 0:
				level.fx.dust(m["p"], Vector2(-signf(v.x) * 60.0, -80.0), 0.8)
		elif m.get("solid_kill", true) and level.point_solid(m["p"] + v.normalized() * float(m["r"]) * 0.6):
			m["dead"] = true
			_minion_burst(m)

	func _minion_burst(m: Dictionary) -> void:
		level.fx.puff(m["p"], 6, Color(1, 1, 1, 0.8))

	func _draw_minions() -> void:
		for m in minions:
			match String(m["k"]):
				"wave":
					var p: Vector2 = m["p"]
					var h := float(m.get("h", 40.0))
					var a := clampf(1.0 - float(m.get("age", 0.0)) / float(m["life"]) + 0.3, 0.0, 1.0)
					var col: Color = m.get("c", Color(1, 1, 1))
					var pts := PackedVector2Array([p + Vector2(-26, 0), p + Vector2(-8, -h), p + Vector2(8, -h * 0.85), p + Vector2(26, 0)])
					draw_colored_polygon(pts, Color(col, 0.85 * a))
					draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3]]), Color(INK, a), 4.0, true)
				_:
					_draw_minion(m)

	func _draw_minion(_m: Dictionary) -> void:
		pass

	func _draw() -> void:
		_draw_minions()
		if state == "gone":
			return
		_draw_boss()

	func _draw_boss() -> void:
		pass

	func white_mix(c: Color) -> Color:
		return c.lerp(Color.WHITE, clampf(flash, 0.0, 1.0) * 0.8)


# ====================================================================== 1: King Slime

## Hops at Blip; every landing sends shock waves along the floor. After a few hops it is
## worn out and sits flat for a moment: jump on its crown. Each hit spits out little slimes.
class KingSlime extends Boss:
	var hops := 0
	var sq := Vector2.ONE
	var body := Color(0.38, 0.85, 0.55)
	var dark := Color(0.2, 0.6, 0.4)
	var tired_col := Color(0.5, 0.75, 0.6)
	var w := 190.0
	var h := 150.0

	func _init_boss() -> void:
		max_hp = 3
		hp = max_hp
		title = "KRAL SÜMÜK"
		subtitle = "Yeşil Vadi'nin bekçisi"

	func _phase() -> int:
		return max_hp - hp

	func hops_needed() -> int:
		return 3 if _phase() < 2 else 4

	func stomp_rect() -> Rect2:
		var hh := h * sq.y
		return Rect2(pos.x - w * sq.x * 0.36, pos.y - hh - 10.0, w * sq.x * 0.72, 46.0)

	func body_hits(r: Rect2) -> bool:
		if state in ["tired", "wait"]:
			return false  # worn out: safe to stand next to it
		var hh := h * sq.y
		var br := Rect2(pos.x - w * sq.x * 0.42, pos.y - hh * 0.82, w * sq.x * 0.84, hh * 0.82)
		return br.intersects(r)

	func vulnerable() -> bool:
		return state == "tired"

	func _think(dt: float) -> void:
		var tgt_sq := Vector2.ONE
		match state:
			"intro":
				# falls from the sky and lands with a thud
				if st < 1.0:
					pos = home + Vector2(0, -760.0 * (1.0 - st) * (1.0 - st))
					tgt_sq = Vector2(0.8, 1.25)
				elif st < 1.05:
					pos = home
					_land(false)
				else:
					tgt_sq = Vector2(1.0 + sin(st * 6.0) * 0.06, 1.0 - sin(st * 6.0) * 0.06)
				if st > intro_len():
					go("idle")
			"idle":
				face = signf(player_pos().x - pos.x) if absf(player_pos().x - pos.x) > 10.0 else face
				tgt_sq = Vector2(1.12, 0.86) if st > 0.25 else Vector2(1.0, 1.0)
				if st > 0.5 - 0.08 * float(_phase()):
					_start_hop(player_pos().x)
			"hop":
				vel.y += 3000.0 * dt
				pos += vel * dt
				pos.x = clampf(pos.x, arena.position.x + w * 0.4, arena.end.x - w * 0.4)
				tgt_sq = Vector2(0.85, 1.2) if vel.y < 0.0 else Vector2(0.95, 1.08)
				if vel.y > 0.0 and pos.y >= ground():
					pos.y = ground()
					hops += 1
					# the landing that wears it out is a calm one, so the opening is fair
					var worn := hops >= hops_needed()
					_land(not worn)
					if worn:
						hops = 0
						go("tired")
						for m in minions:
							if m["k"] == "fire":
								m["dead"] = true
								level.fx.puff(m["p"], 5, Color(1.0, 0.7, 0.3, 0.9))
					else:
						go("idle")
			"tired":
				tgt_sq = Vector2(1.25, 0.7)
				if int(st * 3.0) != int((st - dt) * 3.0):
					level.fx.sparkle(pos + Vector2(randf_range(-60, 60), -h * 0.8), Color(0.7, 0.9, 1.0))
				if st > 2.2 - 0.25 * float(_phase()):
					go("idle")
			"hurt":
				tgt_sq = Vector2(1.3, 0.65) if st < 0.15 else Vector2(1.0, 1.0)
				if st > 0.5:
					# jump away to the far side
					var far := arena.position.x + w * 0.6 if pos.x > level.width_px * 0.5 else arena.end.x - w * 0.6
					_start_hop(far)
		sq = sq.lerp(tgt_sq, 1.0 - exp(-dt * 14.0))

	func _start_hop(tx: float) -> void:
		var dur := 0.95 - 0.1 * float(_phase())
		tx = clampf(tx, arena.position.x + w * 0.4, arena.end.x - w * 0.4)
		vel = Vector2((tx - pos.x) / dur, -3000.0 * dur * 0.5)
		face = signf(tx - pos.x) if absf(tx - pos.x) > 1.0 else face
		sq = Vector2(1.3, 0.7)
		go("hop")
		Sfx.play("jump", -2.0, 0.55)

	func _land(waves: bool) -> void:
		sq = Vector2(1.45, 0.6)
		level.shake(14.0)
		Sfx.play("land", 2.0, 0.6)
		Sfx.play("crumble", -6.0, 0.7)
		level.fx.land_puff(pos, 1.0)
		Game.vibrate(60, 0.4)
		if waves:
			_land_attack()

	func _land_attack() -> void:
		var sp := 430.0 + 50.0 * float(_phase())
		for s: float in [-1.0, 1.0]:
			minions.append({"k": "wave", "p": Vector2(pos.x + s * w * 0.45, ground()), "v": Vector2(s * sp, 0),
				"r": 20.0, "life": 3.0, "h": 38.0, "c": body.lightened(0.3)})

	func _on_hit() -> void:
		go("hurt")
		vel = Vector2.ZERO
		# little slimes pop out
		for s: float in [-1.0, 1.0]:
			minions.append({"k": "slimelet", "p": pos + Vector2(s * 50.0, -h * 0.6), "v": Vector2(s * 260.0, -700.0),
				"r": 24.0, "life": 7.0, "g": 2400.0, "stompable": true, "goo": true, "solid_kill": false})

	func _tick_minion(m: Dictionary, dt: float) -> void:
		if m["k"] != "slimelet":
			super._tick_minion(m, dt)
			return
		var v: Vector2 = m["v"]
		v.y += 2400.0 * dt
		var p: Vector2 = m["p"] + v * dt
		if p.y >= ground() - float(m["r"]) * 0.8:
			p.y = ground() - float(m["r"]) * 0.8
			v.x *= 0.8
			# hop toward Blip
			if v.y > 0.0:
				var dir := signf(player_pos().x - p.x)
				v = Vector2(dir * randf_range(160, 260), -randf_range(500, 750))
		if p.x < 80.0 or p.x > level.width_px - 80.0:
			v.x = -v.x
			p.x = clampf(p.x, 80.0, level.width_px - 80.0)
		m["p"] = p
		m["v"] = v

	func _draw_minion(m: Dictionary) -> void:
		if m["k"] == "slimelet":
			var p: Vector2 = m["p"]
			var r: float = m["r"]
			var blink := float(m.get("age", 0.0)) > float(m["life"]) - 1.0 and int(float(m.get("age", 0.0)) * 10.0) % 2 == 0
			if blink:
				return
			var pts := PackedVector2Array()
			for k in 14:
				var a := PI + PI * float(k) / 13.0
				pts.append(p + Vector2(cos(a) * r * 1.1, sin(a) * r * 1.1 + r * 0.6))
			BossArt.outline_poly(self, pts, body.lightened(0.15))
			BossArt.eyes(self, p + Vector2(0, -r * 0.05), r * 0.38, r * 0.26, player_pos() - p, "angry", t)

	func _draw_boss() -> void:
		var hh := h * sq.y
		var ww := w * sq.x
		var base := pos
		var col := white_mix(body if state != "tired" else body.lerp(tired_col, 0.5))
		# shadow
		draw_colored_polygon(_ellipse(Vector2(pos.x, ground() + 2.0), ww * 0.5, 12.0), Color(0, 0, 0, 0.18))
		var pts := PackedVector2Array()
		for k in 25:
			var a := PI + PI * float(k) / 24.0
			var wob := 1.0 + sin(t * 5.0 + float(k) * 0.9) * 0.02
			pts.append(base + Vector2(cos(a) * ww * 0.5 * wob, sin(a) * hh * 0.92 * wob))
		pts.append(base + Vector2(ww * 0.5, 0))
		pts.append(base + Vector2(-ww * 0.5, 0))
		BossArt.outline_poly(self, pts, col)
		# darker belly and shine
		draw_colored_polygon(_ellipse(base + Vector2(0, -hh * 0.18), ww * 0.38, hh * 0.18), Color(dark, 0.35))
		draw_colored_polygon(_ellipse(base + Vector2(-ww * 0.22, -hh * 0.68), ww * 0.1, hh * 0.08), Color(1, 1, 1, 0.55))
		_draw_extra(base, ww, hh)
		var mood := "angry"
		if state == "tired" or state == "dying":
			mood = "dizzy"
		elif _phase() > 0 or state == "hop":
			mood = "angry"
		BossArt.eyes(self, base + Vector2(face * ww * 0.08, -hh * 0.55), ww * 0.16, ww * 0.085, (player_pos() - base).normalized(), mood, t)
		# mouth
		if state == "hop" or state == "hurt":
			draw_circle(base + Vector2(face * ww * 0.08, -hh * 0.3), ww * 0.07, INK)
		else:
			draw_arc(base + Vector2(face * ww * 0.08, -hh * 0.34), ww * 0.08, 0.2, PI - 0.2, 10, INK, 5.0, true)
		_draw_hat(base, ww, hh)
		if state == "tired":
			for k in 3:
				var a2 := t * 3.0 + TAU * float(k) / 3.0
				var sp := base + Vector2(cos(a2) * ww * 0.4, -hh - 26.0 + sin(a2) * 10.0)
				BossArt.outline_poly(self, BossArt.star_poly(sp, 12.0, t * 4.0), Color(1.0, 0.9, 0.3), 3.0)

	func _draw_extra(_base: Vector2, _ww: float, _hh: float) -> void:
		pass

	func _draw_hat(base: Vector2, ww: float, hh: float) -> void:
		BossArt.horns(self, base + Vector2(0, -hh * 0.86), ww * 0.5, Color(0.92, 0.88, 0.78))

	func _ellipse(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for k in 20:
			var a := TAU * float(k) / 20.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		return pts


# ====================================================================== 4: Lava Lord (a hotter King Slime)

## Like the King Slime, but every landing throws fireballs in arcs; when it is worn out it
## cools down to grey rock, and that is the moment to jump on it.
class LavaLord extends KingSlime:
	func _init_boss() -> void:
		max_hp = 5
		hp = max_hp
		title = "ATEŞ SÜMÜĞÜ LORDU"
		subtitle = "Mantar Mağarası'nın kalbi"
		body = Color(0.95, 0.42, 0.28)
		dark = Color(0.7, 0.2, 0.15)
		tired_col = Color(0.5, 0.48, 0.5)
		w = 200.0
		h = 160.0

	func hops_needed() -> int:
		return 3

	func _land_attack() -> void:
		var n := 3 + mini(2, _phase())
		for i in n:
			var a := -PI * 0.5 + (float(i) - float(n - 1) * 0.5) * 0.38
			var sp := randf_range(820.0, 1000.0)
			minions.append({"k": "fire", "p": pos + Vector2(0, -h * 0.8), "v": Vector2(cos(a), sin(a)) * sp,
				"r": 16.0, "life": 4.0, "g": 1500.0})
		if _phase() >= 2:
			super._land_attack()

	func _on_hit() -> void:
		go("hurt")
		vel = Vector2.ZERO
		level.fx.puff(pos + Vector2(0, -h * 0.6), 14, Color(1.0, 0.6, 0.3, 0.9))

	func _tick_minion(m: Dictionary, dt: float) -> void:
		if m["k"] == "fire" and int(float(m.get("age", 0.0)) * 60.0) % 3 == 0:
			level.fx.ember(m["p"])
		super._tick_minion(m, dt)

	func _minion_burst(m: Dictionary) -> void:
		level.fx.puff(m["p"], 6, Color(1.0, 0.6, 0.2, 0.9))

	func _draw_minion(m: Dictionary) -> void:
		if m["k"] == "fire":
			var p: Vector2 = m["p"]
			draw_circle(p, 26.0, Color(1.0, 0.55, 0.15, 0.22))
			draw_set_transform(p, (m["v"] as Vector2).angle() + PI, Vector2.ONE)
			draw_texture_rect(Game.tex("tiles/fireball"), Rect2(-30, -30, 60, 60), false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			super._draw_minion(m)

	func _draw_extra(base: Vector2, ww: float, hh: float) -> void:
		if state == "tired":
			# cracks in the cooled rock
			draw_polyline(PackedVector2Array([base + Vector2(-ww * 0.3, -hh * 0.2), base + Vector2(-ww * 0.15, -hh * 0.4), base + Vector2(-ww * 0.22, -hh * 0.6)]), INK, 4.0)
			draw_polyline(PackedVector2Array([base + Vector2(ww * 0.25, -hh * 0.15), base + Vector2(ww * 0.32, -hh * 0.45)]), INK, 4.0)
		elif int(t * 30.0) % 4 == 0:
			level.fx.ember(base + Vector2(randf_range(-ww * 0.4, ww * 0.4), -hh * randf_range(0.5, 1.0)))

	func _draw_hat(base: Vector2, ww: float, hh: float) -> void:
		if state == "tired":
			super._draw_hat(base, ww, hh)
			return
		# a crown of flames
		for k in 5:
			var x := (float(k) - 2.0) * ww * 0.12
			var fh := hh * (0.32 + 0.08 * sin(t * 12.0 + float(k) * 1.7)) * (1.0 - absf(float(k) - 2.0) * 0.15)
			var b := base + Vector2(x, -hh * 0.86)
			var pts := PackedVector2Array([b + Vector2(-ww * 0.07, 0), b + Vector2(0, -fh), b + Vector2(ww * 0.07, 0)])
			draw_colored_polygon(pts, Color(1.0, 0.65, 0.2))
			draw_colored_polygon(PackedVector2Array([b + Vector2(-ww * 0.035, 0), b + Vector2(0, -fh * 0.6), b + Vector2(ww * 0.035, 0)]), Color(1.0, 0.92, 0.5))


# ====================================================================== 2: Sand Worm

## Moves under the sand (a mound shows where), bursts out in a big arc and dives back in.
## After a few leaps it pokes its head up, dizzy: jump on its head.
class SandWorm extends Boss:
	var trail: Array = []  # head positions, newest last
	var leaps := 0
	var head := Vector2.ZERO
	var hv := Vector2.ZERO
	var mound_x := 0.0
	var launched := false
	const SEG := 9
	const SEG_GAP := 7  # trail samples between segments
	const R_HEAD := 46.0
	const R_SEG := 36.0

	func _init_boss() -> void:
		max_hp = 4
		hp = max_hp
		title = "KUM KURDU"
		subtitle = "Altın Çöl'ün derinliklerinden"
		head = Vector2(home.x, ground() + 200.0)
		mound_x = home.x
		z_index = -1  # behind the ground tiles, so whatever is under the floor stays hidden

	func _phase() -> int:
		return max_hp - hp

	func _go_home() -> void:
		super._go_home()
		trail.clear()
		head = Vector2(home.x, ground() + 200.0)
		mound_x = home.x

	func stomp_rect() -> Rect2:
		if state != "peek":
			return Rect2()
		return Rect2(head.x - R_HEAD, head.y - R_HEAD - 8.0, R_HEAD * 2.0, 40.0)

	func vulnerable() -> bool:
		return state == "peek"

	func body_hits(r: Rect2) -> bool:
		if state in ["peek", "under", "wait", "hurt"]:
			return false
		if head.y < ground() + 10.0 and Geom.circle_hits_rect(head, R_HEAD - 8.0, r):
			return true
		for i in range(1, SEG + 1):
			var p := _seg(i)
			if p.y < ground() + 10.0 and Geom.circle_hits_rect(p, R_SEG - 8.0, r):
				return true
		return false

	func _seg(i: int) -> Vector2:
		var idx := trail.size() - 1 - i * SEG_GAP
		if idx < 0:
			return Vector2(head.x, ground() + 200.0)
		return trail[idx]

	func _think(dt: float) -> void:
		match state:
			"intro":
				if st < 0.7:
					_rumble(dt, home.x)
				elif not launched:
					launched = true
					trail.clear()
					head = Vector2(home.x, ground() + 60.0)
					hv = Vector2(-300.0, -1350.0)
					_burst(head.x)
				elif hv != Vector2.ZERO:
					_fly(dt)
					if head.y > ground() + 150.0 and hv.y > 0.0:
						hv = Vector2.ZERO
						level.shake(6.0)
				if st > intro_len():
					_start_under()
			"idle":
				_start_under()
			"under":
				var spd := 300.0 + 60.0 * float(_phase())
				var dur := 1.35 - 0.1 * float(_phase())
				if st < dur - 0.45:
					mound_x = move_toward(mound_x, clampf(player_pos().x, arena.position.x + 60.0, arena.end.x - 60.0), spd * dt)
					_rumble(dt, mound_x)
				else:
					# stops and shakes hard just before it bursts out: time to get away
					_rumble(dt, mound_x)
					_rumble(dt, mound_x)
				if st > dur:
					leaps += 1
					if leaps > 3 - mini(1, _phase() / 2):
						leaps = 0
						go("rise")
						head = Vector2(clampf(mound_x, arena.position.x + 100.0, arena.end.x - 100.0), ground() + 80.0)
						_burst(head.x)
					else:
						var dir := -1.0 if mound_x > level.width_px * 0.5 else 1.0
						head = Vector2(mound_x, ground() + 60.0)
						hv = Vector2(dir * (380.0 + 40.0 * float(_phase())), -1250.0 - 60.0 * float(_phase()))
						_burst(head.x)
						go("leap")
			"leap":
				_fly(dt)
				if head.y > ground() + 160.0 and hv.y > 0.0:
					level.shake(6.0)
					_start_under()
			"rise":
				head.y = move_toward(head.y, ground() - 120.0, 900.0 * dt)
				_push_trail_column()
				if head.y <= ground() - 119.0:
					go("peek")
					Sfx.play("cannon", -8.0, 0.6)
			"peek":
				_push_trail_column()
				head.y = ground() - 120.0 + sin(t * 3.0) * 4.0
				if st > 2.3 - 0.25 * float(_phase()):
					go("sink")
			"sink", "hurt":
				head.y = move_toward(head.y, ground() + 200.0, (700.0 if state == "sink" else 500.0) * dt)
				_push_trail_column()
				if head.y >= ground() + 199.0:
					_start_under()

	func _push_trail_column() -> void:
		# body straight down under the head
		trail.clear()
		for i in SEG * SEG_GAP + 1:
			trail.push_front(head + Vector2(0, float(i) * 6.0))

	func _start_under() -> void:
		go("under")
		trail.clear()
		mound_x = clampf(head.x, arena.position.x + 60.0, arena.end.x - 60.0)

	func _fly(dt: float) -> void:
		hv.y += 1900.0 * dt
		head += hv * dt
		if head.x < arena.position.x or head.x > arena.end.x:
			hv.x = -hv.x
			head.x = clampf(head.x, arena.position.x, arena.end.x)
		trail.append(head)
		if trail.size() > SEG * SEG_GAP + 4:
			trail.pop_front()
		# sand spray where the body crosses the floor
		for i in [0, 4, SEG]:
			var p := _seg(i) if i > 0 else head
			if absf(p.y - ground()) < 20.0:
				level.fx.dust(Vector2(p.x, ground()), Vector2(randf_range(-150, 150), -220.0), 1.2)

	func _burst(x: float) -> void:
		level.shake(12.0)
		Sfx.play("crumble", 0.0, 0.7)
		Sfx.play("cannon", -4.0, 0.5)
		for i in 14:
			level.fx.dust(Vector2(x + randf_range(-50, 50), ground()), Vector2(randf_range(-260, 260), randf_range(-500, -150)), 1.4)
		Game.vibrate(70, 0.4)

	func _rumble(dt: float, x: float) -> void:
		if int(st * 20.0) != int((st - dt) * 20.0):
			level.fx.dust(Vector2(x + randf_range(-40, 40), ground()), Vector2(randf_range(-60, 60), -140.0), 0.9)
			level.shake(2.5)

	func _on_hit() -> void:
		go("hurt")
		level.fx.puff(head, 12, Color(1.0, 0.9, 0.6, 0.9))

	func _draw_boss() -> void:
		var sand := Color(0.92, 0.75, 0.42)
		var col := white_mix(Color(0.86, 0.52, 0.3))
		if state == "under" or (state == "intro" and st < 0.7) or state == "wait":
			var mx := mound_x
			var pts := PackedVector2Array()
			for k in 13:
				var a := PI + PI * float(k) / 12.0
				pts.append(Vector2(mx, ground() + 4.0) + Vector2(cos(a) * 70.0, sin(a) * (26.0 + sin(t * 20.0) * 3.0)))
			BossArt.outline_poly(self, pts, sand, 4.0)
			return
		# body segments, tail first; parts under the floor are hidden by the ground clip below
		for i in range(SEG, 0, -1):
			var p := _seg(i)
			if p.y - R_SEG > ground():
				continue
			var r := R_SEG * (1.0 - float(i) / float(SEG) * 0.3)
			draw_circle(p, r + 4.0, INK)
			draw_circle(p, r, col if i % 2 == 0 else col.darkened(0.12))
			draw_arc(p, r * 0.7, -PI * 0.9, -PI * 0.4, 8, Color(1, 1, 1, 0.35), 5.0, true)
		if head.y - R_HEAD <= ground():
			draw_circle(head, R_HEAD + 5.0, INK)
			draw_circle(head, R_HEAD, col)
			var look := (player_pos() - head).normalized()
			var mood := "dizzy" if state == "peek" else "angry"
			BossArt.eyes(self, head + Vector2(0, -8), 18.0, 13.0, look, mood, t)
			# jaw
			draw_arc(head + Vector2(0, 14), 20.0, 0.1, PI - 0.1, 12, INK, 5.0, true)
			for s: float in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([head + Vector2(s * 10.0, 30), head + Vector2(s * 4.0, 30), head + Vector2(s * 7.0, 40)]), Color.WHITE)
			# little spikes on top
			for s2: float in [-1.0, 0.0, 1.0]:
				var b := head + Vector2(s2 * 20.0, -R_HEAD + 4.0)
				BossArt.outline_poly(self, PackedVector2Array([b + Vector2(-8, 4), b + Vector2(0, -16), b + Vector2(8, 4)]), Color(1.0, 0.8, 0.26), 3.0)
			if state == "peek":
				for k in 3:
					var a2 := t * 3.0 + TAU * float(k) / 3.0
					BossArt.outline_poly(self, BossArt.star_poly(head + Vector2(cos(a2) * 50.0, -R_HEAD - 24.0 + sin(a2) * 8.0), 11.0, t * 4.0), Color(1.0, 0.9, 0.3), 3.0)


# ====================================================================== 3: Queen Bee

## Flies along the top shooting ice shards and dropping icicles, then dives at Blip and gets
## her stinger stuck in the ice: jump on her while she wriggles free.
class QueenBee extends Boss:
	var shot_t := 0.0
	var dive_from := Vector2.ZERO
	var dive_to := Vector2.ZERO
	var shots := 0

	func _init_boss() -> void:
		max_hp = 4
		hp = max_hp
		title = "KRALİÇE ARI"
		subtitle = "Buzul Tepeleri'nin hükümdarı"
		pos = Vector2(home.x, ground() - 380.0)

	func _phase() -> int:
		return max_hp - hp

	func _go_home() -> void:
		super._go_home()
		pos = Vector2(home.x, fly_y())

	func fly_y() -> float:
		return ground() - 390.0

	func stomp_rect() -> Rect2:
		return Rect2(pos.x - 60.0, pos.y - 62.0, 120.0, 40.0)

	func vulnerable() -> bool:
		return state == "stuck"

	func body_hits(r: Rect2) -> bool:
		if state in ["stuck", "wait", "hurt"]:
			return false
		return Geom.circle_hits_rect(pos, 52.0, r)

	func _think(dt: float) -> void:
		match state:
			"intro":
				var k := minf(1.0, st / 1.4)
				pos = Vector2(lerpf(level.width_px + 200.0, home.x, k), fly_y() + sin(st * 5.0) * 40.0 * (1.0 - k))
				if st > intro_len():
					go("idle")
			"idle", "fly":
				var cx: float = level.width_px * 0.5
				var span := (arena.size.x * 0.5) - 80.0
				var tx: float = cx + sin(t * (0.7 + 0.1 * float(_phase()))) * span
				pos.x = move_toward(pos.x, tx, 520.0 * dt)
				pos.y = move_toward(pos.y, fly_y() + sin(t * 2.2) * 30.0, 300.0 * dt)
				face = signf(player_pos().x - pos.x) if absf(player_pos().x - pos.x) > 20.0 else face
				shot_t -= dt
				if shot_t <= 0.0:
					shot_t = 1.25 - 0.15 * float(_phase())
					shots += 1
					if shots % 2 == 0:
						_ice_shot()
					else:
						_drop_icicle()
				if st > 5.5 - 0.6 * float(_phase()):
					go("aim")
					dive_from = pos
			"aim":
				pos = dive_from + Vector2(randf_range(-4, 4), randf_range(-4, 4))
				flash = 0.25 + 0.25 * sin(st * 30.0)
				if st > 0.6:
					dive_to = Vector2(clampf(player_pos().x, arena.position.x + 60.0, arena.end.x - 60.0), ground() - 46.0)
					go("dive")
					Sfx.play("walljump", 0.0, 0.6)
			"dive":
				var d := dive_to - pos
				var sp := 1000.0 + 120.0 * float(_phase())
				if d.length() < sp * dt:
					pos = dive_to
					go("stuck")
					level.shake(12.0)
					level.fx.shatter(pos + Vector2(0, 40), Color(0.8, 0.93, 1.0))
					level.fx.shatter(pos + Vector2(0, 40), Color(0.8, 0.93, 1.0))
					Sfx.play("crumble", 0.0, 1.2)
				else:
					pos += d.normalized() * sp * dt
					if int(st * 40.0) % 2 == 0:
						level.fx.sparkle(pos, Color(0.7, 0.9, 1.0))
			"stuck":
				pos = dive_to + Vector2(sin(st * 25.0) * 3.0, 0)
				if st > 2.2 - 0.25 * float(_phase()):
					go("rise")
			"rise", "hurt":
				pos = pos.move_toward(Vector2(pos.x, fly_y()), 600.0 * dt)
				if absf(pos.y - fly_y()) < 2.0 and st > 0.3:
					go("fly")

	func _ice_shot() -> void:
		var n := 1 + mini(2, _phase())
		var base := (player_pos() - pos).angle()
		for i in n:
			var a := base + (float(i) - float(n - 1) * 0.5) * 0.28
			minions.append({"k": "ice", "p": pos + Vector2(0, 30), "v": Vector2(cos(a), sin(a)) * (380.0 + 30.0 * float(_phase())),
				"r": 14.0, "life": 5.0})
		Sfx.play("walljump", -6.0, 1.6)

	func _drop_icicle() -> void:
		minions.append({"k": "icicle", "p": pos + Vector2(0, 50), "v": Vector2(0, 100), "r": 16.0, "life": 4.0, "g": 1900.0})
		Sfx.play("tick", -6.0, 1.8)

	func _on_hit() -> void:
		go("hurt")
		level.fx.puff(pos, 12, Color(0.8, 0.93, 1.0, 0.9))

	func _minion_burst(m: Dictionary) -> void:
		level.fx.shatter(m["p"], Color(0.8, 0.93, 1.0))

	func _draw_minion(m: Dictionary) -> void:
		var p: Vector2 = m["p"]
		var v: Vector2 = m["v"]
		if m["k"] == "ice":
			var a := v.angle()
			var f := Vector2(cos(a), sin(a))
			var sd := Vector2(-f.y, f.x)
			var pts := PackedVector2Array([p + f * 22.0, p + sd * 9.0, p - f * 16.0, p - sd * 9.0])
			BossArt.outline_poly(self, pts, Color(0.75, 0.92, 1.0), 3.0)
		else:
			var pts2 := PackedVector2Array([p + Vector2(-14, -22), p + Vector2(14, -22), p + Vector2(0, 26)])
			BossArt.outline_poly(self, pts2, Color(0.78, 0.92, 1.0), 3.0)

	func _draw_boss() -> void:
		var p := pos
		var sx := -face  # body drawn facing left by default
		var body := white_mix(Color(1.0, 0.82, 0.3))
		var wing_a := sin(t * 40.0) * 0.5 if state != "stuck" else sin(t * 60.0) * 0.2
		# wings (icy)
		for s: float in [-1.0, 1.0]:
			var wc := p + Vector2(s * 10.0 + 14.0 * sx, -52.0)
			var wp := PackedVector2Array()
			for k in 14:
				var a := TAU * float(k) / 14.0
				wp.append(wc + Vector2(cos(a) * 30.0, sin(a) * 46.0).rotated(s * (0.5 + wing_a)))
			BossArt.outline_poly(self, wp, Color(0.85, 0.95, 1.0, 0.85), 4.0)
		# stinger
		var tail := p + Vector2(62.0 * -sx * -1.0, 10.0)
		BossArt.outline_poly(self, PackedVector2Array([tail + Vector2(0, -12), tail + Vector2(30.0 * -sx * -1.0, 6), tail + Vector2(0, 16)]), Color(0.75, 0.9, 1.0), 4.0)
		# body
		var bp := PackedVector2Array()
		for k in 24:
			var a2 := TAU * float(k) / 24.0
			bp.append(p + Vector2(cos(a2) * 66.0, sin(a2) * 50.0))
		BossArt.outline_poly(self, bp, body)
		for s2: float in [-1.0, 1.0]:
			var x: float = p.x + s2 * 20.0 + 10.0 * -sx * -1.0
			draw_line(Vector2(x, p.y - 46.0), Vector2(x, p.y + 46.0), INK, 13.0)
		# head
		var hp2 := p + Vector2(-56.0 * -sx * -1.0, -8.0)
		draw_circle(hp2, 42.0, INK)
		draw_circle(hp2, 37.0, white_mix(Color(1.0, 0.86, 0.4)))
		var mood := "dizzy" if state == "stuck" else "angry"
		BossArt.eyes(self, hp2 + Vector2(0, -4), 14.0, 11.0, (player_pos() - hp2).normalized(), mood, t)
		# antennae and crown
		for s3: float in [-1.0, 1.0]:
			draw_line(hp2 + Vector2(s3 * 12.0, -32.0), hp2 + Vector2(s3 * 26.0, -60.0), INK, 4.0, true)
			draw_circle(hp2 + Vector2(s3 * 26.0, -60.0), 6.0, INK)
		BossArt.horns(self, hp2 + Vector2(0, -30.0), 56.0, Color(0.75, 0.92, 1.0))
		if state == "stuck":
			for k in 3:
				var a3 := t * 3.0 + TAU * float(k) / 3.0
				BossArt.outline_poly(self, BossArt.star_poly(p + Vector2(cos(a3) * 60.0, -90.0 + sin(a3) * 8.0), 11.0, t * 4.0), Color(1.0, 0.9, 0.3), 3.0)


# ====================================================================== Monster Builder bosses

## A boss put together from Monster Builder parts and driven by its entry in boss_defs.gd: it
## moves (walks, hops, flies or teleports), winds up every attack so it can be read, and after a
## few attacks it is worn out and collapses, dizzy: that is the moment to jump on its head.
## From half health it roars, turns red, gets faster and adds its rage attacks.
class Monster extends Boss:
	const Art = preload("res://scripts/monster_art.gd")
	var id := ""
	var def: Dictionary
	var art
	var move := "walk"
	var atks: Array = []
	var combo_n := 3
	var combo := 0
	var spd := 1.0
	var fxc := Color(1, 0.6, 0.3)
	var enraged := false
	var cur := ""
	var last := ""
	var tgt := Vector2.ZERO
	var sq := Vector2.ONE
	var sit := 0.0
	var arms := 0.0  # 0 rest .. 1 up
	var walk_ph := 0.0
	var walk_amp := 0.0
	var face_mode := "angry"
	var alpha := 1.0
	var spin := 0.0
	var hover := 300.0  # flyers: height of the feet above the floor
	var shots := 0
	var shot_t := 0.0
	var beam_y := 0.0
	var _rage_k := 0.0

	func set_def(i: String) -> void:
		id = i
		def = BossDefsRef.get_def(i)

	func _init_boss() -> void:
		art = Art.new(def["look"])
		max_hp = int(def.get("hp", 4))
		hp = max_hp
		title = String(def.get("name", "BOSS"))
		subtitle = String(def.get("sub", ""))
		move = String(def.get("move", "walk"))
		atks = (def.get("atk", ["stomp"]) as Array).duplicate()
		combo_n = int(def.get("combo", 3))
		spd = float(def.get("spd", 1.0))
		fxc = def.get("fx", Color(1, 0.6, 0.3))

	func _phase() -> int:
		return max_hp - hp

	func _sp() -> float:
		return spd * (1.0 + 0.07 * float(_phase())) * (1.12 if enraged else 1.0)

	func intro_len() -> float:
		return 2.8

	func _go_home() -> void:
		super._go_home()
		sit = 0.0
		alpha = 1.0
		combo = 0
		cur = ""
		if move == "fly":
			pos = home + Vector2(0, -hover)

	func _pose() -> Dictionary:
		var p := {"t": t, "sq": sq, "sit": sit, "arm_l": arms * 1.7, "arm_r": arms * 1.7, "walk": walk_ph,
			"walk_amp": walk_amp, "face": face_mode, "flash": flash, "alpha": alpha, "rage": _rage_k,
			"wing": t * (16.0 if move == "fly" and sit < 0.5 else 3.0)}
		if state == "roll":
			p["ball"] = true
			p["spin"] = spin
		if move == "fly":
			p["ground"] = ground() - pos.y
		return p

	func _feet() -> Vector2:
		return pos

	func stomp_rect() -> Rect2:
		var p := _pose()
		var tp: float = art.top(pos, p)
		var w: float = art.bs.x * 0.74
		return Rect2(pos.x - w * 0.5, tp - 12.0, w, 46.0)

	func body_hits(r: Rect2) -> bool:
		if state in ["rest", "wait", "fall_rest", "rise"] or alpha < 0.5:
			return false
		var p := _pose()
		if (art.body_rect(pos, p) as Rect2).intersects(r):
			return true
		var lr: Rect2 = art.legs_rect(pos, p)
		return lr.size.x > 0.0 and lr.intersects(r)

	func vulnerable() -> bool:
		return state == "rest" and sit > 0.85

	func _face_player() -> void:
		var dx := player_pos().x - pos.x
		if absf(dx) > 8.0:
			face = signf(dx)

	func _xclamp(x: float) -> float:
		var hw: float = art.bs.x * 0.55
		return clampf(x, arena.position.x + hw, arena.end.x - hw)

	# ---------------------------------------------------------------- brain

	func _think(dt: float) -> void:
		var tsq := Vector2(1.0 + sin(t * 3.0) * 0.02, 1.0 - sin(t * 3.0) * 0.02)
		var tarms := 0.0
		var tsit := 0.0
		walk_amp = move_toward(walk_amp, 0.0, dt * 3.0)
		face_mode = "roar" if _rage_k > 0.95 and state == "roar" else "angry"
		match state:
			"intro":
				_intro(dt)
				if st > 1.6:
					tarms = 1.0
					face_mode = "roar"
					tsq = Vector2(1.08, 0.94)
				if st > intro_len():
					go("idle")
			"idle":
				_face_player()
				_hover_drift(dt)
				if st > 0.32 / _sp():
					if combo >= combo_n:
						_start_rest()
					else:
						_start_move()
			"walk":
				_face_player()
				var gap := player_pos().x - pos.x
				var want: float = 230.0 + art.bs.x * 0.5
				if absf(gap) > want:
					pos.x = _xclamp(pos.x + signf(gap) * 170.0 * _sp() * dt)
					walk_ph += dt * 9.0 * _sp()
					walk_amp = 0.42
					tsq = Vector2(1.0, 1.0 + absf(sin(walk_ph)) * 0.04)
					if int(walk_ph / PI) != int((walk_ph - dt * 9.0 * _sp()) / PI):
						level.shake(3.0 + art.s * 3.0)
						level.fx.dust(pos + Vector2(randf_range(-20, 20), 0), Vector2(-face * 80, -60), 1.0)
						Sfx.play("land", -12.0, 0.6)
				if st > 0.9 / _sp() or (absf(gap) <= want and st > 0.2):
					_start_wind()
			"hop":
				vel.y += 3000.0 * dt
				pos += vel * dt
				pos.x = _xclamp(pos.x)
				tsq = Vector2(0.88, 1.14) if vel.y < 0.0 else Vector2(0.95, 1.06)
				tarms = 0.6
				if vel.y > 0.0 and pos.y >= ground():
					pos.y = ground()
					_thud(0.7)
					sq = Vector2(1.25, 0.78)
					_start_wind()
			"fly":
				_face_player()
				_hover_drift(dt)
				if st > 0.9 / _sp():
					_start_wind()
			"vanish":
				alpha = clampf(1.0 - st / 0.3, 0.0, 1.0)
				if st > 0.35:
					var px := player_pos().x
					var opts: Array = []
					for x: float in [arena.position.x + 200.0, arena.position.x + arena.size.x * 0.5, arena.end.x - 200.0]:
						if absf(x - px) > 300.0:
							opts.append(x)
					pos.x = _xclamp(float(opts.pick_random()) if not opts.is_empty() else arena.end.x - 200.0)
					level.fx.ring(pos + Vector2(0, -art.height() * 0.5), fxc, 120.0)
					Sfx.play("portal", -6.0, 0.7)
					go("appear")
			"appear":
				alpha = clampf(st / 0.3, 0.0, 1.0)
				_face_player()
				if st > 0.35:
					alpha = 1.0
					_start_wind()
			"wind":
				_face_player()
				var wl := _wind_len()
				var k := clampf(st / wl, 0.0, 1.0)
				tarms = k
				tsq = Vector2(1.0 + 0.12 * k, 1.0 - 0.1 * k)
				face_mode = "roar" if k > 0.5 else "angry"
				flash = maxf(flash, 0.25 * (0.5 + 0.5 * sin(st * 30.0)) * k)
				_wind_fx(dt, k)
				if st >= wl:
					_act_start()
			"act":
				face_mode = "roar"
				tarms = 1.0
				_act(dt)
			"roll":
				_roll(dt)
			"rest":
				tsit = 1.0
				face_mode = "dizzy"
				# slumped low enough that a plain jump reaches its head
				tsq = Vector2(1.12, minf(0.9, 140.0 / art.bs.y))
				if int(st * 3.0) != int((st - dt) * 3.0):
					level.fx.sparkle(pos + Vector2(randf_range(-60, 60), -art.bs.y), Color(0.7, 0.9, 1.0))
				if st > maxf(1.7, 2.7 - 0.18 * float(_phase())):
					go("rise")
			"fall_rest":
				tsit = 0.6
				face_mode = "hurt"
				vel.y += 2600.0 * dt
				pos.y += vel.y * dt
				if pos.y >= ground():
					pos.y = ground()
					_thud(1.0)
					go("rest")
			"rise":
				tsit = 0.0
				if move == "fly":
					pos.y = move_toward(pos.y, ground() - hover, dt * 700.0)
				if st > 0.45:
					go("idle")
			"hurt":
				face_mode = "hurt"
				tsit = 0.6
				tsq = Vector2(1.25, 0.75) if st < 0.15 else Vector2.ONE
				if st > 0.45:
					if not enraged and hp * 2 <= max_hp:
						go("roar")
					else:
						_escape()
			"roar":
				face_mode = "roar"
				tarms = 1.0
				tsq = Vector2(1.12, 0.9)
				_rage_k = minf(1.0, st * 2.0)
				if st < 0.05:
					enraged = true
					for a in def.get("rage", []):
						atks.append(a)
					level.shake(20.0)
					Sfx.play("cannon", 0.0, 0.45)
					Sfx.play("death", -6.0, 0.5)
					level.fx.ring(pos + Vector2(0, -art.height() * 0.5), Color(1.0, 0.3, 0.2), 260.0)
				if int(st * 12.0) != int((st - dt) * 12.0):
					level.fx.ring(pos + Vector2(0, -art.height() * 0.6), Color(1.0, 0.4, 0.3, 0.6), 160.0)
				if st > 1.2:
					_escape()
			"leap":
				vel.y += 3000.0 * dt
				pos += vel * dt
				pos.x = _xclamp(pos.x)
				tarms = 0.8
				tsq = Vector2(0.9, 1.1)
				if vel.y > 0.0 and pos.y >= ground():
					pos.y = ground()
					_thud(0.8)
					go("idle")
		if enraged:
			_rage_k = maxf(_rage_k, 0.55 + 0.45 * absf(sin(t * 3.0)))
		sit = move_toward(sit, tsit, dt * 8.0)
		arms = lerpf(arms, tarms, 1.0 - exp(-dt * 12.0))
		sq = sq.lerp(tsq, 1.0 - exp(-dt * 12.0))

	func _intro(dt: float) -> void:
		match move:
			"fly":
				var k := clampf(st / 1.4, 0.0, 1.0)
				pos = home + Vector2(0, -hover - 600.0 * (1.0 - k) * (1.0 - k))
			"tele":
				alpha = clampf(st / 1.2, 0.0, 1.0)
				if int(st * 10.0) != int((st - dt) * 10.0) and st < 1.2:
					level.fx.ring(pos + Vector2(0, -art.height() * 0.5), fxc, 90.0 + st * 80.0)
				pos = home
			_:
				if st < 1.0:
					pos = home + Vector2(0, -760.0 * (1.0 - st) * (1.0 - st))
					sq = Vector2(0.85, 1.2)
				elif st - dt < 1.0:
					pos = home
					_thud(1.4)
					sq = Vector2(1.35, 0.7)
		if st > 1.6 and st - dt <= 1.6:
			Sfx.play("cannon", -2.0, 0.55)
			level.shake(16.0)
			level.fx.ring(pos + Vector2(0, -art.height() * 0.6), Color(1, 1, 1, 0.8), 220.0)

	func _hover_drift(dt: float) -> void:
		if move != "fly":
			return
		var tx := _xclamp(player_pos().x + (260.0 if pos.x > player_pos().x else -260.0))
		pos.x = move_toward(pos.x, tx, dt * 220.0 * _sp())
		var ty := ground() - hover + sin(t * 2.2) * 18.0
		pos.y = move_toward(pos.y, ty, dt * 400.0)

	func _thud(k: float) -> void:
		level.shake(10.0 * k)
		Sfx.play("land", 0.0, 0.6)
		Sfx.play("crumble", -8.0, 0.7)
		level.fx.land_puff(pos, k)
		Game.vibrate(int(40.0 * k), 0.4)

	func _start_move() -> void:
		match move:
			"walk":
				go("walk")
			"hop":
				var tx := _xclamp(player_pos().x + randf_range(-60, 60))
				var dur := 0.85 / sqrt(_sp())
				vel = Vector2((tx - pos.x) / dur, -3000.0 * dur * 0.5)
				_face_player()
				sq = Vector2(1.3, 0.7)
				Sfx.play("jump", -2.0, 0.55)
				go("hop")
			"fly":
				go("fly")
			"tele":
				Sfx.play("portal", -8.0, 1.2)
				go("vanish")

	func _start_rest() -> void:
		combo = 0
		cur = ""
		if move == "fly" or pos.y < ground() - 2.0:
			vel = Vector2.ZERO
			go("fall_rest")
		else:
			_thud(0.6)
			go("rest")

	func _escape() -> void:
		combo = 0
		match move:
			"fly":
				go("rise")
			"tele":
				go("vanish")
			_:
				var far: float = arena.position.x + art.bs.x if player_pos().x > arena.get_center().x else arena.end.x - art.bs.x
				far = _xclamp(far)
				var dur := 0.9
				vel = Vector2((far - pos.x) / dur, -3000.0 * dur * 0.5)
				Sfx.play("jump", -2.0, 0.5)
				go("leap")

	func _on_hit() -> void:
		go("hurt")
		vel = Vector2.ZERO
		cur = ""
		level.fx.puff(pos + Vector2(0, -art.bs.y * 0.5), 12, Color(fxc, 0.9))

	# ---------------------------------------------------------------- attacks

	func _pick() -> String:
		var pool := atks.duplicate()
		if pool.size() > 1:
			pool.erase(last)
		if move == "fly":
			pool.erase("roll")
			pool.erase("stomp")
		return String(pool.pick_random()) if not pool.is_empty() else "orb"

	func _start_wind() -> void:
		cur = _pick()
		last = cur
		shots = 0
		shot_t = 0.0
		tgt = player_pos()
		if cur == "beam":
			# low beam: jump over it; mid beam: stay on the ground under it
			var low := randf() < 0.6 or move == "fly"
			beam_y = ground() - (26.0 if low else 96.0)
		go("wind")
		Sfx.play("switch", -8.0, 0.5)

	func _wind_len() -> float:
		var base := 0.75
		match cur:
			"beam":
				base = 1.0
			"roll":
				base = 0.9
			"rain", "ring":
				base = 0.8
			"spikes":
				base = 0.7
		return maxf(0.45, base / sqrt(_sp()))

	func _wind_fx(dt: float, k: float) -> void:
		var c := pos + Vector2(0, -art.bs.y * 0.6 - (art.leg_len() if move != "fly" else 0.0))
		if int(st * 20.0) != int((st - dt) * 20.0):
			level.fx.sparkle(c + Vector2(randf_range(-50, 50), randf_range(-50, 30)), fxc)
		if cur == "roll" and int(st * 12.0) != int((st - dt) * 12.0):
			level.fx.dust(pos + Vector2(-face * 30.0, 0), Vector2(-face * 160.0, -90.0), 1.0)
		if cur == "beam":
			minions = minions.filter(func(m): return m["k"] != "beam_tel")
			minions.append({"k": "beam_tel", "p": Vector2(arena.position.x, beam_y), "v": Vector2.ZERO, "r": 0.0,
				"life": 0.05, "w": arena.size.x, "a": k})

	func _mouth() -> Vector2:
		var p := _pose()
		return (art.body_center(pos, p) as Vector2) + Vector2(0, art.bs.y * 0.15)

	func _act_start() -> void:
		go("act")
		match cur:
			"roll":
				go("roll")
				vel = Vector2(face * 820.0 * _sp(), 0.0)
				Sfx.play("jump", -2.0, 0.4)
				Sfx.play("crumble", -4.0, 0.5)
			"stomp":
				if move == "hop" or move == "walk":
					_stomp()
			"beam":
				Sfx.play("cannon", -2.0, 1.4)
				level.shake(8.0)

	func _act(dt: float) -> void:
		shot_t += dt
		var done := false
		match cur:
			"stomp":
				if move == "tele":
					if shots == 0:
						_stomp()
						shots = 1
				done = st > 0.55
			"orb":
				var n := 2 + mini(2, _phase() / 2)
				if shots < n and shot_t >= 0.0:
					shot_t = -0.28 / _sp()
					shots += 1
					var o := _mouth()
					_orb(o, (player_pos() + Vector2(0, -10) - o).normalized() * 430.0 * _sp(), 20.0)
				done = shots >= n and st > 0.5
			"spread":
				if shots == 0:
					shots = 1
					var o2 := _mouth()
					var a0 := (player_pos() - o2).angle()
					var n2 := 5 if _phase() < 3 else 7
					for i in n2:
						var a := a0 + (float(i) - float(n2 - 1) * 0.5) * 0.24
						_orb(o2, Vector2(cos(a), sin(a)) * 380.0 * _sp(), 17.0)
					Sfx.play("cannon", -6.0, 1.3)
				done = st > 0.6
			"ring":
				if shots < 2 and shot_t >= 0.0:
					shot_t = -0.45
					var o3 := pos + Vector2(0, -art.height() * 0.55)
					var n3 := 10
					for i in n3:
						var a2 := TAU * float(i) / float(n3) + float(shots) * PI / float(n3)
						_orb(o3, Vector2(cos(a2), sin(a2)) * 280.0 * _sp(), 16.0)
					shots += 1
					Sfx.play("cannon", -6.0, 1.1)
					level.fx.ring(o3, fxc, 120.0)
				done = shots >= 2 and st > 0.7
			"homing":
				if shots < 2 and shot_t >= 0.0:
					shot_t = -0.4
					shots += 1
					var o4 := _mouth()
					minions.append({"k": "homing", "p": o4, "v": Vector2(face * 160.0, -260.0), "r": 19.0, "life": 3.4,
						"solid_kill": false, "c": fxc})
					Sfx.play("portal", -6.0, 1.6)
				done = shots >= 2 and st > 0.8
			"rain":
				if shots == 0:
					shots = 1
					var n4 := 5 + mini(3, _phase())
					var xs: Array = [player_pos().x]
					for i in n4 - 1:
						xs.append(randf_range(arena.position.x + 60.0, arena.end.x - 60.0))
					for i in xs.size():
						minions.append({"k": "rock", "p": Vector2(float(xs[i]), 90.0), "v": Vector2.ZERO, "r": 24.0,
							"life": 4.0, "delay": 0.75 + float(i) * 0.12, "g": 2200.0, "c": fxc})
					level.shake(10.0)
					Sfx.play("crumble", -2.0, 0.6)
				done = st > 0.9
			"bounce":
				if shots < 2 and shot_t >= 0.0:
					shot_t = -0.5
					shots += 1
					var o5 := _mouth()
					minions.append({"k": "bounce", "p": o5, "v": Vector2(face * randf_range(260, 360) * _sp(), -500.0), "r": 24.0,
						"life": 5.5, "g": 2000.0, "solid_kill": false, "c": fxc})
					Sfx.play("jump", -4.0, 0.7)
				done = shots >= 2 and st > 0.7
			"spikes":
				var n5 := 7
				var step := 104.0
				if shots < n5 and shot_t >= 0.0:
					shot_t = -0.11 / _sp()
					var x: float = pos.x + face * (art.bs.x * 0.6 + step * float(shots))
					if x > arena.position.x + 30.0 and x < arena.end.x - 30.0:
						minions.append({"k": "spike", "p": Vector2(x, ground()), "v": Vector2.ZERO, "r": 30.0,
							"life": 1.15, "solid_kill": false, "c": fxc})
					shots += 1
				done = shots >= n5 and st > 1.2
			"beam":
				if shots == 0:
					shots = 1
					minions.append({"k": "beam", "p": Vector2(arena.position.x, beam_y), "v": Vector2.ZERO, "r": 0.0,
						"life": 0.42, "w": arena.size.x, "solid_kill": false, "c": fxc})
				done = st > 0.6
			"imps":
				if shots == 0:
					shots = 1
					for s: float in [-1.0, 1.0]:
						minions.append({"k": "imp", "p": pos + Vector2(s * art.bs.x * 0.5, -art.bs.y * 0.6),
							"v": Vector2(s * 240.0, -650.0), "r": 22.0, "life": 7.0, "g": 2400.0, "stompable": true,
							"solid_kill": false, "c": art.col})
					Sfx.play("splat", -4.0, 1.3)
				done = st > 0.6
			_:
				done = true
		if done:
			combo += 1
			go("idle")

	func _stomp() -> void:
		_thud(1.3)
		sq = Vector2(1.3, 0.72)
		var sp := 420.0 + 40.0 * float(_phase())
		for s: float in [-1.0, 1.0]:
			minions.append({"k": "wave", "p": Vector2(pos.x + s * art.bs.x * 0.5, ground()), "v": Vector2(s * sp, 0),
				"r": 20.0, "life": 3.0, "h": 38.0, "c": fxc.lightened(0.2)})

	func _orb(o: Vector2, v: Vector2, r: float) -> void:
		minions.append({"k": "orb", "p": o, "v": v, "r": r, "life": 4.0, "c": fxc})

	func _roll(dt: float) -> void:
		pos.x += vel.x * dt
		spin += vel.x * dt / (art.ball_d() * 0.5)
		if int(t * 20.0) != int((t - dt) * 20.0):
			level.fx.dust(pos, Vector2(-signf(vel.x) * 120.0, -70.0), 1.0)
		var hw: float = art.ball_d() * 0.5
		if pos.x < arena.position.x + hw or pos.x > arena.end.x - hw:
			pos.x = clampf(pos.x, arena.position.x + hw, arena.end.x - hw)
			# crash into the wall: rocks fall and it is dizzy for a moment
			_thud(1.6)
			level.shake(22.0)
			for i in 3:
				minions.append({"k": "rock", "p": Vector2(randf_range(arena.position.x + 60.0, arena.end.x - 60.0), 90.0),
					"v": Vector2.ZERO, "r": 22.0, "life": 4.0, "delay": 0.5 + 0.2 * float(i), "g": 2200.0, "c": fxc})
			combo = combo_n
			cur = ""
			spin = 0.0
			go("idle")

	# ---------------------------------------------------------------- minions

	func _minion_rect_hit(m: Dictionary, r: Rect2) -> bool:
		match String(m["k"]):
			"rock":
				if float(m.get("delay", 0.0)) > 0.0:
					return false
			"spike":
				var age := float(m.get("age", 0.0))
				if age < 0.45 or age > 1.0:
					return false
				var h := 84.0 * clampf((age - 0.45) / 0.07, 0.0, 1.0)
				return Rect2(m["p"] - Vector2(26, h), Vector2(52, h)).intersects(r)
			"beam":
				return Rect2(m["p"].x, m["p"].y - 14.0, float(m["w"]), 28.0).intersects(r)
			"beam_tel":
				return false
		return super._minion_rect_hit(m, r)

	func _tick_minion(m: Dictionary, dt: float) -> void:
		match String(m["k"]):
			"rock":
				if float(m.get("delay", 0.0)) > 0.0:
					m["delay"] = float(m["delay"]) - dt
					m["age"] = 0.0
					return
				var v: Vector2 = m["v"]
				v.y += float(m["g"]) * dt
				m["v"] = v
				m["p"] = m["p"] + v * dt
				if m["p"].y >= ground() - float(m["r"]):
					m["dead"] = true
					level.fx.puff(m["p"], 8, Color(0.85, 0.8, 0.7, 0.9))
					level.shake(4.0)
					Sfx.play("crumble", -10.0, 1.2)
			"bounce":
				var v2: Vector2 = m["v"]
				v2.y += float(m["g"]) * dt
				var p: Vector2 = m["p"] + v2 * dt
				if p.y >= ground() - float(m["r"]) and v2.y > 0.0:
					p.y = ground() - float(m["r"])
					v2.y = -820.0
					level.fx.dust(p + Vector2(0, float(m["r"])), Vector2(0, -60), 0.6)
				if p.x < arena.position.x + 20.0 or p.x > arena.end.x - 20.0:
					v2.x = -v2.x
					p.x = clampf(p.x, arena.position.x + 20.0, arena.end.x - 20.0)
				m["p"] = p
				m["v"] = v2
			"homing":
				var v3: Vector2 = m["v"]
				var want := (player_pos() - (m["p"] as Vector2)).normalized() * 250.0 * _sp()
				v3 = v3.lerp(want, 1.0 - exp(-dt * 1.6))
				m["v"] = v3
				m["p"] = m["p"] + v3 * dt
				if int(float(m["age"]) * 30.0) % 3 == 0:
					level.fx.sparkle(m["p"], m["c"])
			"imp":
				var v4: Vector2 = m["v"]
				v4.y += 2400.0 * dt
				var p4: Vector2 = m["p"] + v4 * dt
				if p4.y >= ground() - float(m["r"]) * 0.8:
					p4.y = ground() - float(m["r"]) * 0.8
					if v4.y > 0.0:
						var dir := signf(player_pos().x - p4.x)
						v4 = Vector2(dir * randf_range(160, 250), -randf_range(500, 700))
				if p4.x < arena.position.x + 20.0 or p4.x > arena.end.x - 20.0:
					v4.x = -v4.x
					p4.x = clampf(p4.x, arena.position.x + 20.0, arena.end.x - 20.0)
				m["p"] = p4
				m["v"] = v4
			"spike", "beam", "beam_tel":
				if m["k"] == "spike" and float(m["age"]) - dt < 0.45 and float(m["age"]) >= 0.45:
					level.fx.dust(m["p"], Vector2(0, -200), 1.0)
					Sfx.play("crumble", -12.0, 1.5)
			_:
				super._tick_minion(m, dt)

	func _minion_burst(m: Dictionary) -> void:
		level.fx.puff(m["p"], 7, Color(m.get("c", Color.WHITE), 0.9))

	func _draw_minion(m: Dictionary) -> void:
		var p: Vector2 = m["p"]
		var c: Color = m.get("c", fxc)
		var age := float(m.get("age", 0.0))
		match String(m["k"]):
			"orb", "homing", "bounce":
				var r := float(m["r"])
				draw_circle(p, r * 1.9, Color(c, 0.18))
				draw_circle(p, r + 4.0, INK)
				draw_circle(p, r, c)
				draw_circle(p, r * 0.55, c.lightened(0.5))
				draw_circle(p + Vector2(-r * 0.3, -r * 0.3), r * 0.25, Color(1, 1, 1, 0.8))
				if m["k"] == "homing":
					var e := p + (player_pos() - p).normalized() * r * 0.3
					draw_circle(e, r * 0.32, INK)
			"rock":
				if float(m.get("delay", 0.0)) > 0.0:
					# warning on the floor below
					var blink := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.03)
					var g := Vector2(p.x, ground())
					draw_colored_polygon(PackedVector2Array([g + Vector2(-26, -4), g + Vector2(26, -4), g + Vector2(0, -40)]), Color(1.0, 0.25, 0.2, 0.35 + 0.5 * blink))
					draw_rect(Rect2(g + Vector2(-3, -32), Vector2(6, 16)), Color(1, 1, 1, 0.9))
					draw_rect(Rect2(g + Vector2(-3, -13), Vector2(6, 6)), Color(1, 1, 1, 0.9))
					return
				var r2 := float(m["r"])
				var pts := PackedVector2Array()
				for i in 8:
					var a := TAU * float(i) / 8.0 + 0.3
					pts.append(p + Vector2(cos(a), sin(a)) * r2 * (0.85 + 0.25 * float((i * 7) % 3) / 2.0))
				BossArt.outline_poly(self, pts, Color(0.62, 0.58, 0.55).lerp(c, 0.25), 4.0)
			"spike":
				var k := 0.0
				if age < 0.45:
					var blink2 := 0.5 + 0.5 * sin(age * 40.0)
					draw_rect(Rect2(p + Vector2(-28, -6), Vector2(56, 6)), Color(c, 0.4 + 0.5 * blink2))
					return
				k = clampf((age - 0.45) / 0.07, 0.0, 1.0) * clampf((1.15 - age) / 0.15, 0.0, 1.0)
				var h := 84.0 * k
				for j in 3:
					var ox := (float(j) - 1.0) * 17.0
					var hh := h * (1.0 if j == 1 else 0.7)
					BossArt.outline_poly(self, PackedVector2Array([p + Vector2(ox - 11, 0), p + Vector2(ox, -hh), p + Vector2(ox + 11, 0)]),
						c.lerp(Color(0.85, 0.85, 0.9), 0.4), 4.0)
			"beam_tel":
				var a2 := float(m.get("a", 0.0))
				var blink3 := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.04)
				draw_line(p, p + Vector2(float(m["w"]), 0), Color(c, 0.25 + 0.5 * a2 * blink3), 3.0 + 5.0 * a2)
			"beam":
				var w := float(m["w"])
				var fade := clampf((float(m["life"]) - age) / 0.12, 0.0, 1.0)
				draw_rect(Rect2(p.x, p.y - 22.0, w, 44.0), Color(c, 0.25 * fade))
				draw_rect(Rect2(p.x, p.y - 14.0, w, 28.0), Color(c, 0.9 * fade))
				draw_rect(Rect2(p.x, p.y - 6.0, w, 12.0), Color(1, 1, 1, 0.95 * fade))
			"imp":
				var blink4 := age > float(m["life"]) - 1.0 and int(age * 10.0) % 2 == 0
				if blink4:
					return
				var r3 := float(m["r"])
				var bt := Game.tex("monsters/bodyB")
				var sc := r3 * 2.2 / bt.get_size().x
				draw_set_transform(p, sin(age * 12.0) * 0.15, Vector2(sc, sc))
				for d: Vector2 in [Vector2(5, 0), Vector2(-5, 0), Vector2(0, 5), Vector2(0, -5)]:
					draw_texture(bt, -bt.get_size() * 0.5 + d / sc, INK)
				draw_texture(bt, -bt.get_size() * 0.5, c.lightened(0.1))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				BossArt.eyes(self, p + Vector2(0, -r3 * 0.1), r3 * 0.38, r3 * 0.26, player_pos() - p, "angry", t)

	func _draw_boss() -> void:
		var p := _pose()
		art.draw(self, pos, p, player_pos() - pos)
		if state == "rest":
			var tp: float = art.top(pos, p)
			for k in 3:
				var a3 := t * 3.0 + TAU * float(k) / 3.0
				var sp := Vector2(pos.x + cos(a3) * art.bs.x * 0.45, tp - 24.0 + sin(a3) * 9.0)
				BossArt.outline_poly(self, BossArt.star_poly(sp, 12.0, t * 4.0), Color(1.0, 0.9, 0.3), 3.0)

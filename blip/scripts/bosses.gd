extends RefCounted
## World bosses. Each boss is one node that draws itself, its attacks and its minions in level
## coordinates (the node stays at the origin). Blip beats a boss by jumping on its head while it
## is tired; touching it anywhere else (or its attacks) is deadly. The level asks `hits(rect)`
## every tick like any other hazard, and that is also where stomps are detected.

const Geom = preload("res://scripts/geom.gd")
const BossArt = preload("res://scripts/boss_art.gd")
const INK := Color(0.16, 0.16, 0.23)


static func make(kind: String) -> Node2D:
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
		var mood := "ok"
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
		var cb := base + Vector2(0, -hh * 0.9)
		BossArt.crown(self, cb, ww * 0.34)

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
			var mood := "dizzy" if state == "peek" else ("angry" if _phase() > 0 else "ok")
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
		var mood := "dizzy" if state == "stuck" else ("angry" if state in ["aim", "dive"] or _phase() > 1 else "ok")
		BossArt.eyes(self, hp2 + Vector2(0, -4), 14.0, 11.0, (player_pos() - hp2).normalized(), mood, t)
		# antennae and crown
		for s3: float in [-1.0, 1.0]:
			draw_line(hp2 + Vector2(s3 * 12.0, -32.0), hp2 + Vector2(s3 * 26.0, -60.0), INK, 4.0, true)
			draw_circle(hp2 + Vector2(s3 * 26.0, -60.0), 6.0, INK)
		BossArt.crown(self, hp2 + Vector2(0, -34.0), 44.0, Color(0.75, 0.92, 1.0))
		if state == "stuck":
			for k in 3:
				var a3 := t * 3.0 + TAU * float(k) / 3.0
				BossArt.outline_poly(self, BossArt.star_poly(p + Vector2(cos(a3) * 60.0, -90.0 + sin(a3) * 8.0), 11.0, t * 4.0), Color(1.0, 0.9, 0.3), 3.0)

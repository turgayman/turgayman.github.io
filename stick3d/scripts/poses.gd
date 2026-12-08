extends RefCounted
## Pose library for rig.gd. Angles in degrees in the side view: limbs hang down at 0 and
## positive swings them forward (towards where the fighter faces); elbows/knees are relative
## to the parent bone (knees bend with negative values). "ft" is the foot's world angle
## (90 = flat). hip_y / hip_x move the hips in metres, spin rotates the whole body.

const Rig = preload("res://scripts/rig.gd")


static func P(over: Dictionary) -> Dictionary:
	var d := Rig.pose_default()
	for k in over:
		d[k] = over[k]
	return d


# ---------------------------------------------------------------- movement

static func idle(t: float) -> Dictionary:
	# a kung fu guard: low, wide, knees bent, the lead fist up, the rear fist by the chin; it breathes
	var b := sin(t * 2.2)
	var b2 := sin(t * 1.1 + 0.7)
	return P({"lean": 12.0 + b * 1.5, "head": -6.0 - b * 1.0, "ua_f": 58.0 + b2 * 3.0, "la_f": 98.0 + b * 4.0,
		"ua_b": 28.0 - b2 * 2.0, "la_b": 128.0, "th_f": 34.0, "sh_f": -52.0 - b * 3.0, "th_b": -24.0, "sh_b": -14.0 - b * 2.0,
		"ft_f": 90.0, "ft_b": 90.0, "hip_y": -0.12 + b * 0.014, "hip_x": -0.02, "twist": -18.0 + b2 * 2.0})


static func run(ph: float, amt: float = 1.0) -> Dictionary:
	var sf := sin(ph)
	var cf := cos(ph)
	var sb := sin(ph + PI)
	var cb := cos(ph + PI)
	var d := P({
		"lean": 22.0 * amt + 4.0,
		"head": -14.0 * amt,
		# arms swept back like a running ninja, small counter swing
		"ua_f": lerpf(10.0, -58.0, amt) + sf * 12.0 * amt,
		"la_f": lerpf(40.0, 18.0, amt),
		"ua_b": lerpf(-10.0, -66.0, amt) - sf * 12.0 * amt,
		"la_b": lerpf(40.0, 14.0, amt),
		"th_f": 10.0 + sf * 46.0 * amt,
		"sh_f": -12.0 - 78.0 * maxf(0.0, cf) * amt,
		"th_b": 10.0 + sb * 46.0 * amt,
		"sh_b": -12.0 - 78.0 * maxf(0.0, cb) * amt,
		"ft_f": 90.0 - maxf(0.0, -cf) * 25.0,
		"ft_b": 90.0 - maxf(0.0, -cb) * 25.0,
		"hip_y": -0.08 * amt + absf(cf) * 0.05 * amt,
		"twist": sf * 10.0 * amt,
	})
	return d


static func skid() -> Dictionary:
	return P({"lean": -18.0, "head": 6.0, "ua_f": 50.0, "la_f": 40.0, "ua_b": -30.0, "la_b": 50.0,
		"th_f": 45.0, "sh_f": -15.0, "th_b": -20.0, "sh_b": -50.0, "hip_y": -0.14})


static func jump_up() -> Dictionary:
	return P({"lean": 6.0, "head": -10.0, "ua_f": -40.0, "la_f": 35.0, "ua_b": -70.0, "la_b": 25.0,
		"th_f": 55.0, "sh_f": -80.0, "th_b": -15.0, "sh_b": -45.0, "ft_f": 70.0, "ft_b": 60.0})


static func fall() -> Dictionary:
	return P({"lean": 0.0, "head": 6.0, "ua_f": 62.0, "la_f": 45.0, "ua_b": -55.0, "la_b": 35.0,
		"th_f": 25.0, "sh_f": -35.0, "th_b": -12.0, "sh_b": -28.0, "ft_f": 70.0, "ft_b": 70.0})


static func tuck() -> Dictionary:
	return P({"lean": 38.0, "head": 18.0, "ua_f": 55.0, "la_f": 125.0, "ua_b": 45.0, "la_b": 125.0,
		"th_f": 118.0, "sh_f": -148.0, "th_b": 105.0, "sh_b": -150.0, "hip_y": 0.12, "ft_f": 30.0, "ft_b": 30.0})


static func mix(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var d := {}
	for k in a:
		d[k] = lerpf(float(a[k]), float(b.get(k, a[k])), t)
	return d


static func _ease(k: float) -> float:
	return k * k * (3.0 - 2.0 * k)


## In the air, from the vertical speed vy (up is positive). run (0..1) turns the jump into a
## running split leap; t is the time since leaving the ground, for a little life in the limbs.
static func air(vy: float, run: float, t: float) -> Dictionary:
	# a standing jump: drive the knee up, tuck at the top, reach down for the ground
	var rise := P({"lean": 12.0, "head": -8.0, "ua_f": 118.0, "la_f": 55.0, "ua_b": -48.0, "la_b": 55.0,
		"th_f": 88.0, "sh_f": -100.0, "th_b": -22.0, "sh_b": -60.0, "ft_f": 55.0, "ft_b": 15.0,
		"hip_y": 0.02, "twist": -8.0, "sq": 0.07})
	var apex := P({"lean": 20.0, "head": -4.0, "ua_f": 100.0, "la_f": 45.0, "ua_b": -75.0, "la_b": 50.0,
		"th_f": 100.0, "sh_f": -125.0, "th_b": 62.0, "sh_b": -128.0, "ft_f": 50.0, "ft_b": 45.0,
		"hip_y": 0.1, "twist": -14.0})
	var fall := P({"lean": 12.0, "head": 12.0, "ua_f": 98.0, "la_f": 55.0, "ua_b": -95.0, "la_b": 50.0,
		"th_f": 55.0, "sh_f": -82.0, "th_b": 10.0, "sh_b": -98.0, "ft_f": 68.0, "ft_b": 40.0,
		"hip_y": 0.04, "twist": 6.0, "sq": 0.03})
	# a running leap: a long split, arms swept back like a running ninja
	var l_rise := P({"lean": 26.0, "head": -16.0, "ua_f": -55.0, "la_f": 25.0, "ua_b": -78.0, "la_b": 15.0,
		"th_f": 78.0, "sh_f": -28.0, "th_b": -52.0, "sh_b": -48.0, "ft_f": 100.0, "ft_b": 20.0,
		"hip_y": 0.0, "twist": 10.0, "sq": 0.08})
	var l_apex := P({"lean": 22.0, "head": -12.0, "ua_f": -40.0, "la_f": 35.0, "ua_b": -90.0, "la_b": 20.0,
		"th_f": 92.0, "sh_f": -22.0, "th_b": -62.0, "sh_b": -62.0, "ft_f": 110.0, "ft_b": 25.0,
		"hip_y": 0.05, "twist": 12.0})
	var l_fall := P({"lean": 14.0, "head": 4.0, "ua_f": 70.0, "la_f": 30.0, "ua_b": -100.0, "la_b": 30.0,
		"th_f": 52.0, "sh_f": -30.0, "th_b": -18.0, "sh_b": -105.0, "ft_f": 85.0, "ft_b": 30.0,
		"hip_y": 0.0, "twist": 4.0})
	var up := clampf(vy / 10.0, 0.0, 1.0)  # 1 = rising fast
	var down := clampf(-vy / 13.0, 0.0, 1.0)  # 1 = falling fast
	var a := mix(mix(apex, rise, _ease(up)), fall, _ease(down))
	var b := mix(mix(l_apex, l_rise, _ease(up)), l_fall, _ease(down))
	var d := mix(a, b, clampf(run, 0.0, 1.0))
	# life: arms circle a little for balance, legs pedal more the longer the fall
	var pedal := 6.0 + 16.0 * clampf((t - 0.5) / 0.6, 0.0, 1.0) * down
	d["ua_f"] += sin(t * 7.0) * 9.0
	d["ua_b"] += sin(t * 7.0 + 1.9) * 9.0
	d["la_f"] += sin(t * 9.0 + 0.6) * 6.0
	d["th_f"] += sin(t * 8.0) * pedal * (1.0 - run * 0.6)
	d["th_b"] -= sin(t * 8.0) * pedal * (1.0 - run * 0.6)
	d["sh_b"] += cos(t * 8.0) * pedal * 0.8
	return d


## The double-jump flip at progress k (0..1). Kinds:
## "front": tucked front somersault, a snap of the knees to the chest, opening up to land;
## "twist": a butterfly twist, body flat, legs split, rolling through the depth;
## "tornado": a spinning tornado kick, a full turn round the vertical with one leg whipping out
## (the cinematic one).
static func flip(kind: String, k: float) -> Dictionary:
	k = clampf(k, 0.0, 1.0)
	# the turn follows a quartic tween curve: a snap out of the jump, a hang in the air, a snap to land
	var e: float = Tween.interpolate_value(0.0, 1.0, k, 1.0, Tween.TRANS_QUART, Tween.EASE_IN_OUT)
	var start := air(8.0, 0.0, 0.0)
	var land := air(-12.0, 0.0, 0.0)
	match kind:
		"twist":
			var open := P({"lean": 70.0, "head": -22.0, "ua_f": 115.0, "la_f": 25.0, "ua_b": -105.0, "la_b": 25.0,
				"th_f": 72.0, "sh_f": -18.0, "th_b": -68.0, "sh_b": -40.0, "ft_f": 150.0, "ft_b": 20.0,
				"hip_y": 0.05, "twist": 15.0})
			var d := mix(start, open, _ease(clampf(k / 0.22, 0.0, 1.0)))
			d = mix(d, land, _ease(clampf((k - 0.78) / 0.22, 0.0, 1.0)))
			d["roll"] = e * 360.0
			d["spin"] = sin(k * PI) * 22.0
			return d
		"tornado":
			# chamber: coiled, knee up, arms wrapped; whip: the leg sweeps out straight; recover
			var coil := P({"lean": 10.0, "head": -6.0, "ua_f": 70.0, "la_f": 115.0, "ua_b": 55.0, "la_b": 120.0,
				"th_f": 105.0, "sh_f": -130.0, "th_b": 40.0, "sh_b": -120.0, "ft_f": 40.0, "ft_b": 40.0,
				"hip_y": 0.08, "twist": -30.0})
			var whip := P({"lean": -22.0, "head": -14.0, "ua_f": -70.0, "la_f": 30.0, "ua_b": -150.0, "la_b": 25.0,
				"th_f": 122.0, "sh_f": -4.0, "th_b": 70.0, "sh_b": -135.0, "ft_f": 175.0, "ft_b": 40.0,
				"hip_y": 0.1, "twist": 25.0, "sq": 0.05})
			var d2 := mix(start, coil, _ease(clampf(k / 0.2, 0.0, 1.0)))
			d2 = mix(d2, whip, _ease(clampf((k - 0.3) / 0.2, 0.0, 1.0)))
			d2 = mix(d2, land, _ease(clampf((k - 0.72) / 0.28, 0.0, 1.0)))
			d2["yaw"] = e * 360.0
			# the axis leans into the kick
			d2["roll"] = sin(k * PI) * -18.0
			return d2
	# front
	var t := _ease(clampf(k / 0.18, 0.0, 1.0)) * (1.0 - _ease(clampf((k - 0.7) / 0.3, 0.0, 1.0)))
	var d3 := mix(mix(start, land, k), tuck(), t)
	d3["spin"] = e * 360.0
	return d3


## Three-point landing after a long fall: one knee down, a fist on the ground.
static func hero_land(k: float) -> Dictionary:
	var hard := P({"lean": 42.0, "head": -26.0, "ua_f": 12.0, "la_f": 6.0, "ua_b": -75.0, "la_b": 30.0,
		"th_f": 80.0, "sh_f": -110.0, "th_b": -10.0, "sh_b": -118.0, "ft_f": 90.0, "ft_b": 170.0,
		"hip_y": -0.5, "twist": -10.0, "sq": -0.06})
	return mix(idle(0.0), hard, clampf(k, 0.0, 1.0))


static func wall() -> Dictionary:
	# clinging to a wall behind the back, crouched and looking out
	return P({"lean": -6.0, "head": -6.0, "ua_f": 40.0, "la_f": 70.0, "ua_b": -95.0, "la_b": 10.0,
		"th_f": 70.0, "sh_f": -105.0, "th_b": 35.0, "sh_b": -95.0, "hip_y": -0.12, "hip_x": -0.06, "ft_f": 20.0, "ft_b": 10.0})


static func dash() -> Dictionary:
	return P({"lean": 42.0, "head": -30.0, "ua_f": -85.0, "la_f": 5.0, "ua_b": -95.0, "la_b": 5.0,
		"th_f": 60.0, "sh_f": -95.0, "th_b": -55.0, "sh_b": -40.0, "hip_y": -0.12, "ft_f": 60.0, "ft_b": 100.0})


static func land(k: float) -> Dictionary:
	return P({"lean": 20.0 * k + 6.0, "head": -6.0, "ua_f": 45.0, "la_f": 60.0, "ua_b": -30.0, "la_b": 60.0,
		"th_f": 50.0 * k + 15.0, "sh_f": -95.0 * k - 15.0, "th_b": 15.0 * k - 10.0, "sh_b": -80.0 * k - 10.0,
		"hip_y": -0.26 * k - 0.04, "sq": -0.1 * k})


static func hurt() -> Dictionary:
	return P({"lean": -28.0, "head": -22.0, "ua_f": -45.0, "la_f": 70.0, "ua_b": -70.0, "la_b": 40.0,
		"th_f": 25.0, "sh_f": -35.0, "th_b": -18.0, "sh_b": -25.0, "hip_y": -0.05, "twist": 20.0})


## Struck in the face: the head snaps back, the body twists away. alt mirrors the twist.
static func hurt_high(alt: bool) -> Dictionary:
	var sg := -1.0 if alt else 1.0
	return P({"lean": -30.0, "head": -38.0, "ua_f": -30.0 + sg * 25.0, "la_f": 60.0, "ua_b": -85.0 - sg * 20.0, "la_b": 30.0,
		"th_f": 30.0, "sh_f": -42.0, "th_b": -22.0, "sh_b": -30.0, "hip_y": -0.06, "hip_x": -0.06, "twist": 32.0 * sg})


## Struck in the stomach: folded over, arms pulled in.
static func hurt_gut() -> Dictionary:
	return P({"lean": 52.0, "head": 20.0, "ua_f": 35.0, "la_f": 125.0, "ua_b": 20.0, "la_b": 120.0,
		"th_f": 40.0, "sh_f": -70.0, "th_b": -15.0, "sh_b": -55.0, "hip_y": -0.16, "hip_x": -0.12, "twist": -8.0})


## Flying backwards head over heels; t is the time in the air.
static func tumble(t: float) -> Dictionary:
	var d := P({"lean": -20.0, "head": -30.0, "ua_f": 140.0, "la_f": 40.0, "ua_b": -130.0, "la_b": 40.0,
		"th_f": 70.0, "sh_f": -90.0, "th_b": 20.0, "sh_b": -70.0, "hip_y": 0.0})
	d["spin"] = -minf(t * 520.0, 300.0)
	return d


## Knocked flat on the back, knees up.
static func down(t: float) -> Dictionary:
	var b := sin(t * 5.0) * 3.0
	return P({"lean": 0.0, "head": 12.0 + b, "ua_f": 150.0, "la_f": 30.0, "ua_b": -140.0, "la_b": 45.0,
		"th_f": 55.0, "sh_f": -95.0, "th_b": 25.0, "sh_b": -60.0, "hip_y": -0.78, "spin": -90.0})


## Getting back up from the ground: roll onto a knee and spring up (k 0..1).
static func getup(k: float) -> Dictionary:
	var kneel := P({"lean": 35.0, "head": -10.0, "ua_f": 30.0, "la_f": 70.0, "ua_b": -40.0, "la_b": 50.0,
		"th_f": 85.0, "sh_f": -120.0, "th_b": -15.0, "sh_b": -120.0, "hip_y": -0.45, "spin": -10.0})
	if k < 0.5:
		return mix(down(0.0), kneel, _ease(k / 0.5))
	return mix(kneel, idle(0.0), _ease((k - 0.5) / 0.5))


static func dead() -> Dictionary:
	return P({"lean": -8.0, "head": -30.0, "ua_f": 150.0, "la_f": 20.0, "ua_b": -150.0, "la_b": 30.0,
		"th_f": 20.0, "sh_f": -20.0, "th_b": -10.0, "sh_b": -40.0, "hip_y": -0.78, "spin": -90.0})


static func heal(t: float) -> Dictionary:
	var b := sin(t * 6.0) * 2.0
	return P({"lean": 2.0, "head": 12.0 + b, "ua_f": 40.0, "la_f": 112.0, "ua_b": 44.0, "la_b": 108.0,
		"th_f": 88.0, "sh_f": -150.0, "th_b": 55.0, "sh_b": -150.0, "hip_y": -0.48, "ft_f": 170.0, "ft_b": 170.0, "twist": 0.0})


# ---------------------------------------------------------------- player attacks

static func jab_wind() -> Dictionary:
	return P({"lean": 8.0, "ua_f": 45.0, "la_f": 110.0, "ua_b": 20.0, "la_b": 110.0, "twist": -22.0,
		"th_f": 24.0, "sh_f": -24.0, "th_b": -20.0, "sh_b": -8.0, "hip_y": -0.08})


static func jab() -> Dictionary:
	return P({"lean": 16.0, "head": -6.0, "ua_f": 92.0, "la_f": 0.0, "ua_b": 28.0, "la_b": 115.0, "twist": 28.0,
		"th_f": 34.0, "sh_f": -22.0, "th_b": -28.0, "sh_b": -4.0, "hip_y": -0.1, "hip_x": 0.06})


static func cross() -> Dictionary:
	return P({"lean": 20.0, "head": -6.0, "ua_f": 15.0, "la_f": 115.0, "ua_b": 94.0, "la_b": 0.0, "twist": -34.0,
		"th_f": 38.0, "sh_f": -26.0, "th_b": -32.0, "sh_b": -2.0, "hip_y": -0.12, "hip_x": 0.1})


static func kick_wind() -> Dictionary:
	return P({"lean": -8.0, "ua_f": 50.0, "la_f": 60.0, "ua_b": -50.0, "la_b": 40.0, "twist": 30.0,
		"th_f": 85.0, "sh_f": -115.0, "th_b": -6.0, "sh_b": -6.0, "ft_f": 40.0, "hip_y": -0.02})


static func kick() -> Dictionary:
	return P({"lean": -24.0, "head": 8.0, "ua_f": 70.0, "la_f": 30.0, "ua_b": -62.0, "la_b": 25.0, "twist": 45.0,
		"th_f": 100.0, "sh_f": 0.0, "th_b": -10.0, "sh_b": -4.0, "ft_f": 110.0, "hip_y": 0.0, "hip_x": 0.08})


static func up_wind() -> Dictionary:
	return P({"lean": 6.0, "head": -8.0, "ua_f": 20.0, "la_f": 140.0, "ua_b": 30.0, "la_b": 100.0,
		"th_f": 22.0, "sh_f": -40.0, "th_b": -14.0, "sh_b": -30.0, "hip_y": -0.16})


static func up_strike() -> Dictionary:
	return P({"lean": -6.0, "head": -26.0, "ua_f": 172.0, "la_f": 0.0, "ua_b": 30.0, "la_b": 95.0,
		"th_f": 12.0, "sh_f": -8.0, "th_b": -12.0, "sh_b": -6.0, "hip_y": 0.04, "ft_f": 70.0, "ft_b": 70.0})


static func air_kick() -> Dictionary:
	return P({"lean": -14.0, "head": 6.0, "ua_f": 40.0, "la_f": 85.0, "ua_b": -55.0, "la_b": 30.0, "twist": 30.0,
		"th_f": 96.0, "sh_f": 0.0, "th_b": 15.0, "sh_b": -95.0, "ft_f": 105.0})


static func pogo() -> Dictionary:
	# diving kick down and forward, the other leg tucked, arms flung up
	return P({"lean": -18.0, "head": 18.0, "ua_f": 135.0, "la_f": 25.0, "ua_b": 150.0, "la_b": 30.0,
		"th_f": 34.0, "sh_f": 0.0, "ft_f": 36.0, "th_b": 75.0, "sh_b": -130.0, "ft_b": 40.0})


static func palm_wind() -> Dictionary:
	return P({"lean": -8.0, "head": -4.0, "ua_f": -20.0, "la_f": 120.0, "ua_b": -30.0, "la_b": 120.0,
		"th_f": 40.0, "sh_f": -50.0, "th_b": -32.0, "sh_b": -10.0, "hip_y": -0.18, "twist": -30.0})


static func palm() -> Dictionary:
	return P({"lean": 22.0, "head": -8.0, "ua_f": 88.0, "la_f": 0.0, "ua_b": 84.0, "la_b": 6.0,
		"th_f": 44.0, "sh_f": -44.0, "th_b": -36.0, "sh_b": -4.0, "hip_y": -0.18, "hip_x": 0.12, "twist": 10.0})


# ---------------------------------------------------------------- enemies

static func brawl_idle(t: float) -> Dictionary:
	# a street brawler bouncing on the balls of the feet, shoulders rolling, a feint now and then
	var bounce := absf(sin(t * 4.4))
	var roll := sin(t * 2.2)
	var feint := maxf(0.0, sin(t * 0.9) - 0.85) * 6.0
	return P({"lean": 14.0 + roll * 3.0, "head": -10.0 + bounce * 3.0,
		"ua_f": 50.0 + roll * 6.0 + feint * 25.0, "la_f": 92.0 - feint * 50.0, "ua_b": 26.0 - roll * 5.0, "la_b": 112.0,
		"th_f": 28.0 + bounce * 6.0, "sh_f": -38.0 - bounce * 10.0, "th_b": -22.0 + bounce * 4.0, "sh_b": -16.0 - bounce * 8.0,
		"hip_y": -0.12 + bounce * 0.035, "twist": -12.0 + roll * 8.0})


## A slow, low stalk towards the target with the guard up.
static func stalk(ph: float, amt: float) -> Dictionary:
	var d := run(ph, amt)
	var s := sin(ph)
	d["lean"] = 16.0
	d["head"] = -12.0
	d["ua_f"] = 48.0 + s * 6.0
	d["la_f"] = 96.0
	d["ua_b"] = 24.0 - s * 6.0
	d["la_b"] = 112.0
	d["hip_y"] = float(d["hip_y"]) - 0.05
	d["twist"] = -10.0 + s * 8.0
	return d


static func lunge_wind() -> Dictionary:
	return P({"lean": -14.0, "head": 0.0, "ua_f": -35.0, "la_f": 125.0, "ua_b": 30.0, "la_b": 90.0, "twist": -36.0,
		"th_f": 30.0, "sh_f": -40.0, "th_b": -30.0, "sh_b": -20.0, "hip_y": -0.14})


static func lunge() -> Dictionary:
	return P({"lean": 34.0, "head": -12.0, "ua_f": 96.0, "la_f": 0.0, "ua_b": -40.0, "la_b": 50.0, "twist": 40.0,
		"th_f": 58.0, "sh_f": -48.0, "th_b": -45.0, "sh_b": -6.0, "hip_y": -0.2, "hip_x": 0.12})


static func shield_idle(t: float) -> Dictionary:
	var b := sin(t * 2.5)
	return P({"lean": 6.0, "ua_f": 72.0, "la_f": 25.0, "ua_b": 10.0, "la_b": 70.0,
		"th_f": 26.0, "sh_f": -26.0, "th_b": -22.0, "sh_b": -10.0, "hip_y": -0.09 + b * 0.01})


static func shield_raise() -> Dictionary:
	return P({"lean": -10.0, "head": -10.0, "ua_f": 150.0, "la_f": 10.0, "ua_b": 140.0, "la_b": 20.0,
		"th_f": 20.0, "sh_f": -20.0, "th_b": -18.0, "sh_b": -10.0, "hip_y": -0.02})


static func shield_slam() -> Dictionary:
	return P({"lean": 42.0, "head": -20.0, "ua_f": 70.0, "la_f": 0.0, "ua_b": 55.0, "la_b": 10.0,
		"th_f": 55.0, "sh_f": -60.0, "th_b": -35.0, "sh_b": -10.0, "hip_y": -0.24, "hip_x": 0.1})


static func boss_slam_wind() -> Dictionary:
	return P({"lean": -16.0, "head": -20.0, "ua_f": 165.0, "la_f": 15.0, "ua_b": 155.0, "la_b": 25.0,
		"th_f": 30.0, "sh_f": -30.0, "th_b": -26.0, "sh_b": -16.0, "hip_y": 0.02})


static func boss_slam() -> Dictionary:
	return P({"lean": 58.0, "head": -24.0, "ua_f": 40.0, "la_f": 0.0, "ua_b": 32.0, "la_b": 0.0,
		"th_f": 60.0, "sh_f": -75.0, "th_b": -40.0, "sh_b": -20.0, "hip_y": -0.34, "hip_x": 0.12})


static func charge() -> Dictionary:
	return P({"lean": 40.0, "head": -26.0, "ua_f": 80.0, "la_f": 10.0, "ua_b": -70.0, "la_b": 20.0, "twist": 25.0,
		"th_f": 55.0, "sh_f": -70.0, "th_b": -50.0, "sh_b": -30.0, "hip_y": -0.14})


## The boss at rest: a wide, low, heavy stance; slow breaths that lift the whole chest.
static func boss_idle(t: float) -> Dictionary:
	var br := sin(t * 1.6)
	var neck := maxf(0.0, sin(t * 0.45) - 0.9) * 10.0  # now and then a slow roll of the neck
	return P({"lean": 10.0 - br * 2.0, "head": -10.0 + br * 2.0 + neck * 3.0, "ua_f": 42.0 + br * 4.0, "la_f": 88.0,
		"ua_b": 30.0 - br * 3.0, "la_b": 96.0, "th_f": 34.0, "sh_f": -46.0, "th_b": -30.0, "sh_b": -24.0,
		"hip_y": -0.14 + br * 0.02, "twist": -14.0 + neck * 2.0, "sq": br * 0.015})


## A heavy stomping walk: the body drops on every footfall.
static func boss_walk(ph: float) -> Dictionary:
	var d := run(ph, 0.45)
	var fall := absf(sin(ph))
	d["lean"] = 14.0
	d["head"] = -12.0
	d["ua_f"] = 44.0 + sin(ph) * 10.0
	d["la_f"] = 90.0
	d["ua_b"] = 30.0 - sin(ph) * 10.0
	d["la_b"] = 96.0
	d["hip_y"] = -0.16 + fall * 0.06
	d["twist"] = sin(ph) * 12.0
	return d


## Pounding the chest, fists alternating (intro).
static func chest_pound(t: float) -> Dictionary:
	var a := sin(t * 9.0)
	return P({"lean": -12.0, "head": -22.0, "ua_f": 60.0 + a * 30.0, "la_f": 120.0 - a * 30.0,
		"ua_b": 60.0 - a * 30.0, "la_b": 120.0 + a * 30.0, "th_f": 32.0, "sh_f": -34.0, "th_b": -28.0, "sh_b": -16.0,
		"hip_y": -0.1, "twist": a * 10.0, "sq": absf(a) * 0.03})


## Roaring at the sky: chest out, arms spread wide, shaking with rage.
static func roar(t: float) -> Dictionary:
	var sh := sin(t * 60.0)
	return P({"lean": -26.0 + sh * 1.5, "head": -40.0, "ua_f": 120.0, "la_f": 35.0 + sh * 4.0, "ua_b": -120.0, "la_b": 35.0,
		"th_f": 36.0, "sh_f": -40.0, "th_b": -34.0, "sh_b": -20.0, "hip_y": -0.12, "sq": 0.05})


## Down on one knee, head bowed, one fist on the ground (a beaten boss).
static func boss_kneel() -> Dictionary:
	return P({"lean": 40.0, "head": 30.0, "ua_f": 10.0, "la_f": 5.0, "ua_b": -30.0, "la_b": 40.0,
		"th_f": 85.0, "sh_f": -95.0, "th_b": -5.0, "sh_b": -125.0, "ft_f": 90.0, "ft_b": 170.0, "hip_y": -0.48})


## Fallen forward on the face.
static func boss_fallen() -> Dictionary:
	return P({"lean": 0.0, "head": 10.0, "ua_f": 160.0, "la_f": 10.0, "ua_b": 150.0, "la_b": 20.0,
		"th_f": 10.0, "sh_f": -10.0, "th_b": -5.0, "sh_b": -30.0, "hip_y": -0.8, "spin": 90.0})


static func taunt(t: float) -> Dictionary:
	var b := sin(t * 5.0)
	return P({"lean": -10.0, "head": -18.0, "ua_f": 120.0 + b * 10.0, "la_f": 60.0, "ua_b": 110.0 - b * 10.0, "la_b": 60.0,
		"th_f": 28.0, "sh_f": -20.0, "th_b": -26.0, "sh_b": -10.0, "hip_y": -0.05})


static func fly(t: float) -> Dictionary:
	var b := sin(t * 7.0)
	return P({"lean": 20.0, "head": -10.0, "ua_f": 60.0 + b * 20.0, "la_f": 30.0, "ua_b": -60.0 - b * 20.0, "la_b": 30.0,
		"th_f": 20.0, "sh_f": -60.0, "th_b": 0.0, "sh_b": -70.0, "hip_y": 0.0, "ft_f": 20.0, "ft_b": 20.0})

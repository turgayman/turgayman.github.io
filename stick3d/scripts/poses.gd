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
	var b := sin(t * 2.2)
	return P({"lean": 8.0 + b * 1.5, "head": -4.0, "ua_f": 38.0, "la_f": 88.0 + b * 3.0, "ua_b": 16.0, "la_b": 105.0,
		"th_f": 20.0, "sh_f": -22.0, "th_b": -18.0, "sh_b": -8.0, "hip_y": -0.07 + b * 0.012, "twist": -12.0})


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
	return P({"lean": 30.0, "head": 10.0, "ua_f": 60.0, "la_f": 120.0, "ua_b": 50.0, "la_b": 120.0,
		"th_f": 100.0, "sh_f": -140.0, "th_b": 85.0, "sh_b": -140.0, "hip_y": 0.1, "ft_f": 30.0, "ft_b": 30.0})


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
		"hip_y": -0.26 * k - 0.04})


static func hurt() -> Dictionary:
	return P({"lean": -28.0, "head": -22.0, "ua_f": -45.0, "la_f": 70.0, "ua_b": -70.0, "la_b": 40.0,
		"th_f": 25.0, "sh_f": -35.0, "th_b": -18.0, "sh_b": -25.0, "hip_y": -0.05, "twist": 20.0})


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
	var b := sin(t * 3.0)
	return P({"lean": 12.0, "head": -8.0, "ua_f": 45.0, "la_f": 95.0 + b * 5.0, "ua_b": 25.0, "la_b": 110.0,
		"th_f": 24.0, "sh_f": -30.0, "th_b": -22.0, "sh_b": -14.0, "hip_y": -0.1 + b * 0.015, "twist": -10.0})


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


static func taunt(t: float) -> Dictionary:
	var b := sin(t * 5.0)
	return P({"lean": -10.0, "head": -18.0, "ua_f": 120.0 + b * 10.0, "la_f": 60.0, "ua_b": 110.0 - b * 10.0, "la_b": 60.0,
		"th_f": 28.0, "sh_f": -20.0, "th_b": -26.0, "sh_b": -10.0, "hip_y": -0.05})


static func fly(t: float) -> Dictionary:
	var b := sin(t * 7.0)
	return P({"lean": 20.0, "head": -10.0, "ua_f": 60.0 + b * 20.0, "la_f": 30.0, "ua_b": -60.0 - b * 20.0, "la_b": 30.0,
		"th_f": 20.0, "sh_f": -60.0, "th_b": 0.0, "sh_b": -70.0, "hip_y": 0.0, "ft_f": 20.0, "ft_b": 20.0})

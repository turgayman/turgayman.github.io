extends RefCounted
## Stickman skeleton poses and drawing.
## Coordinates face RIGHT, origin is between the feet, negative y is up.
## A pose may name a "_base" pose and only override some joints.

const KEYS = ["head", "neck", "hip", "elbow_f", "hand_f", "elbow_b", "hand_b", "knee_f", "foot_f", "knee_b", "foot_b"]

const POSES = {
	"idle": {
		"head": Vector2(3, -42), "neck": Vector2(2, -36), "hip": Vector2(0, -22),
		"elbow_f": Vector2(9, -31), "hand_f": Vector2(13, -38),
		"elbow_b": Vector2(-3, -29), "hand_b": Vector2(5, -33),
		"knee_f": Vector2(6, -11), "foot_f": Vector2(10, 0),
		"knee_b": Vector2(-5, -11), "foot_b": Vector2(-9, 0),
	},
	"idle2": {
		"_base": "idle",
		"head": Vector2(3, -41), "neck": Vector2(2, -35), "hip": Vector2(0, -21),
		"elbow_f": Vector2(9, -30), "hand_f": Vector2(13, -37),
		"elbow_b": Vector2(-3, -28), "hand_b": Vector2(5, -32),
		"knee_f": Vector2(7, -10), "knee_b": Vector2(-6, -10),
	},
	"walk_a": {
		"_base": "idle",
		"head": Vector2(4, -42), "neck": Vector2(3, -36),
		"knee_f": Vector2(8, -11), "foot_f": Vector2(12, 0),
		"knee_b": Vector2(-6, -10), "foot_b": Vector2(-12, -1),
	},
	"walk_b": {
		"_base": "idle",
		"head": Vector2(4, -41), "neck": Vector2(3, -35), "hip": Vector2(0, -21),
		"knee_f": Vector2(2, -12), "foot_f": Vector2(1, 0),
		"knee_b": Vector2(0, -12), "foot_b": Vector2(-3, -1),
	},
	"jump": {
		"_base": "idle",
		"head": Vector2(3, -46), "neck": Vector2(2, -40), "hip": Vector2(0, -26),
		"elbow_f": Vector2(9, -36), "hand_f": Vector2(13, -42),
		"elbow_b": Vector2(-6, -35), "hand_b": Vector2(-2, -41),
		"knee_f": Vector2(8, -20), "foot_f": Vector2(4, -10),
		"knee_b": Vector2(-3, -18), "foot_b": Vector2(-9, -10),
	},
	"fall": {
		"_base": "jump",
		"knee_f": Vector2(6, -15), "foot_f": Vector2(8, -4),
		"knee_b": Vector2(-4, -15), "foot_b": Vector2(-7, -3),
		"elbow_b": Vector2(-7, -33), "hand_b": Vector2(-9, -38),
	},
	"crouch": {
		"head": Vector2(6, -31), "neck": Vector2(4, -26), "hip": Vector2(0, -13),
		"elbow_f": Vector2(11, -21), "hand_f": Vector2(15, -27),
		"elbow_b": Vector2(1, -19), "hand_b": Vector2(8, -23),
		"knee_f": Vector2(10, -9), "foot_f": Vector2(10, 0),
		"knee_b": Vector2(-7, -6), "foot_b": Vector2(-10, 0),
	},
	"block": {
		"_base": "idle",
		"head": Vector2(0, -42), "neck": Vector2(0, -36),
		"elbow_f": Vector2(8, -31), "hand_f": Vector2(8, -41),
		"elbow_b": Vector2(7, -28), "hand_b": Vector2(10, -37),
	},
	"jab_w": {
		"_base": "idle",
		"elbow_f": Vector2(6, -31), "hand_f": Vector2(9, -35),
	},
	"jab_h": {
		"_base": "idle",
		"head": Vector2(5, -42), "neck": Vector2(4, -36), "hip": Vector2(1, -22),
		"elbow_f": Vector2(13, -35), "hand_f": Vector2(22, -36),
		"elbow_b": Vector2(0, -30), "hand_b": Vector2(6, -34),
	},
	"cross_w": {
		"_base": "idle",
		"head": Vector2(1, -42), "neck": Vector2(0, -36),
		"elbow_b": Vector2(-7, -31), "hand_b": Vector2(-3, -35),
		"elbow_f": Vector2(8, -31), "hand_f": Vector2(11, -37),
	},
	"cross_h": {
		"_base": "idle",
		"head": Vector2(8, -41), "neck": Vector2(6, -35), "hip": Vector2(1, -22),
		"elbow_b": Vector2(14, -34), "hand_b": Vector2(24, -35),
		"elbow_f": Vector2(7, -29), "hand_f": Vector2(9, -35),
		"knee_b": Vector2(-4, -11), "foot_b": Vector2(-11, 0),
	},
	"upper_w": {
		"head": Vector2(5, -38), "neck": Vector2(3, -32), "hip": Vector2(0, -19),
		"elbow_f": Vector2(9, -25), "hand_f": Vector2(9, -17),
		"elbow_b": Vector2(0, -27), "hand_b": Vector2(7, -31),
		"knee_f": Vector2(8, -9), "foot_f": Vector2(10, 0),
		"knee_b": Vector2(-6, -9), "foot_b": Vector2(-10, 0),
	},
	"upper_h": {
		"head": Vector2(4, -46), "neck": Vector2(3, -40), "hip": Vector2(1, -26),
		"elbow_f": Vector2(9, -46), "hand_f": Vector2(11, -56),
		"elbow_b": Vector2(-3, -33), "hand_b": Vector2(4, -36),
		"knee_f": Vector2(5, -14), "foot_f": Vector2(7, -2),
		"knee_b": Vector2(-3, -13), "foot_b": Vector2(-6, 0),
	},
	"kick_w": {
		"head": Vector2(-3, -42), "neck": Vector2(-2, -36), "hip": Vector2(-1, -22),
		"elbow_f": Vector2(5, -31), "hand_f": Vector2(9, -37),
		"elbow_b": Vector2(-8, -30), "hand_b": Vector2(-4, -35),
		"knee_f": Vector2(8, -27), "foot_f": Vector2(5, -16),
		"knee_b": Vector2(-3, -11), "foot_b": Vector2(-3, 0),
	},
	"kick_h": {
		"_base": "kick_w",
		"head": Vector2(-6, -41), "neck": Vector2(-5, -35),
		"knee_f": Vector2(11, -25), "foot_f": Vector2(24, -27),
		"elbow_f": Vector2(2, -31), "hand_f": Vector2(6, -36),
		"elbow_b": Vector2(-10, -29), "hand_b": Vector2(-15, -33),
	},
	"round_w": {
		"_base": "kick_w",
		"knee_f": Vector2(7, -30), "foot_f": Vector2(-1, -24),
	},
	"round_h": {
		"head": Vector2(-9, -40), "neck": Vector2(-7, -35), "hip": Vector2(0, -23),
		"elbow_f": Vector2(-2, -31), "hand_f": Vector2(-6, -25),
		"elbow_b": Vector2(-13, -31), "hand_b": Vector2(-19, -28),
		"knee_f": Vector2(11, -32), "foot_f": Vector2(24, -38),
		"knee_b": Vector2(-1, -11), "foot_b": Vector2(0, 0),
	},
	"sweep_h": {
		"head": Vector2(-8, -28), "neck": Vector2(-6, -23), "hip": Vector2(-2, -11),
		"elbow_f": Vector2(0, -19), "hand_f": Vector2(5, -22),
		"elbow_b": Vector2(-10, -14), "hand_b": Vector2(-12, -4),
		"knee_f": Vector2(9, -6), "foot_f": Vector2(22, -2),
		"knee_b": Vector2(-6, -6), "foot_b": Vector2(-4, 0),
	},
	"air_h": {
		"head": Vector2(-5, -43), "neck": Vector2(-4, -37), "hip": Vector2(0, -24),
		"elbow_f": Vector2(-1, -33), "hand_f": Vector2(4, -38),
		"elbow_b": Vector2(-10, -34), "hand_b": Vector2(-15, -30),
		"knee_f": Vector2(10, -20), "foot_f": Vector2(21, -14),
		"knee_b": Vector2(-5, -27), "foot_b": Vector2(-11, -19),
	},
	"airp_h": {
		"_base": "jump",
		"head": Vector2(5, -46), "neck": Vector2(4, -40),
		"elbow_f": Vector2(11, -38), "hand_f": Vector2(21, -37),
	},
	"palm_w": {
		"head": Vector2(-3, -41), "neck": Vector2(-3, -35), "hip": Vector2(-1, -21),
		"elbow_f": Vector2(-6, -27), "hand_f": Vector2(-1, -24),
		"elbow_b": Vector2(-8, -28), "hand_b": Vector2(-3, -25),
		"knee_f": Vector2(7, -10), "foot_f": Vector2(11, 0),
		"knee_b": Vector2(-6, -10), "foot_b": Vector2(-10, 0),
	},
	"palm_h": {
		"head": Vector2(7, -40), "neck": Vector2(5, -35), "hip": Vector2(0, -21),
		"elbow_f": Vector2(14, -31), "hand_f": Vector2(23, -31),
		"elbow_b": Vector2(13, -28), "hand_b": Vector2(22, -27),
		"knee_f": Vector2(9, -11), "foot_f": Vector2(13, 0),
		"knee_b": Vector2(-5, -11), "foot_b": Vector2(-13, 0),
	},
	"heavy_w": {
		"_base": "cross_w",
		"head": Vector2(-1, -41), "neck": Vector2(-2, -35),
		"elbow_b": Vector2(-10, -33), "hand_b": Vector2(-6, -40),
	},
	"heavy_h": {
		"_base": "cross_h",
		"head": Vector2(10, -40), "neck": Vector2(8, -34),
		"elbow_b": Vector2(15, -34), "hand_b": Vector2(26, -33),
	},
	"burst_w": {
		"_base": "crouch",
		"elbow_f": Vector2(6, -22), "hand_f": Vector2(4, -20),
		"elbow_b": Vector2(-4, -22), "hand_b": Vector2(-2, -20),
	},
	"burst_h": {
		"head": Vector2(0, -43), "neck": Vector2(0, -37), "hip": Vector2(0, -22),
		"elbow_f": Vector2(9, -40), "hand_f": Vector2(17, -45),
		"elbow_b": Vector2(-9, -40), "hand_b": Vector2(-17, -45),
		"knee_f": Vector2(7, -11), "foot_f": Vector2(12, 0),
		"knee_b": Vector2(-7, -11), "foot_b": Vector2(-12, 0),
	},
	"dash": {
		"head": Vector2(11, -38), "neck": Vector2(8, -33), "hip": Vector2(0, -21),
		"elbow_f": Vector2(3, -28), "hand_f": Vector2(-4, -26),
		"elbow_b": Vector2(-1, -27), "hand_b": Vector2(-8, -24),
		"knee_f": Vector2(8, -10), "foot_f": Vector2(13, 0),
		"knee_b": Vector2(-7, -12), "foot_b": Vector2(-15, -4),
	},
	"hurt": {
		"head": Vector2(-10, -40), "neck": Vector2(-7, -35), "hip": Vector2(-2, -22),
		"elbow_f": Vector2(-1, -30), "hand_f": Vector2(3, -24),
		"elbow_b": Vector2(-13, -32), "hand_b": Vector2(-17, -27),
		"knee_f": Vector2(4, -11), "foot_f": Vector2(6, 0),
		"knee_b": Vector2(-6, -11), "foot_b": Vector2(-9, 0),
	},
	"launched": {
		"head": Vector2(-18, -20), "neck": Vector2(-12, -18), "hip": Vector2(0, -14),
		"elbow_f": Vector2(-8, -25), "hand_f": Vector2(-4, -31),
		"elbow_b": Vector2(-15, -11), "hand_b": Vector2(-13, -4),
		"knee_f": Vector2(8, -20), "foot_f": Vector2(14, -27),
		"knee_b": Vector2(10, -12), "foot_b": Vector2(17, -15),
	},
	"lying": {
		"head": Vector2(-20, -5), "neck": Vector2(-14, -3), "hip": Vector2(0, -3),
		"elbow_f": Vector2(-10, -1), "hand_f": Vector2(-4, 0),
		"elbow_b": Vector2(-17, -1), "hand_b": Vector2(-23, 0),
		"knee_f": Vector2(7, -7), "foot_f": Vector2(14, -1),
		"knee_b": Vector2(8, -2), "foot_b": Vector2(16, 0),
	},
	"wallslide": {
		"head": Vector2(2, -38), "neck": Vector2(1, -32), "hip": Vector2(-2, -18),
		"elbow_f": Vector2(7, -27), "hand_f": Vector2(11, -31),
		"elbow_b": Vector2(-8, -30), "hand_b": Vector2(-11, -37),
		"knee_f": Vector2(6, -12), "foot_f": Vector2(4, -2),
		"knee_b": Vector2(-6, -10), "foot_b": Vector2(-10, -4),
	},
	"airdash": {
		"head": Vector2(12, -36), "neck": Vector2(8, -32), "hip": Vector2(-4, -25),
		"elbow_f": Vector2(14, -30), "hand_f": Vector2(21, -31),
		"elbow_b": Vector2(-2, -30), "hand_b": Vector2(-10, -27),
		"knee_f": Vector2(4, -17), "foot_f": Vector2(-6, -14),
		"knee_b": Vector2(-12, -22), "foot_b": Vector2(-21, -20),
	},
	"pogo_h": {
		"head": Vector2(0, -46), "neck": Vector2(0, -40), "hip": Vector2(0, -26),
		"elbow_f": Vector2(7, -36), "hand_f": Vector2(9, -44),
		"elbow_b": Vector2(-7, -36), "hand_b": Vector2(-9, -44),
		"knee_f": Vector2(3, -14), "foot_f": Vector2(2, -1),
		"knee_b": Vector2(-6, -22), "foot_b": Vector2(-4, -14),
	},
	"victory": {
		"head": Vector2(0, -42), "neck": Vector2(0, -36), "hip": Vector2(0, -22),
		"elbow_f": Vector2(6, -44), "hand_f": Vector2(8, -53),
		"elbow_b": Vector2(-8, -28), "hand_b": Vector2(-3, -24),
		"knee_f": Vector2(4, -11), "foot_f": Vector2(7, 0),
		"knee_b": Vector2(-4, -11), "foot_b": Vector2(-7, 0),
	},
}

static var _cache := {}


static func get_pose(pose_name: String) -> Dictionary:
	if _cache.has(pose_name):
		return _cache[pose_name]
	var key := pose_name
	if not POSES.has(key):
		key = "idle"
	var src: Dictionary = POSES[key]
	var out := {}
	if src.has("_base"):
		out = get_pose(str(src["_base"])).duplicate()
	for k in src:
		if k != "_base":
			out[k] = src[k]
	_cache[pose_name] = out
	return out


static func blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for k in KEYS:
		var va: Vector2 = a.get(k, Vector2.ZERO)
		var vb: Vector2 = b.get(k, va)
		out[k] = va.lerp(vb, t)
	return out


static func draw_stickman(ci: CanvasItem, pose: Dictionary, facing: float, sc: float, col: Color,
		width: float, band: Color, t: float) -> void:
	if pose.is_empty():
		return
	var m := Vector2(facing * sc, sc)
	var head: Vector2 = pose["head"] * m
	var neck: Vector2 = pose["neck"] * m
	var hip: Vector2 = pose["hip"] * m
	var ef: Vector2 = pose["elbow_f"] * m
	var hf: Vector2 = pose["hand_f"] * m
	var eb: Vector2 = pose["elbow_b"] * m
	var hb: Vector2 = pose["hand_b"] * m
	var kf: Vector2 = pose["knee_f"] * m
	var ff: Vector2 = pose["foot_f"] * m
	var kb: Vector2 = pose["knee_b"] * m
	var fb: Vector2 = pose["foot_b"] * m
	var back := col.darkened(0.35)
	# back limbs first
	_limb(ci, neck, eb, hb, back, width)
	_limb(ci, hip, kb, fb, back, width)
	# torso
	ci.draw_line(hip, neck, col, width)
	ci.draw_circle(hip, width * 0.5, col)
	ci.draw_circle(neck, width * 0.5, col)
	# front limbs
	_limb(ci, hip, kf, ff, col, width)
	_limb(ci, neck, ef, hf, col, width)
	# head
	var r := 5.0 * sc
	ci.draw_circle(head, r, col)
	# kung fu headband with waving tails
	if band.a > 0.0:
		var bw := maxf(1.5, 1.6 * sc)
		ci.draw_line(head + Vector2(-r, -1.2 * sc), head + Vector2(r, -1.2 * sc), band, bw)
		var knot := head + Vector2(-facing * r, -1.2 * sc)
		var w1 := sin(t * 12.0) * 1.5
		var w2 := sin(t * 12.0 + 1.3) * 1.5
		ci.draw_line(knot, knot + Vector2(-facing * 7.0 * sc, (1.0 + w1) * sc), band, bw)
		ci.draw_line(knot, knot + Vector2(-facing * 6.0 * sc, (4.0 + w2) * sc), band, bw)


static func _limb(ci: CanvasItem, a: Vector2, b: Vector2, c: Vector2, col: Color, w: float) -> void:
	ci.draw_line(a, b, col, w)
	ci.draw_line(b, c, col, w)
	ci.draw_circle(b, w * 0.5, col)
	ci.draw_circle(c, w * 0.65, col)

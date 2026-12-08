extends RefCounted
## Bosses built from Kenney's Monster Builder parts (CC0): a body, arms, legs, eyes, a mouth and
## details, tinted, outlined in the game's ink colour and posed by code. All sizes are worked out
## from the part images so any combination stands on its feet.
##
## A pose is a dictionary: sq (squash), sit (0 standing .. 1 collapsed), leg_k (leg length),
## arm_l / arm_r (raise angle), walk (leg swing phase), tilt, face (angry/roar/hurt/dizzy),
## flash, alpha, rage, wing (flap phase), ball (rolling) with spin.

const INK := Color(0.16, 0.16, 0.23)
const BODY_SIZE := {"A": Vector2(165, 165), "B": Vector2(192, 192), "C": Vector2(141, 194), "D": Vector2(174, 182),
	"E": Vector2(132, 250), "F": Vector2(170, 236)}
const ARM_PIV := {"A": Vector2(31, 31), "B": Vector2(21.5, 21.5), "C": Vector2(39.5, 40.5), "D": Vector2(34, 35),
	"E": Vector2(33.5, 22)}
const LEG_PIV := {"A": Vector2(25, 25), "B": Vector2(16.5, 16.5), "C": Vector2(20.5, 21.5), "D": Vector2(20.5, 21.5),
	"E": Vector2(24.5, 25.5)}
const LEG_H := {"A": 167.0, "B": 149.0, "C": 124.0, "D": 122.0, "E": 109.0}
const HIP := 0.34  # hips sit this far below the body centre (fraction of the body height)

var look: Dictionary
var s := 1.0  # scale of every part
var bs := Vector2.ONE  # body size in px
var col: Color
var limb: Color
var det: Color


func _init(lk: Dictionary) -> void:
	look = lk
	var b: Vector2 = BODY_SIZE[String(lk.get("body", "B"))]
	var th := lerpf(150.0, 192.0, float(lk.get("size", 0.5)))
	s = minf(th / b.y, 235.0 / b.x)
	bs = b * s
	col = lk.get("col", Color(0.5, 0.5, 0.5))
	limb = lk.get("limb", col.darkened(0.14))
	det = lk.get("det", Color(0.93, 0.9, 0.82))


func _tex(n: String) -> Texture2D:
	return Game.tex("monsters/" + n)


func has_legs() -> bool:
	return String(look.get("leg", "")) != ""


## Hip to sole, in px.
func leg_len() -> float:
	var l := String(look.get("leg", ""))
	if l == "":
		return 0.0
	return (float(LEG_H[l]) - (LEG_PIV[l] as Vector2).y) * s * 0.94


## Standing height (feet to the top of the body).
func height() -> float:
	return leg_len() + bs.y * (0.5 + HIP)


func body_center(feet: Vector2, p: Dictionary) -> Vector2:
	var sq: Vector2 = p.get("sq", Vector2.ONE)
	var sit := float(p.get("sit", 0.0))
	var low := bs.y * 0.5 * sq.y
	var stand := leg_len() * float(p.get("leg_k", 1.0)) + bs.y * HIP * sq.y
	if not has_legs() or p.get("ball", false):
		stand = low
	return feet - Vector2(0, lerpf(stand, low, sit))


func top(feet: Vector2, p: Dictionary) -> float:
	var sq: Vector2 = p.get("sq", Vector2.ONE)
	if p.get("ball", false):
		return feet.y - ball_d()
	return body_center(feet, p).y - bs.y * 0.5 * sq.y


func ball_d() -> float:
	return minf(minf(bs.x, bs.y), 120.0)


## Rectangle of the body (no limbs), for hits.
func body_rect(feet: Vector2, p: Dictionary) -> Rect2:
	var sq: Vector2 = p.get("sq", Vector2.ONE)
	if p.get("ball", false):
		var d := ball_d()
		return Rect2(feet.x - d * 0.42, feet.y - d * 0.88, d * 0.84, d * 0.84)
	var c := body_center(feet, p)
	var sz := bs * sq * Vector2(0.84, 0.86)
	return Rect2(c - sz * 0.5, sz)


func legs_rect(feet: Vector2, p: Dictionary) -> Rect2:
	if not has_legs() or p.get("ball", false) or float(p.get("sit", 0.0)) > 0.5:
		return Rect2()
	var c := body_center(feet, p)
	var hip := c.y + bs.y * HIP
	return Rect2(feet.x - bs.x * 0.32, hip, bs.x * 0.64, maxf(0.0, feet.y - hip))


# ------------------------------------------------------------------ drawing

var _base := Transform2D.IDENTITY
var _k := 1.0
var _flash := 0.0
var _alpha := 1.0


func _fill(c: Color) -> Color:
	var r := c.lerp(Color.WHITE, clampf(_flash, 0.0, 1.0) * 0.85)
	r.a *= _alpha
	return r


func _part(ci: CanvasItem, tex: Texture2D, at: Vector2, rot: float, scl: Vector2, piv: Vector2, fill: Color, ol: bool = true) -> void:
	ci.draw_set_transform_matrix(_base * Transform2D(rot, scl, 0.0, at))
	if ol:
		var o := 4.2 / (absf(scl.y) * _k)
		var ink := Color(INK, _alpha)
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(0.7, 0.7), Vector2(-0.7, 0.7),
				Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]:
			ci.draw_texture(tex, -piv + d * o, ink)
	ci.draw_texture(tex, -piv, _fill(fill))


## feet: where it stands (level coordinates); look_dir: toward Blip; k: extra scale (portraits).
func draw(ci: CanvasItem, feet: Vector2, p: Dictionary, look_dir: Vector2 = Vector2.ZERO, k: float = 1.0, shadow: bool = true) -> void:
	_k = k
	_flash = float(p.get("flash", 0.0))
	_alpha = float(p.get("alpha", 1.0))
	_base = Transform2D(0.0, Vector2(k, k), 0.0, feet)
	var sq: Vector2 = p.get("sq", Vector2.ONE)
	var sit := float(p.get("sit", 0.0))
	var bcol := col.lerp(Color(0.9, 0.15, 0.12), float(p.get("rage", 0.0)) * 0.3)
	var lcol := limb.lerp(Color(0.7, 0.1, 0.1), float(p.get("rage", 0.0)) * 0.3)
	if shadow:
		ci.draw_set_transform_matrix(_base)
		var gy := float(p.get("ground", 0.0))  # ground relative to the feet (flyers)
		var sw := bs.x * 0.55 * clampf(1.0 - absf(gy) / 600.0, 0.35, 1.0)
		var pts := PackedVector2Array()
		for i in 20:
			var a := TAU * float(i) / 20.0
			pts.append(Vector2(cos(a) * sw, gy + sin(a) * 10.0))
		ci.draw_colored_polygon(pts, Color(0, 0, 0, 0.2 * _alpha))
	var body_tex := _tex("body" + String(look.get("body", "B")))
	var bsz := body_tex.get_size()
	if p.get("ball", false):
		var d := ball_d()
		var sc := d / maxf(bsz.x, bsz.y)
		_part(ci, body_tex, Vector2(0, -d * 0.5), float(p.get("spin", 0.0)), Vector2(sc, sc), bsz * 0.5, bcol)
		# the face peeks out as it rolls
		var fa := float(p.get("spin", 0.0))
		var ep := Vector2(cos(fa), sin(fa)) * d * 0.22 + Vector2(0, -d * 0.5)
		_eyes(ci, ep, Vector2(d, d) * 0.9, Vector2.ONE, "angry", Vector2.ZERO, 0.7)
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	var c := body_center(Vector2.ZERO, p)
	var tilt := float(p.get("tilt", 0.0))
	# wings behind everything
	if look.get("wings", false):
		_wings(ci, c, sq, float(p.get("wing", 0.0)), lcol)
	# legs
	if has_legs():
		var lg := String(look.get("leg"))
		var lt := _tex("leg" + lg)
		var piv: Vector2 = LEG_PIV[lg]
		var ph := float(p.get("walk", 0.0))
		var amp := float(p.get("walk_amp", 0.0))
		var lk := float(p.get("leg_k", 1.0))
		for side: float in [-1.0, 1.0]:
			var hip := c + Vector2(side * bs.x * 0.2 * sq.x, bs.y * HIP * sq.y)
			var sw2 := sin(ph + (0.0 if side > 0 else PI)) * amp
			var rot := sw2 - side * sit * 1.2
			_part(ci, lt, hip, rot * (1.0 if side > 0 else 1.0), Vector2(side * s, s * lk * lerpf(1.0, 0.85, sit)), piv,
				lcol.darkened(0.06 if side < 0 else 0.0))
	# details behind the body: horns, antennae, ears, eye stalks
	for dk: String in ["horn", "antenna", "ear", "stalk"]:
		var dn := String(look.get(dk, ""))
		if dn == "":
			continue
		_detail(ci, dk, dn, c, sq)
	# arms (behind the body)
	if String(look.get("arm", "")) != "":
		var am := String(look.get("arm"))
		var at := _tex("arm" + am)
		var apiv: Vector2 = ARM_PIV[am]
		var pairs := 2 if look.get("arms4", false) else 1
		for pi in pairs:
			for side: float in [-1.0, 1.0]:
				var sh := c + Vector2(side * bs.x * 0.4 * sq.x, (-0.06 + 0.26 * float(pi)) * bs.y * sq.y)
				var raise := float(p.get("arm_r" if side > 0 else "arm_l", 0.0)) * (1.0 - 0.35 * float(pi))
				raise += sin(float(p.get("t", 0.0)) * 2.2 + side + float(pi)) * 0.06
				var rot2 := -raise * side + sit * side * 0.5
				_part(ci, at, sh, rot2, Vector2(side * s, s), apiv, lcol.darkened(0.08 * float(pi)))
	# body
	_part(ci, body_tex, c, tilt, Vector2(s * sq.x, s * sq.y), bsz * 0.5, bcol)
	if look.get("spikes", false):
		_spikes(ci, c, sq, bcol)
	# face
	var face := String(p.get("face", "angry"))
	var lookv := look_dir.normalized() * bs.x * 0.025 if look_dir != Vector2.ZERO else Vector2.ZERO
	_eyes(ci, c + lookv, bs, sq, face, lookv, 1.0)
	var nose := String(look.get("nose", ""))
	if nose != "":
		var nt := _tex(nose)
		var nsc := bs.x * 0.2 / nt.get_size().x
		_part(ci, nt, c + lookv + Vector2(0, bs.y * 0.02 * sq.y), 0.0, Vector2(nsc, nsc), nt.get_size() * 0.5, Color.WHITE, false)
	var mn := String(look.get("mouth", "mouth_closed_fangs"))
	var msc := 1.0
	if face == "roar":
		mn = String(look.get("roar", "mouthJ"))
		msc = 1.3
	elif face == "hurt" or face == "dizzy":
		mn = "mouthG"
		msc = 0.8
	var mt := _tex(mn)
	var mw := bs.x * 0.46 * msc / mt.get_size().x
	var my := bs.y * (0.17 if int(look.get("eyes", 2)) < 3 else 0.2) * sq.y
	_part(ci, mt, c + lookv + Vector2(0, my), 0.0, Vector2(mw, mw), mt.get_size() * 0.5, Color.WHITE, false)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


func _eye_slots(n: int) -> Array:
	match n:
		1:
			return [[Vector2(0, -0.13), 1.45]]
		3:
			return [[Vector2(-0.24, -0.08), 0.85], [Vector2(0.24, -0.08), 0.85], [Vector2(0, -0.27), 0.9]]
	return [[Vector2(-0.21, -0.14), 1.0], [Vector2(0.21, -0.14), 1.0]]


func _eyes(ci: CanvasItem, c: Vector2, size: Vector2, sq: Vector2, face: String, _lookv: Vector2, k: float) -> void:
	var en := String(look.get("eye", "eye_angry_red"))
	var et := _tex(en)
	var es := size.x * 0.27 * float(look.get("eye_s", 1.0)) * k / et.get_size().x
	var brow := String(look.get("brow", "A"))
	for slot: Array in _eye_slots(int(look.get("eyes", 2))):
		var off: Vector2 = slot[0]
		var sc: float = es * float(slot[1])
		var ep := c + Vector2(off.x * size.x * sq.x, off.y * size.y * sq.y)
		if face == "dizzy":
			_spiral(ci, ep, et.get_size().x * sc * 0.5)
			continue
		if face == "hurt":
			var dt := _tex("eye_dead")
			var ds := sc * et.get_size().x * 0.7 / dt.get_size().x
			_part(ci, dt, ep, 0.0, Vector2(ds, ds), dt.get_size() * 0.5, Color.WHITE, false)
			continue
		var tex := et
		_part(ci, tex, ep, 0.0, Vector2(sc, sc), tex.get_size() * 0.5, Color.WHITE, false)
		if brow != "":
			var bt := _tex("eyebrow" + brow)
			var bsc := sc * et.get_size().x * 0.95 / bt.get_size().x
			var side := signf(off.x) if absf(off.x) > 0.01 else 0.0
			var bp := ep + Vector2(0, -et.get_size().y * sc * 0.62)
			if side == 0.0:
				# one big eye: two brows meeting in a V
				for s2: float in [-1.0, 1.0]:
					_part(ci, bt, bp + Vector2(s2 * et.get_size().x * sc * 0.27, 0), -s2 * 0.42,
						Vector2(s2 * bsc * 0.6, bsc * 0.8), bt.get_size() * 0.5, Color.WHITE, false)
			else:
				var ang := 0.38 if face != "roar" else 0.55
				_part(ci, bt, bp, side * -ang, Vector2(-side * bsc, bsc), bt.get_size() * 0.5, Color.WHITE, false)


func _spiral(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_set_transform_matrix(_base)
	ci.draw_circle(c, r + 3.0, Color(INK, _alpha))
	ci.draw_circle(c, r, Color(1, 1, 1, _alpha))
	var pts := PackedVector2Array()
	var t := float(Time.get_ticks_msec()) * 0.008
	for i in 26:
		var f := float(i) / 25.0
		var a := t + f * TAU * 2.2
		pts.append(c + Vector2(cos(a), sin(a)) * r * 0.85 * f)
	ci.draw_polyline(pts, Color(INK, _alpha), maxf(2.0, r * 0.16), true)


func _detail(ci: CanvasItem, kind: String, name: String, c: Vector2, sq: Vector2) -> void:
	var tn := "detail_" + name
	var tex := _tex(tn)
	var sz := tex.get_size()
	var dc := det if not name.begins_with("dark") else Color.WHITE
	var sc := s * float(look.get("det_s", 1.15))
	for side: float in [-1.0, 1.0]:
		var at := c
		var rot := 0.0
		var piv := Vector2(sz.x * 0.35, sz.y * 0.92)
		match kind:
			"horn":
				at += Vector2(side * bs.x * 0.27 * sq.x, -bs.y * 0.43 * sq.y)
				rot = side * 0.25
			"antenna":
				at += Vector2(side * bs.x * 0.17 * sq.x, -bs.y * 0.46 * sq.y)
				rot = side * 0.3
				piv = Vector2(sz.x * 0.5, sz.y * 0.95)
			"ear":
				at += Vector2(side * bs.x * 0.42 * sq.x, -bs.y * 0.3 * sq.y)
				rot = side * 0.7
				piv = Vector2(sz.x * 0.3, sz.y * 0.85)
			"stalk":
				at += Vector2(side * bs.x * 0.2 * sq.x, -bs.y * 0.45 * sq.y)
				rot = side * 0.35
				piv = Vector2(sz.x * 0.5, sz.y * 0.95)
		_part(ci, tex, at, rot, Vector2(-side * sc if kind != "horn" else side * sc, sc), piv,
			dc if kind != "ear" else limb)


func _wings(ci: CanvasItem, c: Vector2, sq: Vector2, ph: float, lc: Color) -> void:
	ci.draw_set_transform_matrix(_base)
	var flap := sin(ph) * 0.5
	var span := bs.x * 0.95
	for side: float in [-1.0, 1.0]:
		var root := c + Vector2(side * bs.x * 0.25, -bs.y * 0.18 * sq.y)
		var a0 := -0.55 + flap
		var tip := root + Vector2(side * cos(a0) * span, sin(a0) * span)
		var mid := root + Vector2(side * cos(a0 + 0.5) * span * 0.75, sin(a0 + 0.5) * span * 0.75)
		var low := root + Vector2(side * span * 0.35, bs.y * 0.25)
		var pts := PackedVector2Array([root, tip, mid + Vector2(side * 4, 26), mid, low + Vector2(side * 10, 18), low])
		var wc := _fill(lc.darkened(0.25))
		if not Geometry2D.triangulate_polygon(pts).is_empty():
			ci.draw_colored_polygon(pts, wc)
		else:
			# the flap folded the outline over itself: fill it as a fan from the root instead
			for i in range(1, pts.size() - 1):
				var tri := PackedVector2Array([pts[0], pts[i], pts[i + 1]])
				if absf((tri[1] - tri[0]).cross(tri[2] - tri[0])) > 1.0:
					ci.draw_colored_polygon(tri, wc)
		var loop := pts.duplicate()
		loop.append(pts[0])
		ci.draw_polyline(loop, Color(INK, _alpha), 5.0, true)
		ci.draw_line(root, tip, Color(INK, _alpha * 0.7), 3.0, true)
		ci.draw_line(root, mid, Color(INK, _alpha * 0.5), 3.0, true)


func _spikes(ci: CanvasItem, c: Vector2, sq: Vector2, bc: Color) -> void:
	ci.draw_set_transform_matrix(_base)
	var n := 5
	for i in n:
		var f := (float(i) / float(n - 1)) * 2.0 - 1.0
		var a := -PI * 0.5 + f * 0.95
		var r := Vector2(bs.x * 0.48 * sq.x, bs.y * 0.5 * sq.y)
		var b := c + Vector2(cos(a) * r.x, sin(a) * r.y)
		var nrm := Vector2(cos(a), sin(a))
		var tg := Vector2(-nrm.y, nrm.x)
		var h := bs.y * (0.2 if i % 2 == 0 else 0.15)
		var pts := PackedVector2Array([b - tg * h * 0.35, b + nrm * h, b + tg * h * 0.35])
		ci.draw_colored_polygon(pts, _fill(det))
		ci.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2]]), Color(INK, _alpha), 4.0, true)

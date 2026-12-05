extends RefCounted
## Gameplay geometry of a stage in the side view (metres, Y up). Solid blocks, one-way
## platforms (land on top, pass from below), hazard areas (thorns) and gates that can close.
## Rect2 here: position = bottom-left corner, end = top-right corner.

var solids: Array[Rect2] = []
var oneways: Array[Rect2] = []  # thin: position.y = top surface
var hazards: Array[Rect2] = []
var gates: Array = []  # [{"r": Rect2, "closed": bool}]


static func box(x0: float, y0: float, x1: float, y1: float) -> Rect2:
	return Rect2(x0, y0, x1 - x0, y1 - y0)


func add_solid(x0: float, y0: float, x1: float, y1: float) -> void:
	solids.append(box(x0, y0, x1, y1))


func add_oneway(x0: float, x1: float, y: float) -> void:
	oneways.append(Rect2(x0, y, x1 - x0, 0.0))


func add_hazard(x0: float, y0: float, x1: float, y1: float) -> void:
	hazards.append(box(x0, y0, x1, y1))


func add_gate(x: float, y: float, h: float) -> int:
	gates.append({"r": Rect2(x - 0.35, y, 0.7, h), "closed": false})
	return gates.size() - 1


func set_gate(i: int, closed: bool) -> void:
	gates[i]["closed"] = closed


func solids_in(r: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for s in solids:
		if _overlap(s, r):
			out.append(s)
	for g in gates:
		if bool(g["closed"]):
			var gr: Rect2 = g["r"]
			if _overlap(gr, r):
				out.append(gr)
	return out


## Strict overlap (touching edges do not count).
static func _overlap(a: Rect2, b: Rect2) -> bool:
	return a.position.x < b.end.x and a.end.x > b.position.x and a.position.y < b.end.y and a.end.y > b.position.y


## Highest one-way top crossed by a body whose bottom moved from old_bottom down to r.position.y.
## Returns -INF when nothing was crossed.
func oneway_land(r: Rect2, old_bottom: float) -> float:
	var best := -INF
	for o in oneways:
		if r.end.x <= o.position.x or r.position.x >= o.end.x:
			continue
		var top := o.position.y
		if old_bottom >= top - 0.001 and r.position.y < top:
			best = maxf(best, top)
	return best


func standing_on_oneway(r: Rect2) -> bool:
	for o in oneways:
		if r.end.x <= o.position.x or r.position.x >= o.end.x:
			continue
		if absf(r.position.y - o.position.y) < 0.02:
			return true
	return false


func hazard_hit(r: Rect2) -> bool:
	for h in hazards:
		if _overlap(h, r):
			return true
	return false


func point_solid(p: Vector2) -> bool:
	for s in solids:
		if s.has_point(p):
			return true
	return false


## Top of the ground under (x, y) or -INF.
func ground_below(x: float, y: float) -> float:
	var best := -INF
	for s in solids:
		if x >= s.position.x and x <= s.end.x and s.end.y <= y + 0.01:
			best = maxf(best, s.end.y)
	for o in oneways:
		if x >= o.position.x and x <= o.end.x and o.position.y <= y + 0.01:
			best = maxf(best, o.position.y)
	return best

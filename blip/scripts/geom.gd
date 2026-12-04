extends RefCounted
## Small geometry helpers shared by level objects.


static func circle_hits_rect(c: Vector2, r: float, rect: Rect2) -> bool:
	var px := clampf(c.x, rect.position.x, rect.end.x)
	var py := clampf(c.y, rect.position.y, rect.end.y)
	return Vector2(px, py).distance_squared_to(c) < r * r

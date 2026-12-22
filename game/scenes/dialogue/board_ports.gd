extends RefCounted

const SIDES := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]


static func pin(rect: Rect2, side: Vector2) -> Vector2:
	return rect.get_center() + side * rect.size / 2


static func facing(rect: Rect2, target: Vector2) -> Vector2:
	var delta := (target - rect.get_center()) / rect.size
	if absf(delta.x) > absf(delta.y):
		return Vector2(signf(delta.x), 0)
	return Vector2(0, signf(delta.y))


static func hit(delta: Vector2, side: Vector2, touch: bool, drop: bool) -> bool:
	var radius := 36 if touch else 30
	var inset := radius if drop else (12 if touch else 10)
	return maxf(absf(delta.x), absf(delta.y)) <= radius and -delta.dot(side) <= inset


# 두 끝과 카드 모서리를 후보로 삼아, 다른 카드를 통과하지 않는 최단 경로를 잇는다.
static func route(a: Vector2, b: Vector2, cards: Array) -> PackedVector2Array:
	var blocks: Array[PackedVector2Array] = []
	var points := PackedVector2Array([a, b])
	for card: Control in cards:
		var r := card.get_rect()
		var corners := PackedVector2Array(
			[r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		)
		for index in corners.size():
			var corner := corners[index]
			points.append(corner + (corner - r.get_center()).sign() * 10)
			corners[index] = corner - (corner - r.get_center()).sign()
		blocks.append(corners)
	if _clear(a, b, blocks):
		return [a, b]
	var graph := AStar2D.new()
	for i in points.size():
		graph.add_point(i, points[i])
		for j in i:
			if _clear(points[i], points[j], blocks):
				graph.connect_points(i, j)
	var path := graph.get_point_path(0, 1)
	return PackedVector2Array([a, b]) if path.is_empty() else path


static func _clear(a: Vector2, b: Vector2, blocks: Array[PackedVector2Array]) -> bool:
	for rect: PackedVector2Array in blocks:
		if not Geometry2D.intersect_polyline_with_polygon([a, b], rect).is_empty():
			return false
	return true

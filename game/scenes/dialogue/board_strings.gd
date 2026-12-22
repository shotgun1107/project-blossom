extends Control

# 자료 위로 지나는 실과 핀. 판과 함께 움직이고 입력은 받지 않는다.
const T = preload("res://scenes/common/blossom_theme.gd")
const SHADOW := Color(.08, .02, .015, .5)
const CORD := Color("#b22b18")
const LIT := Color("#ea4426")


# 팽팽한 실. 값이 전해지는 방향은 가운데 촉으로 읽는다.
func cord(a: Vector2, b: Vector2, selected: bool, forward: bool, backward: bool) -> void:
	draw_line(a + Vector2(.8, 2.2), b + Vector2(.8, 2.2), SHADOW, 3.2, true)
	draw_line(a, b, T.FOCUS if selected else CORD, 3.2, true)
	draw_line(a - Vector2(.2, .6), b - Vector2(.2, .6), Color(1, .55, .4, .2), .7, true)
	var way := a.direction_to(b)
	var middle := (a + b) / 2
	if forward:
		_tip(middle + way * (8 if backward else 0), way)
	if backward:
		_tip(middle - way * (8 if forward else 0), -way)


func _tip(at: Vector2, way: Vector2) -> void:
	var points := PackedVector2Array()
	for part: Vector2 in [Vector2(13, 0), Vector2(-9, 8), Vector2(-4, 0), Vector2(-9, -8)]:
		points.append(at + way * part.x + way.orthogonal() * part.y)
	draw_colored_polygon(points, Color("#fff3b1"))
	points.append(points[0])
	draw_polyline(points, Color("#631909"), 1.3, true)


func pin(at: Vector2, linked: bool, hot: bool) -> void:
	draw_circle(at + Vector2(1.6, 3.4), 6, Color(.05, .02, 0, .45), true, -1, true)
	if hot:
		draw_circle(at, 10, T.FOCUS, false, 2.4, true)
	var tones := (
		[Color("#5a130a"), Color("#8d1e10"), Color("#b53920"), Color("#e49167")]
		if linked
		else [Color("#51412e"), Color("#8a6539"), Color("#b98f58"), Color("#f3deb0")]
	)
	for index in 4:
		var shift := Vector2(-.55, -.8) * index
		draw_circle(at + shift, [6.2, 5.1, 3.4, 1.3][index], tones[index], true, -1, true)

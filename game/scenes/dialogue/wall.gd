extends Control

# B 차음선 wall.css / common.css. 960×540 논리 좌표로 반올림한다.
const SHEET := Color("#0e1313")
const FONT := Color("#f6f7f1")
const INK_NAME := Color("#e9dfc9")
const CUE := Color("#e6c272")
const FOCUS := Color("#f4e0af")
const ADVANCE := Color("#d4cab2")
const DIM := Color("#bfceca")
const OFF := Color("#8b9995")
const WORDS := 19  # --words 2.02cqw
const LABEL := 12  # --label 1.19cqw
const SIDE := .087
const TOOLBAR := 40
const SHUTTER := .41
const LEAD := 1.5
const READING := 3.8
const GAP := .46
const COLUMN := 3.42
const HAND_WIDTH := 2.62

var source := -1.0
var em := WORDS


static func toolbar(area: Vector2) -> float:
	return TOOLBAR * (1.75 if area.x <= 1.2 * area.y else 1.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), SHEET)
	# .strip은 아래 양 끝에서만 희미하게 드러난다.
	for edge in [0.0, size.x]:
		for i in range(-20, 21):
			var foot := Vector2(edge + i * .22 * em, size.y)
			var tint := Color("#d8eeeb", .07 * (1 - absf(i) / 21))
			draw_polyline_colors(
				[foot, foot + Vector2(2, -3.76) * em], [tint, Color(tint, 0)], .03 * em, true
			)
	var shutter := SHUTTER * em
	for band: Vector2 in [Vector2(0, .16), Vector2(.36, .59), Vector2(.89, 1)]:
		draw_rect(Rect2(0, -band.y * shutter, size.x, (band.y - band.x) * shutter), SHEET)
	if source >= 0:
		var tip := Vector2(size.x * source, -shutter)
		draw_rect(Rect2(tip - Vector2(1.59 * em, 0), Vector2(3.18 * em, shutter * .22)), CUE)
		draw_colored_polygon(
			[tip + Vector2(-.2 * em, 0), tip + Vector2(.2 * em, 0), Vector2(tip.x, 0)], CUE
		)
	var start := Vector2(size.x * SIDE, size.y - toolbar(get_parent().size))
	draw_line(start, Vector2(size.x - start.x, start.y), Color("#bac6c445"), .5, true)

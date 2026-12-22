extends ColorRect

# 자료와 메모가 함께 쓰는 종이. 글과 인쇄 선은 부모가 그 위에 그린다.
const SHADER := preload("res://scenes/dialogue/board_paper.gdshader")
const MARGIN := Vector2(14, 14)


func setup(extent: Vector2, stock: Color, grain: int, shape := {}) -> void:
	show_behind_parent = true
	mouse_filter = MOUSE_FILTER_IGNORE
	position = -MARGIN
	size = extent + MARGIN * 2
	var paper := ShaderMaterial.new()
	paper.shader = SHADER
	paper.set_shader_parameter("extent", extent)
	paper.set_shader_parameter("stock", stock)
	paper.set_shader_parameter("seed", float(grain % 97))
	for key: String in shape:
		paper.set_shader_parameter(key, shape[key])
	material = paper


# 붙은 자리마다 끝이 조금씩 뜯긴 반투명 테이프
static func tape(
	on: CanvasItem, center: Vector2, width: float, turn: float, ink := Color("#ccb887")
) -> void:
	on.draw_set_transform(center, turn)
	var edge := PackedVector2Array()
	for side: int in [1, -1]:
		for i in 6:
			var jag := 1.6 if i % 2 == 0 else 0.0
			edge.append(Vector2(side * (width / 2 - jag), side * (i * 3.0 - 7.5)))
	on.draw_colored_polygon(edge, Color(ink, .66))
	for y: float in [-4.0, 1.0, 5.0]:
		on.draw_line(
			Vector2(3 - width / 2, y), Vector2(width / 2 - 3, y), Color(1, 0.95, 0.8, 0.13)
		)
	on.draw_set_transform(Vector2.ZERO)

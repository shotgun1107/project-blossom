extends Control

const MapScene = preload("res://scenes/dialogue/modules/wuxia_map/map.gd")
const HYPOTHESES := {
	"바로넘기": "첫소리에 바로 건넌다",
	"기다렸다넘기": "메아리가 울릴 때까지 기다린다",
}

var _visited: Array[Rect2] = []


static func attach(scene: Node, state: Dictionary) -> void:
	var map := scene as MapScene
	if map == null or not map.can_save():
		return
	var route: Control = new()
	route.name = "Route"
	route.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.add_child(route)
	map.save_allowed_changed.connect(route.set_visible)
	route._show_progress(map, map._floor, state)


func _show_progress(map: MapScene, floor: int, state: Dictionary) -> void:
	var places := PackedStringArray()
	for column in range(floor - 1):
		var place: Variant = state.get("강호.층%d" % (column + 1))
		var row: int = map._layers[column].find(place)
		_visited.append(map._node_rect(column, row) if row >= 0 else Rect2())
		if row >= 0:
			places.append(place)
	if not places.is_empty():
		_label("Trail", 175, "지나온 길  ·  " + " → ".join(places), MapScene.JADE)
	if floor == 4:
		var hypothesis: String = HYPOTHESES.get(state.get("시험.가설"), "")
		var text := "등록된 가설 없음" if hypothesis.is_empty() else "등록한 가설  ·  " + hypothesis
		_label("Hypothesis", 447, "결전 준비  ·  " + text, MapScene.SOFT)


func _label(id: String, top: float, text: String, color: Color) -> void:
	var label := Label.new()
	label.name = id
	label.position = Vector2(64, top)
	label.size = Vector2(832, 26)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", color)
	label.text = text
	add_child(label)


func _draw() -> void:
	for column in range(1, _visited.size()):
		var left := _visited[column - 1]
		var right := _visited[column]
		if not left.has_area() or not right.has_area():
			continue
		var start := left.get_center()
		var end := right.get_center()
		# 연결선의 양끝을 기존 노드 테두리에서 멈춰 안쪽 글자를 가리지 않는다.
		var slope := (end.y - start.y) / (end.x - start.x)
		var left_inset := Vector2(left.size.x * 0.5, left.size.x * 0.5 * slope)
		var right_inset := Vector2(right.size.x * 0.5, right.size.x * 0.5 * slope)
		draw_line(start + left_inset, end - right_inset, MapScene.JADE, 3, true)
	for box in _visited:
		if box.has_area():
			draw_rect(box, MapScene.JADE, false, 2)

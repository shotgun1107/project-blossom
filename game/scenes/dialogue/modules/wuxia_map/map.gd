extends Control

signal finished(bundle: Dictionary)
signal save_allowed_changed(allowed: bool)

const ProgramSource = preload("res://scenes/dialogue/slot_restore.gd")
const Condition = preload("res://dialogue/condition.gd")
const T = preload("res://scenes/common/blossom_theme.gd")
const Answers = preload("res://scenes/common/kit/answers.gd")
const JADE := T.COPY
const SOFT := T.MUTED
const ENTER := -2

@export_file("*.json") var program_path := "res://generated/dialogue/program.json"

var _kit: T = preload("res://scenes/common/blossom_theme.tres")
var _answers: Answers
var _layers: Array[Array] = []
var _floor := 0
var _focus := 0
var _pressed := -1

@onready var _settings: Node = get_node("/root/DialogueSystemSettings")


func _ready() -> void:
	theme = _kit
	_kit.changed.connect(queue_redraw)
	if can_save():
		_show_answers()
	grab_focus()


func start(args: Dictionary) -> void:
	if not _open(args, {}):
		push_error("강호 지도의 호출 층 또는 노드 등록이 잘못되었습니다.")


func cancel() -> void:
	_pressed = -1
	if can_save():
		_floor = 0
		if _answers:
			_answers.hide()
		queue_redraw()
		save_allowed_changed.emit(false)


func can_save() -> bool:
	return _floor != 0


func snapshot() -> Dictionary:
	if not can_save():
		return {}
	return {"층": _floor, "단계": "선택", "초점": _layers[_floor - 1][_focus]}


func restore(args: Dictionary, point: Dictionary) -> bool:
	if point.size() != 3 or not is_same(point.get("단계"), "선택"):
		return false
	if not Condition.is_script_integer(point.get("층")) or not point.get("초점") is String:
		return false
	return _open(args, point)


func _open(args: Dictionary, point: Dictionary) -> bool:
	if args.size() != 1 or not Condition.is_script_integer(args.get("층")):
		return false
	var layer := int(args["층"])
	if layer < 1 or layer > 4 or (not point.is_empty() and point["층"] != layer):
		return false
	var data := ProgramSource.read_program(program_path)
	if data.has("error"):
		return false
	var layers := _read_layers(data.program.get("modules", {}))
	if layers.is_empty():
		return false
	var focus := 0 if point.is_empty() else layers[layer - 1].find(point["초점"])
	if focus < 0:
		return false
	var was_open := can_save()
	_layers = layers
	_floor = layer
	_focus = focus
	_pressed = -1
	if is_inside_tree():
		_show_answers()
	queue_redraw()
	if not was_open:
		save_allowed_changed.emit(true)
	return true


# 층별 등록의 결과 행 순서가 곧 표시 순서다. 축소판도 같은 경로로 읽는다.
func _read_layers(modules: Dictionary) -> Array[Array]:
	var layers: Array[Array] = []
	var seen := {}
	var counts := []
	for layer in range(1, 5):
		var module: Dictionary = modules.get("강호%d층" % layer, {})
		var rows: Array = module.get("결과", [])
		var allowed: Array = module.get("결과형", {}).get("노드", {}).get("허용값", [])
		if rows.size() != allowed.size():
			return []
		var ids: Array[String] = []
		for row: Dictionary in rows:
			var id: Variant = row.get("노드")
			if row.size() != 1 or not id is String or id not in allowed or seen.has(id):
				return []
			seen[id] = true
			ids.append(id)
		layers.append(ids)
		counts.append(ids.size())
	return layers if counts in [[1, 2, 2, 1], [1, 1, 1, 1]] else []


func handle_play_input(event: InputEvent) -> void:
	if not can_save() or event.is_echo():
		return
	if event is InputEventMouseMotion:
		var hover := _candidate_at(make_input_local(event).position)
		if hover >= 0:
			_focus = hover
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_press(_candidate_at(make_input_local(event).position), event.pressed)
	elif event is InputEventKey:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			_press(ENTER, event.pressed)
		elif event.pressed and event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
			var step := 1 if event.keycode in [KEY_RIGHT, KEY_DOWN] else -1
			_focus = posmod(_focus + step, _layers[_floor - 1].size())
	if can_save() and _answers:
		_point()
	queue_redraw()


func _press(target: int, pressed: bool) -> void:
	if pressed:
		_pressed = target
		return
	var matched := target != -1 and target == _pressed
	_pressed = -1
	if matched:
		var index := _focus if target == ENTER else target
		var id: String = _layers[_floor - 1][index]
		cancel()
		finished.emit({"노드": id})


func _candidate_rect(index: int) -> Rect2:
	var count := _layers[_floor - 1].size()
	return Rect2(324, 414 + (index - (count - 1) * 0.5) * 52 - 22, 312, 44)


func _candidate_at(point: Vector2) -> int:
	for index in _layers[_floor - 1].size():
		if (
			_candidate_rect(index).has_point(point)
			or _node_rect(_floor - 1, index).has_point(point)
		):
			return index
	return -1


func _position(column: int, row: int) -> Vector2:
	var center := 276.0 + (row - (_layers[column].size() - 1) * 0.5) * 84
	return Vector2(135 + column * 230, center)


func _node_rect(column: int, row: int) -> Rect2:
	return Rect2(_position(column, row) - Vector2(68, 26), Vector2(136, 52))


func _show_answers() -> void:
	if _answers:
		_answers.queue_free()
	_answers = Answers.new()
	_answers.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_answers)
	var first := _candidate_rect(0)
	_answers.position = first.position
	_answers.size.x = first.size.x
	for id: String in _layers[_floor - 1]:
		var row := _answers.add_answer(id + "  ·  이동")
		row.em = 18
		row.focus_mode = FOCUS_NONE
		row.mouse_filter = MOUSE_FILTER_IGNORE
	_answers.add_theme_constant_override("separation", 8)
	_point(true)


func _point(initial := false) -> void:
	_answers._aim(_focus)
	if initial or _settings.value("reduce_shake_flash"):
		_answers._dial.point(_focus, _answers.rows.size(), false)


func _text(center: Vector2, value: String, pixels: int, color: Color) -> void:
	var font := _kit.voice if pixels > T.LABEL else _kit.default_font
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	var baseline := (font.get_ascent(pixels) - font.get_descent(pixels)) / 2
	draw_string(
		font,
		center + Vector2(-width / 2, baseline),
		value,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		pixels,
		color
	)


func _draw() -> void:
	if not can_save():
		return
	draw_rect(Rect2(Vector2.ZERO, size), T.BACKGROUND)
	_text(Vector2(838 if _kit.right else 122, 72), "강호 지도", 25, T.TEXT)
	for column in 3:
		for left in _layers[column].size():
			for right in _layers[column + 1].size():
				draw_line(_position(column, left), _position(column + 1, right), T.LINE, 1, true)
	for column in 4:
		var current := column == _floor - 1
		var x := _position(column, 0).x
		_text(Vector2(x, 138), "%d층" % (column + 1), T.COMMAND, T.TEXT if current else T.MUTED)
		for row in _layers[column].size():
			var box := _node_rect(column, row)
			var active := current and row == _focus
			draw_rect(box, T.PANEL)
			if current:
				draw_rect(box, T.ACCENT if active else T.LINE, false, 1)
			_text(box.get_center(), _layers[column][row], T.SPEECH, T.ACCENT if active else T.COPY)
	_text(Vector2(480, 484), "↑ ↓ 선택 / Enter 이동   ·   현재 층의 칸이나 이동 버튼을 클릭하세요.", T.DETAIL, SOFT)

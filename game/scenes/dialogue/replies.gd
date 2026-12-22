extends "res://scenes/common/kit/answers.gd"

signal page_changed(first: int, last: int, total: int)

const Wall = preload("res://scenes/dialogue/wall.gd")

var _scroll: ScrollContainer
var _top: float
var _limit: float
var _first := 0
var _offset := 0
var _adjusting := false


func _init() -> void:
	super()
	# 대본 경로를 누르는 기존 Button 목록에서 공용 바늘 레이어를 제외한다.
	_dial.modulate = Wall.CUE / T.ACCENT
	var layer := _dial.get_parent()
	remove_child(layer)
	add_child(layer, false, INTERNAL_MODE_FRONT)


# 줄바꿈으로 높이가 바뀌므로 VBox가 버튼 배치를 마친 뒤 경계를 다시 구한다.
func fit_window(scroll: ScrollContainer, min_top: float) -> void:
	if _scroll == null:
		_scroll = scroll
		# 막대 표시가 줄바꿈을 바꾸면 페이지 높이를 맞출 때마다 막대가 생겼다 사라진다.
		_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
		_scroll.get_v_scroll_bar().value_changed.connect(_scrolled)
		sort_children.connect(_reflow)
	_top = scroll.position.y
	_limit = scroll.get_rect().end.y - min_top
	queue_sort()


func _reflow() -> void:
	# 회귀 안내에 초점이 남아 있을 때도 첫 페이지를 배치한다.
	if get_child_count() > 0:
		# 실제 줄바꿈을 반영해 한 단계씩 줄이고, 읽기 어려운 장문은 쪽을 나눈다.
		# 큰 글자를 선택한 경우에는 확대된 크기를 유지한다.
		var floor_em := T.DETAIL if rows.size() == 4 else T.LABEL
		if (
			rows.size() <= 4
			and floor_em < rows[0].em
			and rows[0].em <= Wall.WORDS
			and _end(rows.size() - 1) > _limit
		):
			for row in rows:
				row.em -= 1
			return
		_reveal(maxi(_index, 0))


# 회귀 목록의 위아래 여백은 첫 항목 앞과 마지막 항목 뒤에만 포함한다.
func _start(index: int) -> float:
	return 0.0 if index == 0 else position.y + get_child(index).position.y


func _end(index: int) -> float:
	var bottom: float = position.y + get_child(index).get_rect().end.y
	return bottom + position.y if index == get_child_count() - 1 else bottom


func _reveal(index: int) -> void:
	if _scroll == null or not is_visible_in_tree():
		return
	var bottom := _end(index)
	_first = mini(_first, index)
	while _first < index and bottom - _start(_first) > _limit:
		_first += 1
	_show_page()


func _show_page() -> void:
	# 끝에서는 위쪽의 빈 자리에 앞 항목도 함께 보여 준다.
	var total := _end(get_child_count() - 1)
	while _first > 0 and total - _start(_first - 1) <= _limit:
		_first -= 1
	_offset = roundi(_start(_first))
	var last := _first
	for i in range(_first + 1, get_child_count()):
		if _end(i) - _offset > _limit:
			break
		last = i
	var height := _end(last) - _offset
	var top := _scroll.get_rect().end.y - height
	if _first == 0 and last == get_child_count() - 1:
		top = minf(_top, top)
	_adjusting = true
	_scroll.set_anchor_and_offset(SIDE_TOP, 0, top)
	# ScrollContainer의 다음 정렬 전에도 새 페이지의 맨 아래까지 이동할 수 있게 한다.
	var bar := _scroll.get_v_scroll_bar()
	bar.max_value = total
	bar.page = _scroll.size.y
	_scroll.scroll_vertical = _offset
	_adjusting = false
	page_changed.emit(_first + 1, last + 1, get_child_count())
	_place()


func _scrolled(value: float) -> void:
	if _adjusting or not is_visible_in_tree() or is_equal_approx(value, _offset):
		return
	# 휠 한 칸이 한 항목보다 짧아도 이동 방향의 다음 경계에 맞춘다.
	if value > _offset:
		while _first < get_child_count() - 1 and _start(_first) < value:
			_first += 1
	else:
		while _first > 0 and _start(_first) > value:
			_first -= 1
	_show_page()


func decorate(button: Button, badge: String) -> void:
	var row := add_answer(button.text)
	row.column_em = Wall.COLUMN
	row.answer_padding = .13
	row.answer_color = Wall.FONT
	row.focus_color = Wall.FOCUS
	row.underline = Color(Wall.CUE, .93)
	remove_child(row)
	button.add_child(row, false, INTERNAL_MODE_BACK)
	row.focus_mode = FOCUS_NONE
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if badge:
		var mark := Label.new()
		mark.text = badge
		mark.theme_type_variation = &"ChoiceBadge"
		mark.mouse_filter = MOUSE_FILTER_IGNORE
		button.add_child(mark)
		kit.changed.connect(func() -> void: _align(row, mark))
		_align(row, mark)
	button.self_modulate = Color.TRANSPARENT
	for state in ["normal", "hover", "focus", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.add_theme_font_size_override("font_size", T.DETAIL)
	button.focus_entered.connect(_aim.bind(rows.size() - 1))
	button.focus_entered.connect(_reveal.bind(rows.size() - 1))
	button.gui_input.connect(_hover.bind(button))
	row.minimum_size_changed.connect(_fit.bind(button, row))
	_fit(button, row)


func _align(row: Line, mark: Label) -> void:
	var right := kit.right
	var width := mark.get_minimum_size().x + T.MD
	row.offset_left = width if right else 0.0
	row.offset_right = 0.0 if right else -width
	mark.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT if right else PRESET_CENTER_RIGHT)


func _fit(button: Button, row: Line) -> void:
	button.custom_minimum_size.y = row.get_minimum_size().y


func _hover(event: InputEvent, button: Button) -> void:
	var area := get_viewport_rect().intersection(_scroll.get_global_rect())
	if not area.encloses(button.get_global_rect()):
		if event.is_action("ui_accept") or event is InputEventMouseButton:
			button.accept_event()
		return
	if event is InputEventMouseMotion and not event.button_mask:
		button.grab_focus()


func _place() -> void:
	if rows.is_empty():
		return
	var width := Wall.HAND_WIDTH * rows[0].em
	var center := _offset + minf(size.y, _scroll.size.y) / 2
	_dial.size = Vector2(width, 0)
	_dial.position = Vector2(size.x - width if kit.right else 0.0, center - width * 60 / 162)
	_dial.queue_redraw()

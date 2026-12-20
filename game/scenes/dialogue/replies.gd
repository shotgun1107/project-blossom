extends "res://scenes/common/kit/answers.gd"


func _init() -> void:
	super()
	# 대본 경로를 누르는 기존 Button 목록에서 공용 바늘 레이어를 제외한다.
	var layer := _dial.get_parent()
	remove_child(layer)
	add_child(layer, false, INTERNAL_MODE_FRONT)


func decorate(button: Button, badge: String) -> void:
	var row := add_answer(button.text, badge)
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
	button.add_theme_font_size_override("font_size", T.DETAIL)
	button.focus_entered.connect(_aim.bind(rows.size() - 1))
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
	if event is InputEventMouseMotion and not event.button_mask:
		button.grab_focus()


func _place() -> void:
	if rows.is_empty():
		return
	super()
	var pivot := rows[rows.size() >> 1]
	var width := minf(58, 3.2 * pivot.em)
	_dial.size.x = width
	_dial.position.x = size.x - width if kit.right else 0.0
	_dial.position.y += pivot.get_parent().position.y + (58 - width) * 60 / 162

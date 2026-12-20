extends "res://scenes/common/kit/slider.gd"

const Surface = preload("res://scenes/dialogue/archive_surface.gd")
var preview := Button.new()
var _amount: Label


func _ready() -> void:
	kit = Surface.fixed
	super()
	if _amount:
		return
	Surface.caption(preview, preview.text)
	add_child(preview)
	preview.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	preview.grow_horizontal = GROW_DIRECTION_BEGIN
	preview.position.y = 96


func _update() -> void:
	super()
	if _amount:
		_amount.text = accessibility_name + "　" + _number(value) + " %"
		_amount.add_theme_color_override("font_color", T.ACCENT if has_focus() else T.TEXT)
		_reset.position.y = 80
		_reset.size.y = 24


# 눈금은 사용자 조작에만 적용한다. 파일·직접 입력·복귀 값은 정확히 보존한다.
func sync(amount: float) -> void:
	var tick := step
	step = 0
	set_value_no_signal(amount)
	step = tick
	_update()


func _set_value(amount: float) -> void:
	grab_focus()
	sync(amount)
	value_changed.emit(value)


func number(field: LineEdit) -> void:
	# 수치 영역에서 기존 직접 입력과 잘못된 값 검사도 계속 쓸 수 있다.
	add_child(field)
	field.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	field.offset_left = -108
	field.offset_right = -32
	field.offset_bottom = 34
	field.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	field.self_modulate = Color.TRANSPARENT
	field.focus_entered.connect(func() -> void: field.self_modulate = Color.WHITE)
	field.focus_exited.connect(func() -> void: field.self_modulate = Color.TRANSPARENT)


# 음량 행은 수치를 제목 바로 옆에 둔다. 03의 눈금과 조작 영역은 그대로 쓴다.
func volume_row() -> VBoxContainer:
	_amount = Label.new()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var header := HBoxContainer.new()
	header.custom_minimum_size.y = 36
	box.add_child(header)
	_amount.add_theme_font_override("font", Surface.fixed.voice)
	_amount.add_theme_font_size_override("font_size", 18)
	header.add_child(_amount)
	_amount.size_flags_horizontal = SIZE_EXPAND_FILL
	Surface.caption(preview, "한 번 듣기")
	header.add_child(preview)
	var rail := Control.new()
	rail.custom_minimum_size.y = 70
	rail.clip_contents = true
	box.add_child(rail)
	rail.add_child(self)
	anchor_right = 1
	offset_top = -36
	focus_entered.connect(_update)
	focus_exited.connect(_update)
	return box

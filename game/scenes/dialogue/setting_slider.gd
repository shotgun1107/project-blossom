extends "res://scenes/common/kit/slider.gd"

const Surface = preload("res://scenes/dialogue/archive_surface.gd")
var preview := Button.new()
var compact := false
var _amount: Label
var _field: LineEdit


func _ready() -> void:
	kit = Surface.fixed
	super()
	if compact:
		_update()
		return
	Surface.caption(preview, preview.text)
	add_child(preview)
	preview.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	preview.size = preview.get_combined_minimum_size()
	preview.position = Vector2(size.x - preview.size.x, 96)


func _update() -> void:
	super()
	if compact:
		_amount.text = _number(value) + " %"
		_amount.add_theme_color_override("font_color", T.ACCENT if has_focus() else T.TEXT)
		_reset.position.y = 80
		_reset.size.y = 24


func sync(amount: float) -> void:
	# 이전 설정에는 5% 눈금 사이의 정수 음량도 있다. 여는 것만으로 반올림하지 않는다.
	if compact and not is_zero_approx(fmod(amount, 5.0)):
		step = 1
	set_value_no_signal(amount)
	_update()


func number(field: LineEdit) -> void:
	# 수치 영역에서 기존 직접 입력과 잘못된 값 검사도 계속 쓸 수 있다.
	_field = field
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
	compact = true
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	header.custom_minimum_size.y = 36
	box.add_child(header)
	var caption := Label.new()
	caption.text = accessibility_name
	for label: Label in [caption, _amount]:
		label.add_theme_font_override("font", Surface.fixed.voice)
		label.add_theme_font_size_override("font_size", 18)
		header.add_child(label)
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


func _number(amount: float) -> String:
	if _field and amount == value and _field.text.is_valid_float():
		return super(_field.text.to_float())
	return super(amount)

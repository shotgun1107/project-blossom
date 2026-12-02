extends Window

signal setting_changed(key: String, value: Variant)

const Playback = preload("res://dialogue/playback.gd")
const Store = preload("res://dialogue/settings.gd")

var _settings: Playback.Settings
var _fields := GridContainer.new()
var _speed: LineEdit
var _instant: CheckBox
var _auto: CheckBox
var _delay: LineEdit
var _skip: OptionButton
var _error := Label.new()


func _ready() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	margin.add_child(layout)
	_fields.columns = 2
	_fields.add_theme_constant_override("h_separation", 16)
	layout.add_child(_fields)
	_speed = _number_field("글자 출력 속도 (자/초)", "characters_per_second")
	_instant = _toggle("즉시 출력", "instant_text")
	_auto = _toggle("자동 진행", "auto_advance")
	_delay = _number_field("자동 진행 대기 시간 (초)", "auto_delay")
	_skip = OptionButton.new()
	_skip.add_item("읽은 대사만")
	_skip.add_item("전체 대사")
	_skip.item_selected.connect(func(index: int) -> void: setting_changed.emit("skip_mode", index))
	_add_field("스킵 대상", _skip)
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(_error)
	var close := Button.new()
	close.text = "닫기"
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	layout.add_child(close)
	close.pressed.connect(hide)
	close_requested.connect(hide)


func open(settings: Playback.Settings) -> void:
	_settings = settings
	sync_controls()
	popup_centered(Vector2i(460, 325))
	_speed.grab_focus()


func sync_controls() -> void:
	if _settings == null:
		return
	_speed.text = str(_settings.characters_per_second)
	_instant.set_pressed_no_signal(_settings.instant_text)
	_auto.set_pressed_no_signal(_settings.auto_advance)
	_delay.text = str(_settings.auto_delay)
	_skip.select(_settings.skip_mode)


func show_error(message: String) -> void:
	_error.text = message


func _add_field(caption: String, field: Control) -> void:
	var label := Label.new()
	label.text = caption
	_fields.add_child(label)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fields.add_child(field)


func _toggle(caption: String, key: String) -> CheckBox:
	var toggle := CheckBox.new()
	toggle.toggled.connect(func(enabled: bool) -> void: setting_changed.emit(key, enabled))
	_add_field(caption, toggle)
	return toggle


func _number_field(caption: String, key: String) -> LineEdit:
	var field := LineEdit.new()
	var limits: Array = Store.LIMITS[key]
	field.placeholder_text = "%s~%s" % limits
	field.tooltip_text = "%s~%s · Enter로 적용" % limits
	field.text_submitted.connect(func(_text: String) -> void: _submit_number(field, key))
	field.focus_exited.connect(_submit_number.bind(field, key))
	_add_field(caption, field)
	return field


func _submit_number(field: LineEdit, key: String) -> void:
	if field.text == str(_settings.get(key)):
		return
	var text := field.text.strip_edges()
	setting_changed.emit(key, text.to_float() if text.is_valid_float() else NAN)

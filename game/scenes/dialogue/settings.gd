extends Window

signal setting_changed(key: String, value: Variant)

const Playback = preload("res://dialogue/playback.gd")
const Store = preload("res://dialogue/settings.gd")
const SystemSettings = preload("res://scenes/dialogue/settings.runtime.gd")

var _settings: Playback.Settings
var _fields := GridContainer.new()
var _speed: LineEdit
var _instant: CheckBox
var _auto: CheckBox
var _delay: LineEdit
var _skip: OptionButton
var _duel_timing: CheckBox
var _fullscreen: OptionButton
var _reduce_shake_flash: CheckBox
var _volumes: Dictionary[String, HSlider] = {}
var _volume_labels: Dictionary[String, Label] = {}
var _error := Label.new()
var _playback_error := ""
var _empty_check: ImageTexture

@onready var _system_settings := get_node("/root/DialogueSystemSettings") as SystemSettings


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
	_fields.add_theme_constant_override("v_separation", 2)
	layout.add_child(_fields)
	var check := Image.create_empty(14, 14, false, Image.FORMAT_RGBA8)
	check.fill(Color(0.8, 0.8, 0.8))
	check.fill_rect(Rect2i(2, 2, 10, 10), Color(0.15, 0.10, 0.16))
	_empty_check = ImageTexture.create_from_image(check)
	_speed = _number_field("글자 출력 속도 (자/초)", "characters_per_second")
	_instant = _toggle("즉시 출력", "instant_text")
	_auto = _toggle("자동 진행", "auto_advance")
	_delay = _number_field("자동 진행 대기 시간 (초)", "auto_delay")
	_skip = OptionButton.new()
	_skip.add_item("읽은 대사만")
	_skip.add_item("전체 대사")
	_skip.item_selected.connect(func(index: int) -> void: setting_changed.emit("skip_mode", index))
	_add_field("스킵 대상", _skip)
	_add_section_gap()
	_add_volume("전체 음량", "master_volume")
	_add_volume("음악 음량", "music_volume")
	_add_volume("효과음 음량", "sfx_volume")
	_add_section_gap()
	_fullscreen = OptionButton.new()
	_fullscreen.add_item("창 모드")
	_fullscreen.add_item("전체 화면")
	_fullscreen.tooltip_text = "Alt+Enter로 전환"
	_fullscreen.item_selected.connect(
		func(index: int) -> void: _change_system("fullscreen", index == 1)
	)
	_add_field("화면 모드", _fullscreen)
	_reduce_shake_flash = _toggle("흔들림·번쩍임 줄이기", "reduce_shake_flash")
	_duel_timing = _toggle("합 쳐내기 타이밍 입력", "duel_timing")
	_system_settings.settings_changed.connect(_sync_system_controls)
	_system_settings.settings_error.connect(_sync_error)
	_sync_error(_system_settings.error_message)
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(_error)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	layout.add_child(actions)
	var reset := Button.new()
	reset.name = "RestoreDefaults"
	reset.text = "기본값 복원"
	reset.pressed.connect(_restore_defaults)
	actions.add_child(reset)
	var close := Button.new()
	close.name = "ReturnToMenu"
	close.text = "메뉴로 돌아가기 (Esc)"
	actions.add_child(close)
	close.pressed.connect(hide)
	close_requested.connect(hide)


func _input(event: InputEvent) -> void:
	if visible and get_last_exclusive_window() == self and event.is_action_pressed(&"ui_cancel"):
		set_input_as_handled()
		hide()


func open(settings: Playback.Settings) -> void:
	_settings = settings
	sync_controls()
	popup_centered(Vector2i(460, 460))
	_speed.grab_focus()


func sync_controls() -> void:
	if _settings == null:
		return
	_speed.text = str(_settings.characters_per_second)
	_sync_toggle(_instant, _settings.instant_text)
	_sync_toggle(_auto, _settings.auto_advance)
	_delay.text = str(_settings.auto_delay)
	_skip.select(_settings.skip_mode)
	_sync_system_controls()


func show_error(message: String) -> void:
	_playback_error = message
	_sync_error(_system_settings.error_message)


func _restore_defaults() -> void:
	var defaults := Playback.Settings.new()
	for key: String in Store.KEYS:
		setting_changed.emit(key, defaults.get(key))
		if not _playback_error.is_empty():
			return
	for key: String in Store.SYSTEM_DEFAULTS:
		if not _system_settings.change(key, Store.SYSTEM_DEFAULTS[key]):
			return


func _sync_error(system_error: String) -> void:
	_error.text = system_error if _playback_error.is_empty() else _playback_error


func _change_system(key: String, value: Variant) -> void:
	if not _system_settings.change(key, value):
		_sync_system_controls()


func _sync_system_controls() -> void:
	for key: String in _volumes:
		var value: float = _system_settings.value(key)
		_volumes[key].set_value_no_signal(value)
		_volume_labels[key].text = "%d%%" % value
	_sync_toggle(_duel_timing, _system_settings.value("duel_timing"))
	_fullscreen.select(1 if _system_settings.value("fullscreen") else 0)
	_sync_toggle(_reduce_shake_flash, _system_settings.value("reduce_shake_flash"))


func _sync_toggle(toggle: CheckBox, enabled: bool) -> void:
	toggle.set_pressed_no_signal(enabled)
	toggle.text = "켜짐" if enabled else "꺼짐"


func _add_volume(caption: String, key: String) -> void:
	var row := HBoxContainer.new()
	var slider := HSlider.new()
	slider.max_value = 100.0
	slider.step = 1.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(value: float) -> void: _change_system(key, value))
	row.add_child(slider)
	var amount := Label.new()
	amount.custom_minimum_size.x = 48
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(amount)
	_volumes[key] = slider
	_volume_labels[key] = amount
	_add_field(caption, row)


func _add_field(caption: String, field: Control) -> void:
	var label := Label.new()
	label.text = caption
	_fields.add_child(label)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fields.add_child(field)


func _add_section_gap() -> void:
	for column in _fields.columns:
		var space := Control.new()
		space.custom_minimum_size.y = 6
		_fields.add_child(space)


func _toggle(caption: String, key: String) -> CheckBox:
	var toggle := CheckBox.new()
	toggle.add_theme_icon_override("unchecked", _empty_check)
	if key in Store.SYSTEM_DEFAULTS:
		toggle.toggled.connect(func(enabled: bool) -> void: _change_system(key, enabled))
	else:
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

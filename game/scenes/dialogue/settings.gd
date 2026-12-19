extends Window

signal setting_changed(key: String, value: Variant)

const Playback = preload("res://dialogue/playback.gd")
const Store = preload("res://dialogue/settings.gd")
const SystemSettings = preload("res://scenes/dialogue/settings.runtime.gd")
const Tokens = preload("res://scenes/common/blossom_theme.gd")

var _settings: Playback.Settings
var _fields: GridContainer
var _categories := VBoxContainer.new()
var _content := ScrollContainer.new()
var _active_page: Control
var _active_category: Button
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
	theme = preload("res://scenes/common/blossom_theme.tres")
	borderless = true
	var surface := PanelContainer.new()
	surface.name = "Surface"
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(surface)
	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, Tokens.EDGE)
	surface.add_child(margin)
	var layout := VBoxContainer.new()
	layout.name = "Layout"
	layout.add_theme_constant_override("separation", Tokens.LG)
	margin.add_child(layout)
	var heading := Label.new()
	heading.text = "설정"
	heading.theme_type_variation = &"ScreenHeading"
	layout.add_child(heading)
	layout.add_child(HSeparator.new())
	var body := HBoxContainer.new()
	body.name = "Body"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", Tokens.XL)
	layout.add_child(body)
	_categories.custom_minimum_size.x = Tokens.SETTINGS_NAV_WIDTH
	_categories.name = "Categories"
	body.add_child(_categories)
	body.add_child(VSeparator.new())
	_content.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content.name = "Content"
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.follow_focus = true
	body.add_child(_content)
	var check := Image.create_empty(Tokens.BODY, Tokens.BODY, false, Image.FORMAT_RGBA8)
	check.fill(Tokens.MUTED)
	check.fill_rect(
		Rect2i(Vector2i.ONE * Tokens.RULE, check.get_size() - Vector2i.ONE * Tokens.XS),
		Tokens.PANEL
	)
	_empty_check = ImageTexture.create_from_image(check)
	_add_grid("읽기")
	_speed = _number_field("글자 출력 속도 (자/초)", "characters_per_second")
	_instant = _toggle("즉시 출력", "instant_text")
	_add_grid("자동·넘기기")
	_auto = _toggle("자동 진행", "auto_advance")
	_delay = _number_field("자동 진행 대기 시간 (초)", "auto_delay")
	_skip = OptionButton.new()
	_skip.add_item("읽은 대사만")
	_skip.add_item("전체 대사")
	_skip.item_selected.connect(func(index: int) -> void: setting_changed.emit("skip_mode", index))
	_add_field("스킵 대상", _skip)
	_add_grid("소리")
	_add_volume("전체 음량", "master_volume")
	_add_volume("음악 음량", "music_volume")
	_add_volume("효과음 음량", "sfx_volume")
	_add_grid("화면")
	_fullscreen = OptionButton.new()
	_fullscreen.add_item("창 모드")
	_fullscreen.add_item("전체 화면")
	_fullscreen.tooltip_text = "Alt+Enter로 전환"
	_fullscreen.item_selected.connect(
		func(index: int) -> void: _change_system("fullscreen", index == 1)
	)
	_add_field("화면 모드", _fullscreen)
	_add_grid("접근성")
	_reduce_shake_flash = _toggle("흔들림·번쩍임 줄이기", "reduce_shake_flash")
	_add_grid("조작")
	_duel_timing = _toggle("합 쳐내기 타이밍 입력", "duel_timing")
	_system_settings.settings_changed.connect(_sync_system_controls)
	_system_settings.settings_error.connect(_sync_error)
	_sync_error(_system_settings.error_message)
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error.theme_type_variation = &"ErrorText"
	layout.add_child(_error)
	layout.add_child(HSeparator.new())
	var actions := HBoxContainer.new()
	layout.add_child(actions)
	var hint := Label.new()
	hint.text = "↑↓ 분류 · → 항목 · Tab 이동 · Enter 선택 · Esc 닫기"
	hint.theme_type_variation = &"Hint"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(hint)
	var reset := Button.new()
	reset.name = "RestoreDefaults"
	reset.text = "기본값 복원"
	reset.pressed.connect(_restore_defaults)
	actions.add_child(reset)
	var close := Button.new()
	close.name = "ReturnToMenu"
	close.text = "닫기"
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
	_show_section(_categories.get_child(0), _speed.get_parent())
	popup_centered(Tokens.SETTINGS_SIZE)
	_categories.get_child(0).grab_focus()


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
	amount.custom_minimum_size.x = Tokens.GUTTER
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(amount)
	_volumes[key] = slider
	_volume_labels[key] = amount
	_add_field(caption, row)


func _add_field(caption: String, field: Control) -> void:
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.y = Tokens.MENU_ROW
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fields.add_child(label)
	field.custom_minimum_size.x = Tokens.VALUE_WIDTH
	field.size_flags_horizontal = Control.SIZE_SHRINK_END | Control.SIZE_EXPAND
	field.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_fields.add_child(field)


func _add_grid(caption: String) -> void:
	_fields = GridContainer.new()
	_fields.columns = 2
	_fields.add_theme_constant_override("h_separation", Tokens.XL)
	_fields.add_theme_constant_override("v_separation", Tokens.SM)
	add_section(caption, _fields)


func add_section(caption: String, page: Control) -> void:
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if page.get_parent() != null:
		page.reparent(_content, false)
	else:
		_content.add_child(page)
	page.hide()
	var category := Button.new()
	category.name = caption
	category.text = caption
	category.alignment = HORIZONTAL_ALIGNMENT_LEFT
	category.theme_type_variation = &"Category"
	category.custom_minimum_size.y = Tokens.MENU_ROW
	category.toggle_mode = true
	category.focus_entered.connect(_show_section.bind(category, page))
	category.pressed.connect(_show_section.bind(category, page))
	_categories.add_child(category)


func _show_section(category: Button, page: Control) -> void:
	category.set_pressed_no_signal(true)
	if _active_page == page:
		return
	if _active_page != null:
		_active_page.hide()
		_active_category.set_pressed_no_signal(false)
	_active_page = page
	_active_category = category
	page.show()
	var first := page.find_next_valid_focus()
	if first != null and page.is_ancestor_of(first):
		category.focus_neighbor_right = category.get_path_to(first)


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

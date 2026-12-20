extends Window

signal setting_changed(key: String, value: Variant)

const Playback = preload("res://dialogue/playback.gd")
const Store = preload("res://dialogue/settings.gd")
const SystemSettings = preload("res://scenes/dialogue/settings.runtime.gd")
const Tokens = preload("res://scenes/common/blossom_theme.gd")

const SettingSlider = preload("res://scenes/dialogue/setting_slider.gd")
const Preview = preload("res://scenes/dialogue/setting_preview.gd")
const Surface = preload("res://scenes/dialogue/archive_surface.gd")
const Replies = preload("res://scenes/dialogue/replies.gd")
const Tabs = preload("res://scenes/common/kit/tabs.gd")
const Switch = preload("res://scenes/common/kit/switch.gd")

var _settings: Playback.Settings
var _fields: VBoxContainer
var _categories := Tabs.new()
var _content := ScrollContainer.new()
var _active_page: Control
var _pages: Array[Control] = []
var _large := Switch.new()
var _side := Switch.new()
var _speed: LineEdit
var _instant: CheckBox
var _auto: CheckBox
var _delay: LineEdit
var _skip: OptionButton
var _duel_timing: CheckBox
var _fullscreen: OptionButton
var _reduce_shake_flash: CheckBox
var _volumes: Dictionary[String, SettingSlider] = {}
var _tuning: Dictionary[String, SettingSlider] = {}
var _preview := Preview.new()
var _error := Label.new()
var _playback_error := ""
var _resume_reading := false
var _kit: Tokens = preload("res://scenes/common/blossom_theme.tres")

@onready var _system_settings := get_node("/root/DialogueSystemSettings") as SystemSettings


func _ready() -> void:
	theme = _kit
	borderless = true
	transparent = true
	transparent_bg = true
	var surface := PanelContainer.new()
	add_child(surface)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 9)
	surface.add_child(layout)
	var close := Button.new()
	close.name = "ReturnToMenu"
	layout.add_child(close)
	Surface.style(surface, 518, "설정", close)
	_categories.kit = Surface.fixed
	layout.add_child(_categories)
	_categories.selected.connect(_show_section)
	_content.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.follow_focus = true
	layout.add_child(_content)
	_add_grid("읽기")
	_speed = _number_field("글자 속도", "characters_per_second")
	_instant = _toggle("즉시 출력", "instant_text")
	_fields.move_child(_instant, 0)
	_fields.add_child(_preview)
	_add_grid("진행")
	_auto = _toggle("대사 자동 진행", "auto_advance")
	_delay = _number_field("자동 진행 대기", "auto_delay")
	_skip = OptionButton.new()
	_skip.add_item("읽은 대사만")
	_skip.add_item("전체 대사")
	_skip.item_selected.connect(func(index: int) -> void: setting_changed.emit("skip_mode", index))
	_indicator(_skip, "읽지 않은 대사도 넘기기")
	_skip.get_node("Indicator").mouse_filter = Control.MOUSE_FILTER_STOP
	_skip.get_node("Indicator").pressed.connect(
		func() -> void:
			_skip.grab_focus()
			setting_changed.emit("skip_mode", 1 - _skip.selected)
	)
	_add_grid("소리")
	_add_volume("전체 음량", "master_volume")
	_add_volume("음악", "music_volume")
	_add_volume("효과음", "sfx_volume")
	_add_grid("화면")
	_fullscreen = OptionButton.new()
	_fullscreen.add_item("창 모드")
	_fullscreen.add_item("전체 화면")
	_fullscreen.tooltip_text = "Alt+Enter로 전환"
	_fullscreen.item_selected.connect(
		func(index: int) -> void: _change_system("fullscreen", index == 1)
	)
	_display_switch(_large, "큰 글자", _set_large)
	_reduce_shake_flash = _toggle("동작 줄이기", "reduce_shake_flash")
	_reduce_shake_flash.disabled = _system_settings.reduced_by_device()
	if _reduce_shake_flash.disabled:
		_reduce_shake_flash.tooltip_text = "기기 설정 적용 중"
	_display_switch(_side, "오른쪽 배치", _set_right)
	_duel_timing = _toggle("합 쳐내기 타이밍 입력", "duel_timing")
	_add_field("화면 모드", _fullscreen)
	_system_settings.settings_changed.connect(_sync_system_controls)
	_system_settings.settings_error.connect(_sync_error)
	_sync_error(_system_settings.error_message)
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error.theme_type_variation = &"ErrorText"
	layout.add_child(_error)
	var reset := Button.new()
	reset.name = "RestoreDefaults"
	Surface.caption(reset, "기본값 복원")
	reset.size_flags_horizontal = Control.SIZE_SHRINK_END
	reset.pressed.connect(_confirm_defaults.bind(reset))
	layout.add_child(reset)
	close.pressed.connect(hide)
	close_requested.connect(hide)
	visibility_changed.connect(_screen)
	if get_parent().has_node("Dialogue"):
		_kit.changed.connect(_apply_size)
		$"../Dialogue/Line".visibility_changed.connect(_apply_size)
		$"../Dialogue/Options".visibility_changed.connect(_apply_size)
		get_parent().resized.connect(_apply_size, CONNECT_DEFERRED)
		_apply_size()


func _screen() -> void:
	_preview.stop()
	var dialogue := get_node_or_null("../Dialogue")
	if dialogue:
		if visible:
			_resume_reading = dialogue.is_processing()
			dialogue.set_process(false)
		elif _resume_reading:
			dialogue.set_process(true)
	for path in ["../Menu", "../Title", "../Dialogue"]:
		var node := get_node_or_null(path) as CanvasItem
		if node:
			node.modulate.a = 0 if visible else 1


func _display_switch(control: Switch, caption: String, change: Callable) -> void:
	control.text = caption
	control.kit = Surface.fixed
	control.changed.connect(change)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fields.add_child(control)


func _set_right(right: bool) -> void:
	if not _system_settings.appearance(right, _system_settings.large):
		_side.on = _kit.right


func _set_large(large: bool) -> void:
	if not _system_settings.appearance(_kit.right, large):
		_large.on = _system_settings.large
	_scale_ui()


func _scale_ui() -> void:
	var em := 23 if _system_settings.large else 20
	_preview._sample.add_theme_font_size_override("font_size", em - 1)
	for tab in _categories.tabs:
		tab.em = em - 1
	for item in [_large, _side, _instant, _auto, _duel_timing, _reduce_shake_flash]:
		if item is CheckBox:
			item.get_node("Indicator").em = em
			item.custom_minimum_size.y = 3 * em
		else:
			item.em = em


func _apply_size() -> void:
	var line := get_node("../Dialogue/Line/Margin/Text") as Control
	var area := get_node("../Dialogue") as Control
	var base := 36 if area.size.x <= area.size.y * 1.2 else Tokens.SPEECH
	line.em = roundi(base * 1.15) if _system_settings.large else base
	var choices: Control = area._choices
	if not choices is Replies or not $"../Dialogue/Options".visible:
		return
	var count: int = choices.rows.size()
	area._layout_replies(count)
	var room: float = (area.size.y * (1 - area.CHOICE_TOP) - 56) / (2.4 * maxi(count, 1))
	for i in count:
		var row: Control = choices.rows[i]
		row.em = clampi(floori(room), Tokens.DETAIL, line.em)
		var button := row.get_parent()
		if not button.focus_entered.is_connected(_reduce_motion):
			button.focus_entered.connect(_reduce_motion.bind(choices, i))


func _reduce_motion(choices: Control, index: int) -> void:
	if _system_settings.value("reduce_shake_flash"):
		choices._dial.point(index, choices.rows.size(), false)


func _input(event: InputEvent) -> void:
	if not visible or get_last_exclusive_window() != self or not event.is_pressed():
		return
	var focused := gui_get_focus_owner() as SettingSlider
	if focused and focused._drag and event.is_action_pressed(&"ui_cancel"):
		return
	if (
		event.is_action_pressed(&"ui_cancel")
		or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT)
	):
		set_input_as_handled()
		hide()
	elif event is InputEventKey and event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
		set_input_as_handled()
		var step := 1 if event.keycode == KEY_PAGEDOWN else -1
		var page := posmod(_categories.current + step, _pages.size())
		_categories.select(page)
		_categories.tabs[page].grab_focus()


func open(settings: Playback.Settings) -> void:
	_settings = settings
	sync_controls()
	for slider: SettingSlider in _tuning.values() + _volumes.values():
		slider.initial = slider.value
		slider.sync(slider.value)
	_side.on = _kit.right
	_large.on = _system_settings.large
	_scale_ui()
	popup(Rect2i(Vector2i.ZERO, get_parent().get_viewport().get_visible_rect().size))
	_categories.tabs[_categories.current].grab_focus()


func sync_controls() -> void:
	if _settings == null:
		return
	_speed.text = str(_settings.characters_per_second)
	_sync_toggle(_instant, _settings.instant_text)
	_sync_toggle(_auto, _settings.auto_advance)
	_delay.text = str(_settings.auto_delay)
	_skip.select(_settings.skip_mode)
	_skip.get_node("Indicator").on = _settings.skip_mode == 1
	_tuning.characters_per_second.sync(_settings.characters_per_second)
	_tuning.auto_delay.sync(_settings.auto_delay)
	_tuning.characters_per_second.reason = "즉시 출력이 켜져 있습니다." if _settings.instant_text else ""
	_speed.editable = not _settings.instant_text
	_speed.focus_mode = Control.FOCUS_NONE if _settings.instant_text else Control.FOCUS_ALL
	_preview.read(_settings.characters_per_second, _settings.instant_text)
	_sync_system_controls()


func show_error(message: String) -> void:
	_playback_error = message
	_sync_error(_system_settings.error_message)


func _confirm_defaults(origin: Button) -> void:
	var prompt := preload("res://scenes/common/kit/prompt.gd").new()
	prompt.kit = Surface.fixed
	prompt.cancel.kit = Surface.fixed
	prompt.accept.kit = Surface.fixed
	prompt.accept.menu = true
	prompt.cancel.menu = true
	prompt.configure("설정을 기본값으로 돌릴까요?", "되돌리기", "", "읽기, 진행, 소리와 화면, 조작 설정이 모두 처음 값으로 돌아갑니다.")
	prompt.answered.connect(
		func(accepted: bool) -> void:
			if accepted:
				_restore_defaults()
	)
	prompt.ask(origin)


func _restore_defaults() -> void:
	if not _system_settings.appearance(false, false):
		return
	_side.on = false
	_large.on = false
	_scale_ui()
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
	_error.visible = not _error.text.is_empty()


func _change_system(key: String, value: Variant) -> void:
	if not _system_settings.change(key, value):
		_sync_system_controls()


func _sync_system_controls() -> void:
	for key: String in _volumes:
		var value: float = _system_settings.value(key)
		_volumes[key].sync(value)
	_sync_toggle(_duel_timing, _system_settings.value("duel_timing"))
	_fullscreen.select(1 if _system_settings.value("fullscreen") else 0)
	_sync_toggle(_reduce_shake_flash, _system_settings.value("reduce_shake_flash"))


func _sync_toggle(toggle: CheckBox, enabled: bool) -> void:
	toggle.get_node("Indicator").on = enabled
	toggle.set_pressed_no_signal(enabled)
	toggle.text = "켜짐" if enabled else "꺼짐"


func _add_volume(caption: String, key: String) -> void:
	var slider := SettingSlider.new()
	slider.accessibility_name = caption
	slider.unit = "%"
	slider.step = 5
	slider.preview.text = "한 번 듣기"
	slider.preview.accessibility_name = caption + " 한 번 듣기"
	slider.preview.pressed.connect(_preview.listen.bind(slider.preview, key))
	slider.value_changed.connect(func(value: float) -> void: _change_system(key, value))
	_volumes[key] = slider
	_fields.add_child(slider.volume_row())


func _add_field(caption: String, field: Control) -> void:
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.y = Tokens.MENU_ROW
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	_fields.add_child(row)
	row.add_child(label)
	field.custom_minimum_size.x = Tokens.VALUE_WIDTH
	field.size_flags_horizontal = Control.SIZE_SHRINK_END | Control.SIZE_EXPAND
	field.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(field)


func _add_grid(caption: String) -> void:
	_fields = VBoxContainer.new()
	_fields.add_theme_constant_override("separation", Tokens.SM)
	add_section(caption, _fields)
	var page := _fields
	page.draw.connect(
		func() -> void:
			for child: Control in page.get_children().slice(1):
				var y := child.position.y - 2
				page.draw_line(Vector2(0, y), Vector2(page.size.x, y), Color(Tokens.MUTED, .22))
	)


func add_section(caption: String, page: Control) -> void:
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if page.get_parent() != null:
		page.reparent(_content, false)
	else:
		_content.add_child(page)
	page.hide()
	_pages.append(page)
	var category := _categories.add_tab(caption)
	category.kit = Surface.fixed
	category.em = 19
	category.name = caption


func _show_section(index: int) -> void:
	if _active_page:
		_preview.stop()
		_active_page.hide()
	_active_page = _pages[index]
	_active_page.show()
	_content.scroll_vertical = 0


func _toggle(caption: String, key: String) -> CheckBox:
	var toggle := CheckBox.new()
	if key in Store.SYSTEM_DEFAULTS:
		toggle.toggled.connect(func(enabled: bool) -> void: _change_system(key, enabled))
	else:
		toggle.toggled.connect(func(enabled: bool) -> void: setting_changed.emit(key, enabled))
	_indicator(toggle, caption)
	return toggle


func _indicator(toggle: Button, caption: String) -> void:
	var face := Indicator.new()
	face.name = "Indicator"
	face.kit = Surface.fixed
	face.text = caption
	face.focus_mode = Control.FOCUS_NONE
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toggle.self_modulate = Color.TRANSPARENT
	toggle.accessibility_name = caption
	toggle.add_child(face)
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	toggle.custom_minimum_size.y = 60
	toggle.focus_entered.connect(face.queue_redraw)
	toggle.focus_exited.connect(face.queue_redraw)
	toggle.gui_input.connect(
		func(event: InputEvent) -> void:
			if event is InputEventKey and event.pressed and event.keycode in [KEY_LEFT, KEY_RIGHT]:
				toggle.accept_event()
				if toggle == _skip:
					setting_changed.emit("skip_mode", int(event.keycode == KEY_RIGHT))
				else:
					toggle.button_pressed = event.keycode == KEY_RIGHT
	)
	_fields.add_child(toggle)


func _number_field(caption: String, key: String) -> LineEdit:
	var field := LineEdit.new()
	var limits: Array = Store.LIMITS[key]
	field.placeholder_text = "%s~%s" % limits
	field.tooltip_text = "%s~%s · Enter로 적용" % limits
	field.text_submitted.connect(func(_text: String) -> void: _submit_number(field, key))
	field.focus_exited.connect(_submit_number.bind(field, key))
	var slider := SettingSlider.new()
	var speed := key == "characters_per_second"
	slider.min_value = limits[0]
	slider.max_value = limits[1]
	slider.step = 5 if speed else .5
	slider.accessibility_name = caption
	slider.unit = "자/초" if speed else "초"
	slider.preview.text = "미리 보기" if speed else "간격 확인"
	slider.value_changed.connect(func(value: float) -> void: setting_changed.emit(key, value))
	slider.preview.pressed.connect(
		func() -> void:
			if speed:
				_preview.read(_settings.characters_per_second, _settings.instant_text)
			else:
				_preview.interval(slider.preview, _settings.auto_delay)
	)
	_tuning[key] = slider
	_fields.add_child(slider)
	slider.number(field)
	return field


func _submit_number(field: LineEdit, key: String) -> void:
	if field.text == str(_settings.get(key)):
		return
	var text := field.text.strip_edges()
	setting_changed.emit(key, text.to_float() if text.is_valid_float() else NAN)


class Indicator:
	extends "res://scenes/common/kit/switch.gd"

	func hot() -> bool:
		return get_parent().has_focus()

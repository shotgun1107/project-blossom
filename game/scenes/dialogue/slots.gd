extends Window

signal save_requested(slot: int)
signal load_requested(slot: int)

const SlotStore = preload("res://dialogue/slots.gd")
const COUNT := 3

var save_directory := ""
var _message := Label.new()
var _save_buttons: Array[Button] = []
var _loads: Dictionary[int, Button] = {}
var _summaries: Dictionary[int, Label] = {}
var _special_load_allowed := true
var _close: Button


func _ready() -> void:
	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var layout := VBoxContainer.new()
	layout.name = "Layout"
	layout.add_theme_constant_override("separation", 8)
	margin.add_child(layout)
	for slot in range(1, COUNT + 1):
		_add_slot(layout, slot, "Slot%d" % slot, true)
	layout.add_child(HSeparator.new())
	_add_slot(layout, SlotStore.AUTO, "Auto", false)
	_add_slot(layout, SlotStore.QUICK, "Quick", false)
	_message.name = "Message"
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(_message)
	_close = _add_button(layout, "Close", "닫기", hide)
	close_requested.connect(hide)


func _input(event: InputEvent) -> void:
	if visible and get_last_exclusive_window() == self and event.is_action_pressed(&"ui_cancel"):
		set_input_as_handled()
		hide()


func open() -> void:
	show_message("")
	_refresh_rows()
	popup_centered(Vector2i(568, 380))
	position.y += 16
	_focus_load_or_close()


func show_message(text: String) -> void:
	_message.text = text


func report_save(text: String) -> void:
	show_message(text)
	if visible:
		_refresh_rows()


func describe(slot: int) -> String:
	var summary := SlotStore.summarize_slot(_directory(), slot)
	return "%s · %s" % [SlotStore.slot_label(slot), _summary_text(summary).replace("\n", " · ")]


func _directory() -> String:
	if not save_directory.is_empty():
		return save_directory
	# 타이틀의 공용 슬롯 창은 이어하기와 같은 데이터 디렉터리를 읽는다.
	var title_directory: Variant = get_parent().get("data_directory")
	return title_directory.path_join("saves") if title_directory is String else ""


func _refresh_rows() -> void:
	var directory := _directory()
	for slot in _loads:
		var summary := SlotStore.summarize_slot(directory, slot)
		var load_button := _loads[slot]
		var text := _summary_text(summary)
		var unavailable := slot < 0 and not _special_load_allowed
		if unavailable and not summary.is_empty():
			text += " · 현재 불러오기 불가"
		_summaries[slot].text = text
		_summaries[slot].tooltip_text = text
		var had_focus := load_button.has_focus()
		load_button.disabled = summary.is_empty() or unavailable
		load_button.focus_mode = Control.FOCUS_NONE if load_button.disabled else Control.FOCUS_ALL
		if load_button.disabled and had_focus:
			_focus_load_or_close()


func _summary_text(summary: Dictionary) -> String:
	if summary.is_empty():
		return "비어 있음"
	if summary.has("error"):
		return "저장 정보를 읽을 수 없음"
	var modified: int = summary["modified"]
	var time := "저장 시각 확인 불가"
	if modified > 0:
		time = Time.get_datetime_string_from_unix_time(modified, true) + " UTC"
	return "%s\n%s" % [summary["scene"], time]


func _focus_load_or_close() -> void:
	# 연속으로 Enter를 눌러도 새 저장이나 덮어쓰기를 시작하지 않는다.
	for button in _loads.values():
		if not button.disabled:
			button.grab_focus()
			return
	_close.grab_focus()


func set_save_enabled(enabled: bool) -> void:
	for button in _save_buttons:
		button.disabled = not enabled
		# 확인 창이 열려 있는 사이 저장이 막혀도 복귀 요청은 받을 수 있게 둔다.
		button.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_CLICK
		if button.has_focus():
			_redirect_disabled_save(button)


func _redirect_disabled_save(button: Button) -> void:
	if button.disabled:
		var load_button: Button = button.get_node("../Load")
		if load_button.disabled:
			_focus_load_or_close()
		else:
			load_button.grab_focus()


func set_special_load_allowed(allowed: bool) -> void:
	if _special_load_allowed != allowed:
		_special_load_allowed = allowed
		if visible:
			_refresh_rows()


func _add_slot(layout: Control, slot: int, node_name: String, can_save: bool) -> void:
	var row := HBoxContainer.new()
	row.name = node_name
	row.custom_minimum_size.y = 46
	layout.add_child(row)
	var label := Label.new()
	label.text = SlotStore.slot_label(slot)
	label.custom_minimum_size.x = 72
	row.add_child(label)
	var summary := Label.new()
	summary.name = "Summary"
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.add_theme_font_size_override("font_size", 14)
	summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	summary.mouse_filter = Control.MOUSE_FILTER_PASS
	_summaries[slot] = summary
	row.add_child(summary)
	if can_save:
		var button := _add_button(row, "Save", "저장", func() -> void: save_requested.emit(slot))
		button.focus_entered.connect(_redirect_disabled_save.bind(button))
		_save_buttons.append(button)
	_loads[slot] = _add_button(row, "Load", "불러오기", _request_load.bind(slot))


func _request_load(slot: int) -> void:
	if not _loads[slot].disabled:
		load_requested.emit(slot)


func _add_button(parent: Control, node_name: String, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.pressed.connect(action)
	parent.add_child(button)
	return button

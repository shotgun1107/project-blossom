extends Window

signal save_requested(slot: int)
signal load_requested(slot: int)

const SlotStore = preload("res://dialogue/slots.gd")
const COUNT := 3

var _message := Label.new()
var _save_buttons: Array[Button] = []
var _special_rows: Array[Control] = []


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
	var separator := HSeparator.new()
	layout.add_child(separator)
	_special_rows = [
		separator,
		_add_slot(layout, SlotStore.AUTO, "Auto", false),
		_add_slot(layout, SlotStore.QUICK, "Quick", false),
	]
	_message.name = "Message"
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(_message)
	_add_button(layout, "Close", "닫기", hide)
	close_requested.connect(hide)


func _input(event: InputEvent) -> void:
	if visible and get_last_exclusive_window() == self and event.is_action_pressed(&"ui_cancel"):
		set_input_as_handled()
		hide()


func open() -> void:
	show_message("")
	popup_centered(Vector2i(460, 350))
	# 연속으로 Enter를 눌러도 새 저장이나 덮어쓰기를 시작하지 않는다.
	$Margin/Layout/Slot1/Load.grab_focus()


func show_message(text: String) -> void:
	_message.text = text


func set_save_enabled(enabled: bool) -> void:
	for button in _save_buttons:
		button.disabled = not enabled
		# 확인 창이 열려 있는 사이 저장이 막혀도 복귀 요청은 받을 수 있게 둔다.
		button.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_CLICK
		if button.has_focus():
			_redirect_disabled_save(button)


func _redirect_disabled_save(button: Button) -> void:
	if button.disabled:
		button.get_node("../Load").grab_focus()


func set_special_rows_visible(shown: bool) -> void:
	for row in _special_rows:
		row.visible = shown


func _add_slot(layout: Control, slot: int, node_name: String, can_save: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = node_name
	layout.add_child(row)
	var label := Label.new()
	label.text = SlotStore.slot_label(slot)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	if can_save:
		var button := _add_button(row, "Save", "저장", func() -> void: save_requested.emit(slot))
		button.focus_entered.connect(_redirect_disabled_save.bind(button))
		_save_buttons.append(button)
	_add_button(row, "Load", "불러오기", func() -> void: load_requested.emit(slot))
	return row


func _add_button(parent: Control, node_name: String, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.pressed.connect(action)
	parent.add_child(button)
	return button

extends Window

signal save_requested(slot: int)
signal load_requested(slot: int)

const COUNT := 3

var _message := Label.new()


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
		var row := HBoxContainer.new()
		row.name = "Slot%d" % slot
		layout.add_child(row)
		var label := Label.new()
		label.text = "슬롯 %d" % slot
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		_add_button(row, "Save", "저장", func() -> void: save_requested.emit(slot))
		_add_button(row, "Load", "불러오기", func() -> void: load_requested.emit(slot))
	_message.name = "Message"
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(_message)
	_add_button(layout, "Close", "닫기", hide)
	close_requested.connect(hide)


static func has_save(directory: String, slot: int) -> bool:
	var path := directory.path_join("%d.json" % slot)
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")


func open() -> void:
	show_message("")
	popup_centered(Vector2i(460, 260))


func show_message(text: String) -> void:
	_message.text = text


func _add_button(parent: Control, node_name: String, caption: String, action: Callable) -> void:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.pressed.connect(action)
	parent.add_child(button)

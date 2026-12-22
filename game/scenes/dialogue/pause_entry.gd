extends "res://scenes/common/kit/entry.gd"

var _button: Button


static func attach(button: Button) -> void:
	var entry := new()
	entry._button = button
	entry.text = button.text
	entry.focus_mode = FOCUS_NONE
	entry.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(entry)
	entry.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	button.self_modulate = Color.TRANSPARENT
	button.focus_entered.connect(entry.queue_redraw)
	button.focus_exited.connect(entry.queue_redraw)
	button.button_down.connect(entry.queue_redraw)
	button.button_up.connect(entry.queue_redraw)


func hot() -> bool:
	return _button.has_focus()


func tone(idle := T.COPY) -> Color:
	if _button.disabled:
		return T.DISABLED
	return T.TOUCH if _button.get_draw_mode() == DRAW_PRESSED else super(idle)

extends "res://scenes/common/kit/command.gd"

# 기존 Button이 입력과 접근성 이름을 맡고 펜촉은 그 상태만 그린다.
var _button: Button


static func attach(button: Button, theme_kit: T = null) -> void:
	var pen := new()
	pen._button = button
	if theme_kit:
		pen.kit = theme_kit
	pen.menu = true
	pen.em = T.ENTRY
	pen.text = button.text
	pen.focus_mode = FOCUS_NONE
	pen.mouse_filter = MOUSE_FILTER_IGNORE
	pen.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	button.add_child(pen)
	button.custom_minimum_size.y = pen.get_minimum_size().y
	button.self_modulate = Color.TRANSPARENT
	button.button_down.connect(pen.button_down.emit)
	button.button_up.connect(pen.button_up.emit)
	button.pressed.connect(pen.pressed.emit)
	button.focus_entered.connect(pen.queue_redraw)
	button.focus_exited.connect(pen.queue_redraw)
	button.gui_input.connect(pen._hover)


func _hover(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not event.button_mask:
		_button.grab_focus()


func hot() -> bool:
	return _button.has_focus()


func tone(idle := T.COPY) -> Color:
	return T.TOUCH if _button.get_draw_mode() == DRAW_PRESSED else super(idle)

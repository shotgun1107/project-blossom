extends PanelContainer

signal answered(accepted: bool)

const T = preload("res://scenes/common/blossom_theme.gd")
const Command = preload("res://scenes/common/kit/command.gd")

var kit: T = preload("res://scenes/common/blossom_theme.tres")
var cancel := Command.new()
var accept := Command.new()
var _body := VBoxContainer.new()
var _actions := HBoxContainer.new()
var _origin: Control
var _window: Window


func _init() -> void:
	theme = kit
	custom_minimum_size.x = 570
	var panel := T.box(T.PANEL, T.LINE, 37, 37)
	panel.border_width_left = 0
	panel.border_width_right = 0
	panel.content_margin_bottom = 21
	add_theme_stylebox_override("panel", panel)
	_body.add_theme_constant_override("separation", 12)
	add_child(_body)
	_actions.add_theme_constant_override("separation", 40)
	_body.add_child(_actions)
	for button: Command in [cancel, accept]:
		button.em = 19
		_actions.add_child(button)
		button.pressed.connect(_finish.bind(button == accept))
		button.gui_input.connect(_navigate.bind(button))
	kit.changed.connect(_align)
	_align()


func _align() -> void:
	_actions.alignment = (BoxContainer.ALIGNMENT_BEGIN if kit.right else BoxContainer.ALIGNMENT_END)
	for node in _body.get_children():
		if node is HBoxContainer and node != _actions:
			node.layout_direction = LAYOUT_DIRECTION_RTL if kit.right else LAYOUT_DIRECTION_LTR
		if node is Label:
			node.horizontal_alignment = (
				HORIZONTAL_ALIGNMENT_RIGHT if kit.right else HORIZONTAL_ALIGNMENT_LEFT
			)


func configure(
	question: String, verb: String, risk: String, stay: String, records: Array[Dictionary] = []
) -> void:
	cancel.text = "취소" if verb else "닫기"
	accept.text = verb
	accept.visible = not verb.is_empty()
	for child in _body.get_children():
		if child != _actions:
			child.free()
	_paragraph(question, 25, T.TEXT)
	if risk:
		_paragraph(risk, 19, T.TEXT)
	for i in records.size():
		if i > 0:
			_body.add_child(HSeparator.new())
		var record := records[i]
		var cap := HBoxContainer.new()
		_body.add_child(cap)
		var name_label := _paragraph(record.label, 13, T.TEXT if i else T.MUTED, cap)
		name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		var meta := _paragraph(record.meta, 13, T.MUTED, cap)
		meta.size_flags_horizontal = SIZE_EXPAND_FILL
		meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_paragraph(record.line, 19, T.TEXT)
	if stay:
		_paragraph(stay, 13, T.MUTED)
	_body.move_child(_actions, -1)
	_align()


func _paragraph(words: String, px: int, color: Color, host: Container = _body) -> Label:
	var label := Label.new()
	label.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", kit.default_font if px == 13 else kit.voice)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	host.add_child(label)
	return label


# 독립 견본은 판만 배치한다. 실제 호출에서는 전용 창에 입력을 가둔다.
func ask(origin: Control) -> void:
	if is_inside_tree():
		return
	_origin = origin
	_window = Window.new()
	_window.transient = true
	_window.exclusive = true
	_window.transparent = true
	_window.transparent_bg = true
	_window.borderless = true
	_window.close_requested.connect(_finish.bind(false))
	origin.get_viewport().add_child(_window)
	var shade := ColorRect.new()
	shade.color = T.SCRIM
	_window.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(_outside)
	var scroll := ScrollContainer.new()
	shade.add_child(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.add_child(self)
	size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.size = Vector2(570, 500)
	_window.popup()
	_window.position = Vector2i.ZERO
	_window.size = origin.get_viewport().get_visible_rect().size
	cancel.grab_focus()
	await get_tree().process_frame
	if is_instance_valid(_window) and _window.visible:
		scroll.size.y = mini(500, ceili(get_combined_minimum_size().y))
		scroll.set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_KEEP_SIZE)


func _outside(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if not event.pressed and not event.canceled:
		accept_event()
		_finish(false)


func _navigate(event: InputEvent, button: Command) -> void:
	if not event is InputEventKey or not event.pressed or not _window:
		return
	match event.keycode:
		KEY_TAB, KEY_LEFT, KEY_RIGHT, KEY_HOME, KEY_END:
			accept_event()
			var yes: bool = (
				button == cancel and event.keycode != KEY_HOME or event.keycode == KEY_END
			)
			(accept if yes and accept.visible and not accept.disabled else cancel).grab_focus()
		KEY_ESCAPE:
			accept_event()
			_finish(false)


func _finish(accepted: bool) -> void:
	if _window:
		if not _window.visible:
			return
		_window.hide()
		_window.queue_free()
		if is_instance_valid(_origin) and _origin.is_visible_in_tree():
			_origin.grab_focus()
	answered.emit(accepted)

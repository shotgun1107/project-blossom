extends HBoxContainer

signal selected(index: int)

const T = preload("res://scenes/common/blossom_theme.gd")

var kit: T = preload("res://scenes/common/blossom_theme.tres")
var tabs: Array[Tab] = []
var current := -1


func _ready() -> void:
	add_theme_constant_override("separation", roundi(T.ENTRY * 1.32))
	kit.changed.connect(_align)
	_align()


func _align() -> void:
	alignment = ALIGNMENT_END if kit.right else ALIGNMENT_BEGIN


func add_tab(word: String, reason := "") -> Tab:
	var tab := Tab.new()
	var index := tabs.size()
	tabs.append(tab)
	tab.text = word
	tab.disabled = not reason.is_empty()
	tab.tooltip_text = reason
	tab.accessibility_description = reason
	tab.pressed.connect(select.bind(index))
	tab.focus_entered.connect(_rove.bind(index))
	tab.focus_exited.connect(_restore, CONNECT_DEFERRED)
	tab.gui_input.connect(_navigate.bind(index))
	add_child(tab)
	if current < 0 and not tab.disabled:
		select(index)
	else:
		tab.focus_mode = FOCUS_NONE if tab.disabled else FOCUS_CLICK
	return tab


func select(index: int) -> void:
	if index == current or tabs[index].disabled:
		return
	current = index
	_rove(index)
	for i in tabs.size():
		tabs[i].active = i == index
		tabs[i].queue_redraw()
	selected.emit(index)


func _restore() -> void:
	if is_inside_tree() and not get_viewport().gui_get_focus_owner() is Tab:
		_rove(current)


func _rove(index: int) -> void:
	for i in tabs.size():
		if not tabs[i].disabled:
			tabs[i].focus_mode = FOCUS_ALL if i == index else FOCUS_CLICK


func _navigate(event: InputEvent, index: int) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	var step := -1 if event.keycode in [KEY_LEFT, KEY_END] else 1
	match event.keycode:
		KEY_HOME, KEY_END:
			index = -1 if step > 0 else 0
		KEY_ESCAPE:
			tabs[current].grab_focus()
			accept_event()
			return
		KEY_LEFT, KEY_RIGHT:
			pass
		_:
			return
	accept_event()
	for i in tabs.size():
		index = posmod(index + step, tabs.size())
		if not tabs[index].disabled:
			tabs[index].grab_focus()
			return


func _draw() -> void:
	draw_line(Vector2(0, size.y), size, T.LINE, T.RULE)


class Tab:
	extends "res://scenes/common/kit/part.gd"
	var active := false

	func _get_minimum_size() -> Vector2:
		return Vector2(maxf(em * 2.72, width_of(text, em) + .64 * em), em * 2.54)

	func _draw() -> void:
		var w := width_of(text, em)
		var x := (size.x - w) / 2
		var y := size.y / 2
		write(text, x, y, em, tone(T.MUTED))
		if active:
			draw_rect(Rect2(0, size.y - 2, size.x, 3), T.TEXT)
		if hot():
			draw_set_transform(Vector2(size.x / 2, .14 * em), 0, Vector2.ONE * em)
			polygon([-.185, 0, .185, 0, 0, .23], T.ACCENT)
		elif disabled:
			draw_line(Vector2(x, y), Vector2(x + w, y), T.DISABLED, .5)
		elif is_hovered():
			draw_rect(Rect2(Vector2.ZERO, size), Color(T.TEXT, .055))

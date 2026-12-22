extends VBoxContainer

signal chosen(index: int)

const T = preload("res://scenes/common/blossom_theme.gd")
const Line = preload("res://scenes/common/kit/line.gd")

var kit: T = preload("res://scenes/common/blossom_theme.tres")
var rows: Array[Line] = []
var _dial := Line.Dial.new()
var _index := -1


func _init() -> void:
	add_theme_constant_override("separation", 0)
	_dial.visible = false
	var layer := Node2D.new()
	add_child(layer)
	layer.add_child(_dial)
	sort_children.connect(_place)
	kit.changed.connect(queue_sort)


func add_answer(word: String, history := "", reason := "") -> Line:
	var row := Line.new()
	row.answer = true
	row.text = word
	row.history = history
	row.reason = reason
	var index := rows.size()
	rows.append(row)
	row.focus_entered.connect(_aim.bind(index))
	row.gui_input.connect(_navigate.bind(row, index))
	row.pressed.connect(chosen.emit.bind(index))
	add_child(row)
	if _index < 0 and not row.disabled:
		_aim(index)
	else:
		_dial.point(_index, rows.size(), false)
	return row


func _navigate(event: InputEvent, row: Line, index: int) -> void:
	if row.disabled:
		return
	if event is InputEventMouseMotion and not event.button_mask:
		row.grab_focus()
	if event is InputEventKey and event.pressed:
		var step := -1 if event.keycode in [KEY_UP, KEY_END] else 1
		match event.keycode:
			KEY_HOME, KEY_END:
				index = -1 if step > 0 else 0
			KEY_UP, KEY_DOWN:
				pass
			_:
				return
		accept_event()
		for i in rows.size():
			index = posmod(index + step, rows.size())
			if not rows[index].disabled:
				rows[index].grab_focus()
				return


func _aim(index: int) -> void:
	if _index == index:
		return
	if _index >= 0:
		rows[_index].current = false
		rows[_index].queue_redraw()
	rows[index].current = true
	rows[index].queue_redraw()
	_dial.point(index, rows.size(), _index >= 0)
	_index = index
	_dial.show()


func _place() -> void:
	if rows.is_empty():
		return
	var pivot := rows[rows.size() >> 1]
	var y := pivot.position.y
	if rows.size() % 2:
		y += 1.2 * pivot.em
	_dial.size = Vector2(58, 0)
	_dial.position = Vector2(size.x - 58 if kit.right else 0.0, y - 58.0 * 60 / 162)
	_dial.queue_redraw()

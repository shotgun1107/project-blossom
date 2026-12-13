extends PanelContainer

const Format = preload("res://dialogue/format.gd")
const History = preload("res://dialogue/history.gd")
const ModuleCall = preload("res://scenes/dialogue/module_call.gd")

@onready var _scroll: ScrollContainer = $Layout/Scroll
@onready var _entries: VBoxContainer = $Layout/Scroll/Entries
@onready var _close: Button = $Layout/Close


static func visible_point(point: Dictionary, call: ModuleCall) -> Dictionary:
	if call == null:
		return point
	if call.line_wait == null:
		return {}
	return {"backlog": call.backlog, "backlog_marks": call.backlog_marks}


static func marks_from(point: Dictionary) -> Array:
	var marks: Variant = point.get("backlog_marks")
	if not marks is Array or marks.size() > History.LIMIT:
		return []
	var valid := []
	for mark: Variant in marks:
		if not mark is Dictionary or not mark.get("text") is String:
			continue
		var row: Variant = mark.get("row")
		if row is String and row.is_valid_int() and int(row) >= 0 and int(row) <= History.LIMIT:
			if mark.get("kind") in ["section", "choice"]:
				valid.append(mark)
	return valid


static func add_mark(marks: Array, row: int, kind: String, text: String) -> void:
	marks.append({"row": str(row), "kind": kind, "text": text})
	if marks.size() > History.LIMIT:
		marks.pop_front()


static func before_line(marks: Array, entries: Array) -> void:
	if entries.size() < History.LIMIT:
		return
	for index in range(marks.size() - 1, -1, -1):
		var mark: Dictionary = marks[index]
		var row := int(mark["row"])
		if row == 0:
			marks.remove_at(index)
		else:
			marks[index] = {"row": str(row - 1), "kind": mark["kind"], "text": mark["text"]}


func open(entries: Array, marks: Array) -> void:
	for child in _entries.get_children():
		_entries.remove_child(child)
		child.queue_free()
	var by_row := {}
	for mark: Dictionary in marks:
		var index := int(mark["row"])
		if not by_row.has(index):
			by_row[index] = []
		by_row[index].append(mark)
	for index in range(entries.size() + 1):
		for mark: Dictionary in by_row.get(index, []):
			var section: bool = mark["kind"] == "section"
			if section:
				_entries.add_child(HSeparator.new())
			var caption := "구간 · %s" if section else "고른 선택 · %s"
			_add_row(caption % mark["text"], 16)
		if index == entries.size():
			break
		var entry: Dictionary = entries[index]
		var text := Format.render(tr(entry["text_key"]), entry["substitutions"])
		var name_key: String = entry["name_key"]
		if not name_key.is_empty():
			text = "%s\n%s" % [tr(name_key), text]
		_add_row(text, 17)
	show()
	_close.grab_focus()
	_scroll.scroll_vertical = 0


func _add_row(text: String, font_size: int) -> void:
	var row := Label.new()
	row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_theme_font_size_override("font_size", font_size)
	row.text = text
	_entries.add_child(row)


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not _close.has_focus():
		return
	if event.is_action_pressed(&"ui_down", true):
		_scroll.scroll_vertical += 48
	elif event.is_action_pressed(&"ui_up", true):
		_scroll.scroll_vertical -= 48
	else:
		return
	get_viewport().set_input_as_handled()

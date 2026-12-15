extends PanelContainer

const Format = preload("res://dialogue/format.gd")
const History = preload("res://dialogue/history.gd")
const ModuleCall = preload("res://scenes/dialogue/module_call.gd")
const SECTION_TITLES := {
	"시연무대": "견본 길목",
	"시연나루": "나루",
	"시연오솔길": "오솔길",
	"시연갈림길": "갈림길",
	"시연기억길": "숨은 길",
	"시연겹조명": "물안개 낀 길",
	"시연수문앞": "수문 앞",
	"시연강호1층": "강호 1층",
	"시연강호객잔": "객잔",
	"시연강호2층": "강호 2층",
	"시연강호수련": "수련",
	"시연강호3층": "강호 3층",
	"시연강호사건": "사건 조사",
	"시험울림": "문의 메아리",
	"시험종이조사": "문틈의 종이",
	"시험문앞": "문 앞",
}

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
		by_row.get_or_add(int(mark["row"]), []).append(mark)
	for index in range(entries.size() + 1):
		for mark: Dictionary in by_row.get(index, []):
			var text: String = mark["text"]
			if mark["kind"] == "section":
				_entries.add_child(HSeparator.new())
				_add_row("구간 · %s" % tr(SECTION_TITLES.get(text, text)), &"RecordMark")
			else:
				_add_row("고른 선택 · %s" % text, &"RecordMark")
		if index == entries.size():
			break
		var entry: Dictionary = entries[index]
		var text := Format.render(tr(entry["text_key"]), entry["substitutions"])
		var name_key: String = entry["name_key"]
		if not name_key.is_empty():
			text = "%s\n%s" % [tr(name_key), text]
		_add_row(text, &"DialogueText")
	show()
	_close.grab_focus()
	# 줄바꿈과 컨테이너 배치가 스크롤 범위를 계산한 뒤 끝으로 이동한다.
	var frame := get_tree().process_frame
	if not frame.is_connected(_show_latest):
		frame.connect(_show_latest, CONNECT_ONE_SHOT | CONNECT_DEFERRED)


func _show_latest() -> void:
	if is_visible_in_tree():
		_scroll.get_v_scroll_bar().set_as_ratio(1.0)


func _add_row(text: String, variation: StringName) -> void:
	var row := Label.new()
	row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.theme_type_variation = variation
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

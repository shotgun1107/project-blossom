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
	"시연강호누각": "누각 조사",
}

const Surface = preload("res://scenes/dialogue/archive_surface.gd")
const Row = preload("res://scenes/dialogue/archive_line.gd")
const Prompt = preload("res://scenes/common/kit/prompt.gd")

var _step := Button.new()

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


func _ready() -> void:
	Surface.style(self, 595, "대사 기록", _close)
	$Layout/Heading.hide()
	$Layout.add_theme_constant_override("separation", 14)
	_entries.add_theme_constant_override("separation", 0)
	_scroll.follow_focus = true
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	Surface.caption(_step, "한 줄 되감기")
	_step.size_flags_horizontal = SIZE_SHRINK_END
	_step.custom_minimum_size.y = 26
	_step.pressed.connect(_rewind.bind(1))
	$Layout.add_child(_step)


func open(entries: Array, marks: Array) -> void:
	for child in _entries.get_children():
		_entries.remove_child(child)
		child.queue_free()
	var by_row := {}
	for mark: Dictionary in marks:
		by_row.get_or_add(int(mark["row"]), []).append(mark)
	var rows: Array[Row] = []
	for index in range(entries.size() + 1):
		for mark: Dictionary in by_row.get(index, []):
			var text: String = mark["text"]
			if mark["kind"] == "section":
				_entries.add_child(HSeparator.new())
				_add_row("구간", tr(SECTION_TITLES.get(text, text)), " · ")
			else:
				rows.append(_add_row("고른 선택", text, " · "))
		if index == entries.size():
			break
		var entry: Dictionary = entries[index]
		var words := Format.render(tr(entry["text_key"]), entry["substitutions"])
		var key: String = entry["name_key"]
		var line := _add_row(tr(key) if key else "", words, "\n")
		line.key = entry["text_key"]
		rows.append(line)
	_link_points(rows)
	_step.visible = not $"../HistoryControls/Rewind".disabled
	show()
	if rows.is_empty():
		_close.grab_focus()
	else:
		var last := rows.back() as Row
		last.current = true
		last.disabled = false
		last.pressed.connect(_close.pressed.emit)
		last.grab_focus()
	var frame := get_tree().process_frame
	if not frame.is_connected(_show_latest):
		frame.connect(_show_latest, CONNECT_ONE_SHOT | CONNECT_DEFERRED)


func _show_latest() -> void:
	if is_visible_in_tree():
		_scroll.get_v_scroll_bar().set_as_ratio(1.0)


func _add_row(speaker: String, words: String, separator: String) -> Row:
	var row := Row.new()
	row.speaker = speaker
	row.words = words
	row.text = speaker + separator + words if speaker else words
	row.gui_input.connect(_navigate.bind(row))
	row.disabled = true
	_entries.add_child(row)
	return row


func _link_points(rows: Array[Row]) -> void:
	var view := get_parent()
	if view._module_call != null or $"../HistoryControls/Rewind".disabled:
		return
	# 선택 대기점에는 고른 답이 아직 없다. 다음 대기점부터 답이 기록된다.
	var history: History = view._history
	var index := rows.size() - 1
	if history.current.get("event", {}).get("op") == "대사":
		index -= 1
	for step in range(1, history.previous.size() + 1):
		var point: Dictionary = history.previous[-step]
		if index < 0 or point.has("module"):
			break
		var row := rows[index]
		var event: Dictionary = point["event"]
		if event.op == "대사":
			if row.key != event["글"]:
				break
		elif event.op != "선택" or not row.key.is_empty():
			break
		if index < rows.size() - 1:
			row.disabled = false
			row.pressed.connect(_confirm.bind(row, step))
		index -= 1


func _confirm(row: Row, steps: int) -> void:
	var prompt := Prompt.new()
	prompt.kit = Surface.fixed
	prompt.cancel.kit = Surface.fixed
	prompt.accept.kit = Surface.fixed
	prompt.configure("여기로 되감을까요?", "되감기", row.words, "이후 대화는 기록에서 사라집니다. 저장한 칸과 읽음 표시는 남습니다.")
	prompt.answered.connect(
		func(accept: bool) -> void:
			if accept and visible:
				_rewind(steps)
	)
	prompt.ask(row)


func _rewind(steps: int) -> void:
	for i in steps:
		if not get_parent().rewind():
			break


func _navigate(event: InputEvent, row: Row) -> void:
	if not event is InputEventKey or not event.pressed or event.keycode not in [KEY_UP, KEY_DOWN]:
		return
	row.accept_event()
	var direction := -1 if event.keycode == KEY_UP else 1
	_scroll.scroll_vertical += roundi(row.size.y) * direction
	var index := row.get_index() + direction
	while index >= 0 and index < _entries.get_child_count():
		var next := _entries.get_child(index) as Row
		if next != null and not next.disabled:
			next.grab_focus()
			if next.current:
				_show_latest()
			return
		index += direction
	if direction > 0 and _step.visible and row.current and _scroll.get_v_scroll_bar().ratio >= 1.0:
		_step.grab_focus()
	elif direction < 0 and _scroll.scroll_vertical == 0:
		_close.grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.get_modifiers_mask():
		return
	if not $"../Dialogue".is_visible_in_tree() or $"../HistoryControls".visible:
		return
	var view := get_parent()
	if view._module_call != null or view._popup.point != null:
		return
	var key: Key = event.keycode if event.keycode else event.physical_keycode
	if key in [KEY_S, KEY_L] and view._can_quick_access():
		get_viewport().set_input_as_handled()
		$"../Slots".open(key == KEY_S)
	elif key == KEY_O and not $"../HistoryControls/OpenSettings".disabled:
		get_viewport().set_input_as_handled()
		$"../HistoryControls/OpenSettings".pressed.emit()
	elif key in [KEY_A, KEY_K]:
		var command := "Auto" if key == KEY_A else "Skip"
		var button := get_node("../Dialogue/PlaybackControls/" + command) as Button
		if not button.disabled:
			get_viewport().set_input_as_handled()
			button.button_pressed = not button.button_pressed
	elif key == KEY_J and not $"../HistoryControls/OpenBacklog".disabled:
		get_viewport().set_input_as_handled()
		$"../HistoryControls/OpenBacklog".pressed.emit()
	elif key == KEY_PAGEUP and not $"../HistoryControls/Rewind".disabled:
		get_viewport().set_input_as_handled()
		_rewind(1)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			_close.pressed.emit()
	elif event is InputEventKey and event.pressed and event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
		var direction := -1 if event.keycode == KEY_PAGEUP else 1
		_scroll.scroll_vertical += roundi(direction * .8 * _scroll.size.y)
	else:
		return
	get_viewport().set_input_as_handled()

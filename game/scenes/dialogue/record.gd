extends "res://scenes/common/kit/slot.gd"

const Surface = preload("res://scenes/dialogue/archive_surface.gd")

var summary := Label.new()
var save: Button
var restore: Button
var active: Button


func _init() -> void:
	kit = Surface.fixed
	em = 20
	custom_minimum_size.y = 92
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_mode = FOCUS_NONE
	summary.name = "Summary"
	summary.hide()
	add_child(summary)


func add_action(node_name: String, action_callback: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	Surface.caption(button, "")
	button.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	button.pressed.connect(action_callback)
	button.focus_entered.connect(queue_redraw)
	button.focus_exited.connect(queue_redraw)
	button.mouse_entered.connect(queue_redraw)
	button.mouse_exited.connect(queue_redraw)
	add_child(button)
	return button


func hot() -> bool:
	return active != null and not active.disabled and active.has_focus()


func display(mark: String, saving: bool, line: String, failed: bool) -> void:
	if save != null:
		save.visible = saving
	restore.visible = not saving
	active = save if saving else restore
	active.tooltip_text = summary.tooltip_text
	var parts := summary.text.split("\n", true, 1)
	if failed:
		unreadable(mark, summary.tooltip_text.split("\n")[-1].left(40))
	else:
		var verb := "불러오기" if not saving else ("저장" if parts.size() == 1 else "덮어쓰기")
		var date := parts[1] if parts.size() > 1 else ""
		var place := _fit(parts[0], kit.voice, 18, 210)
		var preview := _fit(line, kit.default_font, T.DETAIL, 465)
		present(mark, place, date, preview, "" if active.disabled else verb)
	active.accessibility_name = accessibility_name


func _fit(value: String, font: Font, px: int, limit: int) -> String:
	var words := value.left(80).replace("\n", " ")
	if words.length() == value.length() and width_of(words, px, font) <= limit:
		return words
	while not words.is_empty() and width_of(words + "…", px, font) > limit:
		words = words.left(-1)
	return words + "…"


# 목록에 표시할 마지막 말만 읽는다. 실제 복원은 기존 검증과 승인 경로를 거친다.
func read_line(directory: String, slot: int) -> String:
	const Store = preload("res://dialogue/slots.gd")
	var file := Store._open_slot(Store._path(directory, slot))
	if file == null:
		return ""
	var json := JSON.new()
	var data := Store._read_slot_text(file)
	if not data.has("text") or json.parse(data.text) != OK or not json.data is Dictionary:
		return ""
	var point: Variant = json.data.get("current")
	if not point is Dictionary:
		return ""
	return excerpt_of(point)


func excerpt_of(point: Dictionary) -> String:
	if point.get("event") is Dictionary and point.event.get("op") == "선택":
		return "대답을 고르는 중"
	var entries: Variant = point.get("backlog")
	if not entries is Array or entries.is_empty():
		return ""
	var line: Variant = entries.back()
	if (
		not line is Dictionary
		or not line.get("text_key") is String
		or not line.get("substitutions") is Dictionary
	):
		return ""
	var words := preload("res://dialogue/format.gd").render(tr(line.text_key), line.substitutions)
	return words.replace("\n", " ")

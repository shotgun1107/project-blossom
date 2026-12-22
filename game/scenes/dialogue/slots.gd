extends Window

signal save_requested(slot: int)
signal load_requested(slot: int)

const SlotRestore = preload("res://scenes/dialogue/slot_restore.gd")
const SlotStore = preload("res://dialogue/slots.gd")
const Tokens = preload("res://scenes/common/blossom_theme.gd")
const SlotPrompt = preload("res://scenes/dialogue/slot_prompt.gd")
const Surface = preload("res://scenes/dialogue/archive_surface.gd")
const Tabs = preload("res://scenes/common/kit/tabs.gd")
const Record = preload("res://scenes/dialogue/record.gd")
const COUNT := 6
const KST_OFFSET := 9 * 60 * 60

var save_directory := ""
var fingerprints: Dictionary[int, String] = {}
var _message := Label.new()
var _save_buttons: Array[Button] = []
var _loads: Dictionary[int, Button] = {}
var _summaries: Dictionary[int, Label] = {}
var _special_load_allowed := true
var _resume_focus: Button
var _close: Button
var _tabs := Tabs.new()
var _switch: Button
var _quick: Button
var _saving := false
var _enabled := false
var _failures: Dictionary[int, bool] = {}
var _rows: Dictionary[int, Record] = {}


func _ready() -> void:
	theme = preload("res://scenes/common/blossom_theme.tres")
	borderless = true
	transparent = true
	transparent_bg = true
	var margin := PanelContainer.new()
	margin.name = "Margin"
	add_child(margin)
	var layout := VBoxContainer.new()
	layout.name = "Layout"
	layout.add_theme_constant_override("separation", 7)
	margin.add_child(layout)
	_close = _add_button(layout, "Close", "돌아가기", hide)
	Surface.style(margin, 538, "", _close)
	_tabs.name = "Pages"
	_tabs.kit = Surface.fixed
	layout.add_child(_tabs)
	for label in ["01 – 03", "04 – 06", "자동 · 빠른"]:
		var tab := _tabs.add_tab(label)
		tab.em = 19
		tab.kit = Surface.fixed
	_tabs.selected.connect(_show_page)
	for slot in range(1, COUNT + 1):
		_add_slot(layout, slot, "Slot%d" % slot, true)
	_add_slot(layout, SlotStore.AUTO, "Auto", false)
	_add_slot(layout, SlotStore.QUICK, "Quick", false)
	_message.name = "Message"
	_message.theme_type_variation = &"Hint"
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_message.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	layout.add_child(_message)
	var footer := HBoxContainer.new()
	footer.name = "Actions"
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 24)
	layout.add_child(footer)
	_quick = _add_button(footer, "QuickSave", "빠른 저장", save_requested.emit.bind(SlotStore.QUICK))
	_switch = _add_button(footer, "Switch", "저장", _change_mode)
	close_requested.connect(hide)
	visibility_changed.connect(_screen)
	if get_parent().has_node("Dialogue"):
		var confirm := $"../Confirm" as Window
		confirm.about_to_popup.connect(_present.bind(confirm))


func _present(confirm: Window) -> void:
	SlotPrompt.present(confirm, self)


func _screen() -> void:
	for path in ["../Menu", "../Title"] if save_directory.is_empty() else ["../Dialogue"]:
		var node := get_node_or_null(path) as CanvasItem
		if node:
			node.modulate.a = 0 if visible else 1


func _input(event: InputEvent) -> void:
	if not visible or get_last_exclusive_window() != self or not event.is_pressed():
		return
	if event is InputEventKey and event.keycode in [KEY_S, KEY_L] and not save_directory.is_empty():
		set_input_as_handled()
		if (event.keycode == KEY_S) != _saving and not _switch.disabled:
			_change_mode()
	elif (
		event.is_action_pressed(&"ui_cancel")
		or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT)
	):
		set_input_as_handled()
		hide()
	elif (
		event is InputEventKey
		and event.keycode in [KEY_LEFT, KEY_RIGHT]
		and not gui_get_focus_owner() is Tabs.Tab
	):
		set_input_as_handled()
		var step := -1 if event.keycode == KEY_LEFT else 1
		_select(posmod(_tabs.current + step, 2 if _tabs.tabs[2].disabled else 3))


func open(saving := false) -> void:
	show_message("")
	_refresh_rows()
	_saving = saving and not save_directory.is_empty()
	popup(Rect2i(Vector2i.ZERO, get_parent().get_viewport().get_visible_rect().size))
	var target := _resume_focus
	if not _saving and target == null:
		for button in _loads.values():
			if not button.disabled:
				target = button
				break
	var slot: int = _loads.find_key(target) if target != null else 1
	_select(0 if _saving else _page(slot))
	if target != null and not _saving:
		target.grab_focus()


func _change_mode() -> void:
	show_message("")
	_saving = not _saving
	_select(_tabs.current if _tabs.current < 2 else 0)


func _page(slot: int) -> int:
	return 2 if slot < 0 else (1 if slot > 3 else 0)


func _select(page: int) -> void:
	_tabs.tabs[2].disabled = _saving or not _special_load_allowed
	if _tabs.current == page:
		_show_page(page)
	else:
		_tabs.select(page)
	for row in _rows.values():
		if row.visible and not row.active.disabled:
			row.active.grab_focus()
			return
	_tabs.tabs[page].grab_focus()


func _show_page(page: int) -> void:
	title = "저장" if _saving else "불러오기"
	$Margin.queue_redraw()
	_tabs.tabs[2].visible = not _tabs.tabs[2].disabled
	_switch.visible = not save_directory.is_empty()
	_switch.text = "불러오기" if _saving else "저장"
	_quick.visible = _saving and _special_load_allowed
	_switch.disabled = not _enabled and not _saving
	for slot in _rows:
		var row := _rows[slot]
		row.visible = _page(slot) == page
		if row.visible:
			row.divider = slot not in [1, 4, SlotStore.AUTO]
			var mark := "%02d" % slot if slot > 0 else ("자동" if slot == SlotStore.AUTO else "빠른")
			row.display(mark, _saving, row.excerpt, _failures[slot])


func has_resumable_slot() -> bool:
	_refresh_rows()
	return _resume_focus != null


func resume_latest() -> void:
	if has_resumable_slot():
		_resume_focus.pressed.emit()
	else:
		open()


func show_message(text: String) -> void:
	_message.text = text


func report_save(text: String) -> void:
	show_message(text)
	if visible:
		_refresh_rows()


func describe(slot: int) -> String:
	var summary := SlotStore.summarize_slot(_directory(), slot)
	return "%s · %s" % [SlotStore.slot_label(slot), _summary_text(summary).replace("\n", " · ")]


func _directory() -> String:
	if not save_directory.is_empty():
		return save_directory
	# 타이틀의 공용 슬롯 창은 이어하기와 같은 데이터 디렉터리를 읽는다.
	var title_directory: Variant = get_parent().get("data_directory")
	return title_directory.path_join("saves") if title_directory is String else ""


func preview_store() -> SlotStore:
	var view := get_parent()
	if save_directory.is_empty() or view._slot_store == null:
		return null
	return SlotStore.new(_directory(), view._program, view._slot_store._script_hash)


func _refresh_rows() -> void:
	var directory := _directory()
	var program_path: Variant = (
		get_parent().get("program_path") if save_directory.is_empty() else null
	)
	# 목록 미리보기에서 실제 승인용 저장소의 복귀점 캐시를 바꾸지 않는다.
	var view := get_parent()
	var preview := preview_store()
	var latest: Array[int] = []
	var latest_time := 0
	var redirect_focus := false
	var first_error := ""
	_resume_focus = null
	for slot in _loads:
		var summary := SlotStore.summarize_slot(directory, slot)
		if slot > 0 and preview != null:
			fingerprints[slot] = SlotPrompt.fingerprint_of(directory, slot)
		var load_button := _loads[slot]
		var unavailable := slot < 0 and not _special_load_allowed
		var text := _summary_text(summary)
		if unavailable and not summary.is_empty():
			if slot == SlotStore.QUICK and not summary.has("error"):
				text += " · 창을 닫고 F9"
			else:
				text += " · 현재 불러오기 불가"
		var disabled := summary.is_empty() or unavailable
		var reason := ""
		var row := _rows[slot]
		row.excerpt = ""
		if not summary.is_empty() and (program_path is String or preview != null):
			var checked := (
				SlotRestore.read_start(program_path, directory, slot)
				if program_path is String
				else SlotRestore.load_resume(preview, view._program, slot, view._clues)
			)
			reason = checked.get("error", "")
			if reason.is_empty():
				row.excerpt = row.excerpt_of(checked.history.current)
			if summary.has("error") and reason.is_empty():
				reason = "%s · %s" % [SlotStore.slot_label(slot), text]
			disabled = unavailable or not reason.is_empty()
			if not reason.is_empty():
				if not summary.has("error"):
					text += " · 불러오기 불가"
				if first_error.is_empty():
					first_error = reason
			elif program_path is String:
				if _resume_focus == null:
					_resume_focus = load_button
				var modified: int = summary["modified"]
				if modified > latest_time:
					latest_time = modified
					latest.clear()
				if modified > 0 and modified == latest_time:
					latest.append(slot)
		_failures[slot] = summary.has("error") or not reason.is_empty()
		if slot > 0:
			_rows[slot].save.disabled = not _enabled or _failures[slot]
		_summaries[slot].text = text
		_summaries[slot].tooltip_text = text if reason.is_empty() else "%s\n%s" % [text, reason]
		redirect_focus = redirect_focus or (disabled and load_button.has_focus())
		load_button.disabled = disabled
		load_button.focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
	if not latest.is_empty():
		# 같은 초에 저장된 행은 모두 표시하고 목록에서 먼저 나오는 행에 초점을 둔다.
		_resume_focus = _loads[latest[0]]
		for slot in latest:
			var label := _summaries[slot]
			label.text += " · 최신 저장"
			label.tooltip_text = label.text
	if program_path is String and _resume_focus == null and not first_error.is_empty():
		show_message(first_error)
	if visible:
		_show_page(_tabs.current)
	if redirect_focus:
		_focus_load_or_close()


func _summary_text(summary: Dictionary) -> String:
	if summary.is_empty():
		return "비어 있음"
	if summary.has("error"):
		return "저장 정보를 읽을 수 없음"
	var modified: int = summary["modified"]
	var time := "저장 시각 확인 불가"
	if modified > 0:
		time = Time.get_datetime_string_from_unix_time(modified + KST_OFFSET, true) + " KST"
	return "%s\n%s" % [Surface.section_title(summary["scene"]), time]


func _focus_load_or_close() -> void:
	# 연속으로 Enter를 눌러도 새 저장이나 덮어쓰기를 시작하지 않는다.
	if _resume_focus != null and _resume_focus.is_visible_in_tree():
		_resume_focus.grab_focus()
		return
	if not save_directory.is_empty():
		for button in _loads.values():
			if not button.disabled and button.is_visible_in_tree():
				button.grab_focus()
				return
	_close.grab_focus()


func set_save_enabled(enabled: bool) -> void:
	_enabled = enabled
	_quick.disabled = not enabled
	_switch.disabled = not enabled and not _saving
	for button in _save_buttons:
		button.disabled = not enabled or _failures.get(_save_buttons.find(button) + 1, false)
		# 확인 창이 열려 있는 사이 저장이 막혀도 복귀 요청은 받을 수 있게 둔다.
		button.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_CLICK
		if button.has_focus():
			_redirect_disabled_save(button)


func _redirect_disabled_save(button: Button) -> void:
	if button.disabled:
		var load_button: Button = button.get_node("../Load")
		if load_button.disabled or not load_button.is_visible_in_tree():
			_focus_load_or_close()
		else:
			load_button.grab_focus()


func set_special_load_allowed(allowed: bool) -> void:
	if _special_load_allowed != allowed:
		_special_load_allowed = allowed
		if visible:
			_select(0 if not allowed and _tabs.current == 2 else _tabs.current)
			_refresh_rows()


func _add_slot(layout: Control, slot: int, node_name: String, can_save: bool) -> void:
	var row := Record.new()
	row.name = node_name
	layout.add_child(row)
	_rows[slot] = row
	_summaries[slot] = row.summary
	if can_save:
		row.save = row.add_action("Save", save_requested.emit.bind(slot))
		row.save.focus_entered.connect(_redirect_disabled_save.bind(row.save))
		_save_buttons.append(row.save)
	row.restore = row.add_action("Load", _request_load.bind(slot))
	_loads[slot] = row.restore


func _request_load(slot: int) -> void:
	if not _loads[slot].disabled:
		load_requested.emit(slot)
	elif _failures.get(slot, false) and not save_directory.is_empty():
		show_message(_summaries[slot].tooltip_text)


func _add_button(parent: Control, node_name: String, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	Surface.caption(button, caption)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

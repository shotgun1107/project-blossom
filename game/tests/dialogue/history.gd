extends SceneTree

const SlotStore = preload("res://dialogue/slots.gd")
const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const Part = preload("res://scenes/dialogue/part.gd")
const FIXTURE := "res://tests/dialogue/fixtures/history/program.json"


class Reply:
	signal sent(index: int)


class Probe:
	extends Part
	var requests: Array[Reply] = []
	var effects := 0

	func run_options(_options: Array) -> int:
		var reply := Reply.new()
		requests.append(reply)
		var index: int = await reply.sent
		return index

	func run_stage(change: Dictionary) -> void:
		if change["op"] == "효과음":
			effects += 1


var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var program: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	if _check(program is Dictionary, "되감기 시험 대본을 읽을 수 있다"):
		await _branches(program)
		await _log_input(program)
		await _long_speaker(program)
	await _backlog_position()
	await _limit()
	await create_timer(0.3).timeout
	if _failures == 0:
		print("대사 이력 검사 통과")
	quit(0 if _failures == 0 else 1)


func _branches(program: Dictionary) -> void:
	var locale := TranslationServer.get_locale()
	var ko := _install_translation("ko", "가", "점수 {score}")
	var en := _install_translation("en", "A", "Score {score}")
	TranslationServer.set_locale("ko")
	await process_frame
	var view := _new_view()
	var probe := Probe.new()
	view.add_child(probe)
	view.parts.append(probe)
	var panel: Control = view.get_node("Dialogue")
	var stage: Control = view.get_node("Stage")
	var advance: Button = panel.get_node("Line/Margin/Text/Advance")
	var body: Label = panel.get_node("Line/Margin/Text/Body")
	var rewind: Button = view.get_node("HistoryControls/Rewind")
	panel.instant_text = true
	view.play(program)
	_check(body.text == "점수 1" and rewind.disabled, "첫 대기점에는 이전 이력이 없다")
	advance.pressed.emit()
	var first_stage: Dictionary = stage.snapshot()
	var first_layout := _layout(stage)
	var first_color: Color = stage.get_node("Backdrop").color
	var current: Dictionary = view._history.current
	_check(current["cursor"] == {"scene": "시작", "index": 6}, "선택 명령의 커서를 보관한다")
	_check(current["event"]["options"] == ["first", "second"], "보이는 선택지 키를 보관한다")
	_choice(view, 0).pressed.emit()
	await process_frame
	advance.pressed.emit()
	var stale_button := _choice(view, 0)
	var stale_reply := probe.requests.back() as Reply
	_check(view._history.current["state"]["점수"] == 2, "첫 번째 선택의 상태 변경을 적용한다")
	_check(stage.snapshot()["order"] == ["나", "가"], "우회 경로에서 등장 순서가 바뀐다")
	panel.instant_text = false
	rewind.pressed.emit()
	advance.pressed.emit()
	_check(
		body.is_visible_in_tree() and body.visible_characters == -1,
		"되감은 대사는 펼쳐서 그리고 같은 프레임의 입력은 무시한다"
	)
	rewind.pressed.emit()
	stale_reply.sent.emit(0)
	stale_button.pressed.emit()
	_check(
		view.status.text.is_empty() and _choice(view, 1) != null,
		"취소한 대기점의 응답과 버튼은 복원된 선택을 진행시키지 못한다"
	)
	_check(view._history.current["state"] == current["state"], "선택 전의 전체 상태를 복원한다")
	_check(
		stage.snapshot() == first_stage and _layout(stage) == first_layout, "표정과 등장 순서, 실제 위치를 복원한다"
	)
	_check(stage.get_node("Backdrop").color == first_color, "배경을 복원한다")
	_check(stage.get_node("Music").playing, "복원된 음악을 재생한다")
	_check(
		probe.effects == 1 and stage.get_node("Sound").get_child_count() == 0, "되감기는 효과음을 재생하지 않는다"
	)

	TranslationServer.set_locale("en")
	var backlog: Button = view.get_node("HistoryControls/OpenBacklog")
	var focused_choice := _choice(view, 1)
	focused_choice.grab_focus()
	backlog.pressed.emit()
	var entries: VBoxContainer = view.get_node("Backlog/Layout/Scroll/Entries")
	var rows := entries.get_children().filter(func(node: Node) -> bool: return node is BaseButton)
	_check(
		rows.map(func(row: BaseButton) -> String: return row.text) == ["구간 · 시작", "A\nScore 1"],
		"되감기 이후 대사·선택을 버리고 열 때 화자와 대사를 번역한다"
	)
	_choice(view, 0).pressed.emit()
	_check(view._history.current == current, "백로그를 보는 중에는 뒤의 선택지가 반응하지 않는다")
	view.get_node("Backlog/Layout/Close").pressed.emit()
	_check(focused_choice.has_focus(), "백로그를 닫으면 같은 선택지로 돌아간다")

	panel.instant_text = true
	_choice(view, 0).pressed.emit()
	await process_frame
	advance.pressed.emit()
	_choice(view, 0).pressed.emit()
	_check(
		view.status.text == "엔딩" and view._history.current["event"]["값"] == "우회", "첫 선택지의 엔딩에 도착한다"
	)
	for _index in range(3):
		_check(view.rewind(), "엔딩과 지나간 대기점에서 되감을 수 있다")
	_choice(view, 1).pressed.emit()
	_check(
		view.status.text == "엔딩" and view._history.current["event"]["값"] == "직행",
		"선택 직전으로 되감고 다른 엔딩에 도착한다"
	)
	for request in probe.requests:
		request.sent.emit(-1)
	await _legacy_backlog(view, program, current)
	view.queue_free()
	TranslationServer.set_locale(locale)
	TranslationServer.remove_translation(ko)
	TranslationServer.remove_translation(en)


func _legacy_backlog(view: View, program: Dictionary, point: Dictionary) -> void:
	var saved_point := point.duplicate(true)
	for key in ["backlog_marks", "current_checkpoint", "checkpoint_refs"]:
		saved_point.erase(key)
	# 이력 시험 대본은 무대 자원을 선언하지 않는다.
	saved_point["stage"]["background"] = ""
	saved_point["stage"]["music"] = ""
	var script_hash := FileAccess.get_sha256(FIXTURE)
	var slot := {
		"save_version": 1, "script_hash": script_hash, "current": saved_point, "history": []
	}
	var store := SlotStore.new("", program, script_hash)
	var loaded := store.begin_validation().read(JSON.stringify(slot), SlotStore.RESUME)
	if not _check(not loaded.has("error"), "구판 슬롯을 읽는다: " + loaded.get("error", "")):
		return
	view._apply_loaded_slot(loaded)
	view._open_backlog()
	await process_frame
	await process_frame
	var scroll: ScrollContainer = view.get_node("Backlog/Layout/Scroll")
	var entries: VBoxContainer = scroll.get_node("Entries")
	_check(
		(
			scroll.is_visible_in_tree()
			and scroll.scroll_vertical == 0
			and entries.get_child_count() == 1
			and entries.get_child(0).text == "A\nScore 1"
		),
		"구간 표시가 없는 짧은 옛 슬롯에서도 대사를 바로 읽는다"
	)
	view._close_backlog()


func _backlog_position() -> void:
	var view := _new_view()
	var backlog: Control = view.get_node("Backlog")
	var scroll: ScrollContainer = backlog.get_node("Layout/Scroll")
	var entries: VBoxContainer = scroll.get_node("Entries")
	var lines: Array[Dictionary] = []
	for index in range(16):
		lines.append({"text_key": "기록 %d" % index, "name_key": "", "substitutions": {}})
	var latest := "수문에 걸린 작은 손잡이 아래로 왼쪽 화살표가 보인다. ".repeat(5)
	lines.append({"text_key": latest, "name_key": "", "substitutions": {}})
	view._history.current = {
		"backlog": lines,
		"backlog_marks":
		[
			{"row": "0", "kind": "choice", "text": "첫 선택"},
			{"row": str(lines.size()), "kind": "section", "text": "시연수문앞"},
		],
	}
	view._open_backlog()
	await process_frame
	await process_frame
	var first_choice: BaseButton = entries.get_child(0)
	var last_line: BaseButton = entries.get_child(-3)
	var last_section: BaseButton = entries.get_child(-1)
	_check(
		(
			scroll.scroll_vertical > 0
			and scroll.get_global_rect().encloses(last_line.get_global_rect())
			and scroll.get_global_rect().encloses(last_section.get_global_rect())
			and last_line.text == latest
			and last_section.text == "구간 · 수문 앞"
		),
		"긴 최신 문장과 그 뒤의 마지막 구간이 처음부터 보인다"
	)
	var up := InputEventKey.new()
	up.keycode = KEY_UP
	up.pressed = true
	for _index in range(30):
		root.push_input(up)
	await process_frame
	_check(
		(
			scroll.scroll_vertical == 0
			and scroll.get_global_rect().encloses(first_choice.get_global_rect())
			and first_choice.text == "고른 선택 · 첫 선택"
		),
		"위 키로 첫 선택을 다시 읽을 수 있다"
	)
	view._close_backlog(false)
	view._open_backlog()
	await process_frame
	await process_frame
	_check(scroll.scroll_vertical > 0, "위로 올려 읽은 뒤 다시 열어도 최신 기록부터 보인다")
	view.queue_free()
	await process_frame


func _limit() -> void:
	var commands: Array[Dictionary] = []
	for index in range(131):
		commands.append({"op": "대사", "인물": null, "글": "line_%d" % index})
	commands.append({"op": "엔딩", "값": "이력"})
	var view := _new_view()
	var panel: Part = view.get_node("Dialogue")
	view.parts.erase(panel)
	var program := {"entry": "시작", "variables": {}, "characters": {}, "scenes": {"시작": commands}}
	view.play(program)
	var history := view._history
	_check(
		(
			view.status.text == "엔딩"
			and view._history.current["event"]["값"] == "이력"
			and history.previous.size() == 128
		),
		"이전 대기점을 최대 128개만 보관한다"
	)
	var backlog: Array = history.current["backlog"]
	_check(
		backlog.size() == 128 and backlog.front()["text_key"] == "line_3", "가장 오래된 대사를 백로그에서 먼저 버린다"
	)
	_check(backlog.back()["text_key"] == "line_130", "백로그의 최신 대사를 보관한다")
	view.parts.append(panel)
	for expected in range(130, 2, -1):
		if not _check(
			view.rewind() and history.current["cursor"]["index"] == expected,
			"이전 128개 대기점만 역순으로 복원한다"
		):
			break
	_check(not view.rewind(), "한도보다 오래된 대기점은 이미 버렸다")
	view.queue_free()
	await process_frame


func _install_translation(locale: String, name: String, text: String) -> Translation:
	var translation := Translation.new()
	translation.locale = locale
	translation.add_message("history_actor_a", name)
	translation.add_message("history_intro", text)
	TranslationServer.add_translation(translation)
	return translation


func _new_view() -> View:
	var view := ViewScene.instantiate() as View
	view.autostart = false
	root.add_child(view)
	return view


func _choice(view: View, index: int) -> Button:
	var margin: MarginContainer = view.get_node("Dialogue/Options/Margin")
	if margin.get_child_count() == 0 or margin.get_child(0).get_child_count() <= index:
		return null
	return margin.get_child(0).get_child(index) as Button


func _layout(stage: Control) -> Array:
	var result: Array = []
	for node in stage.get_children():
		if node is Label and node.name != &"StageLabel" and node.visible:
			result.append(node.get_rect().get_center().x)
	return result


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await process_frame


func _log_input(program: Dictionary) -> void:
	var view := _new_view()
	var panel: Control = view.get_node("Dialogue")
	panel.instant_text = true
	view.play(program)
	var first := view._history.current
	await _key(KEY_ENTER)
	var choice := view._history.current
	await _key(KEY_ENTER)
	var line := view._history.current
	await _key(KEY_J)
	_check(view.get_node("Backlog").visible and not view.get_node("Board").visible, "J로 대사 기록만 연다")
	await _key(KEY_ESCAPE)
	_check(not view.get_node("Backlog").visible and view._history.current == line, "같은 대사 복귀")
	var open: Button = panel.get_node("QuickControls/Backlog")
	open.grab_focus()
	await _key(KEY_ENTER)
	await _key(KEY_UP)
	var selected := root.gui_get_focus_owner()
	if not _check(selected != null and "first" in selected.text, "이전 행은 실제로 선택한 답이다"):
		view.queue_free()
		return
	await _key(KEY_ENTER)
	await _key(KEY_ESCAPE)
	_check(selected.has_focus() and view._history.current == line, "취소하면 답으로 돌아가고 이력을 보존한다")
	await _key(KEY_UP)
	await _key(KEY_ENTER)
	await _key(KEY_RIGHT)
	await _key(KEY_ENTER)
	_check(view._history.current == first and panel.visible, "확인하면 선택 전 첫 대사까지 되감는다")
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	await _key(KEY_PAGEUP)
	_check(view._history.current == choice, "Page Up은 한 대기점만 되감는다")
	view.queue_free()


func _long_speaker(program: Dictionary) -> void:
	var locale := TranslationServer.get_locale()
	var speaker := "야간 기록 보관소 담당자"
	var translation := _install_translation("ko", speaker, "네.")
	TranslationServer.set_locale("ko")
	var view := _new_view()
	view.play(program)
	view._open_backlog()
	var row := view.get_node("Backlog/Layout/Scroll/Entries").get_child(-1)
	var original: bool = row.kit.right
	for right in [false, true]:
		row.kit.right = right
		await process_frame
		await process_frame
		var name_column: TextParagraph = row._speaker_paragraph()
		_check(row.speaker == speaker and row.words == "네.", "긴 번역 이름과 짧은 본문을 읽는다")
		_check(name_column.get_line_count() > 1, "긴 이름을 화자 열 안에서 줄바꿈한다")
		for i in name_column.get_line_count():
			_check(row.SPEAKER_X + name_column.get_line_size(i).x < row.BODY_X, "화자와 본문이 겹치지 않는다")
		_check(row.size.y >= name_column.get_size().y + 32, "화자 문단 높이와 위아래 여백을 확보한다")
	row.kit.right = original
	view.queue_free()
	TranslationServer.set_locale(locale)
	TranslationServer.remove_translation(translation)

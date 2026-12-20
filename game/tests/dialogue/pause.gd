extends SceneTree

const Scene = preload("res://scenes/title/title.tscn")

var _title := Scene.instantiate()
var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(10).timeout.connect(quit.bind(2))
	_title.program_path = "res://tests/dialogue/fixtures/slots/program.json"
	_title.data_directory = "user://pause-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.size = Vector2i(960, 540)
	root.gui_embed_subwindows = true
	await process_frame
	root.add_child(_title)
	await process_frame
	_click(_title.get_node("Menu/Buttons/NewGame"))
	var view := _title.get_node("DialogueView")
	await process_frame
	var panel: Control = view.get_node("Dialogue")
	var menu: Control = view.get_node("HistoryControls")
	var count: int = panel._body.visible_characters
	_click(panel._body, MOUSE_BUTTON_RIGHT)
	panel._process(2)
	_check(menu.visible and panel._body.visible_characters == count, "오른쪽 클릭으로 출력 정지")
	_click(menu.get_node("Resume"), MOUSE_BUTTON_RIGHT)
	_check(not menu.visible and panel._body.visible_characters == count, "취소로 대사를 넘기지 않는다")
	_click(panel._body)
	await process_frame
	_click(panel._body)
	await process_frame
	var choice := root.gui_get_focus_owner()
	_click(choice, MOUSE_BUTTON_RIGHT)
	_check(menu.visible and menu.get_node("Resume").has_focus(), "선택지 위에서 메뉴 열기")
	_click(menu.get_node("Write"))
	var slots: Window = view.get_node("Slots")
	_check(slots.visible and slots._saving and not menu.visible, "저장 화면 열기")
	_click(slots.get_node("Margin/Layout/Slot1/Save"), MOUSE_BUTTON_RIGHT)
	_check(menu.visible and menu.get_node("Write").has_focus(), "출발한 저장 메뉴로 복귀")
	_click(menu.get_node("OpenSlots"))
	_check(slots.visible and not slots._saving and not menu.visible, "불러오기 화면 열기")
	_click(slots.get_node("Margin/Layout/Auto/Load"), MOUSE_BUTTON_RIGHT)
	_check(menu.visible and menu.get_node("OpenSlots").has_focus(), "출발한 불러오기 메뉴로 복귀")
	_click(menu.get_node("Resume"))
	_check(choice.has_focus() and panel._options.visible, "읽기를 계속하면 같은 선택에 머문다")
	_click(panel.get_node("QuickControls/Menu"))
	_click(menu.get_node("ReturnToTitle"))
	await process_frame
	var confirm: Window = view._confirm
	# 헤드리스에서는 내장 창이 1×1이므로 실제 확인 창 크기로 배치한다.
	confirm.size = view._confirm.Tokens.CONFIRM_SIZE
	await process_frame
	_check(confirm.visible, "복귀 확인")
	_click(confirm.get_node("Layout/Buttons/Yes"))
	await process_frame
	await process_frame
	var resume: Button = _title.get_node("Menu/Buttons/Resume")
	_check(resume.has_focus(), "자동 저장 뒤 첫 항목은 이어하기")
	_click(resume)
	await process_frame
	view = _title.get_node("DialogueView")
	panel = view.get_node("Dialogue")
	_check(panel._options.visible, "이어하기로 동일한 선택지를 복원한다")
	menu = view.get_node("HistoryControls")
	var logbook: Control = view.get_node("Backlog")
	for previous: bool in [false, true]:
		_click(panel._choices.get_child(0))
		await process_frame
		_check(view._history.current.cursor.scene == "우회", "복원한 선택지에서 답을 고른다")
		_click(panel._body, MOUSE_BUTTON_RIGHT)
		_click(menu.get_node("OpenBacklog"))
		await process_frame
		if previous:
			for row in logbook._entries.get_children():
				if row is BaseButton and row.text == "고른 선택 · first":
					_click(row)
					break
			for frame in 3:
				await process_frame
			var cancel := root.get_last_exclusive_window().gui_get_focus_owner()
			_click(cancel.get_parent().get_child(1))
		else:
			_click(logbook._step)
		await process_frame
		_check(
			not menu.visible and not logbook.visible and not panel.playback_blocked, "되감기는 메뉴를 닫는다"
		)
		_check(panel._options.visible and panel._choices.get_child(0).has_focus(), "답으로 초점 복귀")
	_click(panel._choices.get_child(1))
	await process_frame
	_check(view.status.text == "엔딩 · 직행", "마우스만으로 재개 후 끝까지 진행한다")
	_title.queue_free()
	await create_timer(.3).timeout
	quit(1 if _failed else 0)


func _click(target: Control, index := MOUSE_BUTTON_LEFT) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = target.get_global_rect().get_center()
		event.global_position = event.position
		event.button_index = index
		event.pressed = down
		if target.get_window() != root:
			event.position += Vector2(target.get_window().position)
			event.global_position = event.position
		root.push_input(event, true)


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		_failed = true

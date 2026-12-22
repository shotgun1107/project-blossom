extends SceneTree

const Scene = preload("res://scenes/title/title.tscn")
const Board = preload("res://dialogue/board.gd")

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
	_locked_board(view, panel)
	_quick_controls(panel, menu)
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
	_check(
		view.status.text == "엔딩" and view._history.current["event"]["값"] == "직행",
		"마우스만으로 재개 후 끝까지 진행한다"
	)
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


# 숨은 보드 버튼은 초점 순서에서도 빠진다. 확인한 뒤 자료를 하나 얻어 다섯 명령을 모두 켠다.
func _locked_board(view: Control, panel: Control) -> void:
	var opener: Button = panel.get_node("QuickControls/OpenBoard")
	var backlog: Button = panel.get_node("QuickControls/Backlog")
	var last: Button = panel.get_node("QuickControls/Menu")
	_check(not opener.visible, "자료를 얻기 전에는 보드 버튼이 없다")
	_tap_pad(JOY_BUTTON_DPAD_DOWN)
	_check(backlog.has_focus(), "잠긴 보드를 건너 기록으로")
	_tap_pad(JOY_BUTTON_DPAD_LEFT)
	_check(last.has_focus(), "기록에서 메뉴로 순환")
	_tap_pad(JOY_BUTTON_DPAD_RIGHT)
	_tap_pad(JOY_BUTTON_DPAD_UP)
	_key(KEY_TAB)
	_check(backlog.has_focus(), "잠긴 보드를 건너 Tab으로 기록까지")
	panel._advance.grab_focus()
	view.board = Board.new({"A": {"이름": "봉투", "관찰": "밀랍", "칸": {}}})
	view.board.acquire("A")
	view._update_history_controls()
	panel.set_playback_available(true)


func _quick_controls(panel: Control, menu: Control) -> void:
	var row: Array[Button] = []
	for bar in ["QuickControls", "PlaybackControls"]:
		for button: Button in panel.get_node(bar).get_children():
			if button.is_visible_in_tree():
				row.append(button)
	row.sort_custom(
		func(a: Button, b: Button) -> bool: return a.global_position.x < b.global_position.x
	)
	var labels := row.map(func(button: Button) -> String: return button.text)
	_check(labels == ["보드", "기록", "자동", "넘기기", "메뉴"], "하단 명령 다섯 개를 순서대로 배치")
	if row.size() != 5:
		return
	var edge := 0.0
	for i in row.size():
		var rect := row[i].get_global_rect()
		_check(rect.position.x >= edge and panel.get_global_rect().encloses(rect), "하단 명령 간격과 경계")
		if i == 2:
			_check(rect.position.x - edge > rect.size.x, "재생과 기록 묶음 분리")
		edge = rect.end.x
		_tap_pad(JOY_BUTTON_DPAD_DOWN if i == 0 else JOY_BUTTON_DPAD_RIGHT)
		_check(row[i].has_focus(), "방향 패드로 " + row[i].text)
	_tap_pad(JOY_BUTTON_DPAD_UP)
	_check(panel._advance.has_focus(), "대사로 돌아온다")
	for i in row.size():
		_key(KEY_TAB)
		_check(row[i].has_focus(), "Tab으로 " + row[i].text)
	_key(KEY_TAB)
	_check(panel._advance.has_focus(), "Tab으로 대사 복귀")
	for i in [3, 2]:
		var key := KEY_K if i == 3 else KEY_A
		_key(key)
		var button := row[i]
		var fill := button.get_theme_stylebox("pressed") as StyleBoxFlat
		_check(
			button.get_draw_mode() == BaseButton.DRAW_PRESSED and fill.bg_color.a == 1, "재생 중 채움"
		)
		_key(key)
		_check(not button.button_pressed, "단축키로 재생 해제")
	_tap_pad(JOY_BUTTON_DPAD_DOWN)
	_tap_pad(JOY_BUTTON_DPAD_LEFT)
	_tap_pad(JOY_BUTTON_A)
	_check(menu.visible and menu.get_node("Resume").has_focus(), "패드로 메뉴 열기")
	_tap_pad(JOY_BUTTON_B)
	_check(panel._advance.has_focus(), "패드 취소 후 대사 복귀")
	_key(KEY_ESCAPE)
	var expected := [
		"계속하기", "저장", "불러오기", "대사 기록", "설정", "타이틀로", "빠른 저장", "빠른 불러오기", "되감기", "게임 종료"
	]
	for item: Button in menu._main + menu._extra:
		_check(
			item.is_visible_in_tree() and item.text == expected.pop_front(), "메뉴 항목 " + item.text
		)
		if not item.disabled:
			_check(item.has_focus(), "메뉴 방향 패드 이동 " + item.text)
			_tap_pad(JOY_BUTTON_DPAD_DOWN)
	_check(expected.is_empty() and menu.get_node("Resume").has_focus(), "메뉴 순환")
	_tap_pad(JOY_BUTTON_A)
	_check(not menu.visible and panel._advance.has_focus(), "패드로 계속하기")
	_pad_return(panel, menu)


func _pad_return(panel: Control, menu: Control) -> void:
	var view := panel.get_parent()
	_tap_pad(JOY_BUTTON_DPAD_DOWN)
	_tap_pad(JOY_BUTTON_A)
	_check(view.get_node("Board/Close").has_focus(), "패드로 보드 열기")
	_tap_pad(JOY_BUTTON_B)
	_check(
		(
			not view.get_node("Board").visible
			and panel.get_node("QuickControls/OpenBoard").has_focus()
		),
		"보드를 닫고 하단으로 복귀"
	)
	_tap_pad(JOY_BUTTON_DPAD_RIGHT)
	_tap_pad(JOY_BUTTON_A)
	_check(view.get_node("Backlog").visible, "패드로 기록 열기")
	_tap_pad(JOY_BUTTON_B)
	_check(not view.get_node("Backlog").visible and panel._advance.has_focus(), "기록을 닫고 대사로 복귀")
	_tap_pad(JOY_BUTTON_DPAD_DOWN)
	_tap_pad(JOY_BUTTON_DPAD_LEFT)
	_tap_pad(JOY_BUTTON_A)
	for page in ["Slots", "Slots", "Backlog", "Settings", "Confirm"]:
		_tap_pad(JOY_BUTTON_DPAD_DOWN)
		var item := root.gui_get_focus_owner()
		_tap_pad(JOY_BUTTON_A)
		var target := view.get_node(page)
		_check(target.visible, "패드로 열기 · " + page)
		_tap_pad(JOY_BUTTON_B, target if target is Window else root)
		_check(not target.visible and menu.visible and item.has_focus(), "메뉴 항목으로 복귀 · " + page)
	_tap_pad(JOY_BUTTON_B)
	_check(panel._advance.has_focus(), "메뉴를 닫고 대사로 복귀")


func _tap_pad(code: JoyButton, viewport: Viewport = root) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = code
		event.pressed = down
		viewport.push_input(event, true)


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)

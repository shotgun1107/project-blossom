extends SceneTree

const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const DialoguePanel = preload("res://scenes/dialogue/panel.gd")
const Board = preload("res://dialogue/board.gd")
const OPEN := "Dialogue/QuickControls/OpenBoard"
const CLOSE := "Board/Close"

var _view: View
var _panel: DialoguePanel
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(960, 540)
	await process_frame
	await _dialogue()
	await _investigation()
	await _windows()
	await create_timer(0.15).timeout
	if _failures == 0:
		print("추리 보드 입력·정지·복원 검사 통과")
	quit(0 if _failures == 0 else 1)


func _start(fixture: String) -> void:
	_view = ViewScene.instantiate()
	_view.autostart = false
	_view.playback_settings.characters_per_second = 10.0
	var args := OS.get_cmdline_user_args()
	var parent := args[0] if not args.is_empty() else "res://../build/tmp"
	_view.slots_path = parent.path_join("board-%d" % OS.get_process_id())
	root.add_child(_view)
	_panel = _view.get_node("Dialogue")
	_view.play_file("res://tests/dialogue/%s" % fixture)
	await process_frame
	_tap(KEY_B)
	_check(not _view._board.visible and not _view.get_node(OPEN).visible, "첫 자료를 얻기 전에는 잠겨 있다")
	_view.board = Board.new({"A": {"이름": "봉투", "관찰": "밀랍", "칸": {}}})
	_view.board.acquire("A")
	_view._update_history_controls()
	_check(not _view._board.visible and _view.get_node(OPEN).visible, "해금해도 저절로 열리지 않는다")


func _dialogue() -> void:
	await _start("fixtures/view/program.json")
	var body := _panel._body
	var cursor: Dictionary = _view._history.current.cursor.duplicate()
	var advance := root.gui_get_focus_owner()
	_panel._process(0.1)
	var count := body.visible_characters
	_check(count > 0 and count < body.get_total_character_count(), "대사가 출력 중이다")
	_key(KEY_B, true)
	_key(KEY_B, true, true)
	_key(KEY_B, false)
	_check(_view.get_node(CLOSE).has_focus(), "B 첫 누름만 받아 보드를 연다")
	for code: Key in [KEY_TAB, KEY_ESCAPE, KEY_F5, KEY_F9]:
		_tap(code)
	_click("Dialogue/PlaybackControls/Skip")
	_click("Dialogue/Line/Margin/Text/Advance")
	await create_timer(0.2).timeout
	_check(
		body.visible_characters == count and _view._history.current.cursor == cursor, "출력과 커서가 멈춘다"
	)
	_check(not _view._skip.button_pressed and not _view._menu.visible, "스킵과 메뉴를 막는다")
	_check(
		(
			not FileAccess.file_exists(_view.slots_path.path_join("quick.json"))
			and _view.get_node("SaveMessage").text.is_empty()
		),
		"F5·F9를 막는다"
	)
	_key(KEY_B, true)
	_key(KEY_B, true, true)
	_key(KEY_B, false)
	_check(advance.has_focus() and body.visible_characters == count, "닫는 B의 반복·해제를 버리고 초점을 복원한다")
	_tap(KEY_F5)
	var quick := _view.slots_path.path_join("quick.json")
	_check(FileAccess.file_exists(quick), "닫은 뒤 새 F5로 저장한다")
	_check(DirAccess.remove_absolute(quick) == OK, "시험 슬롯 정리")
	_check(DirAccess.remove_absolute(_view.slots_path) == OK, "시험 폴더 정리")
	_tap(KEY_ENTER)
	_check(body.visible_characters == -1, "새 Enter로 펼친다")
	await process_frame
	await process_frame
	_view.playback_settings.auto_advance = true
	_view.playback_settings.auto_delay = _panel._visible_time + 1.0
	_panel._process(0.8)
	var elapsed := _panel._visible_time
	_click(OPEN)
	await create_timer(0.3).timeout
	_check(_view.get_node("Board").visible and _panel._visible_time == elapsed, "자동 진행 시간 보존")
	_click(CLOSE)
	_check(advance.has_focus() and _view.playback_settings.auto_advance, "클릭 후 자동 진행과 포커스 복원")
	_panel._process(0.21)
	_check(_panel._choices != null, "자동 진행의 남은 시간만 지나면 선택에 도착한다")
	await process_frame
	var second: Button = _panel._choices.get_child(1)
	second.grab_focus()
	_click(OPEN)
	_tap(KEY_DOWN)
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, true, true)
	_key(KEY_ENTER, false)
	_check(second.has_focus() and _view._wait.is_options, "닫기 Enter가 선택되지 않고 두 번째 초점이 돌아온다")
	_mouse(second, true)
	_tap(KEY_B)
	_tap(KEY_B)
	_mouse(second, false)
	_check(second.has_focus() and _view._wait.is_options, "열기 전부터 누른 클릭을 놓아도 선택되지 않는다")
	_tap(KEY_ENTER)
	_check(_panel._choices.get_child(0).text == "continue", "다음 Enter로 두 번째를 고른다")
	_view.free()


func _investigation() -> void:
	await _start("fixtures/investigation/program.json")
	var call := _view._module_call
	var timer := Timer.new()
	call.scene.add_child(timer)
	timer.start(1.0)
	await process_frame
	var remaining := timer.time_left
	_key(KEY_ENTER, true)
	_check(not call.input_presses.is_empty(), "조사 모듈이 Enter를 누른 상태다")
	_tap(KEY_B)
	await create_timer(0.1).timeout
	_check(timer.time_left == remaining and call.input_presses.is_empty(), "타이머를 멈추고 누름 기록을 비운다")
	_tap(KEY_B)
	_key(KEY_ENTER, true, true)
	_key(KEY_ENTER, false)
	_check(call.can_play() and call.scene.has_focus(), "이전 Enter 해제로 조각이 시작되지 않는다")
	await process_frame
	await process_frame
	_check(timer.time_left < remaining, "모듈 타이머가 이어진다")
	_panel.instant_text = true
	_tap(KEY_ENTER)
	var point := call.line_wait
	_check(point != null and _panel._line_key == "필수첫줄", "새 Enter로 조사 조각을 연다")
	_click(OPEN)
	_check(_view.get_node(CLOSE).has_focus(), "조각 위에 보드를 연다")
	_key(KEY_F5, true)
	_tap(KEY_B)
	_key(KEY_F5, true, true)
	_key(KEY_F5, false)
	_check(_view.get_node("SaveMessage").text.is_empty(), "닫은 뒤 누르고 있던 F5가 전달되지 않는다")
	_check(call.line_wait == point and _panel._advance.has_focus(), "조각 대기와 초점을 복원한다")
	_tap(KEY_ENTER)
	_check(_panel._line_key == "필수끝줄", "다음 입력으로 한 줄만 진행한다")
	_view.free()


func _windows() -> void:
	await _start("fixtures/view/program.json")
	var wait := _view._wait
	_click("Dialogue/QuickControls/Menu")
	var resume: Button = _view.get_node("HistoryControls/Resume")
	_check(resume.has_focus(), "메뉴를 연다")
	_tap(KEY_B)
	_check(_view._board.visible and _view._menu.visible, "메뉴 위에 보드를 연다")
	_tap(KEY_B)
	_check(resume.has_focus() and _view._wait == wait, "메뉴와 대기점을 유지한다")
	_tap(KEY_ESCAPE)
	var slots: Window = _view.get_node("Slots")
	slots.open()
	await _window_round_trip(slots)
	_view.request_quit()
	await _window_round_trip(_view._confirm)
	_view._confirm.hide()
	slots.hide()
	_view._open_settings()
	await _window_round_trip(_view.get_node("Settings"))
	_view.get_node("Settings").hide()

	var sheet := "res://tests/dialogue/fixtures/stage_prop_popup/sheet.tres"
	_view._program.assets["종이"] = {"종류": "소품", "경로": sheet}
	_view._play_popup("종이")
	var point := _view._popup.point
	_tap(KEY_B)
	_check(point != null and _view._board.visible, "소품 팝업 위에 보드를 연다")
	_tap(KEY_ENTER)
	_check(
		_view._popup.point == point and _view.get_node("PropPopup/Close").has_focus(),
		"보드 닫기가 소품으로 새지 않는다"
	)
	_tap(KEY_ENTER)
	_check(_view._popup.point == null, "새 입력으로 소품을 닫는다")
	_view.free()


func _window_round_trip(host: Window) -> void:
	await process_frame
	var origin := host.gui_get_focus_owner()
	_key(KEY_B, true)
	await process_frame
	_check(
		_view._board.visible and host.get_last_exclusive_window() == _view._board.get_viewport(),
		"독점 창 위에 보드를 연다"
	)
	_key(KEY_B, false)
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, true, true)
	_key(KEY_ENTER, false)
	await process_frame
	_check(host.visible and origin.has_focus() and not _view._board.visible, "독점 창의 기존 포커스를 복원한다")


func _key(code: Key, down: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	event.echo = echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)


func _click(path: String) -> void:
	var button: Button = _view.get_node(path)
	_mouse(button, true)
	_mouse(button, false)


func _mouse(button: Button, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = button.get_global_rect().get_center()
	event.global_position = event.position
	event.pressed = down
	root.push_input(event, true)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)

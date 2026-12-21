extends SceneTree

const Scene = preload("res://scenes/title/title.tscn")
const FIRST := ["새로 시작", "설정", "끝내기"]
const AGAIN := ["이어하기", "새로 시작", "불러오기", "설정", "끝내기"]

var _title := Scene.instantiate()
var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(8).timeout.connect(quit.bind(2))
	_title.program_path = "res://tests/dialogue/fixtures/slots/program.json"
	_title.data_directory = "user://opening-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_title)
	await process_frame
	_expect_menu(FIRST)
	_check(
		root.gui_get_focus_owner().get_global_rect().get_center().x > _title.size.x / 2, "기본 오른쪽 정렬"
	)
	var picture: TextureRect = _title.get_node("Backdrop/Picture")
	_check(picture.texture == null, "배경 ID가 없는 대본")
	var gradient := "res://대본/정의/시연/ferry.tres"
	_title._set_backdrop({_title.BACKGROUND_ID: {"경로": gradient}})
	_check(picture.texture == load(gradient), "지정한 배경 ID의 그라데이션")
	_title._set_backdrop({_title.BACKGROUND_ID: {"경로": "res://missing.png"}})
	_check(picture.texture == null, "그림이 없으면 기본색으로 복귀")
	_key(root, KEY_ESCAPE)
	_check(_title._confirm.visible, "타이틀에서 Esc로 종료 확인")
	_key(_title._confirm, KEY_ESCAPE)
	_expect_menu(FIRST)
	_check(not _title._confirm.visible, "취소 입력 한 번에 종료를 다시 묻지 않는다")

	var path: String = _title.data_directory.path_join("saves/1.json")
	_check(DirAccess.make_dir_recursive_absolute(path.get_base_dir()) == OK, "슬롯 경로 준비")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	_title._show_menu()
	await process_frame
	_expect_menu(["새로 시작", "불러오기", "설정", "끝내기"])
	_key(root, KEY_DOWN)
	_key(root, KEY_ENTER)
	var slots: Window = _title.get_node("Slots")
	_check(slots.visible and not slots.get_node("Margin/Layout/Message").text.is_empty(), "손상 이유")
	_key(slots, KEY_ESCAPE)
	_check(_title.get_node("Menu/Buttons/Continue").has_focus(), "불러오기에서 취소한 자리")
	_check(DirAccess.remove_absolute(path) == OK, "손상 시험 파일 정리")

	for right: bool in [false, true]:
		_title._kit.right = right
		_title._show_menu()
		await process_frame
		var first: Button = root.gui_get_focus_owner()
		_check((first.get_global_rect().get_center().x > _title.size.x / 2) == right, "배치 전환")
		_click(first)
		await process_frame
		var view := _title.get_node("DialogueView")
		var cursor: Dictionary = view._history.current.cursor
		_title._return_to_title(view)
		await process_frame
		_expect_menu(AGAIN)
		_click(root.gui_get_focus_owner())
		await process_frame
		view = _title.get_node("DialogueView")
		_check(view._history.current.cursor == cursor, "마우스로 자동 저장 위치 재개")
		_title._return_to_title(view)
		await process_frame
	_title.queue_free()
	await create_timer(.3).timeout
	quit(1 if _failed else 0)


func _expect_menu(expected: Array) -> void:
	var words := []
	for button: Button in _title.get_node("Menu/Buttons").get_children():
		if button.visible:
			words.append(button.text)
	_check(words == expected and root.gui_get_focus_owner().text == expected[0], str(expected))


func _key(window: Window, code: Key) -> void:
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.pressed = down
		window.push_input(key, true)


func _click(button: Control) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		_failed = true

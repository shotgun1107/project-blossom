extends SceneTree

const Title = preload("res://scenes/title/title.gd")
const TitleScene = preload("res://scenes/title/title.tscn")
const View = preload("res://scenes/dialogue/view.gd")
const FIXTURE := "res://tests/dialogue/fixtures/clue_restore/program.json"
const BUTTONS := "Menu/Buttons/"
const SLOTS := "Slots/Margin/Layout/"
const QUESTION := "모든 전역 단서를 초기화할까요?\n세이브 슬롯·읽음 기록·설정은 유지됩니다."
const KNOWN := {"표식": true}
const KEPT_FILES := [
	"saves/1.json", "saves/auto.json", "saves/quick.json", "read.json", "settings.json"
]

# 실제 화면처럼 user://로 표시하고, 시험 파일은 매 실행마다 별도 폴더에 둔다.
var _directory := "user://clue-reset-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var _path := _directory.path_join("clues.json")
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(15.0).timeout.connect(_timeout)
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--after-reset":
		_directory = args[1]
		_check(_continue_with("Slot1", {}), "재시작 뒤 옛 일반 슬롯의 단서가 꺼져 있다")
		_check(_continue_with("Auto", {}), "재시작 뒤 옛 자동 슬롯의 단서가 꺼져 있다")
		if _failures == 0:
			print("Clue reset restart passed")
		quit(0 if _failures == 0 else 1)
		return
	if not _check(DirAccess.make_dir_recursive_absolute(_directory) == OK, "시험 폴더를 만든다"):
		quit(1)
		return
	if await _seed_files():
		var before := _snapshot()
		_check(before.size() == KEPT_FILES.size() + 1, "단서와 별도로 보존할 파일을 준비한다")
		_check(_continue_with("Slot1", KNOWN), "초기화 전 옛 슬롯에는 현재 단서가 적용된다")
		_translated_question()
		_cancel(before)
		_failed_reset(before)
		_confirm_reset(before)
		await _closes_with_both_errors()
	_cleanup(_directory)
	if _failures == 0:
		print("전역 단서 초기화 검사 통과")
	quit(0 if _failures == 0 else 1)


func _seed_files() -> bool:
	var title := _open_title()
	title.get_node(BUTTONS + "OpenSettings").pressed.emit()
	title.get_node("Settings").setting_changed.emit("instant_text", true)
	title.get_node("Settings").close_requested.emit()
	title.get_node(BUTTONS + "NewGame").pressed.emit()
	var view := title.get_node_or_null("DialogueView") as View
	if not _check(view != null, "시험 대본으로 새 게임을 시작한다"):
		title.free()
		return false
	await process_frame
	_check(view.find_child("ClueReset", true, false) == null, "플레이 중에는 초기화 항목이 없다")
	_advance(view)
	view.get_node("HistoryControls/OpenSlots").pressed.emit()
	view.get_node(SLOTS + "Slot1/Save").pressed.emit()
	view.get_node(SLOTS + "Close").pressed.emit()
	view.get_node("Dialogue/QuickControls/Save").pressed.emit()
	var choices: VBoxContainer = view.get_node("Dialogue")._choices
	if not _check(choices != null and choices.get_child_count() == 2, "시험 갈림길에 도착한다"):
		title.free()
		return false
	choices.get_child(0).pressed.emit()
	var frame := Engine.get_process_frames()
	while Engine.get_process_frames() == frame:
		await process_frame
	_advance(view)
	var gained := _check(view._clues == KNOWN and FileAccess.file_exists(_path), "대본에서 단서를 얻는다")
	title.free()
	for relative: String in KEPT_FILES:
		_check(FileAccess.file_exists(_directory.path_join(relative)), "보존 시험 파일: " + relative)
	return gained


func _translated_question() -> void:
	var old_locale := TranslationServer.get_locale()
	var translation := Translation.new()
	translation.locale = "ko"
	translation.add_message(&"confirm.reset_demo_clues", "시험용 초기화 질문")
	translation.add_message(&"confirm.no", "시험용 취소")
	TranslationServer.add_translation(translation)
	TranslationServer.set_locale("ko")
	var title := _open_settings()
	var confirm := _ask_reset(title)
	_check(
		(
			confirm.get_node("Layout/Question").text == "시험용 초기화 질문"
			and confirm.get_node("Layout/Buttons/No").text == "시험용 취소"
		),
		"초기화 질문과 공용 버튼 모두 등록한 글 키를 우선한다"
	)
	_key(confirm, KEY_ENTER)
	title.free()
	TranslationServer.remove_translation(translation)
	TranslationServer.set_locale(old_locale)


func _cancel(before: Dictionary) -> void:
	var title := _open_settings()
	var confirm := _ask_reset(title)
	_check(confirm.get_node("Layout/Question").text == QUESTION, "삭제 범위와 보존 대상을 묻는다")
	_check(confirm.get_node("Layout/Buttons/Yes").text == "초기화", "초기화 동사를 표시한다")
	_check(confirm.get_node("Layout/Buttons/No").text == "취소", "취소 버튼을 표시한다")
	_check(confirm.get_node("Layout/Buttons/No").has_focus(), "기본 포커스는 아니요에 둔다")
	_check(_snapshot() == before, "확인 전에는 모든 파일의 바이트가 같다")
	_key(confirm, KEY_ENTER)
	_check(
		not confirm.visible and title._clue_reset.get_node("Reset").has_focus(),
		"아니요를 누르면 설정의 초기화 버튼으로 돌아간다"
	)
	_check(_snapshot() == before, "취소하면 모든 파일의 바이트가 같다")
	title.free()


func _failed_reset(before: Dictionary) -> void:
	if OS.get_name() == "Windows":
		# Windows에서는 읽기 전용 파일을 읽을 수는 있지만 삭제할 수 없다.
		if _check(FileAccess.set_read_only_attribute(_path, true) == OK, "단서 파일의 삭제를 막는다"):
			var title := _open_settings()
			_accept(_ask_reset(title))
			_check(_shows_error(title, "파일을 삭제할 수 없습니다"), "삭제 실패 원인을 표시한다")
			_check(_snapshot() == before, "삭제 실패 후 파일 바이트를 유지한다")
			title.free()
			_check(FileAccess.set_read_only_attribute(_path, false) == OK, "단서 파일 속성을 되돌린다")
			_check(_continue_with("Slot1", KNOWN), "삭제 실패 후 옛 슬롯은 같은 단서를 읽는다")

	var backup := _path + ".bak"
	if not _check(DirAccess.rename_absolute(_path, backup) == OK, "저장 교체 중단으로 남은 복구본을 만든다"):
		return
	var with_backup := _snapshot()
	var title := _open_settings()
	_accept(_ask_reset(title))
	_check(_shows_error(title, "복구본이 남아"), "복구본이 있으면 본 파일의 부재를 초기화로 간주하지 않는다")
	_check(_snapshot() == with_backup, "부재 확인 실패 후 복구본과 다른 파일을 보존한다")
	title.free()
	_check(_continue_with("Slot1", KNOWN), "확인 실패 후 옛 슬롯은 복구본의 단서를 유지한다")
	_check(DirAccess.rename_absolute(backup, _path) == OK, "시험 파일을 원래 위치로 돌린다")


func _confirm_reset(before: Dictionary) -> void:
	var title := _open_settings()
	var expected := before.duplicate()
	expected.erase("clues.json")
	_accept(_ask_reset(title))
	_check(not FileAccess.file_exists(_path), "확인하면 전역 단서 파일을 삭제한다")
	_check(_snapshot() == expected, "확인해도 단서 이외 모든 파일의 바이트는 같다")
	_accept(_ask_reset(title))
	_check(
		title._clue_reset_message.text == "전역 단서를 초기화했습니다." and _snapshot() == expected,
		"단서 파일이 이미 없으면 쓰기 없이 완료한다"
	)
	title.free()

	var args := [
		"--headless",
		"--path",
		ProjectSettings.globalize_path("res://"),
		"--script",
		get_script().resource_path,
		"--",
		"--after-reset",
		_directory,
	]
	var output: Array = []
	var code := OS.execute(OS.get_executable_path(), args, output, true)
	var log := str(output.front()) if not output.is_empty() else ""
	_check(
		code == 0 and "Clue reset restart passed" in log and "ERROR:" not in log,
		"새 프로세스가 옛 슬롯을 단서 없이 읽는다 (코드 %d)\n%s" % [code, log]
	)
	_check(_snapshot() == expected, "옛 슬롯을 불러온 뒤에도 단서가 복구되거나 다른 파일이 바뀌지 않는다")


func _closes_with_both_errors() -> void:
	# 헤드리스 기본 창이 아닌 게임 기본 크기에서 표시 영역을 확인한다.
	root.size = Vector2i(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height"),
	)
	await process_frame
	var setup := {
		"settings.json": '{"version":9}', "clues.json.bak": '{"version":1,"clues":["표식"]}'
	}
	for name: String in setup:
		var file := FileAccess.open(_directory.path_join(name), FileAccess.WRITE)
		if not _check(file != null and file.store_string(setup[name]), "두 오류의 시험 파일을 만든다"):
			return
		file.close()
	var title := _open_settings()
	var settings := title._settings_window
	# 헤드리스 DisplayServer가 줄인 팝업을 요청한 설정 크기로 돌린다.
	settings.size = settings.Tokens.SETTINGS_SIZE
	settings.move_to_center()
	_accept(_ask_reset(title))
	await process_frame
	await process_frame
	var shown := Rect2(Vector2.ZERO, Vector2(settings.size))
	var close := settings.find_child("ReturnToMenu", true, false) as Button
	_check("진행 설정 파일의 버전이 잘못되었습니다" in settings._error.text, "진행 설정의 읽기 실패 원인을 표시한다")
	_check(_shows_error(title, "복구본이 남아"), "단서 초기화 실패 원인과 경로를 표시한다")
	_check_full_label(settings._error, shown, "진행 설정 오류")
	_check_full_label(title._clue_reset_message, shown, "단서 초기화 오류")
	if _check(close != null and close.is_visible_in_tree(), "메뉴 복귀 버튼을 표시한다"):
		var rect := close.get_global_rect()
		_check(shown.encloses(rect), "닫기 버튼 전체가 설정 창 안에 있다: %s (창 %s)" % [rect, shown])
		_click(Vector2(settings.position) + rect.get_center())
		_check(not settings.visible, "마우스로 닫기 버튼을 누르면 설정에서 나온다")
	title.free()


func _check_full_label(label: Label, window_rect: Rect2, description: String) -> void:
	var rect := label.get_global_rect()
	var lines := label.get_line_count()
	var visible_lines := label.get_visible_line_count()
	_check(
		(
			label.is_visible_in_tree()
			and window_rect.encloses(rect)
			and lines > 0
			and visible_lines == lines
		),
		(
			"%s 전체가 설정 창 안에 표시된다: %s (창 %s, 줄 %d/%d)"
			% [description, rect, window_rect, visible_lines, lines]
		)
	)


func _click(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.global_position = point
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _open_title() -> Title:
	var title := TitleScene.instantiate() as Title
	title.program_path = FIXTURE
	title.data_directory = _directory
	root.add_child(title)
	return title


func _open_settings() -> Title:
	var title := _open_title()
	title.get_node(BUTTONS + "OpenSettings").pressed.emit()
	title._settings_window.find_child("데이터", true, false).pressed.emit()
	return title


func _ask_reset(title: Title) -> Window:
	var button: Button = title._clue_reset.get_node("Reset")
	_check(button.is_visible_in_tree() and button.text == "전역 단서 초기화", "타이틀 설정에 초기화 버튼을 표시한다")
	button.grab_focus()
	button.pressed.emit()
	_check(
		title._confirm.visible and title._confirm.get_parent() == title.get_node("Settings"),
		"설정 안에서 공용 확인 창을 연다"
	)
	return title._confirm


func _accept(confirm: Window) -> void:
	_key(confirm, KEY_TAB)
	_check(confirm.get_node("Layout/Buttons/Yes").has_focus(), "예를 골라 확인한다")
	_key(confirm, KEY_ENTER)


func _key(window: Window, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	window.push_input(event, true)
	event.pressed = false
	window.push_input(event, true)


func _shows_error(title: Title, reason: String) -> bool:
	var message := title._clue_reset_message
	return message.is_visible_in_tree() and _path in message.text and reason in message.text


func _continue_with(row: String, clues: Dictionary) -> bool:
	var title := _open_title()
	title.get_node(BUTTONS + "Continue").pressed.emit()
	title.get_node(SLOTS + row + "/Load").pressed.emit()
	var view := title.get_node_or_null("DialogueView") as View
	var expected := ["복원_도전", "복원_위험"] if clues.is_empty() else ["복원_도전", "복원_기억"]
	var matches: bool = (
		view != null
		and view._clues == clues
		and view._history.current["event"]["options"] == expected
	)
	title.free()
	return matches


func _advance(view: View) -> void:
	view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()


func _snapshot() -> Dictionary:
	var files := {}
	for name: String in DirAccess.get_files_at(_directory):
		files[name] = FileAccess.get_file_as_bytes(_directory.path_join(name))
	for name: String in DirAccess.get_files_at(_directory.path_join("saves")):
		files["saves/" + name] = FileAccess.get_file_as_bytes(_directory.path_join("saves/" + name))
	return files


func _cleanup(directory: String) -> void:
	for subdir: String in DirAccess.get_directories_at(directory):
		_cleanup(directory.path_join(subdir))
	for name: String in DirAccess.get_files_at(directory):
		_check(DirAccess.remove_absolute(directory.path_join(name)) == OK, "시험 파일을 정리한다")
	_check(DirAccess.remove_absolute(directory) == OK, "시험 폴더를 정리한다")


func _timeout() -> void:
	push_error("전역 단서 초기화 시험 시간 초과")
	quit(1)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition

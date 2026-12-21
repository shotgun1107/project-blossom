extends SceneTree

const EndingCode = preload("res://dialogue/ending_code.gd")
const Ending = preload("res://scenes/dialogue/ending.gd")
const Title = preload("res://scenes/title/title.gd")
const TitleScene = preload("res://scenes/title/title.tscn")
const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const FIXTURE := "res://tests/dialogue/fixtures/slots/program.json"
const TEST_URL := "https://example.org/community?tab=endings"

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_format()
	_test_community()
	await _test_ending()
	# 슬롯 견본의 재생을 끝낸 오디오 서버가 스트림을 놓을 때까지 기다린다.
	await create_timer(0.3).timeout
	if not _failed:
		print("엔딩 코드와 커뮤니티 검사 통과")
	quit(1 if _failed else 0)


func _test_format() -> void:
	var state := {"점수": 1.0, "진로": "나루", "동행": true}
	var code := EndingCode.generate("함께도착", state)
	_check(code == "PB1-8f6ee3abd92a681549e0bba0221b3e75", "문서의 형식과 예시 코드가 일치한다")
	var restored := {"동행": true, "진로": "나루", "점수": 1}
	_check(code == EndingCode.generate("함께도착", restored), "키 순서와 정수의 JSON 표현이 달라도 같다")
	_check(state["점수"] is float, "발급은 원래 상태를 바꾸지 않는다")
	_check(code != EndingCode.generate("혼자도착", state), "같은 상태라도 엔딩 ID가 다르면 달라진다")
	restored["점수"] = 2
	_check(code != EndingCode.generate("함께도착", restored), "같은 엔딩이라도 회차의 상태가 다르면 달라진다")
	var long_code := EndingCode.generate("긴엔딩".repeat(80), {})
	var pattern := RegEx.create_from_string(r"\A[\w-]{1,100}\z")
	_check(pattern.search(long_code) != null, "긴 한글 ID와 빈 상태도 API 형식을 만족한다")


func _test_community() -> void:
	var original: String = ProjectSettings.get_setting(Title.COMMUNITY_URL)
	var opened: Array[String] = []
	for url: String in ["", "  ", "file:///example", TEST_URL]:
		ProjectSettings.set_setting(Title.COMMUNITY_URL, url)
		var title := TitleScene.instantiate() as Title
		title._open_url = func(address: String) -> Error:
			opened.append(address)
			return ERR_CANT_OPEN
		root.add_child(title)
		title._open_settings()
		title._settings_window.find_child("데이터", true, false).pressed.emit()
		var button: Button = title._community
		_check(button.is_visible_in_tree() == (url == TEST_URL), "웹 주소일 때만 커뮤니티를 표시한다")
		if url == TEST_URL:
			button.pressed.emit()
			_check(title._community_error.visible, "외부 열기 실패를 알린다")
		title.free()
	ProjectSettings.set_setting(Title.COMMUNITY_URL, original)
	_check(opened == [TEST_URL], "클릭할 때만 설정 주소를 그대로 연다")


func _test_ending() -> void:
	var view := ViewScene.instantiate() as View
	view.autostart = false
	view.slots_path = "user://ending-code-%d" % Time.get_ticks_usec()
	view.playback_settings.instant_text = true
	var returned: Array[bool] = []
	view.title_requested.connect(func() -> void: returned.append(true))
	root.add_child(view)
	var panel := view.get_node("Dialogue/Ending") as Ending
	var quick: Control = view.get_node("Dialogue/QuickControls")
	var playback: Control = view.get_node("Dialogue/PlaybackControls")
	var code: LineEdit = panel.get_node("Layout/Row/Code")
	var copy: Button = panel.get_node("Layout/Row/Copy")
	var copied: Array[String] = []
	panel._copy_text = func(text: String) -> bool:
		copied.append(text)
		return true

	view.play_file(FIXTURE)
	_check(not panel.visible, "대사 중에는 엔딩 코드를 숨긴다")
	await process_frame
	view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()
	view.get_node("Dialogue/Options/Margin").get_child(0).get_child(1).pressed.emit()
	await process_frame
	var expected := EndingCode.generate("직행", {"점수": 1})
	_check(
		panel.is_visible_in_tree() and code.text == expected and not code.editable, "엔딩 코드를 표시한다"
	)
	_check(copy.has_focus() and copied.is_empty(), "복사 버튼에 포커스를 주고 입력을 기다린다")
	_check(_only_menu(quick) and not playback.visible, "엔딩에서는 진행 조작을 숨긴다")
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.pressed = pressed
		root.push_input(key, true)
	_check(copied == [expected], "Enter로 표시된 코드만 한 번 복사한다")
	panel._copy_text = func(_text: String) -> bool: return false
	copy.pressed.emit()
	_check(code.get_selected_text() == expected, "클립보드 실패 시 수동 복사를 위해 선택한다")

	_check(view._write_slot(1).is_empty(), "엔딩을 저장한다")
	_check(view.rewind() and not panel.visible, "되감으면 코드를 숨긴다")
	_check(quick.get_node("Backlog").visible and playback.visible, "되감으면 진행 조작을 되살린다")
	for name in ["Save", "Write", "Read", "Preferences"]:
		_check(not quick.get_node(name).visible, "되감아도 메뉴로 옮긴 명령은 하단에 없다 · " + name)
	_check(view._restore_slot(1).is_empty(), "저장한 엔딩을 복원한다")
	_check(panel.is_visible_in_tree() and code.text == expected, "복원한 엔딩도 같은 코드를 표시한다")
	_check(_only_menu(quick) and not playback.visible, "엔딩 슬롯 복원 때도 진행 조작을 숨긴다")
	var directory := view.slots_path
	await _test_return(view, panel)
	_check(returned == [true], "재시도 성공 때만 한 번 타이틀을 요청한다")
	view.free()
	_check(DirAccess.remove_absolute(directory.path_join("1.json")) == OK, "시험 슬롯을 정리한다")
	_check(DirAccess.remove_absolute(directory) == OK, "시험 폴더를 정리한다")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)


func _only_menu(quick: Control) -> bool:
	for button: Button in quick.get_children():
		if button.visible != (button.name == "Menu"):
			return false
	return true


func _test_return(view: View, panel: Ending) -> void:
	var path := view.slots_path.path_join("auto.json")
	view.autosave_enabled = true
	_check(DirAccess.make_dir_absolute(path) == OK, "자동 슬롯 쓰기만 막는다")
	for retry in [false, true]:
		panel._return.pressed.emit()
		await process_frame
		var window := root.get_last_exclusive_window()
		var cancel := window.gui_get_focus_owner() as BaseButton
		_check(cancel != null and cancel.text == "취소", "타이틀 복귀 기본 초점은 취소다")
		for code in [KEY_TAB, KEY_ENTER]:
			for down in [true, false]:
				var event := InputEventKey.new()
				event.keycode = code
				event.pressed = down
				window.push_input(event, true)
		await process_frame
		if retry:
			_check(view._leaving and FileAccess.file_exists(path), "재시도하면 엔딩을 저장하고 복귀한다")
		else:
			var error: Label = view.get_node("SaveMessage")
			_check(not view._leaving and panel._return.has_focus(), "실패하면 복귀 명령으로 돌아온다")
			_check("자동" in error.text and error.is_visible_in_tree(), "자동 저장 실패를 안내한다")
			_check(
				not error.get_global_rect().intersects(panel.get_node("Layout").get_global_rect()),
				"오류와 엔딩을 분리한다"
			)
			_check(DirAccess.remove_absolute(path) == OK, "자동 저장을 다시 허용한다")
	_check(DirAccess.remove_absolute(path) == OK, "자동 슬롯을 정리한다")

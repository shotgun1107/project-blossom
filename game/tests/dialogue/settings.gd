extends SceneTree

const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const Screen = preload("res://scenes/dialogue/settings.gd")
const PROGRAM := "res://tests/dialogue/fixtures/playback/program.json"

var _directory := ProjectSettings.globalize_path("res://../build/tmp").simplify_path().path_join(
	"settings-test-%d" % OS.get_process_id()
)
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "appearance":
		var system := root.get_node("DialogueSystemSettings")
		system.load_appearance(args[1])
		quit(0 if system.large and system._kit.right else 1)
		return
	create_timer(15.0).timeout.connect(_timeout)
	if not _check(DirAccess.make_dir_recursive_absolute(_directory) == OK, "시험 경로를 만든다"):
		quit(1)
		return
	var program: Variant = JSON.parse_string(FileAccess.get_file_as_string(PROGRAM))
	if not _check(program is Dictionary, "시험 대본을 읽는다"):
		quit(1)
		return
	await process_frame
	_round_trip(program)
	await _appearance(program)
	await _previews(program)
	_corrupt_files()
	_check(DirAccess.remove_absolute(_directory) == OK, "시험 경로를 정리한다")
	if _failures == 0:
		print("진행 설정 검사 통과")
	quit(0 if _failures == 0 else 1)


func _round_trip(program: Dictionary) -> void:
	var path := _directory.path_join("settings.json")
	var view := _new_view(path)
	var screen := _open_settings(view)
	_check(
		(
			screen._speed.text.to_float() == 30.0
			and screen._delay.text.to_float() == 2.0
			and not screen._instant.button_pressed
			and not screen._auto.button_pressed
			and screen._skip.selected == 0
			and not FileAccess.file_exists(path)
		),
		"파일이 없으면 초기값을 표시한다"
	)
	screen.hide()
	view.play(program)
	var panel: Control = view.get_node("Dialogue")
	panel.set_process(false)
	var body: Label = panel.get_node("Line/Margin/Text/Body")
	screen = _open_settings(view)
	_submit(screen._speed, "5")
	panel._process(0.2)
	_check(body.visible_characters == 1, "글자 출력 속도를 현재 대사에 바로 반영한다")
	screen._instant.button_pressed = true
	_check(body.visible_characters == -1, "즉시 출력 설정으로 현재 대사의 남은 글자를 펼친다")
	_submit(screen._delay, "0.5")
	screen._auto.button_pressed = true
	screen._skip.select(1)
	screen._skip.item_selected.emit(1)
	panel._process(0.49)
	_check(body.text == "playback_intro", "설정한 대기 시간보다 먼저 진행하지 않는다")
	panel._process(0.02)
	_check(body.text == "playback_unread", "현재 대사에 자동 진행과 대기 시간을 반영한다")
	screen.hide()
	_check(view.rewind() and not view.playback_settings.auto_advance, "되감기는 현재 자동 진행을 끈다")
	screen = _open_settings(view)
	_submit(screen._speed, "100")
	var saved := FileAccess.get_file_as_bytes(path)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(data is Dictionary and data.get("version") == 1, "버전이 있는 설정 파일을 저장한다")
	_submit(screen._speed, "101")
	_check(
		(
			not screen._error.text.is_empty()
			and screen._speed.text.to_float() == 100.0
			and FileAccess.get_file_as_bytes(path) == saved
		),
		"범위 밖 입력을 보고하고 기존 설정을 보존한다"
	)
	view.free()

	# 임시 파일 교체 도중 중단된 상태에서도 마지막 저장본을 복원한다.
	if not _check(DirAccess.rename_absolute(path, path + ".bak") == OK, "교체 중단 상태를 만든다"):
		return
	view = _new_view(path)
	screen = _open_settings(view)
	_check(
		(
			screen._speed.text.to_float() == 100.0
			and screen._delay.text.to_float() == 0.5
			and screen._instant.button_pressed
			and screen._auto.button_pressed
			and screen._skip.selected == 1
		),
		"새 화면에 다섯 설정을 복원한다"
	)
	_submit(screen._delay, "5")
	_check(
		(
			not FileAccess.file_exists(path + ".bak")
			and FileAccess.file_exists(path)
			and view.playback_settings.auto_delay == 5.0
		),
		"복원 후 다음 저장으로 설정 파일을 교체한다"
	)
	var reset := screen.find_child("RestoreDefaults", true, false)
	reset.pressed.emit()
	_key(screen.get_last_exclusive_window(), KEY_ESCAPE)
	_check(view.playback_settings.auto_delay == 5.0, "복원 취소는 설정을 바꾸지 않는다")
	reset.pressed.emit()
	var prompt := screen.get_last_exclusive_window()
	_key(prompt, KEY_RIGHT)
	_key(prompt, KEY_ENTER)
	var defaults: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(
		(
			defaults["characters_per_second"] == 30.0
			and defaults["auto_delay"] == 2.0
			and defaults["skip_mode"] == 0
			and not defaults["instant_text"]
			and not defaults["auto_advance"]
			and not screen._instant.button_pressed
			and screen._instant.text == "꺼짐"
		),
		"기본값 복원으로 재생 설정 파일과 표시 상태를 함께 되돌린다"
	)
	view.free()
	_check(DirAccess.remove_absolute(path) == OK, "저장 시험 파일을 정리한다")


func _corrupt_files() -> void:
	var path := _directory.path_join("corrupt.json")
	var data := {
		"version": 1,
		"characters_per_second": 90,
		"instant_text": true,
		"auto_advance": true,
		"auto_delay": 0.49,
		"skip_mode": 1
	}
	for contents: String in ['{"version":', '{"version":2}', JSON.stringify(data)]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if not _check(file != null and file.store_string(contents), "손상된 시험 파일을 만든다"):
			return
		file.close()
		var original := FileAccess.get_file_as_bytes(path)
		var view := _new_view(path)
		var screen := _open_settings(view)
		_check(
			not screen._error.text.is_empty() and screen._speed.text.to_float() == 30.0,
			"손상된 파일을 보고하고 일부 설정만 불러오는 일을 막는다"
		)
		_submit(screen._speed, "50")
		_check(
			(
				FileAccess.get_file_as_bytes(path) == original
				and view.playback_settings.characters_per_second == 30.0
			),
			"설정을 바꿔도 손상된 원본을 보존한다"
		)
		view.free()
	_check(DirAccess.remove_absolute(path) == OK, "손상 시험 파일을 정리한다")


func _new_view(path: String) -> View:
	var view := ViewScene.instantiate() as View
	view.autostart = false
	view.settings_path = path
	root.add_child(view)
	return view


func _open_settings(view: View) -> Screen:
	view.get_node("HistoryControls/OpenSettings").pressed.emit()
	var screen := view.get_node("Settings") as Screen
	_check(screen.visible, "진행 설정 화면이 열린다")
	return screen


func _submit(field: LineEdit, value: String) -> void:
	field.text = value
	field.text_submitted.emit(value)


func _timeout() -> void:
	push_error("진행 설정 시험 시간 초과")
	quit(1)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition


func _appearance(program: Dictionary) -> void:
	var path := _directory.path_join("appearance.cfg")
	var view := _new_view("")
	view.get_node("Dialogue").instant_text = true
	view.play(program)
	var speech := view.get_node("Dialogue/Line/Margin/Text")
	var normal: int = speech.em
	var screen := _open_settings(view)
	var system := screen._system_settings
	system.load_appearance(path)
	screen.size = Vector2i(960, 540)
	await process_frame
	var start := screen._categories.global_position.x
	_check(not view.get_node("Dialogue").is_processing(), "설정에 머물 때 대사 출력과 자동 진행을 멈춘다")
	_key(screen, KEY_PAGEUP)
	_check(screen._side.is_visible_in_tree(), "읽기에서 Page Up으로 화면 탭까지 이동한다")
	screen._side.grab_focus()
	_key(screen, KEY_RIGHT)
	screen._large.grab_focus()
	_key(screen, KEY_RIGHT)
	await process_frame
	await process_frame
	_check(screen._categories.global_position.x > start and screen._kit.right, "설정 열을 오른쪽으로 이동한다")
	_key(screen, KEY_ESCAPE)
	_check(not screen.visible and speech.em > normal and speech.kit.right, "큰 글자와 배치를 대사에 적용한다")
	speech.get_node("Advance").pressed.emit()
	_check(speech.text == "playback_unread" and speech.em > normal, "다음 대사에서도 큰 글자를 유지한다")
	var args := ["--headless", "--script", get_script().resource_path, "--", "appearance", path]
	_check(OS.execute(OS.get_executable_path(), args) == 0, "새 프로세스에서 저장한 두 설정을 다시 적용한다")
	system.load_appearance("")
	system.appearance(false, false)
	view.free()
	_check(DirAccess.remove_absolute(path) == OK, "화면 설정 시험 파일을 정리한다")


func _key(window: Window, code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		window.push_input(event, true)


func _previews(program: Dictionary) -> void:
	var path := _directory.path_join("preview.json")
	var view := _new_view(path)
	view.play(program)
	var screen := _open_settings(view)
	screen.size = Vector2i(960, 540)
	await process_frame
	var preview := screen._preview
	var speed := screen._tuning.characters_per_second
	speed.grab_focus()
	_key(screen, KEY_LEFT)
	_check(view.playback_settings.characters_per_second == 25 and speed.value == 25, "글자 속도 적용")
	_check(preview._sample.visible_characters == 0, "속도를 바꾸면 예문을 처음부터 다시 출력한다")
	await create_timer(.16).timeout
	_check(preview._sample.visible_characters > 0, "설정에서 글자가 늘어난다")
	screen._instant.grab_focus()
	_key(screen, KEY_ENTER)
	_check(not speed.reason.is_empty() and preview._sample.visible_characters == -1, "즉시 출력과 속도 잠금")
	_key(screen, KEY_PAGEDOWN)
	var delay := screen._tuning.auto_delay
	delay.grab_focus()
	_key(screen, KEY_HOME)
	delay.preview.grab_focus()
	_key(screen, KEY_ENTER)
	_check(delay.preview.text == "첫 줄 완료", "간격 확인을 시작한다")
	await create_timer(.65).timeout
	_check(delay.preview.text == "다음 줄 시작", "설정한 간격이 지나면 다음 줄을 알린다")
	screen._skip.grab_focus()
	_key(screen, KEY_RIGHT)
	_check(
		view.playback_settings.skip_mode == 1 and screen._skip.get_node("Indicator").on,
		"미독 넘기기와 표시를 동기화한다"
	)
	_key(screen, KEY_PAGEDOWN)
	var music := screen._volumes.music_volume
	music.grab_focus()
	_key(screen, KEY_LEFT)
	_check(screen._system_settings.value("music_volume") == 75, "음량을 즉시 적용한다")
	music.preview.grab_focus()
	_key(screen, KEY_ENTER)
	_check(preview._tone.playing and preview._tone.bus == &"Music", "음악 버스에서 확인음을 재생한다")
	music.grab_focus()
	_key(screen, KEY_HOME)
	music.preview.grab_focus()
	_key(screen, KEY_ENTER)
	_check(not preview._tone.playing and music.preview.text == "음소거", "음소거면 소리 대신 안내한다")
	_check(screen._system_settings.change("sfx_volume", 63), "이전 설정의 세부 음량을 읽는다")
	var effects := screen._volumes.sfx_volume
	_check(effects.value == 63.0, "눈금 사이 음량을 반올림하지 않는다")
	effects.preview.grab_focus()
	_key(screen, KEY_ENTER)
	_check(preview._tone.playing and preview._tone.bus == &"SFX", "효과음 버스에서 확인음을 재생한다")
	_key(screen, KEY_ESCAPE)
	_check(not screen.visible and not preview._tone.playing, "설정을 닫으면 미리보기를 중단한다")
	screen._instant.button_pressed = false
	_submit(screen._speed, "33")
	_submit(screen._delay, "1.3")
	_open_settings(view)
	for slider in [speed, delay]:
		screen._categories.select(0 if slider == speed else 1)
		var key := "characters_per_second" if slider == speed else "auto_delay"
		var expected := 33.0 if slider == speed else 1.3
		_check(slider.initial == expected and slider.value == expected, key + " 열 때 원래 값 표시")
		slider.value = 45 if slider == speed else 2
		_check(slider.value != expected and slider._reset.visible, key + " 변경과 복귀 버튼 표시")
		_check(slider._number(expected) in slider._reset.text, key + " 원래 수치 안내")
		slider._reset.pressed.emit()
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		_check(slider.value == expected, key + " 표시 복귀")
		_check(saved[key] == expected, key + " 저장값 복귀")
		_check(view.playback_settings.get(key) == expected, key + " 실제 설정 복귀")
	view.free()
	_check(DirAccess.remove_absolute(path) == OK, "미리보기 설정 파일 정리")

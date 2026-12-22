extends SceneTree

const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const Playback = preload("res://dialogue/playback.gd")
const FIXTURE := "res://tests/dialogue/fixtures/playback/program.json"

var _directory := ProjectSettings.globalize_path("res://../build").simplify_path().path_join(
	"playback-test-%d" % OS.get_process_id()
)
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var program: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	if (
		not _check(program is Dictionary, "재생 시험 대본을 읽을 수 있다")
		or not _check(DirAccess.make_dir_recursive_absolute(_directory) == OK, "시험 경로를 만든다")
	):
		quit(1)
		return
	await process_frame
	_headless_default()
	await _read_only(program)
	await _skip_all_and_auto(program)
	await _live_auto(program)
	await _restore_and_race(program)
	await _corrupt_history(program)
	_interrupted_replacement()
	_check(DirAccess.remove_absolute(_directory) == OK, "시험 경로가 비어 있다")
	if _failures == 0:
		print("대사 재생 검사 통과")
	quit(0 if _failures == 0 else 1)


func _headless_default() -> void:
	var view := ViewScene.instantiate() as View
	view.autostart = false
	root.add_child(view)
	_check(view.read_path.is_empty(), "헤드리스 씬의 기본 경로는 사용자 파일을 사용하지 않는다")
	view.free()


func _read_only(program: Dictionary) -> void:
	var view := _new_view("read")
	var first_only := program.duplicate(true)
	var commands: Array = first_only["scenes"]["시작"]
	first_only["scenes"]["시작"] = [commands.front(), commands.back()]
	_check(
		(
			view.playback_settings.auto_delay == 2.0
			and not view.playback_settings.auto_advance
			and not view.playback_settings.instant_text
			and view.playback_settings.skip_mode == Playback.SkipMode.READ_ONLY
		),
		"진행 설정 초기값"
	)
	view.play(first_only)
	_check(not FileAccess.file_exists(view.read_path), "새 기록으로 시작한다")
	_advance(view)
	_check(
		_body(view).visible_characters == -1 and not FileAccess.file_exists(view.read_path),
		"출력 중 클릭은 글자만 펼치고 읽음으로 저장하지 않는다"
	)
	await process_frame
	_advance(view)
	_check(_reads_are(view, ["playback_intro"]), "넘긴 대사의 글 키를 저장한다")

	for restart in [false, true]:
		if restart:
			view.free()
			view = _new_view("read")
		view.play(program)
		_skip(view).button_pressed = true
		await process_frame
		_tick(view, 0.01)
		_check(_body(view).text == "playback_unread", "새 게임과 재시작에서도 읽은 대사를 스킵한다")
		await process_frame
		_tick(view, 0.01)
		_check(
			not _skip(view).button_pressed and _body(view).text == "playback_unread",
			"미독 대사에서 읽은 대사 스킵이 꺼진다"
		)
	var path := view.read_path
	view.free()
	_check(DirAccess.remove_absolute(path) == OK, "생성한 읽음 기록을 정리한다")


func _skip_all_and_auto(program: Dictionary) -> void:
	var view := _new_view("skip")
	view.play(program)
	var mode: OptionButton = view.get_node("Dialogue/PlaybackControls/SkipMode")
	mode.select(1)
	mode.item_selected.emit(1)
	view.get_node("Dialogue/PlaybackControls/Auto").button_pressed = true
	_skip(view).button_pressed = true
	_tick(view, 0.01)
	_check(_body(view).text == "playback_unread", "전체 스킵은 미독 대사도 넘긴다")
	await process_frame
	_tick(view, 0.01)
	await process_frame
	_tick(view, 10.0)
	_check(_at(view, 2) and not _skip(view).button_pressed, "선택에서 스킵과 자동 진행을 멈춘다")
	var auto: Button = view.get_node("Dialogue/PlaybackControls/Auto")
	_check(auto.disabled and _skip(view).disabled and not auto.button_pressed, "선택 중에는 재생 표시도 멈춘다")
	_check(
		view.playback_settings.auto_advance and not FileAccess.file_exists(view.read_path),
		"자동 진행 설정을 유지하고 건너뛴 미독 대사는 저장하지 않는다"
	)
	_choose(view)
	_check(auto.button_pressed and not auto.disabled, "선택 뒤 자동 진행 표시를 되살린다")
	_tick(view, 10.0)
	_check(
		_at(view, 3) and _body(view).visible_characters == -1 and not _skip(view).button_pressed,
		"선택 뒤 스킵은 꺼지고 출력 중 지난 시간으로는 자동 진행하지 않는다"
	)
	_tick(view, 1.99)
	_check(_at(view, 3), "마지막 글자를 표시한 뒤 2초를 기다린다")
	_tick(view, 0.02)
	_check(
		(
			view.status.text == "엔딩"
			and view._history.current["event"]["값"] == "도착"
			and _reads_are(view, ["playback_branch"])
		),
		"선택 뒤 자동 진행을 재개하고 표시한 대사를 읽음으로 저장한다"
	)
	var path := view.read_path
	view.free()
	_check(DirAccess.remove_absolute(path) == OK, "자동 진행 시험 기록을 정리한다")


func _restore_and_race(program: Dictionary) -> void:
	var view := _new_view("restore")
	view.playback_settings.instant_text = true
	view.playback_settings.auto_advance = true
	view.play(program)
	_check(_body(view).visible_characters == -1, "즉시 출력 설정을 적용한다")
	_advance(view)
	_tick(view, 10.0)
	_check(_at(view, 1), "수동 입력 뒤 같은 프레임의 자동 진행이 다음 대사에 반영되지 않는다")
	await process_frame
	_skip(view).button_pressed = true
	_check(view.rewind() and _at(view, 0), "되감기가 이전 대사를 복원한다")
	_check(
		not view.playback_settings.auto_advance and not _skip(view).button_pressed,
		"되감은 뒤 자동 진행과 스킵이 꺼진다"
	)
	_check(_reads_are(view, ["playback_intro"]), "되감기가 전역 기록을 유지하고 취소한 대사는 기록하지 않는다")
	await process_frame
	view.get_node("Dialogue/PlaybackControls/Auto").button_pressed = true
	_tick(view, 2.0)
	_advance(view)
	_check(_at(view, 1), "자동 진행 뒤 같은 프레임의 수동 입력이 다음 대사에 반영되지 않는다")
	await process_frame
	_advance(view)
	_choose(view)
	await process_frame
	_advance(view)
	_check(
		view.status.text == "엔딩" and view._history.current["event"]["값"] == "도착",
		"복원 경로에 넘길 이력을 만든다"
	)
	# 슬롯 구현이 호출할 복원 진입점에 이전 스냅샷을 넘긴다.
	view._history.current = view._history.previous.front()
	_skip(view).button_pressed = true
	view._run("", true)
	_check(
		_at(view, 0) and not _skip(view).button_pressed and not view.playback_settings.auto_advance,
		"스냅샷 복원 진입점에서도 두 모드를 끈다"
	)
	_check(
		_reads_are(view, ["playback_branch", "playback_intro", "playback_unread"]),
		"이전 스냅샷을 복원해도 나중에 읽은 대사를 유지한다"
	)
	var path := view.read_path
	view.free()
	_check(DirAccess.remove_absolute(path) == OK, "복원 시험 기록을 정리한다")


func _live_auto(program: Dictionary) -> void:
	var view := _new_view("live")
	view.playback_settings.instant_text = true
	view.playback_settings.auto_advance = true
	view.playback_settings.auto_delay = 0.5
	view.play(program)
	await create_timer(0.25).timeout
	_check(_at(view, 0), "프레임 처리 중에도 대기 시간 전에 다음 줄로 가지 않는다")
	await create_timer(1.25).timeout
	_check(
		_at(view, 2) and _reads_are(view, ["playback_intro", "playback_unread"]),
		"실제 프레임 처리로 두 대사를 진행하고 선택에서 대기한다"
	)
	var path := view.read_path
	view.free()
	_check(DirAccess.remove_absolute(path) == OK, "프레임 처리 시험 기록을 정리한다")


func _corrupt_history(program: Dictionary) -> void:
	var path := _directory + "/corrupt.json"
	for contents: String in [
		'{"read": [',
		'{"version":2,"read":[]}',
		'{"version":true,"read":[]}',
		'{"version":1,"read":[7]}'
	]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if not _check(file != null, "손상된 시험 파일을 만들 수 있다"):
			return
		file.store_string(contents)
		file.close()
		var view := _new_view("corrupt")
		_check(not view.get_node("ReadError").text.is_empty(), "손상된 읽음 기록의 오류를 화면에 표시한다")
		view.playback_settings.instant_text = true
		view.play(program)
		_advance(view)
		_check(
			_at(view, 1) and FileAccess.get_file_as_string(path) == contents,
			"손상된 읽음 기록을 보존하면서 게임을 진행한다"
		)
		view.free()
		await process_frame
	_check(DirAccess.remove_absolute(path) == OK, "손상된 시험 기록을 정리한다")


func _interrupted_replacement() -> void:
	var path := _directory + "/interrupted.json"
	var backup := path + ".bak"
	var history := Playback.new(path)
	history.confirm("first")
	if not _check(DirAccess.rename_absolute(path, backup) == OK, "교체 도중 중단된 상태를 만든다"):
		return
	history = Playback.new(path)
	_check(history.load_history() and history.has_read("first"), "교체가 중단되면 이전 기록을 읽는다")
	history.confirm("second")
	history = Playback.new(path)
	_check(
		(
			history.load_history()
			and history.has_read("first")
			and history.has_read("second")
			and not FileAccess.file_exists(backup)
		),
		"다음 저장에서 복구한 기록을 포함해 교체한다"
	)
	_check(DirAccess.remove_absolute(path) == OK, "교체 복구 시험 기록을 정리한다")


func _new_view(filename: String) -> View:
	var view := ViewScene.instantiate() as View
	view.autostart = false
	view.read_path = _directory + "/" + filename + ".json"
	root.add_child(view)
	return view


func _reads_are(view: View, expected_keys: Array) -> bool:
	if not FileAccess.file_exists(view.read_path):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(view.read_path))
	return data is Dictionary and data.get("version") == 1 and data.get("read") == expected_keys


func _at(view: View, index: int) -> bool:
	return view._history.current.get("cursor", {}).get("index") == index


func _body(view: View) -> Label:
	return view.get_node("Dialogue/Line/Margin/Text/Body")


func _skip(view: View) -> Button:
	return view.get_node("Dialogue/PlaybackControls/Skip")


func _advance(view: View) -> void:
	view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()
	view.get_node("Dialogue").set_process(false)


func _choose(view: View) -> void:
	var options: MarginContainer = view.get_node("Dialogue/Options/Margin")
	if _check(options.get_child_count() == 1, "선택 버튼을 표시한다"):
		options.get_child(0).get_child(0).pressed.emit()
	view.get_node("Dialogue").set_process(false)


func _tick(view: View, delta: float) -> void:
	var panel: Control = view.get_node("Dialogue")
	panel._process(delta)
	panel.set_process(false)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition

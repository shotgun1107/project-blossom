extends SceneTree

const TitleScene = preload("res://scenes/title/title.tscn")
const View = preload("res://scenes/dialogue/view.gd")
const LinesStub = preload("res://tests/dialogue/fixtures/module_session/lines_stub.gd")
const SELF := "res://tests/dialogue/confirm_module_quit.gd"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 3 and args[0] == "--quit-probe":
		create_timer(6).timeout.connect(quit.bind(2))
		await _child(args[1], args[2] == "true")
		return
	var base := ProjectSettings.globalize_path("res://../build/tmp")
	var directory := base.path_join(
		"module-quit-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	for accepted: bool in [true, false]:
		var probe_dir := directory.path_join(str(accepted))
		if _check(DirAccess.make_dir_recursive_absolute(probe_dir) == OK, "시험 경로를 만든다"):
			_run_probe(probe_dir, accepted)
	_check(DirAccess.remove_absolute(directory) == OK, "시험 경로를 정리한다")
	if _failures == 0:
		print("모듈 진행 중 종료 확인 검사 통과")
	quit(0 if _failures == 0 else 1)


func _run_probe(directory: String, accepted: bool) -> void:
	var output: Array = []
	var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", SELF]
	args.append_array(["--", "--quit-probe", directory, str(accepted)])
	var code := OS.execute(OS.get_executable_path(), args, output, true)
	var log := str(output.front()) if not output.is_empty() else ""
	_check(
		code == 0 and "Quit probe ready" in log and "ERROR:" not in log,
		"종료 시험 프로세스 (%d)\n%s" % [code, log]
	)
	var auto := FileAccess.get_file_as_bytes(directory.path_join("saves/auto.json"))
	var quick := FileAccess.get_file_as_bytes(directory.path_join("saves/quick.json"))
	var before := FileAccess.get_file_as_bytes(directory.path_join("before.json"))
	var clues := directory.path_join("clues.json")
	_check(not before.is_empty() and quick == before, "종료 응답과 관계없이 빠른 슬롯을 보존한다")
	if accepted:
		_check(auto == before and not FileAccess.file_exists(clues), "실제로 종료한 뒤 자동 슬롯과 단서가 그대로다")
	else:
		_check(
			not auto.is_empty() and auto != before and FileAccess.file_exists(clues),
			"종료 취소에서만 자동 저장과 단서가 확정된다"
		)
	for file: String in [
		"saves/auto.json",
		"saves/quick.json",
		"saves",
		"clues.json",
		"read.json",
		"before.json",
		"program.json",
		""
	]:
		var path := directory.path_join(file)
		if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
			_check(DirAccess.remove_absolute(path) == OK, "시험 파일을 정리한다: " + file)


func _child(directory: String, accepted: bool) -> void:
	var title := TitleScene.instantiate()
	title.data_directory = directory
	title.program_path = directory.path_join("program.json")
	if not _write(title.program_path, JSON.stringify(_program())):
		quit(1)
		return
	root.add_child(title)
	title.get_node("Menu/Buttons/NewGame").pressed.emit()
	var view := title.get_node("DialogueView") as View
	view.playback_settings.instant_text = true
	view.get_node("Dialogue").sync_playback_controls()
	var auto_path := view.slots_path.path_join("auto.json")
	var before := FileAccess.get_file_as_string(auto_path)
	if (
		not _check(not before.is_empty(), "모듈에 들어가기 전 자동 슬롯을 만든다")
		or not _write(directory.path_join("before.json"), before)
	):
		quit(1)
		return
	_key(root, KEY_F5)
	view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()
	var stub := view.get_node("ModuleHost/ModuleStub") as LinesStub
	var call := view._module_call
	var timer := stub.schedule_result(0.05)
	root.close_requested.emit()
	await timer.timeout
	await process_frame
	var confirm := view._confirm
	if not _check(
		(
			confirm.visible
			and call.answered
			and view._module_call == call
			and FileAccess.get_file_as_string(auto_path) == before
			and not FileAccess.file_exists(view.clues_path)
		),
		"종료 질문에 응답하기 전에는 결과와 파일을 확정하지 않는다"
	):
		quit(1)
		return
	if accepted:
		_key(confirm, KEY_TAB)
		_check(confirm.get_node("Layout/Buttons/Yes").has_focus(), "종료 예 버튼에 포커스를 둔다")
	print("Quit probe ready")
	_key(confirm, KEY_ENTER)
	if accepted:
		return  # 예 응답만이 이 프로세스를 종료해야 한다.
	await process_frame
	_check(
		(
			view._module_call == null
			and view._history.current["state"]["호감"] == 1
			and view._clue_store.load_clues().get("clues") == {"표식": true}
		),
		"종료 취소 뒤에만 보류한 결과를 적용한다"
	)
	quit(0 if _failures == 0 else 1)


func _program() -> Dictionary:
	var args := {"층": 2, "즉시": false, "타이머": false}
	return {
		"entry": "시작",
		"characters": {},
		"assets": {},
		"clues": {"표식": {}},
		"variables": {"호감": {"타입": "정수", "최소": 0, "최대": 10, "기본값": 0}},
		"modules":
		{
			"시험":
			{
				"씬": "res://tests/dialogue/fixtures/module_session/lines_stub.tscn",
				"인자형": {"층": "정수", "즉시": "논리", "타이머": "논리"},
				"결과": [LinesStub.SUCCESS],
			}
		},
		"scenes":
		{
			"시작":
			[
				{"op": "대사", "인물": null, "글": "first"},
				{"op": "플레이", "값": {"모듈": "시험", "인자": args, "받기": {"점수": {"더함": "호감"}}}},
				{"op": "이동", "값": "다음"},
			],
			"다음":
			[
				{"op": "단서획득", "값": "표식"},
				{"op": "대사", "인물": null, "글": "found"},
				{"op": "엔딩", "값": "끝"},
			],
		},
	}


func _write(path: String, contents: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not _check(file != null, "시험 파일을 연다: " + path):
		return false
	var written := file.store_string(contents)
	file.close()
	return _check(written, "시험 파일을 쓴다: " + path)


func _key(window: Window, key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		window.push_input(event, true)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition

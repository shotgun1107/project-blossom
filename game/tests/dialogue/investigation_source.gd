extends SceneTree

const Investigation = preload("res://scenes/dialogue/modules/investigation/investigation.gd")
const ModuleCheckpoint = preload("res://scenes/dialogue/module_checkpoint.gd")
const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const TEMPLATE := "res://tests/dialogue/fixtures/investigation/program.json"
const HISTORY_CALLS := 8


class CountingSource:
	extends "res://scenes/dialogue/program_source.gd"

	var lookups := 0
	var files: Array[String] = []

	func read(path: String) -> Dictionary:
		lookups += 1
		return super.read(path)

	func _read_file(path: String) -> Dictionary:
		files.append(path)
		return super._read_file(path)


var _root := "user://investigation-source-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var _first := _root.path_join("first/program.json")
var _second := _root.path_join("second/program.json")
var _slot := _root.path_join("saves/1.json")
var _view: View
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if _prepare():
		_view = ViewScene.instantiate()
		_view.autostart = false
		_view.slots_path = _slot.get_base_dir()
		root.add_child(_view)
		_view.play_file(_first)
		if await _save_investigations():
			_check_parse_count()
			_check_title_load()
			await _change_during_confirmation(_second, "history[1]")
			await _change_during_confirmation(_first, "current")
			_check_repaired()
		_view.free()
	for name: String in ["first", "second", "saves", ""]:
		var path := _root.path_join(name)
		if DirAccess.dir_exists_absolute(path):
			for file in DirAccess.get_files_at(path):
				_check(DirAccess.remove_absolute(path.path_join(file)) == OK, "조사 시험 파일 정리")
			_check(DirAccess.remove_absolute(path) == OK, "조사 시험 경로 정리")
	if _failures == 0:
		print("현장조사 대본 경로 격리·재검증 검사 통과")
	quit(0 if _failures == 0 else 1)


# 두 경로의 파일명과 현장 번호는 같지만 첫 영역 ID가 다르다.
func _prepare() -> bool:
	var program: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEMPLATE))
	var modules: Dictionary = program["modules"]
	modules["시험조사"]["저장판"] = 1
	modules["다른조사"] = modules["시험조사"].duplicate(true)
	for path: String in [_first, _second]:
		if not _check(DirAccess.make_dir_recursive_absolute(path.get_base_dir()) == OK, "시험 경로 생성"):
			return false
		var scene := Investigation.new()
		scene.focus_mode = Control.FOCUS_ALL
		scene.program_path = path
		var packed := PackedScene.new()
		var packed_ok := packed.pack(scene) == OK
		scene.free()
		var scene_path := path.get_base_dir().path_join("investigation.tscn")
		if not _check(packed_ok and ResourceSaver.save(packed, scene_path) == OK, "조사 씬 생성"):
			return false
		modules["시험조사" if path == _first else "다른조사"]["씬"] = scene_path
	var commands: Array = program["scenes"]["시작"]
	var play: Dictionary = commands.pop_front()
	for index in range(HISTORY_CALLS, -1, -1):
		var command := play.duplicate(true)
		command["값"]["모듈"] = "시험조사" if index % 2 == 0 else "다른조사"
		commands.push_front(command)
	if not _write(_first, JSON.stringify(program).to_utf8_buffer()):
		return false
	var site: Dictionary = program["investigations"]["7"]
	site["모듈"] = "다른조사"
	site["영역"][0]["ID"] = "C"
	site["완료"]["필수"] = ["C"]
	for row: Dictionary in site["반환표"]:
		row["확인"][0] = "C"
	return _write(_second, JSON.stringify(program).to_utf8_buffer())


func _save_investigations() -> bool:
	for index in range(HISTORY_CALLS):
		var scene := _scene()
		var focus := "A" if index % 2 == 0 else "C"
		if not _check(scene != null and scene.get_focus_id() == focus, "대본 경로 순서대로 조사 진입"):
			return false
		scene.finished.emit({"둘다": false, "점수": 2})
		await process_frame
	var event := InputEventKey.new()
	event.keycode = KEY_RIGHT
	event.pressed = true
	_scene().handle_play_input(event)
	if not _check(_scene().get_focus_id() == "B" and _view._write_slot(1).is_empty(), "현재 B 저장"):
		return false
	event.keycode = KEY_LEFT
	_scene().handle_play_input(event)
	return _check(_scene().get_focus_id() == "A", "저장 뒤 원래 씬의 포커스를 바꾼다")


func _check_parse_count() -> void:
	var source := CountingSource.new()
	var result := ModuleCheckpoint.load_slot(_view._slot_store, _view._program, 1, source)
	_check(
		(
			result.has("history")
			and source.lookups == HISTORY_CALLS + 2
			and source.files == [_first, _second]
			and result["prepared"].scene.restore_source == null
		),
		"이력과 현재 진입·현재 사본을 검증할 때 대본마다 한 번만 읽는다: %s" % [source.files]
	)


func _check_title_load() -> void:
	var loaded := View.read_slot_start(_first, _view.slots_path, 1)
	if not _check(loaded.has("history"), "두 경로의 조사 이력을 복원한다: " + loaded.get("error", "")):
		return
	_check(
		(
			loaded["history"].previous.size() == HISTORY_CALLS
			and loaded["prepared"].scene.get_focus_id() == "B"
			and loaded["prepared"].scene.get_area_ids() == ["A", "B"]
		),
		"타이틀에서 여러 조사 이력과 마지막 경로의 현재 사본을 복원한다"
	)


func _change_during_confirmation(path: String, location: String) -> void:
	var call := _view._module_call
	var history := _view._history
	var before := history.current.duplicate(true)
	var past := history.previous.duplicate(true)
	var slot_bytes := FileAccess.get_file_as_bytes(_slot)
	var original := FileAccess.get_file_as_bytes(path)
	_view._load_slot(1, true)
	if not _check(_view._confirm.visible, "읽을 수 있는 슬롯만 확인 창을 연다"):
		return
	await process_frame
	# 두 번째 대본이면 첫 진입 C가, 첫 번째 대본이면 현재 포커스 B만 무효가 된다.
	var old_id := "C" if path == _second else "B"
	var replacement := (
		original.get_string_from_utf8().replace('"' + old_id + '"', '"D"').to_utf8_buffer()
	)
	if not _write(path, replacement):
		return
	_approve()
	var message: String = _view.get_node("Slots/Margin/Layout/Message").text
	_check(
		(
			location + " · " in message
			and "사본을 복원할 수 없습니다" in message
			and _view._module_call == call
			and _scene().get_focus_id() == "A"
			and _view._history == history
			and history.current == before
			and history.previous == past
			and FileAccess.get_file_as_bytes(_slot) == slot_bytes
			and FileAccess.get_file_as_bytes(path) == replacement
		),
		"승인 시 %s의 대본을 다시 검사하고 원래 씬·진행·슬롯을 보존한다: %s" % [location, message]
	)
	_write(path, original)


func _check_repaired() -> void:
	var call := _view._module_call
	_view._load_slot(1, true)
	if _check(_view._confirm.visible, "대본 복구 뒤 다시 요청한다"):
		_approve()
		_check(_view._module_call != call and _scene().get_focus_id() == "B", "다시 검증한 현재 사본을 장착한다")


func _approve() -> void:
	_view._confirm.get_node("Layout/Buttons/Yes").pressed.emit()


func _scene() -> Investigation:
	return _view._module_call.scene as Investigation if _view._module_call != null else null


func _write(path: String, bytes: PackedByteArray) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	return _check(file != null and file.store_buffer(bytes), "시험 대본 쓰기: " + path)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition

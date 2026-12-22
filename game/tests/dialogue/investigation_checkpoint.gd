extends SceneTree

const Controls = preload("res://tests/dialogue/module_save_controls.gd")

const Investigation = preload("res://scenes/dialogue/modules/investigation/investigation.gd")
const Search = preload("res://dialogue/search.gd")
const ProgramSource = preload("res://scenes/dialogue/slot_restore.gd")
const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const PROGRAM := "res://tests/dialogue/fixtures/investigation_checkpoint/program.json"
const ENTRY := {"site": 7, "phase": "selecting", "checked": [], "focus": "A"}

var _directory := ProjectSettings.globalize_path("res://../build/tmp").path_join(
	"investigation-checkpoint-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
)
var _view: View
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var data := ProgramSource.read_program(PROGRAM)
	if _check(not data.has("error"), "컴파일된 조사 대본을 읽는다"):
		var report := Search.explore(data["program"])
		var indices: Array = report["taken_branches"].map(
			func(branch: Dictionary) -> int: return branch["index"]
		)
		_check(
			report["ok"] and report["complete"] and 0 in indices and 1 in indices,
			"씬 없이 컴파일된 두 후속 대기점과 엔딩에 도달한다: %s" % [report]
		)
		_view = ViewScene.instantiate()
		_view.autostart = false
		_view.slots_path = _directory
		_view.playback_settings.instant_text = true
		root.add_child(_view)
		_view.play_file(PROGRAM)
		await _exercise()
		_view.free()
	if DirAccess.dir_exists_absolute(_directory):
		for name: String in DirAccess.get_files_at(_directory):
			_check(DirAccess.remove_absolute(_directory.path_join(name)) == OK, "시험 슬롯을 지운다")
		_check(DirAccess.remove_absolute(_directory) == OK, "시험 폴더를 지운다")
	if _failures == 0:
		print("컴파일된 현장조사 저장·복원·되감기와 두 후속 대기점 검사 통과")
	quit(0 if _failures == 0 else 1)


func _exercise() -> void:
	var anchor := _view._history.current.duplicate(true)
	_advance()
	var scene := _investigation()
	if not _check(
		scene != null and scene.snapshot() == ENTRY,
		"저장판이 있는 실제 등록이 첫 영역의 빈 조사로 시작한다: " + _view.status.text
	):
		return
	_check(Controls.matches(_view, false), "모듈 입력 중 빠른 버튼을 숨긴다")
	_check(Controls.checks_quick_keys(_view), "저장 가능 단계에서 F5는 슬롯을 보존하고 F9 확인 취소는 호출을 유지한다")
	_tap(KEY_RIGHT)
	await _read_focused_area()
	if not _check(
		scene.get_checked_ids() == ["B"] and scene.can_save(),
		(
			"선택 영역만 읽어 확인한다: 포커스 %s, 확인 %s, 조각 %s"
			% [scene.get_focus_id(), scene.get_checked_ids(), _view._module_call.lines_playing]
		)
	):
		return
	var backlog := _view._module_call.backlog.duplicate(true)
	var current: Dictionary = scene.snapshot()
	var save: Button = _view.get_node("Slots/Margin/Layout/Slot1/Save")
	_check(not save.disabled, "영역 선택 대기는 슬롯 저장을 허용한다")
	_view._save_slot(1)
	var bytes := FileAccess.get_file_as_bytes(_slot(1))
	var saved: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	if not _check(saved is Dictionary, "선택 대기에서 슬롯에 저장한다"):
		return
	var module: Dictionary = saved["current"]["module"]
	_check(
		(
			module["version"] == 1
			and module["entry"]["checked"].is_empty()
			and module["entry"]["focus"] == "A"
			and module["current"]["checked"] == ["B"]
			and module["current"]["focus"] == "B"
			and module["entry_backlog"] == anchor["backlog"]
			and saved["current"]["backlog"] == backlog
			and (
				backlog.map(func(line: Dictionary) -> String: return line["text_key"])
				== ["진입글", "선택글"]
			)
		),
		"진입과 현재의 포커스·확인 집합·백로그를 각각 기록한다"
	)

	_tap(KEY_LEFT)
	_tap(KEY_ENTER)
	_check(Controls.rejects_save(_view, "대사 조각"), "저장 불가 단계에서 F5로 거절 이유를 알린다")
	_view._save_slot(1)
	var message: Label = _view.get_node("Slots/Margin/Layout/Message")
	_check(
		(
			save.disabled
			and "대사 조각" in message.text
			and FileAccess.get_file_as_bytes(_slot(1)) == bytes
		),
		"필수 조각 재생 중 저장을 거절하고 기존 슬롯 바이트를 보존한다"
	)
	_reject_damaged(saved)
	if not _check(
		_view.rewind() and _investigation() == null and _view._history.current == anchor,
		"조각 중 되감으면 조사 전체를 취소하고 직전 본편 대기점으로 간다"
	):
		return
	_view._load_slot(1)
	scene = _investigation()
	if not _check(
		(
			scene != null
			and scene.can_save()
			and scene.snapshot() == current
			and scene.has_focus()
			and _view._module_call.backlog == backlog
			and not _view._module_call.lines_playing
			and not _view.get_node("Dialogue/Line").visible
		),
		"확인 집합·포커스·백로그를 그대로 복원하고 조각을 재생하지 않는다: " + message.text
	):
		return
	_tap(KEY_ENTER)
	_check(not _view._module_call.lines_playing, "복원된 확인 영역은 다시 열리지 않는다")
	await _finish_and_rewind(anchor)


func _finish_and_rewind(anchor: Dictionary) -> void:
	_tap(KEY_LEFT)
	await _read_focused_area()
	_check(_at_followup("둘다후속글", 5), "복원 뒤 필수 영역까지 읽으면 두 영역 결과를 받는다")
	_check(Controls.matches(_view, true), "대사로 돌아오면 빠른 버튼을 다시 표시한다")
	_check(_view._history.previous.size() == 2, "영역마다가 아니라 호출 진입점만 이력에 둔다")
	if not _check(_view.rewind(), "결과 직후 돌아갈 수 있다"):
		return
	var scene := _investigation()
	if not _check(
		(
			scene != null
			and scene.snapshot() == ENTRY
			and _view._module_call.backlog == anchor["backlog"]
			and _view._module_call.entry["state"]["점수"] == 0
		),
		"되감은 조사의 확인 집합·포커스·백로그와 결과 전 상태는 최초 진입과 같다"
	):
		return
	await _read_focused_area()
	if _check(_at_followup("필수후속글", 2), "되감은 조사에서 필수 영역만 읽어 다른 결과를 받는다"):
		_advance()
		_check(
			_view.status.text == "엔딩" and _view._history.current["event"]["값"] == "필수엔딩",
			"두 번째 진행도 엔딩까지 끝낸다"
		)


func _reject_damaged(saved: Dictionary) -> void:
	var call := _view._module_call
	var history := _view._history
	var backlog := call.backlog.duplicate(true)
	var message: Label = _view.get_node("Slots/Margin/Layout/Message")
	for patch: Array in [
		["entry", "focus", "X"],
		["current", "site", 8],
		["current", "site", "7"],
		["current", "phase", "reading"],
		["current", "focus", 2],
		["current", "checked", {}],
		["current", "checked", [true]],
		["current", "checked", ["X"]],
		["current", "checked", ["B", "B"]],
		["current", "checked", ["A", "B"]],
	]:
		var damaged := saved.duplicate(true)
		damaged["current"]["module"][patch[0]][patch[1]] = patch[2]
		var bytes := JSON.stringify(damaged).to_utf8_buffer()
		var file := FileAccess.open(_slot(2), FileAccess.WRITE)
		if not _check(file != null, "손상 슬롯을 연다"):
			return
		var written := file.store_buffer(bytes)
		file.close()
		if not _check(written, "손상 슬롯을 쓴다"):
			return
		_view._load_slot(2)
		if not _check(
			(
				"슬롯 2" in message.text
				and "사본을 복원할 수 없습니다" in message.text
				and _view._history == history
				and _view._module_call == call
				and call.lines_playing
				and call.backlog == backlog
				and FileAccess.get_file_as_bytes(_slot(2)) == bytes
			),
			"손상 사본을 거절하고 조각·백로그·이력·슬롯을 보존한다: %s · %s" % [patch, message.text]
		):
			return


func _at_followup(text: String, score: int) -> bool:
	var point := _view._history.current
	return point["event"].get("글") == text and point["state"]["점수"] == score


func _investigation() -> Investigation:
	var call := _view._module_call
	return call.scene as Investigation if call != null else null


func _read_focused_area() -> void:
	_tap(KEY_ENTER)
	var call := _view._module_call
	if not _check(call != null and call.lines_playing, "별도 Enter로 포커스 영역의 조각을 연다"):
		return
	await process_frame
	await process_frame
	_tap(KEY_ENTER)
	for frame in range(3):
		await physics_frame
		await process_frame
	await process_frame


func _advance() -> void:
	_view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()


func _tap(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _slot(id: int) -> String:
	return _directory.path_join("%d.json" % id)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition

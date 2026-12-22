extends Node

const TitleScene = preload("res://scenes/title/title.tscn")
const View = preload("res://scenes/dialogue/view.gd")
const Search = preload("res://dialogue/search.gd")
const Condition = preload("res://dialogue/condition.gd")
const SAMPLE_LINES := [32, 128, 300, 520, 1800, 3300]

var _view: View
var _line := 0
var _choices := 0
var _modules := 0
var _saves: Array[Dictionary] = []
var _transitions: Array[int] = []
var _lines: Array[int] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var title := TitleScene.instantiate()
	title.data_directory = OS.get_cmdline_user_args()[0]
	add_child(title)
	if (
		not OS.is_debug_build()
		or not get_node("/root/DialogueSystemSettings").change("duel_timing", false)
	):
		_fail("메모리 측정용 디버그 빌드 또는 비무 설정 확인 필요")
		return
	var start := Time.get_ticks_usec()
	title.get_node("Menu/Buttons/NewGame").pressed.emit()
	var start_us := Time.get_ticks_usec() - start
	_view = title.get_node("DialogueView")
	if _view._history.current.is_empty() or _view.tr("규모_00_001") == "규모_00_001":
		_fail("시작 대기점 또는 한국어 번역 누락")
		return
	_view._read_history.read_error.connect(func(message: String) -> void: push_error(message))
	var panel := _view.get_node("Dialogue")
	panel.instant_text = true
	panel._reveal_all()
	var advance: Button = panel.get_node("Line/Margin/Text/Advance")
	var steps := 0
	while _view._running and steps < 3500:
		await get_tree().process_frame
		steps += 1
		if _view.get_node("SaveMessage").text != "":
			_fail(_view.get_node("SaveMessage").text)
			return
		if _view._module_call != null:
			_tap()
			continue
		if panel.get_node("Options").visible:
			panel.get_node("Options/Margin").get_child(0).get_child(0).pressed.emit()
			_choices += 1
			continue
		if not panel.get_node("Line").visible:
			_fail("대기점 누락")
			return
		_line += 1
		var key := "규모_%02d_%03d" % [floori((_line - 1) / 300.0), (_line - 1) % 300 + 1]
		if _view._history.current.event["글"] != key:
			_fail("대사 순서 불일치")
			return
		if _line in SAMPLE_LINES:
			if not _round_trip():
				_fail("저장·복원 불일치")
				return
			await get_tree().process_frame
		start = Time.get_ticks_usec()
		advance.pressed.emit()
		var elapsed := Time.get_ticks_usec() - start
		if _view._module_call != null:
			_modules += 1
		elif _line % 300 == 0 and _line < 3300:
			_transitions.append(elapsed)
		elif panel.get_node("Line").visible:
			_lines.append(elapsed)
	_report(start_us)


func _report(start_us: int) -> void:
	if (
		_view.status.text != "엔딩"
		or _view._history.current["event"]["값"] != "규모완주"
		or _line != 3300
		or _choices != 66
		or _modules != 5
		or _view._clues.size() != 4
		or _transitions.size() != 10
		or _view._history.current.checkpoint_refs.size() != 11
	):
		_fail("완주 검증 실패 · " + _view.status.text)
		return
	var early := _lines.slice(0, 200)
	var late := _lines.slice(-200)
	early.sort()
	late.sort()
	_lines.sort()
	var start := Time.get_ticks_usec()
	var data := View.SlotRestore.read_program(View.PROGRAM_PATH)
	var read_us := Time.get_ticks_usec() - start
	if data.has("error") or data.program != _view._program:
		_fail("실행 대본 다시 읽기 실패")
		return
	var results := {
		"godot": Engine.get_version_info().string,
		"start_us": start_us,
		"read_us": read_us,
		"transitions_us": _transitions,
		"line_count": _line,
		"line_samples": _lines.size(),
		"line_median_us": _median(_lines),
		"first_200_us": _median(early),
		"last_200_us": _median(late),
		"line_p95_us": _lines[ceili(_lines.size() * 0.95) - 1],
		"slots": _saves,
		"memory": _memory(),
	}
	start = Time.get_ticks_usec()
	var report := Search.explore(_view._program)
	results.search_us = Time.get_ticks_usec() - start
	results.visited = report.visited
	results.edges = report.edges
	results.complete = report.complete
	if not report.ok:
		if (
			report.complete
			or report.diagnostics.size() != 1
			or report.diagnostics[0].kind != "incomplete"
		):
			_fail("예상하지 못한 분기 오류 · " + str(report.diagnostics).left(500))
			return
		var stop: Dictionary = report.diagnostics[0]
		results.limit = stop.limit
		results.pending = stop.pending
		results.cursor = stop.path.back().cursor
	print("SCALE ", JSON.stringify(results))
	get_tree().quit()


func _median(sorted: Array[int]) -> float:
	var mid := sorted.size() >> 1
	return (sorted[mid] + sorted[(sorted.size() - 1) >> 1]) * 0.5


func _tap() -> void:
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.physical_keycode = KEY_ENTER
		key.pressed = pressed
		get_viewport().push_input(key, true)


func _round_trip() -> bool:
	var point := _view._history.current.duplicate(true)
	# JSON의 정수 기본값도 처음에는 float다. 슬롯 검증기가 복원하는 정수형과 대조한다.
	for id: String in point.state:
		if _view._program.variables[id]["타입"] == "정수":
			if not Condition.is_script_integer(point.state[id]):
				return false
			point.state[id] = int(point.state[id])
	var start := Time.get_ticks_usec()
	var error := _view._write_slot(1)
	var save_us := Time.get_ticks_usec() - start
	if not error.is_empty():
		push_error(error)
		return false
	var path := _view.slots_path.path_join("1.json")
	var size := FileAccess.get_file_as_bytes(path).size()
	var digest := FileAccess.get_sha256(path)
	start = Time.get_ticks_usec()
	var rewound := _view.rewind()
	var rewind_us := Time.get_ticks_usec() - start
	if not rewound or point.cursor == _view._history.current.cursor:
		return false
	start = Time.get_ticks_usec()
	error = _view._restore_slot(1)
	var restore_us := Time.get_ticks_usec() - start
	if not error.is_empty():
		push_error(error)
		return false
	_saves.append(
		{
			"line": _line,
			"save_us": save_us,
			"restore_us": restore_us,
			"rewind_us": rewind_us,
			"bytes": size,
			"sha256": digest,
			"checkpoints": point.checkpoint_refs.size(),
			"history": _view._history.previous.size(),
			"backlog": point.backlog.size()
		}
	)
	return size > 0 and digest.length() == 64 and point == _view._history.current


func _memory() -> Dictionary:
	# 완주한 시험 세션에서만 참조를 순서대로 놓아 공유 중인 대사를 여러 번 세지 않는다.
	var history := _view._history
	var before := OS.get_static_memory_usage()
	_view._open_backlog()
	var panel_bytes := OS.get_static_memory_usage() - before
	var entries: int = history.current.backlog.size()
	before = OS.get_static_memory_usage()
	history.current.erase("backlog")
	for point: Dictionary in history.previous:
		entries += point.backlog.size()
		point.erase("backlog")
	var without_log := OS.get_static_memory_usage()
	history.previous.clear()
	var without_history := OS.get_static_memory_usage()
	return {
		"backlog_entries": entries,
		"backlog_bytes": before - without_log,
		"history_bytes": without_log - without_history,
		"panel_bytes": panel_bytes,
	}


func _fail(reason: String) -> void:
	push_error("규모 시험 %d줄 · %s" % [_line, reason])
	get_tree().quit(1)

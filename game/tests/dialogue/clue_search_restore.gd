extends SceneTree

const Search = preload("res://dialogue/search.gd")
const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const FIXTURE := "res://tests/dialogue/fixtures/clue_search/restore.json"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var program: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	if not _check(program is Dictionary, "복원 갈래 시험 JSON을 읽는다"):
		quit(1)
		return
	var directory := ProjectSettings.globalize_path("res://../build/tmp").path_join(
		"clue-restore-search-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	if not _check(DirAccess.make_dir_recursive_absolute(directory) == OK, "격리된 시험 경로를 만든다"):
		quit(1)
		return
	var view := ViewScene.instantiate() as View
	view.autostart = false
	view.clues_path = directory.path_join("clues.json")
	view.slots_path = directory.path_join("saves")
	root.add_child(view)
	view.playback_settings.instant_text = true
	var restored := await _replay(view)
	view.free()
	if not restored.is_empty():
		_test_search(program, restored)
	_cleanup(directory)
	if _failures == 0:
		print("복원 대기점 분기 검사 통과")
	quit(0 if _failures == 0 else 1)


func _replay(view: View) -> Dictionary:
	view.play_file(FIXTURE)
	var saved := view._history.current.duplicate(true)
	if not _check(
		saved.get("cursor") == _cursor("저장점") and view._clues.is_empty(), "저장할 대기점에 단서 없이 도달"
	):
		return {}
	view._save_slot(1)
	if not _check(FileAccess.file_exists(view.slots_path.path_join("1.json")), "첫 슬롯에 저장"):
		return {}
	_advance(view)
	if not _check(
		(
			view.status.text == "엔딩"
			and view._history.current["event"]["값"] == "발견"
			and view._clues == {"표식": true}
			and view._history.current["state"]["시험.저장당시"] == false
		),
		"저장 뒤에만 단서가 켜지고 일반 상태가 바뀜"
	):
		return {}
	var before_load: Dictionary = view._history.current["cursor"].duplicate()
	view._load_slot(1)
	var current := view._history.current
	if not _check(
		current == saved and view._clues == {"표식": true}, "실제 슬롯 복원으로 일반 상태만 돌아오고 단서는 유지"
	):
		return {}
	var path: Array[Dictionary] = [
		{"cursor": saved["cursor"], "save_slot": 1},
		{"cursor": before_load, "load_slot": 1},
	]
	var point := {
		"cursor": current["cursor"], "state": current["state"], "clues": view._clues, "path": path
	}
	# 복원 처리와 같은 프레임의 진행 입력은 화면에서 무시한다.
	var restored_frame := Engine.get_process_frames()
	while Engine.get_process_frames() == restored_frame:
		await process_frame
	_advance(view)
	if not _check(
		view.status.text == "엔딩" and view._history.current["event"]["값"] == "옛기억",
		"복원한 대사를 진행한 결과: " + view.status.text
	):
		return {}
	return point


func _test_search(program: Dictionary, restored: Dictionary) -> void:
	var baseline := Search.explore(program)
	var gaps: Dictionary = _diagnostic(baseline, "unreachable").get("locations", {})
	_check(
		not baseline["ok"] and baseline["complete"] and gaps.get("scenes") == ["복원길"],
		"단서를 가지고 새 게임을 해도 복원길에는 닿지 않음"
	)
	var points: Array[Dictionary] = [restored, restored]
	var report := Search.new()._explore(program, 13, 10, points)
	_check(
		report["ok"] and report["complete"] and report["visited"] == 13 and report["edges"] == 10,
		"실제 복원 대기점으로 옛기억에 도달하고 중복 대기점은 한 번만 조사: " + str(report)
	)

	var limited := Search.new()._explore(program, 1, 10, points)
	var detail := _diagnostic(limited, "incomplete")
	_check(
		(
			not limited["ok"]
			and not limited["complete"]
			and detail.get("limit") == "nodes"
			and detail.get("clue_mask") == 1
			and detail.get("visited") == 1
			and detail.get("pending") == 1
		),
		"복원 대기점 등록도 공용 노드 한도를 사용"
	)
	limited = Search.new()._explore(program, 13, 4, points)
	detail = _diagnostic(limited, "incomplete")
	var path: Array[Dictionary] = restored["path"].duplicate()
	path.append({"cursor": _cursor("저장점", 1), "choice": null})
	_check(
		(
			not limited["ok"]
			and not limited["complete"]
			and detail.get("limit") == "edges"
			and detail.get("clue_mask") == 1
			and detail.get("edges") == 4
			and detail.get("path") == path
		),
		"복원 대기점에서 한도에 걸리면 저장·획득·복원 경로를 보고: " + str(detail)
	)


func _cleanup(directory: String) -> void:
	for path: String in ["saves/1.json", "saves", "clues.json"]:
		var target := directory.path_join(path)
		if FileAccess.file_exists(target) or DirAccess.dir_exists_absolute(target):
			_check(DirAccess.remove_absolute(target) == OK, "시험 경로 정리: " + path)
	_check(DirAccess.remove_absolute(directory) == OK, "시험 폴더 정리")


func _diagnostic(report: Dictionary, kind: String) -> Dictionary:
	for item: Dictionary in report["diagnostics"]:
		if item["kind"] == kind:
			return item
	return {}


func _cursor(scene: String, index: int = 0) -> Dictionary:
	return {"scene": scene, "index": index}


func _advance(view: View) -> void:
	view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()


func _check(passed: bool, message: String) -> bool:
	if not passed:
		_failures += 1
		push_error(message)
	return passed

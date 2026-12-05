extends SceneTree

const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const Stage = preload("res://scenes/dialogue/stage.gd")
const Slots = preload("res://dialogue/slots.gd")
const Duel = preload("res://tests/dialogue/fixtures/module_restore/duel.gd")
const A_WAIT := {"scene": "시작", "index": 2}
const B_WAIT := {"scene": "둘째", "index": 2}
const PROGRAM := {
	"entry": "시작",
	"characters": {},
	"assets": {},
	"clues": {"표식": {"타입": "논리", "기본값": false}},
	"variables":
	{
		"부상": {"타입": "정수", "최소": 0, "최대": 10, "기본값": 0},
		"승패": {"타입": "문자열열거", "허용값": ["미정", "승리", "패배"], "기본값": "미정"},
	},
	"modules":
	{
		"비무":
		{
			"씬": "res://tests/dialogue/fixtures/module_restore/duel.tscn",
			"인자형": {"층": "정수"},
			"결과": [Duel.WIN, Duel.LOSE],
			"저장판": 1,
		}
	},
	"scenes":
	{
		"시작":
		[
			{"op": "대사", "인물": null, "글": "처음"},
			{"op": "복귀점", "값": "A"},
			{
				"op": "선택",
				"값":
				[
					{"글": "도전", "조건": ["==", "단서.표식", false], "이동": "사이"},
					{"글": "기억", "조건": ["==", "단서.표식", true], "이동": "기억길"},
				],
			},
			{"op": "엔딩", "값": "끝"},
		],
		"사이":
		[
			{"op": "설정", "값": {"부상": 2}},
			{"op": "대사", "인물": null, "글": "중간"},
			{"op": "이동", "값": "둘째"},
		],
		"둘째":
		[
			{"op": "무대 연출", "값": {"종류": "음량", "목표": 70, "시간": 0, "기다림": false}},
			{"op": "복귀점", "값": "B"},
			{"op": "대사", "인물": null, "글": "둘째"},
			{"op": "무대 연출", "값": {"종류": "음량", "목표": 40, "시간": 30000, "기다림": false}},
			{"op": "설정", "값": {"부상": 9}},
			{
				"op": "플레이",
				"값":
				{
					"모듈": "비무",
					"인자": {"층": 2},
					"받기": {"승패": {"설정": "승패"}},
				},
			},
			{"op": "분기", "값": [{"조건": ["==", "승패", "패배"], "이동": "실패"}, {"이동": "끝"}]},
		],
		"실패":
		[
			{"op": "무대 연출", "값": {"종류": "대기", "시간": 30000, "기다림": true}},
			{"op": "단서획득", "값": "표식"},
			{"op": "강제회귀", "값": {"구간": "A", "과거": true}},
		],
		"기억길": [{"op": "강제회귀", "값": {"구간": "B", "과거": true}}],
		"끝": [{"op": "엔딩", "값": "끝"}],
	},
}

var _root := "user://regression-restore-%s-%s" % [OS.get_process_id(), Time.get_ticks_usec()]
var _directory: String
var _view: View
var _stage: Stage
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _failure_path("success")
	await _failure_path("corrupt")
	await _failure_path("empty")
	await _capture_failure()
	_remove_tree(_root)
	if _failures == 0:
		print("강제회귀 복원 검사 통과")
	quit(0 if _failures == 0 else 1)


func _failure_path(case_name: String) -> void:
	var program := PROGRAM.duplicate(true)
	if case_name == "empty":
		program["scenes"]["시작"][2]["값"].pop_back()
	if not _new_game(case_name, program):
		return
	await _advance()
	var a := _view._history.current.duplicate(true)
	var a_history := _view._history.previous.duplicate(true)
	if not _check(
		a["cursor"] == A_WAIT and a["checkpoint_refs"].has("A") and a["backlog"].size() == 1,
		"A의 선택 대기점과 이전 대사를 한 번만 기록한다"
	):
		_view.free()
		return
	_choose()
	_check(_view._write_slot(1).is_empty(), "B 이전 대기점을 수동 슬롯에 저장한다")
	await _advance()
	var b := _view._history.current.duplicate(true)
	var b_history := _view._history.previous.duplicate(true)
	var refs: Dictionary = b["checkpoint_refs"]
	var auto_path := _slot_directory().path_join("auto.json")
	var auto_bytes := FileAccess.get_file_as_bytes(auto_path)
	var auto := _view._slot_store.load_slot(Slots.AUTO)
	if not _check(
		(
			b["cursor"] == B_WAIT
			and b["current_checkpoint"] == "B"
			and refs.has_all(["A", "B"])
			and auto.has("history")
			and auto["history"].current == b
			and b["backlog"].size() == 3
		),
		"B 첫 대사는 참조를 확정한 뒤 자동 저장하며 백로그에 중복되지 않는다"
	):
		_view.free()
		return
	var checkpoint_path := _checkpoint_directory().path_join(refs["A"] + ".json")
	var checkpoint_files := DirAccess.get_files_at(_checkpoint_directory())
	await _advance()
	var call := _view._module_call
	if not _check(call != null and call.entry["state"]["부상"] == 9, "실패 모듈은 부상 9로 시작한다"):
		_view.free()
		return
	call.scene.finished.emit(Duel.LOSE)
	await process_frame
	var wait := _view._effect_wait
	if not _check(wait != null, "실패 결과 뒤 대기 연출에 도착한다"):
		_view.free()
		return
	_view.get_node("Dialogue/PlaybackControls/Skip").button_pressed = true
	_check(
		(
			_view._effect_wait == wait
			and not FileAccess.file_exists(_directory.path_join("clues.json"))
			and checkpoint_files == DirAccess.get_files_at(_checkpoint_directory())
		),
		"읽음 스킵 선조회는 회귀에서 멈추고 복귀점과 단서를 쓰지 않는다"
	)
	var damaged := "손상된 복귀점".to_utf8_buffer()
	if case_name == "corrupt":
		_check(_write(checkpoint_path, damaged), "선조회 이후 디스크의 A 사본을 손상시킨다")
	var delayed := _stage._effects["music"]
	_view.playback_settings.auto_advance = true
	_stage._effects["wait"].tween.custom_step(31.0)
	_check(_view._clues == {"표식": true}, "회귀 전 획득한 전역 단서를 유지한다")
	_check(
		(
			FileAccess.get_file_as_bytes(auto_path) == auto_bytes
			and checkpoint_files == DirAccess.get_files_at(_checkpoint_directory())
		),
		"회귀 실행은 자동 슬롯과 복귀점 파일 목록을 고치지 않는다"
	)
	if case_name != "success":
		var reason := "해시" if case_name == "corrupt" else "보이는 선택지가 없습니다"
		_check(
			(
				"실패:3 강제회귀" in _view.status.text
				and reason in _view.status.text
				and _view._history.current == b
				and _view._history.previous == b_history
				and _stage.snapshot() == b["stage"]
			),
			"회귀 실패는 위치·원인을 표시하고 마지막 대기점과 무대를 보존한다: " + case_name
		)
		if case_name == "corrupt":
			_check(FileAccess.get_file_as_bytes(checkpoint_path) == damaged, "손상된 원본은 보존한다")
		_view.free()
		return
	a["checkpoint_refs"] = refs
	a["event"]["options"] = ["기억"]
	_check(
		(
			_view._history.current == a
			and _view._history.previous == a_history
			and _stage.snapshot() == a["stage"]
			and _stage._effects.is_empty()
			and not _view.playback_settings.auto_advance
			and not _view.get_node("Dialogue/PlaybackControls/Skip").button_pressed
		),
		"모듈 실패 이후 A의 위치·상태·무대·백로그·이력을 즉시 복원하고 선택지를 갱신한다"
	)
	delayed.completed.emit()
	_view._on_effect_completed(wait)
	_view._on_module_finished(Duel.WIN, call, {})
	_check(
		_view._history.current == a and _stage.snapshot() == a["stage"],
		"이전 모듈과 연출의 늦은 완료는 A를 진행시키지 않는다"
	)
	_choose()
	_check(
		(
			_view._history.current == b
			and _view._history.previous == b_history
			and _stage.snapshot() == b["stage"]
		),
		"A에서도 이미 방문한 B로 명시적으로 돌아간다"
	)
	_view.free()
	_restart(auto_bytes, b)


func _restart(auto_bytes: PackedByteArray, b: Dictionary) -> void:
	var saved := View.read_slot_start(
		_directory.path_join("program.json"), _slot_directory(), Slots.AUTO
	)
	if not _check(saved.has("history"), "다른 세션에서 자동 슬롯을 읽는다: " + saved.get("error", "")):
		return
	_open_view(saved)
	_check(_view._history.current == b, "재시작 후 B 대기점은 A·B를 모두 가진다")
	_check(_view.rewind() and _only_a(), "B 이전으로 되감으면 이 대기점의 A만 남는다")
	_check(_view._restore_slot(Slots.AUTO).is_empty() and _view._history.current == b, "B로 다시 로드한다")
	_check(_view._restore_slot(1).is_empty() and _only_a(), "B 이전 슬롯은 디스크의 B를 합치지 않는다")
	_check(
		FileAccess.get_file_as_bytes(_slot_directory().path_join("auto.json")) == auto_bytes,
		"되감기와 로드는 자동 슬롯을 덮어쓰지 않는다"
	)
	_view.free()


func _capture_failure() -> void:
	var program := PROGRAM.duplicate(true)
	program["scenes"]["시작"].insert(1, {"op": "무대 연출", "값": {"종류": "대기", "시간": 30000, "기다림": true}})
	if not _new_game("write", program):
		return
	var auto_path := _slot_directory().path_join("auto.json")
	var auto_bytes := FileAccess.get_file_as_bytes(auto_path)
	var point := _view._history.current
	_view.get_node("Dialogue/PlaybackControls/Skip").button_pressed = true
	_view._read_history.confirm("처음")
	await _advance()
	if _check(
		(
			_view._effect_wait != null
			and _view._history.current == point
			and not DirAccess.dir_exists_absolute(_checkpoint_directory())
		),
		"앞선 연출을 기다리는 동안 복귀점을 쓰거나 공개하지 않는다"
	):
		var blocked := "기존 파일".to_utf8_buffer()
		_check(_write(_checkpoint_directory(), blocked), "복귀점 저장 경로를 파일로 막는다")
		_stage._effects["wait"].tween.custom_step(31.0)
		_check(
			(
				"시작:3 복귀점" in _view.status.text
				and _view._history.current == point
				and _view._history.previous.is_empty()
				and point["checkpoint_refs"].is_empty()
				and FileAccess.get_file_as_bytes(auto_path) == auto_bytes
				and FileAccess.get_file_as_bytes(_checkpoint_directory()) == blocked
			),
			"복귀점 쓰기에 실패하면 이전 진행과 기존 파일을 보존한다"
		)
	_view.free()


func _new_game(case_name: String, program: Dictionary) -> bool:
	_directory = _root.path_join(case_name)
	var path := _directory.path_join("program.json")
	var contents := JSON.stringify(program)
	if not _check(
		(
			DirAccess.make_dir_recursive_absolute(_directory) == OK
			and _write(path, contents.to_utf8_buffer())
		),
		"시험 대본을 저장한다"
	):
		return false
	_open_view()
	_view.play(program, contents.sha256_text())
	return _check(not _view._history.current.is_empty(), "첫 대기점에 도착한다")


func _open_view(saved := {}) -> void:
	_view = ViewScene.instantiate()
	_view.autostart = false
	_view.autosave_enabled = true
	_view.playback_settings.instant_text = true
	_view.slots_path = _slot_directory()
	_view.clues_path = _directory.path_join("clues.json")
	if not saved.is_empty():
		_view.prepare_slot_start(saved)
	root.add_child(_view)
	_stage = _view.get_node("Stage")


func _only_a() -> bool:
	var current := _view._history.current
	return current["current_checkpoint"] == "A" and current["checkpoint_refs"].keys() == ["A"]


func _advance() -> void:
	await process_frame
	_view.get_node("Dialogue")._on_advance()


func _choose() -> void:
	_view.get_node("Dialogue")._choices.get_child(0).pressed.emit()


func _slot_directory() -> String:
	return _directory.path_join("saves")


func _checkpoint_directory() -> String:
	return _slot_directory().path_join("checkpoints")


func _write(path: String, data: PackedByteArray) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	return file != null and file.store_buffer(data)


func _remove_tree(path: String) -> void:
	for child in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(child))
	for child in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(child))
	DirAccess.remove_absolute(path)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition

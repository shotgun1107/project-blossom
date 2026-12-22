extends SceneTree

const Search = preload("res://dialogue/search.gd")
const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const TitleScene = preload("res://scenes/title/title.tscn")
const Stage = preload("res://scenes/dialogue/stage.gd")
const Slots = preload("res://dialogue/slots.gd")
const History = preload("res://dialogue/history.gd")
const Duel = preload("res://tests/dialogue/fixtures/module_restore/duel.gd")
const A_WAIT := {"scene": "시작", "index": 2}
const B_WAIT := {"scene": "둘째", "index": 2}
const DUEL_COMMAND := {
	"op": "플레이",
	"값": {"모듈": "비무", "인자": {"층": 2}, "받기": {"승패": {"설정": "승패"}}},
}
const FAILURE_REASONS := {
	"corrupt": ["복귀점 A", "해시"],
	"visit_missing": ["복귀점 B", "파일을 열 수 없습니다"],
	"visit_corrupt": ["복귀점 B", "해시"],
	"entry_rejected": ["history[1]", "비무의 진입 사본을 복원할 수 없습니다"],
	"empty": ["보이는 선택지가 없습니다"],
}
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
			DUEL_COMMAND,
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


class CountingSlots:
	extends Slots
	var checkpoint_reads: Array[String] = []
	var slot_reads := 0

	func _checkpoint_text(path: String, digest: String) -> Dictionary:
		checkpoint_reads.append(digest)
		return super._checkpoint_text(path, digest)

	func load_slot(slot: int) -> Dictionary:
		slot_reads += 1
		return super.load_slot(slot)

	func reset_reads() -> void:
		checkpoint_reads.clear()
		slot_reads = 0


var _root := "user://regression-restore-%s-%s" % [OS.get_process_id(), Time.get_ticks_usec()]
var _directory: String
var _view: View
var _stage: Stage
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	ProjectSettings.set_setting("blossom/debug_ui", true)
	await _failure_path("success")
	await _failure_path("entry_ok")
	for case_name: String in FAILURE_REASONS:
		await _failure_path(case_name)
	await _capture_failure()
	await _confirm_checkpoint()
	await _revisit_checkpoint()
	await _run_state()
	await _line_notice()
	await _resume_checkpoint_notice()
	_remove_tree(_root)
	if _failures == 0:
		print("강제회귀 복원 검사 통과")
	quit(0 if _failures == 0 else 1)


func _failure_path(case_name: String) -> void:
	var program := PROGRAM.duplicate(true)
	var expected_a := A_WAIT.duplicate()
	if case_name == "empty":
		program["scenes"]["시작"][2]["값"].pop_back()
	elif case_name in ["entry_rejected", "entry_ok"]:
		# 대역은 정수 인자 3으로 시작할 수 있지만 그 인자로 진입 사본을 복원할 수는 없다.
		var prior_module := DUEL_COMMAND.duplicate(true)
		if case_name == "entry_rejected":
			prior_module["값"]["인자"]["층"] = 3
		program["scenes"]["시작"].insert(1, prior_module)
		expected_a["index"] += 1
	if not _new_game(case_name, program):
		return
	await _advance()
	if case_name in ["entry_rejected", "entry_ok"]:
		await _finish_prior_module()
	var a := _view._history.current.duplicate(true)
	var a_history := _view._history.previous.duplicate(true)
	if not _check(
		a["cursor"] == expected_a and a["checkpoint_refs"].has("A") and a["backlog"].size() == 1,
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
	var checkpoints := _checkpoint_bytes()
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
			and checkpoints == _checkpoint_bytes()
		),
		"읽음 스킵 선조회는 회귀에서 멈추고 복귀점과 단서를 쓰지 않는다"
	)
	var id := "B" if case_name.begins_with("visit_") else "A"
	var checkpoint_path := _checkpoint_directory().path_join(refs[id] + ".json")
	var damaged := "손상된 복귀점".to_utf8_buffer()
	if case_name.ends_with("corrupt"):
		_check(_write(checkpoint_path, damaged), "선조회 이후 %s 사본을 손상시킨다" % id)
	elif case_name == "visit_missing":
		_check(DirAccess.remove_absolute(checkpoint_path) == OK, "선조회 이후 B 사본을 없앤다")
	checkpoints = _checkpoint_bytes()
	var delayed := _stage._effects["music"]
	_view.playback_settings.auto_advance = true
	_stage._effects["wait"].tween.custom_step(31.0)
	_check(_view._clues == {"표식": true}, "회귀 전 획득한 전역 단서를 유지한다")
	_check(
		(
			FileAccess.get_file_as_bytes(auto_path) == auto_bytes
			and checkpoints == _checkpoint_bytes()
		),
		"회귀 실행은 자동 슬롯과 복귀점 파일 바이트를 고치지 않는다"
	)
	if FAILURE_REASONS.has(case_name):
		var message := _view.status.text
		var reasons: Array = FAILURE_REASONS[case_name]
		_check(
			(
				"실패:3 강제회귀" in message
				and reasons.all(func(reason: String) -> bool: return reason in message)
				and _view._history.current == b
				and _view._history.previous == b_history
				and _stage.snapshot() == b["stage"]
			),
			"회귀 실패는 위치·원인을 표시하고 마지막 대기점과 무대를 보존한다: " + case_name
		)
		_view.free()
		return
	a["regression_notice"] = ["표식"]
	a["checkpoint_refs"] = refs
	a["event"]["options"] = ["기억"]
	_check(
		(
			_view._history.current == a
			and _same_saved_history(a_history)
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
	var panel := _view.get_node("Dialogue")
	var retry: Button = panel.get_node("Regression/Details/ChooseAgain")
	var option: Button = panel._choices.get_child(0)
	_check(
		(
			root.gui_get_focus_owner() == retry
			and "표식" in panel.get_node("Regression/Details/Memory").text
			and option.get_child(0).text == "새 선택"
		),
		"강제 회귀는 남은 기억과 새 선택을 표시하고 복귀 안내에 초점을 둔다"
	)
	_tap(root, KEY_ENTER)
	_check(
		_view._history.current == a and root.gui_get_focus_owner() == option,
		"복귀 직후 Enter는 선택지로만 이동하고 선택을 실행하지 않는다"
	)
	var replies: Control = panel._choices
	# 복귀 직후에는 새 컨테이너가 아직 버튼을 배치하지 않았다.
	await process_frame
	await process_frame
	var motion := InputEventMouseMotion.new()
	motion.position = retry.get_global_rect().get_center()
	root.push_input(motion, true)
	_check(
		retry.has_focus() and not replies._dial.visible and not replies.rows[0].current,
		"마우스로 안내에 돌아가면 답 표시를 지운다"
	)
	_tap(root, KEY_ENTER)
	_check(
		option.has_focus() and replies._dial.visible and replies.rows[0].current,
		"답에 다시 가면 바늘과 강조가 되살아난다"
	)
	_choose()
	_check(
		(
			_view._history.current == b.merged({"regression_notice": ["표식"]})
			and _same_saved_history(b_history)
			and _stage.snapshot() == b["stage"]
		),
		"A에서도 이미 방문한 B로 명시적으로 돌아간다"
	)
	if case_name == "entry_ok":
		_check(
			(
				_view.rewind()
				and _view.rewind()
				and _view.rewind()
				and _view._module_call != null
				and _view._module_call.scene.starts == 0
			),
			"회귀로 복원한 이력에서도 모듈 진입을 재실행 없이 되감는다"
		)
	_view.free()
	_restart(auto_bytes, b)


func _run_state() -> void:
	var program := PROGRAM.duplicate(true)
	program["variables"] = {
		"부상": {"타입": "논리", "기본값": false},
		"사망": {"타입": "논리", "기본값": false, "범위": "회차"},
		"횟수": {"타입": "정수", "기본값": 0, "최소": 0, "최대": 2, "범위": "회차"},
	}
	program["scenes"] = {
		"시작":
		[
			{"op": "대사", "인물": null, "글": "처음"},
			{"op": "복귀점", "값": "A"},
			{
				"op": "선택",
				"값":
				[
					{"글": "진입", "조건": ["==", "사망", false]},
					{"글": "우회", "조건": ["==", "사망", true], "더함": {"횟수": 1}},
				],
			},
			{"op": "분기", "값": [{"조건": ["==", "횟수", 2], "이동": "탈출"}, {"이동": "사망"}]},
		],
		"사망":
		[
			{"op": "대사", "인물": null, "글": "익사"},
			{"op": "단서획득", "값": "표식"},
			{"op": "설정", "값": {"사망": true, "부상": true}},
			{"op": "더함", "값": {"횟수": 1}},
			{"op": "강제회귀", "값": {"구간": "A", "과거": false}},
		],
		"탈출": [{"op": "대사", "인물": null, "글": "생존"}, {"op": "엔딩", "값": "끝"}],
	}
	# 두 번째 게임은 회귀 전후 단서와 복귀점이 같다. 회차 값으로만 탈출할 수 있다.
	var report := Search.explore(program)
	_check(report["ok"] and report["complete"], "회차가 구별되는 순환 탐색: " + str(report))
	var initial := {"부상": false, "사망": false, "횟수": 0}
	var returned := {"부상": false, "사망": true, "횟수": 1}
	for attempt in range(2):
		if not _new_game("run_state", program):
			return
		_check(_view._clues.has("표식") == (attempt == 1), "두 번째 새 게임에만 표식이 있다")
		await _advance()
		var first := _view._history.current
		if not _check(
			first["state"] == initial and first["event"].get("options") == ["진입"],
			"새 게임마다 회차를 초기화한다"
		):
			_view.free()
			return
		_choose()
		_check(_view._history.current["event"].get("글") == "익사", "표식이 있어도 처음에는 사망한다")
		await _advance()
		var landing := _view._history.current
		if not _check(
			(
				landing["state"] == returned
				and landing["event"].get("options") == ["우회"]
				and _view._history.previous.size() == 1
			),
			"회귀는 일반 상태와 이력을 복원하고 직전 회차 값으로 선택지를 다시 계산한다"
		):
			_view.free()
			return
		_choose()
		_check(_view._history.current["event"].get("글") == "생존", "회귀 뒤 다른 분기로 탈출한다")
		_check(_view._write_slot(1).is_empty(), "회차 값이 다른 현재와 이력을 저장한다")
		_view.free()
	var saved := View.read_slot_start(_directory.path_join("program.json"), _slot_directory(), 1)
	if not _check(saved.has("history"), "회차 슬롯 읽기: " + saved.get("error", "")):
		return
	_open_view(saved)
	_check(_view._history.current["state"]["횟수"] == 2, "저장 당시 회차를 복원한다")
	_check(_view.rewind() and _view._history.current["state"] == returned, "회귀 직후 회차로 되감는다")
	_check(_view.rewind() and _view._history.current["state"] == initial, "최초 대기점의 회차로 되감는다")
	_view.free()


func _revisit_checkpoint() -> void:
	var program := PROGRAM.duplicate(true)
	program["scenes"]["실패"] = [{"op": "단서획득", "값": "표식"}, {"op": "이동", "값": "시작"}]
	program["scenes"]["기억길"] = [
		{"op": "설정", "값": {"부상": 5}},
		{"op": "대사", "인물": null, "글": "회귀직전"},
		{"op": "강제회귀", "값": {"구간": "A", "과거": false}},
	]
	if not _new_game("revisit", program):
		return
	await _advance()
	var first := _view._history.current.duplicate(true)
	var original := _checkpoint_bytes()
	_check(_view._write_slot(1).is_empty(), "첫 A를 번호 슬롯에 저장한다")
	_choose()
	await _advance()
	var b: String = _view._history.current["checkpoint_refs"]["B"]
	await _advance()
	var call := _view._module_call
	if not _check(call != null, "B 이후 비무에 들어간다"):
		_view.free()
		return
	call.scene.finished.emit(Duel.LOSE)
	await process_frame
	await _advance()
	var second := _view._history.current.duplicate(true)
	var refs: Dictionary = second["checkpoint_refs"]
	var files := _checkpoint_bytes()
	var old_file: String = first["checkpoint_refs"]["A"] + ".json"
	if not _check(
		(
			second["cursor"] == A_WAIT
			and second["current_checkpoint"] == "A"
			and second["state"] == {"부상": 9, "승패": "패배"}
			and second["event"]["options"] == ["기억"]
			and refs["A"] != first["checkpoint_refs"]["A"]
			and refs["B"] == b
			and files.size() == 3
			and files.get(old_file) == original[old_file]
		),
		"모듈 실패 뒤 A를 다시 지나면 A만 갱신하고 첫 사본과 B는 남긴다"
	):
		_view.free()
		return
	_check(_view._write_slot(Slots.QUICK).is_empty(), "두 번째 A를 빠른 슬롯에 저장한다")
	var clue_path := _directory.path_join("clues.json")
	var clues := FileAccess.get_file_as_bytes(clue_path)
	var latest := _checkpoint_directory().path_join(refs["A"] + ".json")
	for path: String in [latest, _slot_directory().path_join("quick.json")]:
		var contents := FileAccess.get_file_as_string(path)
		_check(not contents.is_empty() and '"clues"' not in contents, "단서 집합은 사본에 쓰지 않는다")
	_view.free()

	first["event"]["options"] = ["기억"]
	for slot: int in [1, Slots.QUICK]:
		var saved := View.read_slot_start(
			_directory.path_join("program.json"), _slot_directory(), slot
		)
		if not _check(saved.has("history"), "재시작 후 A를 읽는다: " + saved.get("error", "")):
			continue
		_open_view(saved)
		var expected := first if slot == 1 else second
		if _check(_view._history.current == expected, "같은 단서로 각 슬롯의 A 선택지를 다시 계산한다"):
			var before := _view._history.previous.duplicate(true)
			_choose()
			_check(_view._history.current["state"]["부상"] == 5, "회귀 전에 부상이 달라진다")
			await _advance()
			expected["regression_notice"] = ["표식"]
			_check(
				(
					_view._history.current == expected
					and _view._history.previous == before
					and _view._clues == {"표식": true}
					and FileAccess.get_file_as_bytes(clue_path) == clues
					and _checkpoint_bytes() == files
				),
				"기본형 강제회귀는 불러온 경로의 A와 그 이력으로 돌아간다: " + Slots.slot_label(slot)
			)
		_view.free()


func _same_saved_history(before: Array[Dictionary]) -> bool:
	var expected := before.duplicate(true)
	for point: Dictionary in expected:
		if point.has("module"):
			# 불투명한 모듈 사본의 숫자는 디스크에서 JSON 숫자로 읽힌다.
			point["module"] = JSON.parse_string(JSON.stringify(point["module"]))
	return _view._history.previous == expected


func _finish_prior_module() -> void:
	var prior := _view._module_call
	if _check(prior != null, "A 이전에 저장판이 있는 모듈을 시작한다"):
		prior.scene.finished.emit(Duel.WIN)
		await process_frame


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


func _confirm_checkpoint() -> void:
	if not _new_game("confirm-checkpoint", PROGRAM):
		return
	var store := CountingSlots.new(
		_slot_directory(), PROGRAM, JSON.stringify(PROGRAM).sha256_text()
	)
	_view._slot_store = store
	_check(_view._write_slot(2).is_empty(), "복원 실패 때 머물 첫 대사를 저장한다")
	await _advance()
	_choose()
	await _advance()
	var saved := _view._history
	if not _check(saved.current["cursor"] == B_WAIT, "불러올 B 복귀점에 도착한다"):
		_view.free()
		return
	var refs: Dictionary = saved.current["checkpoint_refs"]
	var a: String = refs["A"]
	var b: String = refs["B"]
	await _confirm_checkpoint_cases(
		saved, b, "current · 복귀점 B", [a, b], ["missing", "hash", "repaired"]
	)

	var indirect := History.new()
	indirect.current = saved.current.duplicate(true)
	indirect.current["checkpoint_refs"] = {"B": b}
	await _confirm_checkpoint_cases(indirect, a, "current · 복귀점 A", [a, b], ["hash", "repaired"])

	var loaded := store.load_checkpoint("A", a)
	if _check(not loaded.has("error"), "A의 옛 사본을 읽는다"):
		var history: History = loaded["history"]
		var old := history.current.duplicate(true)
		history.current["state"]["부상"] = 1
		var checkpoint := store.save_checkpoint("A", history)
		if _check(checkpoint.has("hash") and checkpoint["hash"] != a, "같은 ID의 다른 사본을 만든다"):
			var newer: String = checkpoint["hash"]
			history.current["checkpoint_refs"] = {"A": newer}
			history.previous.append(old)
			await _confirm_checkpoint_cases(
				history, a, "history[1] · 복귀점 A", [a, newer], ["missing", "repaired"]
			)
	_view.free()


func _confirm_checkpoint_cases(
	history: History, digest: String, location: String, hashes: Array[String], cases: Array[String]
) -> void:
	for slot: int in [Slots.QUICK, 1]:
		_check(_view._slot_store.save_slot(slot, history).is_empty(), "시험 참조를 슬롯에 저장한다")
	var path := _checkpoint_directory().path_join(digest + ".json")
	var fixture := {
		"cursor": history.current["cursor"],
		"path": path,
		"digest": digest,
		"original": FileAccess.get_file_as_bytes(path),
		"location": location,
		"hashes": hashes,
	}
	for quick: bool in [true, false]:
		for damage: String in cases:
			await _approve_checkpoint_load(quick, fixture, damage)


func _approve_checkpoint_load(quick: bool, fixture: Dictionary, damage: String) -> void:
	_view._load_slot(2)
	await process_frame
	var history := _view._history
	var point := history.current.duplicate(true)
	var previous := history.previous.duplicate(true)
	var slot_path := _slot_directory().path_join("quick.json" if quick else "1.json")
	var slot := FileAccess.get_file_as_bytes(slot_path)
	var window: Window = _view.get_node("Slots")
	var store := _view._slot_store as CountingSlots
	store.reset_reads()
	if quick:
		_tap(root, KEY_F9)
	else:
		_view.get_node("HistoryControls/OpenSlots").pressed.emit()
		window.get_node("Margin/Layout/Slot1/Load").grab_focus()
		_tap(window, KEY_ENTER)
	if not _check(_view._confirm.visible, "유효한 복귀점 참조는 먼저 확인한다"):
		return
	var hashes: Array[String] = fixture["hashes"]
	_check(
		store.slot_reads == 1 and _read_once_each(store.checkpoint_reads, hashes),
		"확인 전 별도 검사에서 슬롯과 참조 파일을 각각 한 번 읽는다"
	)
	await process_frame
	store.reset_reads()
	var path: String = fixture["path"]
	var original: PackedByteArray = fixture["original"]
	if damage == "missing":
		_check(DirAccess.remove_absolute(path) == OK, "질문 중 참조 파일을 지운다")
	else:
		_check(_write(path, original + " ".to_utf8_buffer()), "질문 중 참조 파일의 해시를 바꾼다")
	if damage == "repaired":
		_check(_write(path, original), "승인 전에 정상 바이트를 돌려놓는다")
	var checkpoint_bytes := _checkpoint_bytes()
	_tap(_view._confirm, KEY_TAB)
	_tap(_view._confirm, KEY_ENTER)
	_check(store.slot_reads == 0, "승인 시 편의 슬롯을 다시 읽지 않는다")
	var message: Label = _view.get_node("SaveMessage" if quick else "Slots/Margin/Layout/Message")
	if damage == "repaired":
		_check(
			_view._history.current["cursor"] == fixture["cursor"] and not window.visible,
			"승인 시 참조가 정상이라면 읽어 둔 대기점을 복원한다"
		)
		_check(
			_read_once_each(store.checkpoint_reads, hashes),
			(
				"승인 한 번에 참조 사본 %d개를 각각 한 번만 읽는다 (실제 %d회)"
				% [hashes.size(), store.checkpoint_reads.size()]
			)
		)
	else:
		var reason := "파일을 열 수 없습니다" if damage == "missing" else "해시"
		_check(
			(
				Slots.slot_label(Slots.QUICK if quick else 1) in message.text
				and fixture["location"] in message.text
				and reason in message.text
				and _view._history == history
				and history.current == point
				and history.previous == previous
				and (quick or window.visible)
			),
			"승인 시 참조 손상은 정확한 위치를 알리고 대기점·이력·번호 창을 유지한다"
		)
		var read := store.checkpoint_reads
		_check(
			(
				read.count(fixture["digest"]) == 1
				and read.all(func(digest: String) -> bool: return read.count(digest) == 1)
			),
			"오류가 난 참조까지 파일을 중복해서 읽지 않는다"
		)
	_check(
		FileAccess.get_file_as_bytes(slot_path) == slot and _checkpoint_bytes() == checkpoint_bytes,
		"복원 검증은 슬롯과 복귀점 바이트를 변경하지 않는다"
	)
	_check(_write(path, original), "시험 뒤 복귀점 파일을 원복한다")
	window.hide()


func _read_once_each(reads: Array[String], hashes: Array[String]) -> bool:
	return (
		reads.size() == hashes.size()
		and hashes.all(func(digest: String) -> bool: return reads.count(digest) == 1)
	)


func _line_notice() -> void:
	const Fixture = preload("res://tests/dialogue/fixtures/line_notice.gd")
	if not _new_game("line-notice", Fixture.PROGRAM):
		return
	var notice: Control = _view.get_node("Dialogue/Regression")
	_check(_view._write_slot(1).is_empty(), "첫 방문을 저장한다")
	await _advance()
	await _advance()
	await process_frame
	_check_notice_bounds("Line")
	_check(Fixture.matches(notice, "선택 실패   ·   15:14에 돌아왔다"), "서술 복귀점과 남은 기억을 원고의 표시 이름으로 보여 준다")
	_check(_view._write_slot(2).is_empty(), "회귀 직후 서술을 저장한다")
	_view._load_slot(1)
	_check(not notice.visible, "안내 필드 없는 첫 방문은 같은 대사여도 안내가 없다")
	_view._load_slot(2)
	await process_frame
	_check_notice_bounds("Line")
	_check(Fixture.matches(notice), "불러온 서술 대기점에서 복귀점과 기억을 복원한다")
	await _advance()
	_check(not notice.visible, "다음 서술에는 안내가 이어지지 않는다")
	_check(_view.rewind() and Fixture.matches(notice), "서술 대기점으로 되감아도 안내를 복원한다")
	_view.free()


func _resume_checkpoint_notice() -> void:
	var program := {
		"entry": "수문",
		"characters": {"길잡이": {"이름": "견본 길잡이", "표정": ["웃음"]}},
		"assets": {},
		"variables": {},
		"clues":
		{
			"다른기억": {"타입": "논리", "기본값": false},
			"시연수문방향": {"타입": "논리", "기본값": false},
		},
		"scenes":
		{
			"수문":
			[
				{"op": "단서획득", "값": "다른기억"},
				{"op": "등장", "값": {"인물": "길잡이", "표정": "웃음"}},
				{"op": "복귀점", "값": "시연수문"},
				{
					"op": "선택",
					"값":
					[
						{"글": "중앙 고리", "이동": "실패"},
						{"글": "작은 손잡이", "조건": ["==", "단서.시연수문방향", true]},
					],
				},
				{"op": "선택", "값": [{"글": "건너편으로", "이동": "끝"}]},
			],
			"실패":
			[
				{"op": "대사", "인물": null, "글": "수문이 내려앉았다."},
				{"op": "단서획득", "값": "시연수문방향"},
				{"op": "강제회귀", "값": {"구간": "시연수문", "과거": false}},
			],
			"끝": [{"op": "엔딩", "값": "통과"}],
		},
	}
	if not _new_game("resume-notice", program):
		return
	var panel := _view.get_node("Dialogue")
	var notice: Control = panel.get_node("Regression")
	var stage: Stage = _view.get_node("Stage")
	_check(
		(
			not notice.visible
			and panel._choices.get_child(0).has_focus()
			and stage._actors["길잡이"]["label"].is_visible_in_tree()
		),
		"첫 복귀점 선택에는 관계없는 단서의 기억 안내를 띄우지 않는다"
	)
	_check(_view._write_slot(2).is_empty(), "대응하는 단서가 생기기 전 복귀점을 저장한다")
	_view._load_slot(2)
	_check(not notice.visible, "관계없는 단서만 있는 복귀점 사본에는 기억 안내를 띄우지 않는다")
	_tap(root, KEY_ENTER)
	await _advance()
	_check(
		(
			"선택 실패" in notice.get_node("Details/Destination").text
			and not stage._actors["길잡이"]["label"].is_visible_in_tree()
			and panel._choose_again.has_focus()
			and panel._choices.get_child(1).get_child_count() == 1
		),
		"실제 첫 실패는 정상 회귀 안내와 그때 열린 답을 표시한다"
	)
	var slots: Window = _view.get_node("Slots")
	_view.get_node("HistoryControls/OpenSlots").pressed.emit()
	slots.get_node("Margin/Layout/Slot1/Save").pressed.emit()
	slots.hide()
	_tap(root, KEY_F5)
	_check(
		Slots.has_slot(_slot_directory(), 1) and Slots.has_slot(_slot_directory(), Slots.QUICK),
		"회귀 직후 번호 슬롯과 F5 빠른 슬롯을 저장한다"
	)
	_tap(root, KEY_ENTER)
	_tap(root, KEY_ENTER)
	_check(
		not notice.visible and panel._choices.get_child(0).has_focus(),
		"같은 구간의 다음 선택은 회귀 안내 없이 첫 답에 초점을 둔다"
	)
	_check(_view._write_slot(3).is_empty(), "같은 구간의 일반 선택을 저장한다")
	for slot: int in [1, Slots.QUICK, 2, 3]:
		if slot == Slots.QUICK:
			_tap(root, KEY_F9)
		else:
			_view.get_node("HistoryControls/OpenSlots").pressed.emit()
			slots.get_node("Margin/Layout/Slot%d/Load" % slot).grab_focus()
			_tap(slots, KEY_ENTER)
		if _check(_view._confirm.visible, "슬롯 복원을 확인한다: %d" % slot):
			await process_frame
			_tap(_view._confirm, KEY_TAB)
			_tap(_view._confirm, KEY_ENTER)
			await process_frame
			if slot == 2:
				_check(
					not notice.visible and panel._choices.get_child_count() == 2,
					"첫 방문 슬롯은 새 선택지가 열려도 회귀 안내를 띄우지 않는다"
				)
			elif slot == 3:
				_check(
					not notice.visible and panel._choices.get_child(0).has_focus(),
					"같은 구간이라도 복귀점 이후의 일반 선택에는 안내가 없다"
				)
			else:
				_check_notice_bounds("Options")
				_check_restored_notice(Slots.slot_label(slot))
	_view.free()

	var title := TitleScene.instantiate()
	title.data_directory = _directory
	title.program_path = _directory.path_join("program.json")
	root.add_child(title)
	title.get_node("Menu/Buttons/Continue").pressed.emit()
	title._slots.get_node("Margin/Layout/Slot1/Load").pressed.emit()
	_view = title.get_node_or_null("DialogueView")
	if _check(_view != null, "타이틀 이어하기에서 번호 슬롯을 복원한다"):
		_check_restored_notice("타이틀 이어하기")
		_view.get_node("HistoryControls/ReturnToTitle").pressed.emit()
		title.get_node("DialogueView")._confirm.get_node("Layout/Buttons/Yes").pressed.emit()
		await process_frame
		title.get_node("Menu/Buttons/OpenSettings").pressed.emit()
		title._clue_reset.get_node("Reset").pressed.emit()
		title._confirm.get_node("Layout/Buttons/Yes").pressed.emit()
		title._settings_window.hide()
		title.get_node("Menu/Buttons/Continue").pressed.emit()
		title._slots.get_node("Margin/Layout/Slot1/Load").pressed.emit()
		_view = title.get_node_or_null("DialogueView")
		if _check(_view != null, "초기화 뒤 같은 번호 슬롯을 복원한다"):
			panel = _view.get_node("Dialogue")
			_check(
				(
					_view._clues.is_empty()
					and not panel.get_node("Regression").visible
					and panel._choices.get_child_count() == 1
					and panel._choices.get_child(0).has_focus()
				),
				"단서 초기화 후에는 기억 없이 원래 선택 화면으로 복원한다"
			)
	title.free()


func _check_notice_bounds(content: String) -> void:
	var panel := _view.get_node("Dialogue")
	var wall: Control = panel.get_node("Shade")
	var notice: Control = panel.get_node("Regression")
	var below: Control = panel.get_node(content)
	_check(
		(
			wall.visible
			and panel.get_rect().encloses(wall.get_rect())
			and wall.get_rect().encloses(notice.get_rect())
			and wall.get_rect().encloses(below.get_rect())
			and notice.get_rect().end.y <= below.position.y
		),
		"복귀 안내와 %s을 같은 판에 겹치지 않게 표시한다" % content
	)


func _check_restored_notice(route: String) -> void:
	var panel := _view.get_node("Dialogue")
	var notice: Control = panel.get_node("Regression")
	var destination: Label = notice.get_node("Details/Destination")
	var stage: Stage = _view.get_node("Stage")
	var actor: Label = stage._actors["길잡이"]["label"]
	var point := _view._history.current
	if _check(
		(
			notice.visible
			and destination.text == "복귀점   ·   수문 앞"
			and destination.self_modulate.a == 1.0
			and "왼쪽 화살표" in notice.get_node("Details/Memory").text
			and not actor.is_visible_in_tree()
			and panel._repeat_hint.has_focus()
			and panel._choices.get_child_count() == 2
			and panel._choices.get_child(1).get_child_count() == 0
		),
		"%s · 실패 연출과 새 선택 표시 없이 기억을 보여 주고, 안내 뒤 인물을 숨긴다" % route
	):
		_tap(root, KEY_ENTER)
		_tap(root, KEY_ENTER)
		_check(
			_view._history.current == point and panel._repeat_hint.has_focus(),
			"%s · Enter를 반복해도 선택하지 않는다" % route
		)
		_tap(root, KEY_UP)
		_check(panel._choices.get_child(1).has_focus(), "%s · 방향키로 답을 고른다" % route)
		_tap(root, KEY_ENTER)
		_check(
			(
				_view._history.current["cursor"] == {"scene": "수문", "index": 4}
				and not notice.visible
				and actor.is_visible_in_tree()
				and actor.text == "견본 길잡이\n웃음"
			),
			"%s · 고른 답으로 진행하면 기억 안내가 닫히고 인물 이름과 표정이 보인다" % route
		)


func _tap(viewport: Viewport, code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		viewport.push_input(event, true)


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


func _checkpoint_bytes() -> Dictionary:
	var bytes := {}
	var path := _checkpoint_directory()
	for file in DirAccess.get_files_at(path):
		bytes[file] = FileAccess.get_file_as_bytes(path.path_join(file))
	return bytes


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

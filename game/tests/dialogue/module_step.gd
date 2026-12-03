extends SceneTree

const Condition = preload("res://dialogue/condition.gd")
const Runner = preload("res://dialogue/runner.gd")
const Search = preload("res://dialogue/search.gd")

const FIXTURE := "res://tests/dialogue/fixtures/module_step/program.json"
const CURSOR := {"scene": "시작", "index": 0}
const INITIAL := {"시험.노드": "미선택", "호감.설화": 0, "시험.표식후보": false}
const DISCOVER := {"표식후보": true, "호감변화": 1, "노드": "시험나루"}
const PASS := {"노드": "시험객잔", "호감변화": 0, "표식후보": false}

var _failures := 0


func _initialize() -> void:
	var program: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	if not program is Dictionary:
		push_error("플레이 시험 JSON을 읽지 못했습니다.")
		quit(1)
		return
	_test_wait_and_return(program)
	_test_rejection(program)
	_test_enum_comparison()
	_test_search(program)
	_test_clue_paths(program)
	if _failures == 0:
		print("플레이 전이·탐색 검사 통과")
	quit(0 if _failures == 0 else 1)


func _test_wait_and_return(program: Dictionary) -> void:
	var expected := {"op": "플레이", "값": {"모듈": "시험지도", "인자": {"층": 2, "힌트": true}}}
	var source_args: Dictionary = program["scenes"]["시작"][0]["값"]["인자"]
	_expect(is_same(source_args["층"], 2.0), "JSON 파서가 읽은 정수 인자는 float")
	var cursor := CURSOR.duplicate()
	var state := INITIAL.duplicate()
	var wait := Runner.step(program, cursor, state)
	_expect(wait["ok"] and wait["cursor"] == CURSOR and wait["state"] == INITIAL, "같은 커서·상태에서 대기")
	var event: Variant = wait.get("event")
	_expect(event == expected, "대기 이벤트에 모듈 ID와 인자만 포함")
	if event is Dictionary and event.get("값") is Dictionary and event["값"].get("인자") is Dictionary:
		var args: Dictionary = event["값"]["인자"]
		_expect(is_same(args.get("층"), 2) and is_same(args.get("힌트"), true), "씬에 넘길 정수·논리 타입")
		args["층"] = 3
		args["힌트"] = false
		_expect(
			is_same(source_args["층"], 2.0) and is_same(source_args["힌트"], true), "원본 인자 값과 타입 보존"
		)
		wait["state"]["호감.설화"] = 10
		wait["cursor"]["index"] = 1
		var again := Runner.step(program, cursor, state)
		_expect(again.get("event") == expected, "이벤트 인자 사본을 바꿔도 대본 보존")
		_expect(again["cursor"] == CURSOR and again["state"] == INITIAL, "대기 중 입력 자료 보존")

	# JSON에서 읽은 수는 float이지만 씬은 int를 반환할 수 있다. 사전 필드 순서도 무관하다.
	for row: Dictionary in [DISCOVER, PASS]:
		var result := Runner.step(program, cursor, state, row)
		var next := {"scene": "시작", "index": 1}
		_expect(result["ok"] and result["cursor"] == next, "응답 한 번에 다음 명령으로 한 칸 이동")
		if not result["ok"]:
			continue
		var expected_state := {
			"시험.노드": row["노드"],
			"호감.설화": row["호감변화"],
			"시험.표식후보": row["표식후보"],
		}
		_expect(result["state"] == expected_state and result["event"] == null, "받기 전체를 한 번만 적용")
		var branch := Runner.step(program, next, result["state"])
		var scene := "표식발견" if row == DISCOVER else "갈림길"
		_expect(
			branch["ok"] and branch["cursor"] == {"scene": scene, "index": 0}, "실제 분기 도착: " + scene
		)
	_expect(cursor == CURSOR and state == INITIAL, "두 응답 모두 기존 입력을 바꾸지 않음")


func _test_rejection(program: Dictionary) -> void:
	var bad_args := program.duplicate(true)
	for invalid_arg: Variant in [2.5, 2147483648.0, true]:
		bad_args["scenes"]["시작"][0]["값"]["인자"]["층"] = invalid_arg
		var rejected := Runner.step(bad_args, CURSOR, INITIAL)
		_expect(not rejected["ok"] and "32비트" in rejected.get("error", ""), "잘못된 정수 인자 거절")
		_expect(rejected["cursor"] == CURSOR and rejected["state"] == INITIAL, "인자 오류 시 커서·상태 보존")

	for invalid: Variant in [
		"시험나루",
		{"노드": "시험나루", "호감변화": 0, "표식후보": true},
		{"노드": "시험나루", "호감변화": 1},
		{"노드": "시험나루", "호감변화": 1, "표식후보": true, "추가": false},
		{"노드": "시험나루", "호감변화": true, "표식후보": true},
		{"노드": "시험나루", "호감변화": 1, "표식후보": 1},
		{"노드": "시험나루", "호감변화": 1.5, "표식후보": true},
	]:
		_expect_rejected(program, INITIAL, invalid, "결과 묶음")

	var full_state := INITIAL.duplicate()
	full_state["호감.설화"] = 10
	_expect_rejected(program, full_state, DISCOVER, "범위")
	var retry := Runner.step(program, CURSOR, full_state, PASS)
	_expect(retry["ok"] and retry["state"]["호감.설화"] == 10, "범위 오류 뒤 다른 응답으로 재시도")

	var no_next := program.duplicate(true)
	no_next["scenes"]["시작"].pop_back()
	_expect_rejected(no_next, INITIAL, DISCOVER, "장면 끝")


func _test_enum_comparison() -> void:
	_expect(Condition.evaluate(["!=", "시험.노드", "시험나루"], INITIAL) == true, "열거 불일치 비교")
	_expect(Condition.evaluate(["<", "시험.노드", "시험나루"], INITIAL) == null, "열거 순서 비교 거절")
	_expect(Condition.evaluate(["==", "시험.노드", 0], INITIAL) == null, "다른 타입과 열거 비교 거절")


func _test_search(program: Dictionary) -> void:
	# 실제 씬 파일 없이 두 결과만 실행하고, 등록된 대사 조각은 본편 도달 검사에서 뺀다.
	var report := Search.explore(program)
	_expect(report["ok"] and report["complete"], "씬을 열지 않고 두 갈래 완주: " + str(report["diagnostics"]))
	_expect(report["visited"] == 5 and report["edges"] == 4, "선언된 두 행만 따라 서로 다른 상태 방문")
	var branch := {"scene": "시작", "index": 1}
	_expect(
		(
			report["taken_branches"]
			== [{"cursor": branch, "index": 0}, {"cursor": branch, "index": 1}]
		),
		"조건·기본 간선 모두 방문"
	)

	# 경로에는 JSON으로 읽은 선언 행이 그대로 기록된다.
	var rows: Array = program["modules"]["시험지도"]["결과"]
	var limited := Search.explore(program, 5, 1)
	var limit := _diagnostic(limited, "incomplete")
	_expect(
		not limited["complete"] and limit.get("path") == [_module_path(rows[1])],
		"한도 진단에 모듈 ID·결과 전체 기록"
	)

	var overflow := program.duplicate(true)
	overflow["variables"]["호감.설화"]["기본값"] = 10
	var partial := Search.explore(overflow)
	var error := _diagnostic(partial, "execution_error")
	_expect(
		error.get("path") == [_module_path(rows[0])] and "범위" in error.get("reason", ""),
		"실제 Runner 결과 적용 오류를 보고"
	)
	_expect(
		partial["complete"] and partial["taken_branches"] == [{"cursor": branch, "index": 1}],
		"한 행이 실패해도 나머지 행 탐색"
	)

	var bad_tail := program.duplicate(true)
	bad_tail["scenes"]["표식발견"].insert(0, {"op": "더함", "값": {"호감.설화": 10}})
	error = _diagnostic(Search.explore(bad_tail), "execution_error")
	var final_step := {"cursor": {"scene": "표식발견", "index": 0}, "choice": null}
	_expect(error.get("path") == [_module_path(rows[0]), final_step], "후속 명령 오류에도 이전 결과 묶음 기록")

	var loop := program.duplicate(true)
	var loop_rows: Array = loop["modules"]["시험지도"]["결과"]
	loop_rows[0]["호감변화"] = 0
	loop_rows.reverse()
	loop["scenes"]["표식발견"] = [{"op": "이동", "값": "시작"}]
	_expect(Search.explore(loop)["ok"], "플레이에서 응답을 기다리는 순환은 자동 순환이 아님")

	var empty := program.duplicate(true)
	var module: Dictionary = empty["modules"]["시험지도"]
	for absent: bool in [false, true]:
		if absent:
			module.erase("결과")
		else:
			module["결과"] = []
		report = Search.explore(empty)
		error = _diagnostic(report, "execution_error")
		_expect(not report["ok"] and "결과 목록" in error.get("reason", ""), "빠지거나 빈 결과 목록은 실패")


func _test_clue_paths(program: Dictionary) -> void:
	var with_clue := program.duplicate(true)
	with_clue["clues"] = {"시험표식": {"타입": "논리", "기본값": false}}
	var scenes: Dictionary = with_clue["scenes"]
	scenes["표식발견"] = [
		{"op": "단서획득", "값": "시험표식"},
		{"op": "이동", "값": "갈림길"},
	]
	# 일반 상태를 같게 만들어 단서 비트만 다른 두 방문을 합치면 시험이 실패하게 한다.
	scenes["갈림길"] = [
		{"op": "설정", "값": INITIAL},
		{
			"op": "분기",
			"값":
			[
				{"조건": ["==", "단서.시험표식", true], "이동": "기억길"},
				{"이동": "초행길"},
			]
		},
	]
	scenes["기억길"] = [{"op": "엔딩", "값": "기억"}]
	scenes["초행길"] = [{"op": "엔딩", "값": "처음"}]

	var discovered := Runner.step(with_clue, CURSOR, INITIAL, DISCOVER)
	_expect(discovered.get("clues") == {}, "표식 후보를 받아도 플레이는 단서를 켜지 않음")
	var found_cursor := {"scene": "표식발견", "index": 0}
	var found := Runner.step(
		with_clue, found_cursor, discovered["state"], null, discovered["clues"]
	)
	var expected := {"시험표식": true}
	_expect(found.get("clues") == expected and discovered["clues"] == {}, "발견 장면의 획득에서만 비트 켜짐")
	var wait := Runner.step(with_clue, CURSOR, INITIAL, null, found["clues"])
	var passed := Runner.step(with_clue, CURSOR, INITIAL, PASS, found["clues"])
	_expect(
		wait.get("clues") == expected and passed.get("clues") == expected, "플레이 대기·반환은 기존 단서를 보존"
	)

	var report := Search.explore(with_clue)
	_expect(report["ok"], "표식 발견은 기억길로, 직접 도착은 초행길로: " + str(report["diagnostics"]))
	scenes["표식발견"].pop_front()
	var missing := Search.explore(with_clue)
	var gaps: Dictionary = _diagnostic(missing, "unreachable").get("locations", {})
	_expect(missing["complete"] and gaps.get("scenes") == ["기억길"], "획득을 빼면 기억길만 미도달")


func _expect_rejected(
	program: Dictionary, state: Dictionary, response: Variant, reason: String
) -> void:
	var cursor := CURSOR.duplicate()
	var input := state.duplicate()
	var rejected := Runner.step(program, cursor, input, response)
	_expect(
		not rejected["ok"] and reason in rejected.get("error", ""), "잘못된 응답 거절: " + str(response)
	)
	_expect(rejected["cursor"] == CURSOR and rejected["state"] == state, "실패에서 어느 필드도 적용하지 않음")
	_expect(cursor == CURSOR and input == state, "실패에서 입력 커서·상태 사본도 그대로")


func _module_path(row: Dictionary) -> Dictionary:
	return {"cursor": CURSOR, "module": "시험지도", "result": row}


func _diagnostic(report: Dictionary, kind: String) -> Dictionary:
	for item: Dictionary in report["diagnostics"]:
		if item["kind"] == kind:
			return item
	return {}


func _expect(passed: bool, message: String) -> void:
	if not passed:
		_failures += 1
		push_error(message)

extends SceneTree

const Runner = preload("res://dialogue/runner.gd")
const FIXTURE := "res://tests/dialogue/fixtures/step/program.json"

var _failures := 0


func _initialize() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	if not parsed is Dictionary:
		push_error("대사 전이 시험 JSON을 읽을 수 없습니다.")
		quit(1)
		return
	var program: Dictionary = parsed
	var state: Dictionary = {}
	for id: String in program["variables"]:
		state[id] = program["variables"][id]["기본값"]
	_test_progress(program, state)
	_test_choices(program, state)
	_test_branches(program, state)
	_test_errors(program, state)
	if _failures == 0:
		print("대사 전이 검사 통과")
	quit(0 if _failures == 0 else 1)


func _test_progress(program: Dictionary, state: Dictionary) -> void:
	var entry: String = program["entry"]
	var cursor := {"scene": entry, "index": 0}
	for index in range(9):
		var command: Dictionary = program["scenes"][entry][index]
		var result := Runner.step(program, cursor, state)
		_expect(result.get("ok") == true, "명령 %d 실행" % index)
		if not result.get("ok"):
			return
		_expect(result["cursor"] == {"scene": entry, "index": index + 1}, "명령 다음 위치")
		if index < 7:
			_expect(result["event"] == command, "표시 이벤트와 화자·글 키 보존")
		else:
			_expect(result["event"] == null, "상태 변경은 입력을 기다리지 않음")
		cursor = result["cursor"]
		var next_state: Dictionary = result["state"]
		if index == 7:
			_expect(next_state["경계"] == 1 and next_state["동행.설화"] == true, "여러 값 설정")
			_expect(state["경계"] == 0 and state["동행.설화"] == false, "설정은 원래 상태 보존")
		elif index == 8:
			_expect(next_state["부상.주인공"] == 2, "정수 더함")
			_expect(state["부상.주인공"] == 1, "더함은 원래 상태 보존")
		state = next_state

	var jump := Runner.step(program, {"scene": "치료", "index": 0}, state)
	_expect(jump.get("cursor") == {"scene": "동행", "index": 0}, "이동은 장면의 첫 명령으로")
	var ending := Runner.step(program, jump.get("cursor"), state)
	_expect(ending.get("ok") == true and ending.get("cursor") == null, "엔딩에서 종료")
	_expect(ending.get("event") == {"op": "엔딩", "값": "회복"}, "엔딩 ID 전달")


func _test_choices(program: Dictionary, state: Dictionary) -> void:
	var cursor := {"scene": "시작", "index": 9}
	var prompt := Runner.step(program, cursor, state)
	_expect(prompt.get("cursor") == cursor and prompt.get("state") == state, "선택은 같은 커서에서 대기")
	_expect(
		(
			prompt.get("event")
			== {
				"op": "선택",
				"options": ["기다린다", "경계한다"],
			}
		),
		"보이는 선택지의 순서와 글 키"
	)
	_expect_error(Runner.step(program, cursor, state, "치료한다"), cursor, state, "목록에 없는")
	_expect_error(Runner.step(program, cursor, state, 0), cursor, state, "목록에 없는")
	_expect_error(Runner.step(program, cursor, state, "없는키"), cursor, state, "목록에 없는")
	var injured := state.duplicate()
	injured["부상.주인공"] = 2
	injured["동행.설화"] = true
	prompt = Runner.step(program, cursor, injured)
	_expect(
		(
			prompt.get("event")
			== {
				"op": "선택",
				"options": ["기다린다", "치료한다", "경계한다"],
			}
		),
		"상태가 바뀌면 선택지 목록을 다시 계산"
	)
	var wait := Runner.step(program, cursor, injured, "기다린다")
	_expect(wait.get("cursor") == {"scene": "시작", "index": 10}, "이동 없는 선택은 다음 명령")
	_expect(wait.get("state") is Dictionary and wait["state"]["동행.설화"] == false, "선택지 설정")
	var heal := Runner.step(program, cursor, injured, "치료한다")
	_expect(heal.get("cursor") == {"scene": "치료", "index": 0}, "선택지 목적지로 이동")
	_expect(heal.get("state") is Dictionary and heal["state"]["부상.주인공"] == 1, "선택지 더함")
	_expect(heal == Runner.step(program, cursor, injured, "치료한다"), "같은 입력은 같은 결과")
	_expect_error(Runner.step(program, cursor, injured, "경계한다"), cursor, injured, "부상.주인공")
	_expect(injured["경계"] == 0 and injured["부상.주인공"] == 2, "선택지 변경은 원자적으로 실패")


func _test_branches(program: Dictionary, state: Dictionary) -> void:
	var cursor := {"scene": "시작", "index": 10}
	var current := state.duplicate()
	current["부상.주인공"] = 2
	current["경계"] = 1
	_expect_branch(program, cursor, current, "치료", 0)
	current["부상.주인공"] = 1
	current["경계"] = 0
	_expect_branch(program, cursor, current, "동행", 1)
	current["동행.설화"] = true
	_expect_branch(program, cursor, current, "객잔", 2)


func _expect_branch(
	program: Dictionary, cursor: Dictionary, state: Dictionary, scene: String, index: int
) -> void:
	var result := Runner.step(program, cursor, state)
	_expect(result.get("cursor") == {"scene": scene, "index": 0}, "입력 없는 분기: " + scene)
	_expect(result.get("event") == {"op": "분기", "index": index}, "선택된 분기 간선")


func _test_errors(program: Dictionary, state: Dictionary) -> void:
	var cursor := {"scene": "시작", "index": 8}
	var maximum := state.duplicate()
	maximum["부상.주인공"] = 3
	_expect_error(Runner.step(program, cursor, maximum), cursor, maximum, "범위")
	cursor = {"scene": "시작", "index": 9}
	maximum["부상.주인공"] = 1
	maximum["경계"] = 2147483647
	_expect_error(Runner.step(program, cursor, maximum, "경계한다"), cursor, maximum, "2147483648")
	cursor = {"scene": "시작", "index": 7}
	var invalid_set := program.duplicate(true)
	invalid_set["scenes"]["시작"][7]["값"] = {"동행.설화": true, "경계": -1}
	_expect_error(Runner.step(invalid_set, cursor, state), cursor, state, "범위")
	cursor = {"scene": "빈선택", "index": 0}
	_expect_error(Runner.step(program, cursor, state), cursor, state, "보이는 선택지가 없습니다")
	cursor = {"scene": "추락", "index": 0}
	_expect_error(Runner.step(program, cursor, state), cursor, state, "장면 끝")
	var invalid_cursors: Array = [
		null,
		{"index": 0},
		{"scene": "시작"},
		{"scene": "없는장면", "index": 0},
		{"scene": "시작", "index": -1},
		{"scene": "시작", "index": 0.5},
		{"scene": "시작", "index": 11},
		{"scene": "시작", "index": true},
	]
	for invalid: Variant in invalid_cursors:
		_expect_error(Runner.step(program, invalid, state), invalid, state, "커서")


func _expect_error(result: Dictionary, cursor: Variant, state: Dictionary, reason: String) -> void:
	_expect(result.get("ok") == false, "실패 결과: " + reason)
	_expect(result.has("cursor") and result["cursor"] == cursor, "실패 위치: " + str(cursor))
	_expect(reason in result.get("error", ""), "실패 원인: " + reason)
	_expect(result.get("state") == state, "실패 시 상태 보존")


func _expect(passed: bool, message: String) -> void:
	if not passed:
		_failures += 1
		push_error(message)

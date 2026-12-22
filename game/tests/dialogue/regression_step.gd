extends SceneTree

const Playback = preload("res://dialogue/playback.gd")
const Runner = preload("res://dialogue/runner.gd")
const PROGRAM := {
	"clues": {"표식": {"타입": "논리", "기본값": false}},
	"scenes":
	{
		"첫구간":
		[
			{"op": "복귀점", "값": "A"},
			{
				"op": "선택",
				"값": [{"글": "진행"}, {"글": "기억", "조건": ["==", "단서.표식", true]}],
			},
			{"op": "이동", "값": "둘째구간"},
		],
		"둘째구간":
		[
			{"op": "복귀점", "값": "B"},
			{"op": "대사", "인물": null, "글": "둘째_대사"},
			{"op": "이동", "값": "현재로"},
		],
		"현재로":
		[
			{"op": "단서획득", "값": "표식"},
			{"op": "강제회귀", "값": {"구간": "B", "과거": false}},
		],
		"기본형A": [{"op": "강제회귀", "값": {"구간": "A", "과거": false}}],
		"명시형A": [{"op": "강제회귀", "값": {"구간": "A", "과거": true}}],
		"명시형B": [{"op": "강제회귀", "값": {"구간": "B", "과거": true}}],
	},
}
const A_WAIT := {"scene": "첫구간", "index": 1}
const B_WAIT := {"scene": "둘째구간", "index": 1}
const FAILED_STATE := {"부상": 9}
const LEARNED := {"표식": true}

var _failures := 0


func _initialize() -> void:
	_test_regression()
	_test_past_run_state()
	_test_unavailable_checkpoints()
	_test_invalid_current_checkpoint()
	_test_lookahead()
	_test_segment_current_checkpoint()
	if _failures == 0:
		print("강제회귀 전이 검사 통과")
	quit(0 if _failures == 0 else 1)


func _capture(scene: String, injury: int, visits: Dictionary) -> void:
	var state := {"부상": injury}
	var before := visits.duplicate(true)
	var result := Runner.step(PROGRAM, {"scene": scene, "index": 0}, state, null, {}, null, visits)
	var id: String = PROGRAM["scenes"][scene][0]["값"]
	_expect(result.get("ok") == true, "복귀점 선언 성공: " + id)
	_expect(result.get("cursor") == {"scene": scene, "index": 1}, "선언은 다음 대기 커서 전달")
	_expect(result.get("event") == {"op": "복귀점", "값": id}, "선언은 ID 전달")
	_expect(result.get("state") == state and visits == before, "선언 전이는 사본을 확정하지 않음")
	if result.get("ok"):
		# 연결자가 해당 대기점을 준비한 뒤 ID별 사본을 확정하는 부분의 시험 대역.
		visits[id] = {"cursor": result["cursor"], "state": result["state"]}


func _test_past_run_state() -> void:
	var program := PROGRAM.duplicate(true)
	program["variables"] = {
		"경로": {"타입": "문자열열거", "허용값": ["처음", "복귀"], "기본값": "처음", "범위": "회차"},
	}
	var visits := {"A": {"cursor": A_WAIT, "state": {"경로": "처음"}}}
	var cursor := {"scene": "명시형A", "index": 0}
	var past := Runner.step(program, cursor, {"경로": "복귀"}, null, LEARNED, "B", visits)
	_expect(
		past["ok"] and past["state"] == {"경로": "복귀"} and visits["A"]["state"] == {"경로": "처음"},
		"명시형은 과거 A의 사본을 바꾸지 않고 현재 회차의 문자열열거를 유지한다"
	)
	var missing := Runner.step(program, cursor, {}, null, LEARNED, "B", visits)
	_expect(not missing["ok"] and "경로" in missing["error"], "현재 회차가 누락되면 사본으로 대체하지 않는다")


func _test_regression() -> void:
	var visits := {}
	_capture("첫구간", 1, visits)
	_capture("둘째구간", 3, visits)
	var before := visits.duplicate(true)

	var retry := Runner.step(
		PROGRAM, {"scene": "현재로", "index": 1}, FAILED_STATE, null, LEARNED, "B", visits
	)
	_expect_landing(retry, B_WAIT, 3, "B", false)
	_expect_error("기본형A", "A", "현재 구간으로만", visits)

	var past := _attempt("명시형A", "B", visits)
	_expect_landing(past, A_WAIT, 1, "A", true)
	if past.get("ok"):
		var display := Runner.step(PROGRAM, past["cursor"], past["state"], null, past["clues"])
		_expect(display.get("event") == {"op": "선택", "options": ["진행", "기억"]}, "지금 단서로 선택 조회")
		var return_to_b := _attempt("명시형B", past["current_checkpoint"], visits)
		_expect_landing(return_to_b, B_WAIT, 3, "B", true)
		past["state"]["부상"] = 8
		past["cursor"]["index"] = 0
		past["clues"].clear()
	_expect(visits == before and LEARNED.has("표식"), "회귀 결과는 기존 사본·단서를 변경하지 않음")

	_capture("첫구간", 2, visits)
	_expect_landing(_attempt("명시형A", "B", visits), A_WAIT, 2, "A", true)
	_expect(visits.get("B") == before.get("B"), "A 재선언은 B 사본을 교체하지 않음")


func _test_unavailable_checkpoints() -> void:
	var only_b := {}
	_capture("둘째구간", 3, only_b)
	_expect_error("명시형A", "A", "지난 복귀점 사본이 없습니다", only_b)
	_expect_error("명시형A", "A", "대기 위치가 아닙니다", {"A": only_b.get("B")})


func _test_invalid_current_checkpoint() -> void:
	var visits := {}
	_capture("둘째구간", 3, visits)
	var before := visits.duplicate(true)
	var state := FAILED_STATE.duplicate()
	var clues := LEARNED.duplicate()
	var cursors := [{"scene": "현재로", "index": 1}, {"scene": "명시형B", "index": 0}]
	for cursor: Dictionary in cursors:
		for id: Variant in [17, true, ["B"], {"id": "B"}, RefCounted.new()]:
			var result := Runner.step(PROGRAM, cursor, state, null, clues, id, visits)
			var label := "%s/%s" % [cursor["scene"], type_string(typeof(id))]
			var location := "%s:%d 강제회귀" % [cursor["scene"], int(cursor["index"]) + 1]
			var error: String = result.get("error", "")
			_expect(result.get("ok") == false, "잘못된 현재 구간 ID 거절: " + label)
			_expect(error.begins_with(location) and "현재 구간 ID" in error, "위치와 오류 원인: " + label)
			_expect(result.get("cursor") == cursor, "잘못된 ID로 커서를 바꾸지 않음: " + label)
			_expect(result.get("state") == FAILED_STATE, "잘못된 ID로 상태를 바꾸지 않음: " + label)
			_expect(not result.has("current_checkpoint"), "잘못된 ID로 구간을 교체하지 않음: " + label)
	_expect(visits == before and state == FAILED_STATE and clues == LEARNED, "실패 후 입력 사본 유지")
	var empty := Runner.step(PROGRAM, cursors[0], state, null, clues)
	_expect(empty.get("ok") == false and "현재 구간으로만" in empty.get("error", ""), "null은 구간 없음")


func _test_lookahead() -> void:
	var visits := {}
	var state := {"부상": 3}
	var declaration := Playback.Segment.new(PROGRAM, {"scene": "둘째구간", "index": 0}, state, null, {})
	_expect(declaration.next_line_key() == "둘째_대사", "선언 다음 줄 미리 찾기")
	_expect(declaration.take_step().get("event") == {"op": "복귀점", "값": "B"}, "선언을 먼저 전달")
	_expect(declaration.take_step().get("event", {}).get("글") == "둘째_대사", "대사 한 번 전달")
	_capture("둘째구간", 3, visits)

	var before := visits.duplicate(true)
	var clues := {}
	var segment := Playback.Segment.new(
		PROGRAM, {"scene": "현재로", "index": 0}, FAILED_STATE, null, clues, "B", visits
	)
	_expect(segment.next_line_key().is_empty(), "미리 찾기는 복원될 대사를 읽기 전에 멈춤")
	_expect(visits == before and clues.is_empty(), "미리 찾기는 방문 사본과 기존 단서를 변경하지 않음")
	var acquire := segment.take_step()
	_expect(acquire.get("event") == null and acquire.get("clues") == LEARNED, "회귀 전 명령 먼저 전달")
	_expect_landing(segment.take_step(), B_WAIT, 3, "B", false)


func _test_segment_current_checkpoint() -> void:
	var visits := {}
	_capture("첫구간", 1, visits)
	_capture("둘째구간", 3, visits)
	var before := visits.duplicate(true)
	var program := PROGRAM.duplicate(true)
	program["scenes"]["첫구간"][1] = {"op": "대사", "인물": null, "글": "첫째_대사"}
	program["scenes"]["첫구간"][2] = {"op": "이동", "값": "기본형A"}
	for preflight: bool in [false, true]:
		var segment := Playback.Segment.new(
			program, {"scene": "명시형A", "index": 0}, FAILED_STATE, null, LEARNED, "B", visits
		)
		if preflight:
			_expect(segment.next_line_key().is_empty(), "선조회는 첫 번째 회귀에서 멈춤")
		_expect_landing(segment.take_step(), A_WAIT, 1, "A", true)
		_expect(segment.take_step().get("event", {}).get("글") == "첫째_대사", "복귀 후 A의 대사")
		_expect(segment.take_step().get("cursor") == {"scene": "기본형A", "index": 0}, "기본형 A로 이동")
		_expect_landing(segment.take_step(), A_WAIT, 1, "A", false)
	_expect(visits == before, "같은 재생 구간에서 회귀해도 방문 사본을 보존")


func _attempt(scene: String, current: String, visits: Dictionary) -> Dictionary:
	return Runner.step(
		PROGRAM, {"scene": scene, "index": 0}, FAILED_STATE, null, LEARNED, current, visits
	)


func _expect_landing(
	result: Dictionary, cursor: Dictionary, injury: int, id: String, past: bool
) -> void:
	_expect(result.get("ok") == true, "회귀 성공: " + id)
	_expect(result.get("cursor") == cursor, "선언 또는 다음 줄이 아닌 저장된 대기 커서로 복원")
	_expect(result.get("state") == {"부상": injury}, "복귀점의 일반 상태로 되돌림: " + id)
	_expect(result.get("clues") == LEARNED, "회귀 전까지 얻은 단서 보존")
	_expect(result.get("current_checkpoint") == id, "복원 대상이 현재 구간")
	_expect(result.get("event") == {"op": "강제회귀", "값": {"구간": id, "과거": past}}, "대기 명령은 미실행")


func _expect_error(scene: String, target: String, reason: String, visits: Dictionary) -> void:
	var before := visits.duplicate(true)
	var result := _attempt(scene, "B", visits)
	var expected := "%s:1 강제회귀 (현재 B, 대상 %s): " % [scene, target]
	var error: String = result.get("error", "")
	_expect(
		result.get("ok") == false and error.begins_with(expected) and reason in error,
		"회귀 실패: " + error
	)
	_expect(result.get("cursor") == {"scene": scene, "index": 0}, "실패하면 기존 커서 유지")
	_expect(result.get("state") == FAILED_STATE and visits == before, "실패하면 일반 상태와 방문 사본 유지")
	_expect(not result.has("current_checkpoint") and not result.has("event"), "실패하면 교체 전이 없음")


func _expect(passed: bool, message: String) -> void:
	if not passed:
		_failures += 1
		push_error(message)

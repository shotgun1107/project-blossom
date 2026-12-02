extends SceneTree

const Search = preload("res://dialogue/search.gd")
const FIXTURES := "res://tests/dialogue/fixtures/search/"

var _failures := 0
var _programs: Dictionary[String, Dictionary] = {}


func _initialize() -> void:
	for fixture in ["complete", "unreachable", "cycles", "errors"]:
		var parsed: Variant = JSON.parse_string(
			FileAccess.get_file_as_string(FIXTURES + fixture + ".json")
		)
		if not parsed is Dictionary:
			push_error("대사 분기 시험 JSON을 읽을 수 없습니다: " + fixture)
			quit(1)
			return
		_programs[fixture] = parsed
	_test_complete()
	_test_unreachable()
	_test_cycles()
	_test_errors()
	_test_limits()
	if _failures == 0:
		print("대사 분기 검사 통과")
	quit(0 if _failures == 0 else 1)


func _test_complete() -> void:
	var report := _explore("complete")
	_expect(report["ok"] and report["complete"], "유효한 대본은 완주")
	_expect(report["diagnostics"].is_empty(), "완주 진단 없음")
	_expect(report["visited"] == 7 and report["edges"] == 7, "같은 위치의 다른 상태와 재방문 간선")
	_expect(
		(
			report["taken_branches"]
			== [
				{"cursor": _cursor("갈림"), "index": 0},
				{"cursor": _cursor("갈림"), "index": 1},
			]
		),
		"실행기가 선택한 조건·기본 간선"
	)


func _test_unreachable() -> void:
	var report := _explore("unreachable")
	_expect(not report["ok"] and report["complete"], "완주해도 미도달은 실패")
	_expect(report["diagnostics"].size() == 1, "미도달은 독립 진단")
	var gaps: Dictionary = _diagnostic(report, "unreachable").get("locations", {})
	_expect(gaps.get("scenes") == ["외딴곳"], "미도달 장면")
	_expect(
		(
			gaps.get("lines")
			== [
				{"id": "뒷줄", "cursor": _cursor("기본", 1)},
				{"id": "고립", "cursor": _cursor("외딴곳")},
			]
		),
		"도달한 장면 안의 미도달 대사까지 보고"
	)
	_expect(gaps.get("endings") == [{"id": "외딴결말", "cursor": _cursor("외딴곳", 1)}], "미도달 엔딩")
	_expect(
		gaps.get("branches") == [{"cursor": _cursor("갈림"), "index": 1}], "같은 목적지라도 앞 조건에 가려진 항목"
	)


func _test_cycles() -> void:
	var report := _explore("cycles")
	_expect(not report["ok"] and report["complete"], "함정 순환은 실패")
	_expect(report["visited"] == 7 and report["edges"] == 10, "JSON의 0과 갱신된 정수 0은 같은 상태")
	var trapped: Array = _diagnostic(report, "no_ending_path").get("nodes", [])
	_expect(
		(
			trapped.map(func(node: Dictionary) -> Dictionary: return node["cursor"])
			== [
				_cursor("자동"),
				_cursor("이야기"),
				_cursor("회전"),
				_cursor("이야기", 1),
			]
		),
		"엔딩에서 역방향으로 도달할 수 없는 상태만 보고"
	)
	var cycles: Array = _diagnostic(report, "automatic_cycle").get("nodes", [])
	_expect(cycles == [{"cursor": _cursor("자동"), "state": {"경계": 0}}], "대사·선택 대기는 자동 순환에서 제외")


func _test_errors() -> void:
	var report := _explore("errors")
	_expect(not report["ok"] and report["complete"], "실행 오류가 있어도 다른 경로는 탐색")
	var errors: Array = report["diagnostics"].filter(
		func(item: Dictionary) -> bool: return item["kind"] == "execution_error"
	)
	_expect(errors.size() == 4, "전이 오류 네 가지와 재방문 중복 제거")
	if errors.size() != 4:
		return
	_expect("범위" in errors[0]["reason"] and errors[0]["path"] == _path("바로간다", "변경"), "최초 최단 재현 경로")
	_expect("선택지" in errors[1]["reason"] and errors[1]["path"] == _path("빈선택으로", "빈선택"), "빈 선택")
	_expect("장면 끝" in errors[2]["reason"] and errors[2]["path"] == _path("추락으로", "추락"), "장면 끝 추락")
	_expect(
		"범위" in errors[3]["reason"] and errors[3]["path"] == _path("선택오류로", "선택오류", "무리한다"),
		"실패한 선택 응답"
	)
	_expect(_diagnostic(report, "unreachable").is_empty(), "오류 뒤에도 정상 응답으로 엔딩 도달")


func _test_limits() -> void:
	var report := _explore("complete", 2, 8)
	_expect_limit(report, "nodes", 2, 2, 2)
	report = _explore("complete", 2, 1)
	_expect_limit(report, "edges", 2, 1, 2)
	report = _explore("complete", 7, 7)
	_expect(report["ok"] and report["complete"], "한도에 정확히 닿아도 완료할 수 있음")


func _expect_limit(
	report: Dictionary, limit: String, visited: int, edges: int, pending: int
) -> void:
	_expect(not report["ok"] and not report["complete"], "한도 초과는 탐색 미완료")
	var item := _diagnostic(report, "incomplete")
	_expect(report["diagnostics"].size() == 1, "탐색 미완료와 미도달·탈출 불가를 구별")
	_expect(
		(
			item.get("limit") == limit
			and item.get("visited") == visited
			and item.get("edges") == edges
			and item.get("pending") == pending
		),
		"먼저 걸린 한도, 방문·간선·대기 수"
	)
	_expect(item.get("path") == [{"cursor": _cursor("시작"), "choice": "기다린다"}], "한도에 걸린 경로")
	var unknown: Dictionary = item.get("unconfirmed", {})
	_expect(
		unknown.get("scenes") == ["조건", "기본"] and unknown.get("branches", []).size() == 2,
		"아직 조사하지 않은 위치와 간선은 미확인"
	)


func _explore(
	fixture: String, nodes: int = Search.DEFAULT_NODE_LIMIT, edges: int = Search.DEFAULT_EDGE_LIMIT
) -> Dictionary:
	return Search.explore(_programs[fixture], nodes, edges)


func _diagnostic(report: Dictionary, kind: String) -> Dictionary:
	for item: Dictionary in report["diagnostics"]:
		if item["kind"] == kind:
			return item
	return {}


func _path(choice: String, scene: String, response: Variant = null) -> Array:
	return [
		{"cursor": _cursor("시작"), "choice": choice}, {"cursor": _cursor(scene), "choice": response}
	]


func _cursor(scene: String, index: int = 0) -> Dictionary:
	return {"scene": scene, "index": index}


func _expect(passed: bool, message: String) -> void:
	if not passed:
		_failures += 1
		push_error(message)

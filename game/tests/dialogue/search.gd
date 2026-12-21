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
		_expect(Search.explore_pack(parsed) == Search.explore(parsed), "팩 탐색 결과 일치: " + fixture)
	_test_complete()
	_test_unreachable()
	_test_cycles()
	_test_errors()
	_test_limits()
	_test_scene_costs()
	_test_growth(9, 25_599, 25_598, 512)
	_test_growth(10, 50_000, 50_000, 1024)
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
	var report := Search.explore(_programs[fixture], nodes, edges)
	var visited := 0
	var attempts := 0
	for row: Dictionary in report["scene_costs"]:
		visited += row["visited"]
		attempts += row["edges"]
	_expect(visited == report["visited"] and attempts == report["edges"], "장면별 합계 일치: " + fixture)
	return report


func _test_scene_costs() -> void:
	var report := _explore("complete")
	var costs := _by_scene(report)
	var order: Array = report["scene_costs"].map(
		func(row: Dictionary) -> String: return row["scene"]
	)
	_expect(order == ["갈림", "기본", "조건", "시작"], "방문 수, 간선 수가 큰 장면부터 동률이면 이름순")
	_expect(costs.size() == 4, "방문한 장면마다 한 행")
	_expect(costs["시작"]["edges"] == 2 and costs["시작"]["growth"] == 1, "선택 간선은 출발 장면에 집계")
	_expect(costs["갈림"]["peak_states"] == 2, "합류 뒤 같은 커서의 서로 다른 상태")
	_expect(costs["기본"]["edges"] == 2 and costs["기본"]["growth"] == 0, "재방문은 간선만 집계")
	_expect(costs["조건"]["visited"] == 2 and costs["조건"]["edges"] == 1, "엔딩은 방문만 집계")

	report = _explore("errors")
	_expect("진단 있음" in Search.cost_summary(report), "탐색 완료와 검사 성공 구분")
	costs = _by_scene(report)
	_expect(costs["선택오류"]["edges"] == 2 and costs["선택오류"]["growth"] == 0, "거절한 선택은 간선만 집계")
	costs = _by_scene(_explore("complete", 2, 1))
	_expect(costs["시작"]["edges"] == 1 and costs["갈림"]["edges"] == 0, "간선 한도 직전까지 집계")
	costs = _by_scene(_explore("complete", 2, 8))
	_expect(costs["시작"]["edges"] == 2 and costs["시작"]["growth"] == 0, "노드 한도에 막힌 전이는 간선만 집계")
	_expect(_explore("complete", 0)["scene_costs"].is_empty(), "등록 전 중단하면 방문한 장면 없음")


func _by_scene(report: Dictionary) -> Dictionary:
	var costs := {}
	for row: Dictionary in report["scene_costs"]:
		costs[row["scene"]] = row
	return costs


# 구조 검토 #197과 같은 한 장면이다. 선택 결과가 이후 공통 서술 48줄까지 남는다.
func _test_growth(count: int, visited: int, edges: int, combinations: int) -> void:
	var variables := {}
	var commands := []
	for index in range(count):
		var id := "기록%d" % index
		variables[id] = {"타입": "논리", "기본값": false}
		var options := [{"글": "기억%d" % index, "설정": {id: true}}, {"글": "통과%d" % index}]
		commands.append({"op": "선택", "값": options})
	for index in range(48):
		commands.append({"op": "대사", "인물": null, "글": "공통%d" % index})
	commands.append({"op": "엔딩", "값": "귀환"})
	var program := {
		"format": 0, "entry": "독립선택", "variables": variables, "scenes": {"독립선택": commands}
	}
	var report := Search.explore(program)
	var summary := Search.cost_summary(report)
	print(summary)
	_expect(report["visited"] == visited and report["edges"] == edges, "구조 검토의 방문·간선 수")
	if count == 9:
		_expect(report["ok"] and report["complete"], "독립 선택 9개 완주")
	else:
		var limit := _diagnostic(report, "incomplete")
		_expect(not report["ok"] and not report["complete"], "독립 선택 10개 미완료")
		_expect(limit.get("limit") == "nodes" and limit.get("pending") == 1024, "노드 한도와 대기 수")
		_expect("미완료" in summary, "중단 시점의 관측값으로 표시")
		# 같은 입력을 팩 예산으로 끝까지 탐색하면 선택 1,023개와 이후 49 × 1,024개를 방문한다.
		var pack := Search.explore_pack(program)
		_expect(pack["ok"] and pack["complete"], "팩 검사는 독립 선택 10개 완주")
		_expect(pack["visited"] == 51_199 and pack["edges"] == 51_198, "팩 검사도 모든 조합을 조사")
	_expect("독립선택 · 방문 %d · 간선 %d" % [visited, edges] in summary, "원인 장면과 비용")
	_expect("최다 %d조합 [%d]" % [combinations, count] in summary, "최초 공통 서술의 조합 수")
	_expect("최대 증가 +%d [%d] 선택" % [combinations >> 1, count - 1] in summary, "마지막 선택에서 최대 증가")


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

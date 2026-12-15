extends SceneTree

const Search = preload("res://dialogue/search.gd")
const FIXTURE := "res://tests/dialogue/fixtures/clue_search/program.json"
# 선언 순서와 달리 ID순으로는 다른표식이 비트 0, 표식이 비트 1이다.
const MARK_MASK := 2

var _failures := 0


func _initialize() -> void:
	var program: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	if not program is Dictionary:
		push_error("단서 분기 시험 JSON을 읽을 수 없습니다.")
		quit(1)
		return
	var report := Search.explore(program, 15, 14)
	_expect(report["ok"] and report["complete"], "초행길·기억길·새 게임으로 모두 도달: " + str(report))
	_expect(report["visited"] == 15 and report["edges"] == 14, "새 게임 노드·간선도 같은 예산을 사용")
	var costs := {}
	for row: Dictionary in report["scene_costs"]:
		costs[row["scene"]] = row
	_expect(costs["시작"]["peak_states"] == 2, "같은 시작 명령에 단서 마스크 두 가지")
	_expect(costs["지도"]["growth"] == 1 and costs["지도"]["growth_op"] == "플레이", "모듈 두 행으로 조합 하나 증가")
	_expect(costs["발견"]["growth"] == 0 and costs["발견"]["edges"] == 2, "단서 획득 뒤 새 게임은 분기 간선에서 제외")
	_test_missing_clue(program)
	_test_no_union(program)
	_test_no_escape(program)
	_test_limits(program)
	if _failures == 0:
		print("단서 분기 검사 통과")
	quit(0 if _failures == 0 else 1)


func _test_missing_clue(program: Dictionary) -> void:
	var pass_only := program.duplicate(true)
	pass_only["modules"]["시험지도"]["결과"].pop_front()
	_expect_missing(pass_only, ["발견", "기억길", "새게임"], "후보 없는 모듈 결과로는 단서를 얻지 않음")

	var no_acquisition := program.duplicate(true)
	no_acquisition["scenes"]["발견"].pop_front()
	_expect_missing(no_acquisition, ["기억길", "새게임"], "후보만으로는 단서가 켜지지 않음")


func _test_no_union(program: Dictionary) -> void:
	var split := program.duplicate(true)
	var scenes: Dictionary = split["scenes"]
	scenes["선택"][0]["값"][1]["이동"] = "다른발견"
	scenes["다른발견"] = [{"op": "단서획득", "값": "다른표식"}, {"op": "이동", "값": "갈림길"}]
	# 어느 단서든 가지고 시작하면 바로 끝나므로 두 획득 경로를 한 회차에 잇지 못한다.
	scenes["시작"][0]["값"].insert(0, {"조건": ["==", "단서.다른표식", true], "이동": "새게임"})
	(
		scenes["갈림길"][1]["값"]
		. insert(
			0,
			{
				"조건": ["and", ["==", "단서.표식", true], ["==", "단서.다른표식", true]],
				"이동": "두표식",
			}
		)
	)
	scenes["두표식"] = [{"op": "엔딩", "값": "합집합"}]
	var report := _expect_missing(split, ["두표식"], "서로 다른 경로에서 얻은 단서를 합치지 않음")
	var taken: Array = report["taken_branches"]
	_expect({"cursor": _cursor("시작"), "index": 0} in taken, "두 번째 마스크로도 새 게임을 시작")


func _test_no_escape(program: Dictionary) -> void:
	var trapped := program.duplicate(true)
	trapped["scenes"]["기억길"] = [{"op": "이동", "값": "기억길"}]
	var report := Search.explore(trapped)
	var nodes: Array = _diagnostic(report, "no_ending_path").get("nodes", [])
	_expect(
		(
			not report["ok"]
			and report["complete"]
			and nodes.any(func(node: Dictionary) -> bool: return node["cursor"] == _cursor("발견"))
		),
		"단서를 얻은 뒤 막다른 길에 빠져도 새 게임을 탈출 간선으로 보지 않음"
	)


func _test_limits(program: Dictionary) -> void:
	var path := [
		{"cursor": _cursor("선택"), "choice": "지도를본다"},
		{"cursor": _cursor("지도"), "module": "시험지도", "result": {"후보": true}},
		{"cursor": _cursor("발견", 1), "restart": true, "clue_mask": MARK_MASK},
	]
	var node_limit := Search.explore(program, 10, 14)
	_expect_limit(node_limit, "nodes", 10, 10, 3, path)

	path.append({"cursor": _cursor("시작"), "choice": null})
	var edge_limit := Search.explore(program, 15, 11)
	_expect_limit(edge_limit, "edges", 12, 11, 2, path)


func _expect_missing(program: Dictionary, scenes: Array, message: String) -> Dictionary:
	var report := Search.explore(program)
	var gaps: Dictionary = _diagnostic(report, "unreachable").get("locations", {})
	_expect(not report["ok"] and report["complete"] and gaps.get("scenes") == scenes, message)
	return report


func _expect_limit(
	report: Dictionary, limit: String, visited: int, edges: int, pending: int, path: Array
) -> void:
	var item := _diagnostic(report, "incomplete")
	_expect(not report["ok"] and not report["complete"], "한도가 모자라면 완주가 아님: " + limit)
	_expect(
		(
			item.get("limit") == limit
			and item.get("clue_mask") == MARK_MASK
			and item.get("visited") == visited
			and item.get("edges") == edges
			and item.get("pending") == pending
			and item.get("path") == path
		),
		"한도·단서 비트 순서·공용 예산·대기 수·재현 경로: " + str(item)
	)
	var unconfirmed: Dictionary = item.get("unconfirmed", {})
	_expect("새게임" in unconfirmed.get("scenes", []), "미조사 위치는 미확인")


func _diagnostic(report: Dictionary, kind: String) -> Dictionary:
	for item: Dictionary in report["diagnostics"]:
		if item["kind"] == kind:
			return item
	return {}


func _cursor(scene: String, index: int = 0) -> Dictionary:
	return {"scene": scene, "index": index}


func _expect(passed: bool, message: String) -> void:
	if not passed:
		_failures += 1
		push_error(message)

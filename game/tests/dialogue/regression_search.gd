extends SceneTree

const Search = preload("res://dialogue/search.gd")
const PROGRAM := {
	"entry": "시작",
	"variables": {"부상": {"타입": "정수", "기본값": 0, "최소": 0, "최대": 2}},
	"clues": {"표식": {"타입": "논리", "기본값": false}},
	"scenes":
	{
		"시작":
		[
			{
				"op": "선택",
				"값":
				[
					{"글": "낮은부상", "조건": ["==", "단서.표식", false], "이동": "첫구간"},
					{
						"글": "높은부상",
						"조건": ["==", "단서.표식", false],
						"설정": {"부상": 1},
						"이동": "첫구간",
					},
					{"글": "새게임", "조건": ["==", "단서.표식", true], "이동": "새끝"},
				],
			},
		],
		"첫구간":
		[
			{"op": "복귀점", "값": "A"},
			{
				"op": "선택",
				"값":
				[
					{"글": "실패", "설정": {"부상": 2}, "이동": "둘째구간"},
					{
						"글": "낮은기억",
						"조건": ["and", ["==", "단서.표식", true], ["==", "부상", 0]],
						"이동": "낮은끝",
					},
					{
						"글": "높은기억",
						"조건": ["and", ["==", "단서.표식", true], ["==", "부상", 1]],
						"이동": "높은끝",
					},
				],
			},
		],
		"둘째구간":
		[
			{"op": "복귀점", "값": "B"},
			{"op": "대사", "인물": null, "글": "둘째_대사"},
			{"op": "단서획득", "값": "표식"},
			{"op": "강제회귀", "값": {"구간": "A", "과거": true}},
		],
		"낮은끝": [{"op": "엔딩", "값": "낮은끝"}],
		"높은끝": [{"op": "엔딩", "값": "높은끝"}],
		"새끝": [{"op": "엔딩", "값": "새끝"}],
	},
}

var _failures := 0


func _initialize() -> void:
	_test_explicit_regression()
	_test_return_keeps_checkpoints()
	_test_invalid_regressions()
	_test_trapped_loop()
	_test_automatic_cycle()
	_test_revisit_and_limits()
	if _failures == 0:
		print("강제회귀 분기 검사 통과")
	quit(0 if _failures == 0 else 1)


func _test_explicit_regression() -> void:
	# B의 커서·상태·단서·현재 ID는 같다. 과거 A의 부상만 달라 각각의 끝을 연다.
	# 단서를 든 새 게임은 새끝으로만 가므로 여기서 낮은끝·높은끝을 대신 열 수 없다.
	var report := Search.explore(PROGRAM)
	_expect(report["ok"] and report["complete"], "명시형 A는 두 복원값으로 각각 탈출: " + str(report))


func _test_return_keeps_checkpoints() -> void:
	var program := PROGRAM.duplicate(true)
	var scenes: Dictionary = program["scenes"]
	var options: Array = scenes["첫구간"][1]["값"]
	(
		options
		. append_array(
			[
				{"글": "현재A", "조건": ["==", "단서.표식", true], "이동": "현재로"},
				{"글": "과거B", "조건": ["==", "단서.표식", true], "이동": "과거로"},
			]
		)
	)
	scenes["현재로"] = [{"op": "강제회귀", "값": {"구간": "A", "과거": false}}]
	scenes["과거로"] = [{"op": "강제회귀", "값": {"구간": "B", "과거": true}}]
	var report := Search.explore(program)
	_expect(report["ok"], "A 복귀 뒤 기본형 A와 명시형 B 모두 가능: " + str(report))


func _test_invalid_regressions() -> void:
	var program := PROGRAM.duplicate(true)
	program["scenes"]["둘째구간"][3]["값"]["과거"] = false
	_expect_regression_error(Search.explore(program), "현재 구간으로만", _failure_path("낮은부상"))

	program = PROGRAM.duplicate(true)
	(
		program["scenes"]["시작"][0]["값"]
		. append(
			{
				"글": "건너뛴다",
				"조건": ["==", "단서.표식", false],
				"설정": {"부상": 2},
				"이동": "둘째구간",
			}
		)
	)
	# A를 지난 경로와 같은 B에서 합류한다. 미방문 경로만 실패하고 두 기억길은 열려야 한다.
	var report := Search.explore(program)
	_expect_regression_error(
		report, "지난 복귀점 사본이 없습니다", [_choice("시작", 0, "건너뛴다"), _choice("둘째구간", 3)]
	)
	_expect(_diagnostic(report, "unreachable").is_empty(), "B로 합류해도 A를 지난 두 경로는 완주")


func _test_trapped_loop() -> void:
	var program := PROGRAM.duplicate(true)
	program["scenes"]["첫구간"][1]["값"].resize(1)
	program["scenes"].erase("낮은끝")
	program["scenes"].erase("높은끝")
	var report := Search.explore(program)
	var trapped: Array = _diagnostic(report, "no_ending_path").get("nodes", [])
	_expect(
		not report["ok"] and report["complete"] and _kinds(report) == ["no_ending_path"],
		"입력만 있고 탈출할 수 없는 회귀 반복: " + str(report)
	)
	_expect(
		trapped.any(func(point: Dictionary) -> bool: return point["cursor"] == _cursor("시작", 0)),
		"단서 획득 후 새 게임으로 끝낼 수 있어도 원래 경로의 탈출은 아님"
	)


func _test_automatic_cycle() -> void:
	var program := PROGRAM.duplicate(true)
	program["scenes"]["첫구간"][1]["값"].append({"글": "돌고돈다", "조건": ["==", "단서.표식", true], "이동": "회전"})
	program["scenes"]["회전"] = [{"op": "이동", "값": "회전"}]
	var report := Search.explore(program)
	var cycles: Array = _diagnostic(report, "automatic_cycle").get("nodes", [])
	_expect(
		(
			not report["ok"]
			and report["complete"]
			and _kinds(report) == ["no_ending_path", "automatic_cycle"]
			and not cycles.is_empty()
			and cycles.all(
				func(point: Dictionary) -> bool: return point["cursor"] == _cursor("회전", 0)
			)
		),
		"회귀 대기점 뒤 입력 없는 실제 순환만 별도 진단: " + str(report)
	)


func _test_revisit_and_limits() -> void:
	var program := {
		"entry": "시작",
		"variables": {},
		"scenes":
		{
			"시작":
			[
				{"op": "복귀점", "값": "A"},
				{"op": "대사", "인물": null, "글": "첫_대사"},
				{"op": "이동", "값": "둘째구간"},
			],
			"둘째구간":
			[
				{"op": "복귀점", "값": "B"},
				{"op": "대사", "인물": null, "글": "둘째_대사"},
				{"op": "강제회귀", "값": {"구간": "B", "과거": false}},
			],
		},
	}
	var exact := Search.explore(program, 6, 6)
	_expect(
		(
			exact["complete"]
			and exact["visited"] == 6
			and exact["edges"] == 6
			and _kinds(exact) == ["no_ending_path"]
		),
		"현재 B로 재방문하는 회귀도 간선 하나를 사용하되 노드로 다시 등록하지 않음: " + str(exact)
	)
	_expect_limit(Search.explore(program, 6, 5), "edges", 6, 2)
	_expect_limit(Search.explore(program, 5, 6), "nodes", 5, 1)


func _expect_regression_error(report: Dictionary, reason: String, path: Array) -> void:
	var error := _diagnostic(report, "execution_error")
	var message: String = error.get("reason", "")
	_expect(
		(
			not report["ok"]
			and report["complete"]
			and message.begins_with("둘째구간:4 강제회귀 (현재 B, 대상 A): ")
			and reason in message
			and error.get("path") == path
		),
		"현재·대상 ID와 실패 경로: " + str(report)
	)


func _expect_limit(report: Dictionary, limit: String, visited: int, index: int) -> void:
	var detail := _diagnostic(report, "incomplete")
	_expect(
		(
			not report["ok"]
			and not report["complete"]
			and _kinds(report) == ["incomplete"]
			and detail.get("limit") == limit
			and detail.get("visited") == visited
			and detail.get("edges") == 5
			and detail.get("pending") == 1
			and detail.get("clue_mask") == 0
			and detail.get("path") == [_choice("둘째구간", index)]
		),
		"한도는 막다른 길과 구별하고 경로와 수량을 보고: " + str(report)
	)


func _diagnostic(report: Dictionary, kind: String) -> Dictionary:
	for item: Dictionary in report["diagnostics"]:
		if item["kind"] == kind:
			return item
	return {}


func _kinds(report: Dictionary) -> Array:
	return report["diagnostics"].map(func(item: Dictionary) -> String: return item["kind"])


func _failure_path(first: String) -> Array:
	return [_choice("시작", 0, first), _choice("첫구간", 1, "실패"), _choice("둘째구간", 3)]


func _choice(scene: String, index: int, choice: Variant = null) -> Dictionary:
	return {"cursor": _cursor(scene, index), "choice": choice}


func _cursor(scene: String, index: int) -> Dictionary:
	return {"scene": scene, "index": index}


func _expect(passed: bool, message: String) -> void:
	if not passed:
		_failures += 1
		push_error(message)

extends SceneTree

const Runner = preload("res://dialogue/runner.gd")
const Search = preload("res://dialogue/search.gd")

const TRANSITION := {"종류": "전환", "배경": "객잔", "색": "#000000", "시간": 400, "기다림": true}
const MUSIC := {"종류": "음악 시작", "음악": "평온", "시간": 800, "기다림": false}
const WAIT := {"종류": "대기", "시간": 2147483647}
const FILTER := {"종류": "필터", "층": "조명", "색": "#DDA044", "농도": 30, "시간": 400, "기다림": true}
const FILTER_CLEAR := {"종류": "필터 해제", "층": "조명", "시간": 200, "기다림": false}
const POPUP := {"종류": "팝업", "소품": "시험종이"}

var _failures := 0


func _initialize() -> void:
	_test_step()
	_test_search(TRANSITION, MUSIC, WAIT)
	_test_search(FILTER, POPUP, FILTER_CLEAR)
	for effect: Dictionary in [WAIT, FILTER, FILTER_CLEAR, POPUP]:
		_test_automatic_cycle(effect)
	if _failures == 0:
		print("무대 연출 전이·탐색 검사 통과")
	quit(0 if _failures == 0 else 1)


func _test_step() -> void:
	var program := _normal_program()
	var commands: Array = program["scenes"]["시작"]
	for effect: Dictionary in [TRANSITION, MUSIC, WAIT, FILTER, FILTER_CLEAR, POPUP]:
		var command := _effect(effect)
		commands[0] = command
		var cursor := {"scene": "시작", "index": 0}
		var state := {"신뢰": 1}
		var result := Runner.step(program, cursor, state)
		_expect(result.get("ok") == true, "연출 실행: " + effect["종류"])
		if not result.get("ok"):
			continue
		_expect(result["cursor"] == {"scene": "시작", "index": 1}, "연출은 다음 명령으로 한 칸 이동")
		_expect(result["state"] == {"신뢰": 1}, "연출에서 게임 상태 유지")
		_expect(result["event"] == command, "명령과 같은 연출 이벤트 한 개")
		result["state"]["신뢰"] = 0
		result["event"]["값"]["종류"] = "변경"
		_expect(state == {"신뢰": 1}, "상태 반환값을 바꿔도 입력이 유지됨")
		_expect(command["값"] == effect, "이벤트 반환값을 바꿔도 대본의 연출 값이 유지됨")
		var rejected := Runner.step(program, cursor, state, "돕는다")
		_expect(rejected.get("ok") == false, "연출 명령은 선택 응답을 받지 않음")


func _test_search(first: Dictionary, second: Dictionary, after_choice: Dictionary) -> void:
	var plain := _normal_program()
	var staged := plain.duplicate(true)
	staged["stage_defaults"] = {"music_volume": 100}
	var commands: Array = staged["scenes"]["시작"]
	commands.insert(0, _effect(first))
	commands.insert(1, _effect(second))
	commands.insert(4, _effect(after_choice))

	var baseline := Search.explore(plain)
	var report := Search.explore(staged)
	_expect(baseline["ok"] and baseline["complete"], "원래 대본의 전체 분기 탐색 완료")
	_expect(report["ok"] and report["complete"], "연출 삽입 후에도 모든 대사·분기·엔딩에 도달")
	var taken: Array = report["taken_branches"]
	var branch := {"scene": "시작", "index": 5}
	_expect(
		taken == [{"cursor": branch, "index": 0}, {"cursor": branch, "index": 1}],
		"선택에 따라 탐색기가 같은 분기 갈래를 모두 방문"
	)
	# 앞의 연출 두 개는 한 상태, 선택 뒤의 연출은 두 상태에서 방문한다.
	var nodes: int = baseline["visited"] + 4
	var edges: int = baseline["edges"] + 4
	_expect(report["visited"] == nodes and report["edges"] == edges, "연출마다 상태당 간선 하나")
	_expect(Search.explore(staged, nodes, edges)["ok"], "정확히 한도에 닿으면 탐색 완료")
	_expect_incomplete(Search.explore(staged, nodes - 1, edges), "nodes")
	_expect_incomplete(Search.explore(staged, nodes, edges - 1), "edges")

	for choice: String in ["돕는다", "지나간다"]:
		var original := _trace(plain, choice)
		_expect(original.size() == 5, "원래 대본은 대사·선택·분기·대사·엔딩을 방문: " + choice)
		_expect(_trace(staged, choice) == original, "대사 키·선택·엔딩 및 각 시점 상태 보존: " + choice)


func _test_automatic_cycle(effect: Dictionary) -> void:
	var program := _normal_program()
	program["scenes"] = {"시작": [_effect(effect), {"op": "이동", "값": "시작"}]}
	var report := Search.explore(program)
	_expect(report["complete"] and not report["ok"], "연출과 이동만 도는 대본은 완주해도 실패")
	_expect(report["visited"] == 2 and report["edges"] == 2, "순환을 이루는 두 노드·두 간선 방문")
	var diagnostics: Array = report["diagnostics"]
	var kinds := diagnostics.map(func(item: Dictionary) -> String: return item["kind"])
	_expect(
		kinds == ["no_ending_path", "automatic_cycle"],
		"실행 오류나 사용자 입력이 아니라 자동 순환으로 판정: " + effect["종류"]
	)


func _normal_program() -> Dictionary:
	var opening := [
		{"op": "대사", "인물": null, "글": "인사"},
		{"op": "선택", "값": [{"글": "돕는다", "설정": {"신뢰": 1}}, {"글": "지나간다"}]},
		{"op": "분기", "값": [{"조건": ["==", "신뢰", 1], "이동": "동행"}, {"이동": "홀로"}]},
	]
	return {
		"format": 0,
		"entry": "시작",
		"characters": {},
		"assets":
		{
			"객잔": {"종류": "배경", "경로": "res://backgrounds/inn.png"},
			"평온": {"종류": "음악", "경로": "res://music/quiet.ogg"},
			"시험종이": {"종류": "소품", "경로": "res://props/paper.svg"},
		},
		"variables": {"신뢰": {"타입": "정수", "기본값": 0, "최소": 0, "최대": 1}},
		"scenes":
		{
			"시작": opening,
			"동행": [{"op": "대사", "인물": null, "글": "동행길"}, {"op": "엔딩", "값": "함께도착"}],
			"홀로": [{"op": "대사", "인물": null, "글": "혼잣길"}, {"op": "엔딩", "값": "홀로도착"}],
		},
	}


func _trace(program: Dictionary, choice: String) -> Array[Dictionary]:
	var cursor: Variant = {"scene": program["entry"], "index": 0}
	var state: Dictionary = {"신뢰": program["variables"]["신뢰"]["기본값"]}
	var trace: Array[Dictionary] = []
	for _index in range(8):
		var result := Runner.step(program, cursor, state)
		if not result["ok"]:
			break
		var event: Dictionary = result["event"]
		if event["op"] != "무대 연출":
			trace.append({"event": event, "state": result["state"]})
		if event["op"] == "엔딩":
			return trace
		if event["op"] == "선택":
			result = Runner.step(program, cursor, state, choice)
			if not result["ok"]:
				break
		cursor = result["cursor"]
		state = result["state"]
	_expect(false, "엔딩까지 대본 실행: " + choice)
	return []


func _effect(value: Dictionary) -> Dictionary:
	return {"op": "무대 연출", "값": value.duplicate(true)}


func _expect_incomplete(report: Dictionary, limit: String) -> void:
	_expect(not report["ok"] and not report["complete"], limit + " 한도 초과는 탐색 미완료")
	var items: Array = report["diagnostics"]
	_expect(
		items.size() == 1 and items[0]["kind"] == "incomplete" and items[0]["limit"] == limit,
		limit + " 한도 초과를 다른 진단과 구별"
	)


func _expect(passed: bool, message: String) -> void:
	if not passed:
		_failures += 1
		push_error(message)

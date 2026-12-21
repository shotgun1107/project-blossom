extends SceneTree

const Search = preload("res://dialogue/search.gd")
const FIXTURE := "res://tests/dialogue/fixtures/search/reduce.json"

var _failed := false
var _live: Dictionary


func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	var program: Dictionary = data["program"]
	_live = data["live"]
	var small := _compare(program, "")
	_check(small.ok, "합류와 회귀 뒤 두 엔딩 및 새 게임 엔딩")
	_check(Search._search(program, small.visited, small.edges, _live).ok, "정확한 한도")
	var nodes := Search._search(program, small.visited - 1, small.edges, _live)
	var edges := Search._search(program, small.visited, small.edges - 1, _live)
	_check(not nodes.complete and nodes.diagnostics.back().limit == "nodes", "노드 미완료")
	_check(not edges.complete and edges.diagnostics.back().limit == "edges", "간선 미완료")

	# 상태를 새로 읽지 않는 오류만 주입한다. 각 입력에서 같은 사용 분석이 유효하다.
	var unreachable := program.duplicate(true)
	unreachable.scenes["완주"].append({"op": "대사", "글": "뒷줄", "인물": null})
	_compare(unreachable, "unreachable")
	var blocked := program.duplicate(true)
	blocked.scenes["완주"] = [{"op": "선택", "값": []}]
	_compare(blocked, "execution_error")
	# 다른 선택으로 탈출 가능할 때는 전체 키 재탐색 없이 최초 오류 경로가 같아야 한다.
	var error := program.duplicate(true)
	error.scenes["완주"].push_front({"op": "선택", "값": [{"글": "오류", "설정": {"부상": 1}}, {"글": "통과"}]})
	_compare(error, "execution_error")
	var loop := program.duplicate(true)
	loop.scenes["실패"][0]["값"]["기억"] = false
	_compare(loop, "no_ending_path")
	var automatic := program.duplicate(true)
	automatic.scenes["완주"] = [{"op": "이동", "값": "완주"}]
	_compare(automatic, "automatic_cycle")
	if not _failed:
		print("분기 축약 전후 진단·한도 검사 통과")
	quit(1 if _failed else 0)


func _compare(program: Dictionary, kind: String) -> Dictionary:
	var full := Search.explore(program, 500, 500)
	var reduced := Search.new()._explore(program, 500, 500, [], _live)
	_check(reduced.visited < full.visited and reduced.edges < full.edges, "합류 축약 " + kind)
	var kinds := func(d: Dictionary) -> String: return d.kind
	_check(full.diagnostics.map(kinds) == reduced.diagnostics.map(kinds), "축약 판정 " + kind)
	_check(full.taken_branches == reduced.taken_branches, "축약 분기 " + kind)
	var small := Search._search(program, 500, 500, _live)
	_check(full.complete and small.complete and full.ok == kind.is_empty(), "완주 " + kind)
	_check(full.diagnostics == small.diagnostics, "상태·경로를 포함한 진단 일치 " + kind)
	if not kind.is_empty():
		_check(kind in full.diagnostics.map(kinds), kind)
	return small


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		push_error(message)

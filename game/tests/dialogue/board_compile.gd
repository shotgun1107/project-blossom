extends SceneTree

const Runner = preload("res://dialogue/runner.gd")
const FIXTURE := "res://tests/dialogue/fixtures/board_compile/program.json"

var _failed := false


func _initialize() -> void:
	var program: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	if not program is Dictionary:
		push_error("카드 대본 시험 JSON을 읽을 수 없습니다.")
		quit(1)
		return
	_test_acquisition(program)
	_test_failure(program)
	quit(1 if _failed else 0)


func _test_acquisition(program: Dictionary) -> void:
	var cursor := {"scene": "시작", "index": 0}
	var ids := []
	var clues := {"A": true}
	for id: String in ["A", "B", "C", "A"]:
		var before := ids.duplicate()
		var result := Runner.step(program, cursor, {}, null, clues, null, {}, ids)
		_expect(result.get("ok") == true, "등록한 카드 획득")
		if not result.get("ok"):
			return
		_expect(result["cursor"]["index"] == cursor["index"] + 1, "다음 명령으로 진행")
		_expect(result["event"] == {"op": "카드획득", "값": id}, "획득 이벤트")
		_expect(result["state"] == {} and result["clues"] == {"A": true}, "상태·단서 분리")
		_expect(ids == before, "선조회로 획득 집합을 바꾸지 않음")
		ids = result["acquired_cards"]
		_expect(ids.has(id), "획득 집합에 추가")
		cursor = result["cursor"]
	_expect(ids == ["A", "B", "C"], "재획득은 중복되지 않음")


func _test_failure(program: Dictionary) -> void:
	var cursor := {"scene": "시작", "index": 0}
	var ids := ["A"]
	for value: Variant in ["없는카드", 1, null]:
		program["scenes"]["시작"][0]["값"] = value
		var result := Runner.step(program, cursor, {}, null, {}, null, {}, ids)
		_expect(not result["ok"] and result["cursor"] == cursor, "미등록 획득 거절")
		_expect(ids == ["A"] and not result.has("acquired_cards"), "실패 시 집합 유지")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_failed = true

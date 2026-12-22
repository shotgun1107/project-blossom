extends SceneTree

const Board = preload("res://dialogue/board.gd")
const A := "A.해석"
const B := "B.해석"
const C := "C.해석"
const RED := {"고정": "빨강"}
const BLUE := {"고정": "파랑"}

var _failures := 0
var _events := []


func _initialize() -> void:
	var definitions := {
		"A": _card("갑", [RED, BLUE, {"참조": C}]),
		"B": _card("을", [RED, {"참조": A}]),
		"C": _card("병", [{"참조": B}]),
		"D": _card("정", [{"참조": B}]),
	}
	var board := Board.new(definitions)
	definitions.A["관찰"] = "변조"
	board.changed.connect(_events.append)
	_acquisition(board)
	_chain(board)
	_threads(board)
	_rejections(board)
	_restore(board)
	_detach(board)
	_both_directions()
	if _failures == 0:
		print("추리 보드 모델 검사 통과")
	quit(0 if _failures == 0 else 1)


func _card(observation: String, options: Array) -> Dictionary:
	return {"이름": observation + " 카드", "관찰": observation, "칸": {"해석": {"종류": "색", "선지": options}}}


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)


func _values(board: Board) -> Array:
	var cards: Dictionary = board.view().cards
	var result := []
	for id: String in ["A", "B", "C"]:
		result.append(cards[id].cells["해석"].value)
	return result


func _acquisition(board: Board) -> void:
	board.acquire("B")
	_check(board.candidates(B) == [RED], "미획득 참조 노출")
	_check(board.view().cards.keys() == ["B"], "미획득 카드 노출")
	_check(board.choose(B, {"참조": A}).has("error"), "미획득 참조 허용")
	_check(board.set_thread("A", "B", true).has("error"), "미획득 실 허용")
	_check(board.acquire("X").has("error"), "미등록 카드 획득")
	board.acquire("C")
	board.acquire("A")
	_check(board.acquired() == ["A", "B", "C"], "획득 집합 정렬")
	_check(board.candidates(B) == [RED], "잇기 전 참조 노출")
	_check(board.choose(B, {"참조": A}).has("error"), "잇기 전 참조 허용")
	board.set_thread("B", "A", true)
	board.set_thread("C", "B", true)
	_check(board.candidates(B) == [RED, {"참조": A}], "직접 연결 뒤 후보 누락")
	_check(board.candidates(A) == [RED, BLUE], "간접 연결된 C가 후보로 노출")


func _chain(board: Board) -> void:
	board.choose(A, BLUE)
	board.choose(C, {"참조": B})
	_check(_values(board) == ["파랑", null, null], "미선택 참조")
	board.choose(B, {"참조": A})
	_check(_values(board) == ["파랑", "파랑", "파랑"], "연결된 참조 전파")
	_events.clear()
	board.choose(A, RED)
	_check(_values(board) == ["빨강", "빨강", "빨강"], "고정값 전파")
	_check(_events == [{"cell": A, "choice": RED, "changed": [A, B, C]}], "변경 신호")
	board.choose(A, null)
	_check(_values(board) == [null, null, null], "미선택 전파")
	board.choose(A, RED)


func _threads(board: Board) -> void:
	var before := board.view()
	board.set_thread("C", "B", true)
	board.set_thread("B", "C", true)
	board.set_thread("B", "A", true)
	_check(board.snapshot().threads == [["A", "B"], ["B", "C"]], "실 정렬·중복")
	_check(board.set_thread("B", "B", true).has("error"), "자기 실 허용")
	board.set_thread("A", "C", true)
	board.set_thread("C", "A", false)
	board.acquire("B")
	_check(board.view() == before, "메모용 실 편집·재획득 뒤 해석 변경")
	_events.clear()
	board.set_thread("A", "B", false)
	_check(_events.size() == 1 and _events[0].changed == [B, C], "끊기 한 번에 하류 갱신")
	_check(_values(board) == ["빨강", null, null], "B와 C의 표시값 해제")
	var cut := {"threads": [["B", "C"]], "choices": {A: RED, C: {"참조": B}}}
	_check(board.snapshot() == cut, "B의 직접 참조만 해제")
	board.choose(B, RED)
	_check(_values(board) == ["빨강", "빨강", "빨강"], "직접 지정한 B를 C가 따라감")
	board.choose(B, null)
	board.set_thread("B", "A", true)
	_check(board.snapshot().choices == cut.choices, "다시 이은 실의 참조가 되살아남")
	board.choose(B, {"참조": A})
	_check(board.view() == before, "다시 선택한 참조 복원")


func _rejections(board: Board) -> void:
	board.set_thread("A", "C", true)
	var before := board.snapshot()
	_events.clear()
	var cycle := board.choose(A, {"참조": C})
	_check(cycle.has("error") and cycle.get("path") == [A, C, B, A], "순환 경로")
	var self_ref := board.choose(B, {"참조": B})
	_check(self_ref.has("error") and self_ref.get("path") == [B, B], "자기 참조")
	_check(board.choose(B, BLUE).has("error"), "미선언 고정값")
	_check(board.choose(C, {"참조": A}).has("error"), "미선언 참조")
	_check(board.snapshot() == before and _events.is_empty(), "거절 시 상태 또는 신호 변경")


func _restore(board: Board) -> void:
	board.set_thread("A", "C", false)
	var saved := board.snapshot()
	var expected := {
		"threads": [["A", "B"], ["B", "C"]], "choices": {A: RED, B: {"참조": A}, C: {"참조": B}}
	}
	_check(saved == expected, "슬롯 사본 경계")
	board.acquire("D")
	board.choose(A, BLUE)
	var before := board.view()
	_events.clear()
	for invalid: Dictionary in [
		{"threads": []},
		{"threads": [["A", "X"]], "choices": {}},
		{"threads": [], "choices": {A: {"참조": C}, B: {"참조": A}, C: {"참조": B}}},
		{"threads": [], "choices": {C: {"참조": A}}},
		{"threads": [], "choices": {"X.해석": RED}},
		{"threads": [], "choices": {A: null}},
	]:
		_check(board.restore(invalid).has("error"), "손상된 사본 허용")
		_check(board.view() == before and _events.is_empty(), "복원 실패 시 상태 또는 신호 변경")
	var old := saved.duplicate(true)
	old.threads = [["B", "C"]]
	_check(board.restore(old).is_empty(), "구 사본 복원")
	_check(board.snapshot().choices == {A: RED, C: {"참조": B}}, "실 없는 참조만 해제")
	_check(_values(board) == ["빨강", null, null], "구 사본 표시값 재계산")
	_check(board.restore(JSON.parse_string(JSON.stringify(saved))).is_empty(), "사본 복원")
	_check(_values(board) == ["빨강", "빨강", "빨강"], "복원 뒤 표시 재계산")
	_check(board.view().cards.D.cells["해석"].choice == null, "새 카드에 선택이 생김")
	board.set_thread("B", "D", true)
	board.choose("D.해석", {"참조": B})
	_events.clear()
	board.choose(A, BLUE)
	_check(_events == [{"cell": A, "choice": BLUE, "changed": [A, B, C, "D.해석"]}], "복원 뒤 분기 전파와 정렬")
	board.choose(A, RED)


func _detach(board: Board) -> void:
	_events.clear()
	board.choose(B, RED)
	_check(_events == [{"cell": B, "choice": RED, "changed": []}], "같은 표시값으로 직접 지정")
	_events[0].choice.clear()
	var copy := board.view()
	copy.cards.B.cells["해석"].choice.clear()
	board.snapshot().choices.clear()
	_events.clear()
	board.choose(A, BLUE)
	_check(_events == [{"cell": A, "choice": BLUE, "changed": [A]}], "끊은 의존 전파")
	_check(_values(board) == ["파랑", "빨강", "빨강"], "직접 지정 이후 표시")
	var cards: Dictionary = board.view().cards
	_check(cards.B.cells["해석"].choice == RED, "선택 사본 격리")
	_check(
		(
			[cards.A.observation, cards.B.observation, cards.C.observation, cards.D.observation]
			== ["갑", "을", "병", "정"]
		),
		"관찰 변경"
	)


func _both_directions() -> void:
	var a := _card("갑", [RED])
	var b := _card("을", [{"참조": A}])
	a["칸"]["추가"] = {"종류": "색", "선지": [{"참조": B}]}
	var board := Board.new({"A": a, "B": b})
	board.acquire("A")
	board.acquire("B")
	board.set_thread("A", "B", true)
	board.choose(B, {"참조": A})
	board.choose("A.추가", {"참조": B})
	_check(board.snapshot().choices.size() == 2, "순환 없는 양방향 참조")
	_events.clear()
	board.changed.connect(_events.append)
	board.set_thread("B", "A", false)
	_check(board.snapshot().choices.is_empty(), "양방향 해제")
	_check(_events.size() == 1 and _events[0].changed == [], "표시값 변화 없이 한 번 갱신")

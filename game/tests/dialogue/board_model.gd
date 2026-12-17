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
	if _failures == 0:
		print("추리 보드 모델 검사 통과")
	quit(0 if _failures == 0 else 1)


func _card(observation: String, options: Array) -> Dictionary:
	return {"관찰": observation, "칸": {"해석": {"종류": "색", "선지": options}}}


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
	_check(board.candidates(B) == [RED, {"참조": A}], "획득 뒤 후보 누락")


func _chain(board: Board) -> void:
	board.choose(A, BLUE)
	board.choose(C, {"참조": B})
	_check(_values(board) == ["파랑", null, null], "미선택 참조")
	board.choose(B, {"참조": A})
	_check(_values(board) == ["파랑", "파랑", "파랑"], "실 없는 참조 전파")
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
	board.set_thread("C", "B", false)
	board.acquire("B")
	_check(board.view().cards == before.cards, "실 편집·재획득 뒤 해석 변경")
	_check(board.snapshot().threads == [["A", "B"]], "실 해제·재획득")


func _rejections(board: Board) -> void:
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
	var saved := board.snapshot()
	var expected := {"threads": [["A", "B"]], "choices": {A: RED, B: {"참조": A}, C: {"참조": B}}}
	_check(saved == expected, "슬롯 사본 경계")
	board.acquire("D")
	board.choose(A, BLUE)
	var before := board.view()
	_events.clear()
	for invalid: Dictionary in [
		{"threads": []},
		{"threads": [["A", "X"]], "choices": {}},
		{"threads": [], "choices": {A: {"참조": C}, B: {"참조": A}, C: {"참조": B}}},
		{"threads": [], "choices": {"X.해석": RED}},
		{"threads": [], "choices": {A: null}},
	]:
		_check(board.restore(invalid).has("error"), "손상된 사본 허용")
		_check(board.view() == before and _events.is_empty(), "복원 실패 시 상태 또는 신호 변경")
	_check(board.restore(JSON.parse_string(JSON.stringify(saved))).is_empty(), "사본 복원")
	_check(_values(board) == ["빨강", "빨강", "빨강"], "복원 뒤 표시 재계산")
	_check(board.view().cards.D.cells["해석"].choice == null, "새 카드에 선택이 생김")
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

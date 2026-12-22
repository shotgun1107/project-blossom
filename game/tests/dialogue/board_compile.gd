extends SceneTree

const Runner = preload("res://dialogue/runner.gd")
const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const FIXTURE := "res://tests/dialogue/fixtures/board_compile/program.json"

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var program: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	if not program is Dictionary:
		push_error("카드 대본 시험 JSON을 읽을 수 없습니다.")
		quit(1)
		return
	await _test_acquisition(program)
	_test_failure(program)
	quit(1 if _failed else 0)


func _test_acquisition(program: Dictionary) -> void:
	var view := ViewScene.instantiate() as View
	view.autostart = false
	root.add_child(view)
	view.playback_settings.instant_text = true
	view.play(program)
	var skip: Button = view.get_node("Dialogue/PlaybackControls/Skip")
	skip.button_pressed = true
	var segment := view._effect_segment
	_expect(segment != null and segment.next_line_key() == "확인", "연출 대기 중 다음 대사 선조회")
	_expect(view.board.acquired().is_empty(), "선조회만으로 카드를 공개하지 않음")
	skip.button_pressed = false
	view.get_node("Stage").finish_effects()
	await process_frame
	_expect(view.board.acquired() == ["A", "B", "C"], "실제 대사 도착 전에 카드 획득")
	_expect(view._clues.is_empty(), "전역 단서와 분리")
	_expect(view.board.choose("A.범인", {"고정": "갑"}).is_empty(), "고정 선택")
	_expect(view.board.view().cards.A.name == "먹물이름", "카드 이름 글 키 전달")
	_expect(view.board.set_thread("A", "B", true).is_empty(), "참조할 카드 연결")
	_expect(view.board.choose("B.주인", {"참조": "A.범인"}).is_empty(), "참조 선택")
	_expect(view.board.set_thread("A", "C", true).is_empty(), "실 연결")
	var edits := view.board.view()
	view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()
	await process_frame
	_expect(
		view.status.text == "엔딩" and view._history.current["event"]["값"] == "끝", "재획득 명령을 지나 엔딩 도착"
	)
	_expect(view.board.acquired() == ["A", "B", "C"], "재획득은 중복되지 않음")
	_expect(view.board.view() == edits, "재획득해도 선택·표시값·실과 관찰 유지")
	view.free()


func _test_failure(program: Dictionary) -> void:
	var cursor := {"scene": "시작", "index": 1}
	for value: Variant in ["없는카드", 1, null]:
		program["scenes"]["시작"][1]["값"] = value
		var result := Runner.step(program, cursor, {})
		_expect(not result["ok"] and result["cursor"] == cursor, "미등록 획득 거절")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_failed = true

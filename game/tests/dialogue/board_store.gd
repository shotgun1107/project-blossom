extends SceneTree

const View = preload("res://scenes/dialogue/view.gd")
const Scene = preload("res://scenes/dialogue/view.tscn")
const Slots = preload("res://dialogue/slots.gd")
const Store = preload("res://dialogue/board_store.gd")
const EMPTY := {"threads": [], "choices": {}}
const FIRST := {"고정": "갑"}
const SECOND := {"고정": "을"}
const FROM_A := {"참조": "A.주인"}
const FROM_B := {"참조": "B.주인"}
const PROGRAM := {
	"entry": "시작",
	"characters": {},
	"assets": {},
	"variables": {},
	"cards":
	{
		"A": {"관찰": "글A", "칸": {"주인": {"종류": "인물", "선지": [FIRST, SECOND, FROM_B]}}},
		"B": {"관찰": "글B", "칸": {"주인": {"종류": "인물", "선지": [FROM_A]}}},
		"C": {"관찰": "글C", "칸": {"주인": {"종류": "인물", "선지": [FIRST]}}},
	},
	"scenes":
	{
		"시작":
		[
			{"op": "대사", "인물": null, "글": "시작"},
			{"op": "카드획득", "값": "A"},
			{"op": "카드획득", "값": "B"},
			{"op": "대사", "인물": null, "글": "관찰"},
			{"op": "복귀점", "값": "구간"},
			{"op": "대사", "인물": null, "글": "복귀"},
			{"op": "카드획득", "값": "C"},
			{"op": "대사", "인물": null, "글": "실패"},
			{"op": "강제회귀", "값": {"구간": "구간", "과거": false}},
		]
	},
}


class Blocked:
	extends Store

	func _install_temp(_temp: String) -> Error:
		return ERR_CANT_CREATE


var _root := "user://board-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var _slots := _root.path_join("saves")
var _cards := _root.path_join("cards.json")
var _program := _root.path_join("program.json")
var _view: View
var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check(DirAccess.make_dir_recursive_absolute(_root) == OK, "격리 경로")
	_write(_program, JSON.stringify(PROGRAM))
	_open()
	_view.play_file(_program)
	await _advance()
	_view.board.choose("A.주인", FIRST)
	_view.board.choose("B.주인", FROM_A)
	_view.board.set_thread("A", "B", true)
	var original := _view.board.snapshot()
	await _advance()
	_check(_view._write_slot(1).is_empty(), "번호 저장")
	_view.board.choose("A.주인", SECOND)
	var quick := _view.board.snapshot()
	_check(_view._write_slot(Slots.QUICK).is_empty(), "빠른 저장")
	_view.board.set_thread("A", "B", false)
	var auto := _view.board.snapshot()
	_check(_view._write_slot(Slots.AUTO).is_empty(), "자동 저장")
	await _failed_install()
	_view.board.choose("C.주인", FIRST)
	_view.board.set_thread("A", "C", true)
	await _advance()
	_expect(original, "갑", "강제 회귀")
	_check(_view._history.current.cursor.index == 5, "대상 복귀점에 도착")
	_view.free()

	var saved := View.read_slot_start(_program, _slots, Slots.QUICK)
	_check(not saved.has("error"), str(saved.get("error", "")))
	_open(saved)
	_expect(quick, "을", "타이틀에서 빠른 슬롯")
	_check(_view.rewind(), "직전 대기점 되감기")
	_expect(original, "갑", "되감기")
	_check(_view._history.current.cursor.index == 3, "직전 이력 커서")
	_check(_view._restore_slot(Slots.AUTO).is_empty(), "자동 복원")
	_expect(auto, "을", "자동")
	_check(_view._restore_slot(1).is_empty(), "번호 복원")
	_expect(original, "갑", "번호")
	var cards := FileAccess.get_file_as_bytes(_cards)
	_write(_view.clues_path, '{"version":1,"clues":[]}')
	_check(
		(
			_view._clue_store.remove_clues().is_empty()
			and FileAccess.get_file_as_bytes(_cards) == cards
		),
		"단서 초기화는 카드를 보존"
	)
	_corruption()
	_view.free()
	_open()
	_view.play_file(_program)
	_expect(EMPTY, null, "새 게임")
	_view.free()
	for dir: String in [_slots.path_join("checkpoints"), _slots, _root]:
		for name in DirAccess.get_files_at(dir):
			_check(DirAccess.remove_absolute(dir.path_join(name)) == OK, "시험 파일 정리")
		_check(DirAccess.remove_absolute(dir) == OK, "시험 경로 정리")
	quit(1 if _failed else 0)


func _failed_install() -> void:
	var contents := FileAccess.get_file_as_string(_cards)
	_check(contents == JSON.stringify({"version": 1, "cards": ["A", "B"]}), "전역 파일")
	var point := _view._history.current.duplicate(true)
	var store := _view._board_store
	var blocked := Blocked.new(_slots, PROGRAM)
	blocked.board = store.board
	var cursor: Dictionary = point.next_cursor
	var segment := View.Playback.Segment.new(PROGRAM, cursor, {}, null, {})
	_check(segment.next_line_key() == "실패" and segment._cursor == cursor, "선조회는 실제 커서를 유지")
	_view._board_store = blocked
	var failed := segment.take_step(Callable(), View.Progress._acquire_card.bind(_view))
	_check(failed.get("retry_card") == true and segment._cursor == cursor, "실패한 획득 명령 보존")
	await _advance()
	_check(
		(
			"교체" in _view.status.text
			and _view._history.current == point
			and _view.board.acquired() == ["A", "B"]
			and _view.board.snapshot() == point.board
			and FileAccess.get_file_as_string(_cards) == contents
		),
		"교체 실패 시 커서·보드·파일 보존"
	)
	_view._board_store = store
	_view.get_node("RetryClue").pressed.emit()
	await process_frame
	_check(_view._history.current.cursor.index == 7, "저장 재시도 후 진행")


func _expect(edits: Dictionary, value: Variant, label: String) -> void:
	var cells: Dictionary = _view.board.view().cards
	_check(
		(
			_view.board.acquired() == ["A", "B", "C"]
			and _view.board.snapshot() == edits
			and cells.B.cells["주인"].value == value
			and cells.C.cells["주인"].choice == null
		),
		label + " · 전역 카드, 실, 선택, 다시 계산한 표시값"
	)


func _corruption() -> void:
	var path := _slots.path_join("1.json")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(raw.current.board == _view.board.snapshot() and raw.history.size() == 2, "편집 원본만 저장")
	var live := _view._history
	var before := _view.board.view()
	var cyclic := {"threads": [], "choices": {"A.주인": FROM_B, "B.주인": FROM_A}}
	var previous: Dictionary = live.previous[1].board
	live.previous[1].board = cyclic
	var original := FileAccess.get_file_as_bytes(path)
	_check(
		(
			not _view.rewind()
			and "순환" in _view._write_slot(1)
			and _view.board.view() == before
			and FileAccess.get_file_as_bytes(path) == original
		),
		"손상된 이력으로 되감거나 기존 슬롯을 덮어쓰지 않는다"
	)
	live.previous[1].board = previous
	for broken: Variant in [null, [], {"threads": [["A", "X"]], "choices": {}}, cyclic]:
		var data := raw.duplicate(true)
		if broken == null:
			data.current.erase("board")
		else:
			data.history[1].board = broken
		var text := JSON.stringify(data)
		_write(path, text)
		_check(
			(
				"보드" in _view._restore_slot(1)
				and _view._history == live
				and _view.board.view() == before
				and FileAccess.get_file_as_string(path) == text
			),
			"손상 사본 거절 · " + str(broken)
		)
	raw.erase("board_version")
	for point: Dictionary in raw.history + [raw.current]:
		point.erase("board")
	var legacy := JSON.stringify(raw)
	_write(path, legacy)
	_check(
		(
			_view._restore_slot(1).is_empty()
			and _view.board.snapshot() == EMPTY
			and _view._history.previous[1].board == EMPTY
			and FileAccess.get_file_as_string(path) == legacy
		),
		"구판 현재와 이력을 메모리에서만 이전"
	)
	raw.save_version = 1
	raw.erase("kind")
	_write(path, JSON.stringify(raw))
	_check(_view._restore_slot(1).is_empty() and _view._history.current.board == EMPTY, "v1 이전")
	_write(path, legacy)
	var good := FileAccess.get_file_as_string(_cards)
	for invalid: String in [
		"{", '{"version":1}', '{"version":1,"cards":["X"]}', '{"version":1,"cards":["A","A"]}'
	]:
		_write(_cards, invalid)
		_check(
			(
				"추리 카드" in _view._restore_slot(1)
				and "추리 카드" in _view._write_slot(1)
				and FileAccess.get_file_as_string(_cards) == invalid
				and FileAccess.get_file_as_string(path) == legacy
			),
			"손상 카드 파일과 기존 슬롯 보존"
		)
	_write(_cards, good)


func _open(saved := {}) -> void:
	_view = Scene.instantiate()
	_view.autostart = false
	_view.playback_settings.instant_text = true
	_view.slots_path = _slots
	_view.clues_path = _root.path_join("clues.json")
	if not saved.is_empty():
		_view.prepare_slot_start(saved)
	root.add_child(_view)


func _advance() -> void:
	await process_frame
	_view.get_node("Dialogue")._on_advance()


func _write(path: String, contents: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	_check(file != null and file.store_string(contents), "시험 파일 작성")


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		push_error(message)

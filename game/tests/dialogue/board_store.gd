extends SceneTree

const View = preload("res://scenes/dialogue/view.gd")
const Scene = preload("res://scenes/dialogue/view.tscn")
const Slots = preload("res://dialogue/slots.gd")
const Store = preload("res://dialogue/board_store.gd")
const Duel = preload("res://tests/dialogue/fixtures/module_restore/duel.gd")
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
		"A": {"이름": "이름A", "관찰": "글A", "칸": {"주인": {"종류": "인물", "선지": [FIRST, SECOND, FROM_B]}}},
		"B": {"이름": "이름B", "관찰": "글B", "칸": {"주인": {"종류": "인물", "선지": [FROM_A]}}},
		"C": {"이름": "이름C", "관찰": "글C", "칸": {"주인": {"종류": "인물", "선지": [FIRST]}}},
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
	_view.board.set_thread("A", "B", true)
	_check(_view.board.choose("B.주인", FROM_A).is_empty(), "연결 뒤 참조")
	var original := _view.board.snapshot()
	await _advance()
	_check(_view._write_slot(1).is_empty(), "번호 저장")
	_view.board.choose("A.주인", SECOND)
	_view.board.place("A", Vector2(130, 80))
	var quick := _view.board.snapshot()
	_check(quick.positions.A == [130.0, 80.0], "위치 편집 사본")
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
	_expect(auto, null, "실을 끊고 자동 저장")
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
	await _module_restore()
	for dir: String in [_slots.path_join("checkpoints"), _slots, _root]:
		for name in DirAccess.get_files_at(dir):
			_check(DirAccess.remove_absolute(dir.path_join(name)) == OK, "시험 파일 정리")
		_check(DirAccess.remove_absolute(dir) == OK, "시험 경로 정리")
	quit(1 if _failed else 0)


func _module_restore() -> void:
	var program := PROGRAM.duplicate(true)
	program["modules"] = {
		"비무":
		{
			"씬": "res://tests/dialogue/fixtures/module_restore/duel.tscn",
			"인자형": {"층": "정수"},
			"결과": [Duel.WIN, Duel.LOSE],
			"저장판": 1,
		}
	}
	program.scenes["시작"] = [
		{"op": "대사", "인물": null, "글": "진입"},
		{"op": "플레이", "값": {"모듈": "비무", "인자": {"층": 2}, "받기": {}}},
		{"op": "대사", "인물": null, "글": "반환"},
		{"op": "엔딩", "값": "끝"},
	]
	_write(_program, JSON.stringify(program))
	_open()
	_view.play_file(_program)
	_view.board.choose("A.주인", FIRST)
	_view.board.set_thread("A", "B", true)
	_check(_view.board.choose("B.주인", FROM_A).is_empty(), "모듈 진입 전 참조")
	var entry := _view.board.snapshot()
	await _advance()
	_view._module_call.scene.set_phase("between", 4)
	_view.board.choose("A.주인", SECOND)
	_view.board.set_thread("A", "C", true)
	var current := _view.board.snapshot()
	_check(_view._write_slot(2).is_empty(), "모듈 도중 저장")
	_view._save_slot(1, true)
	_check(_view._confirm.visible, "모듈 도중 덮어쓰기 확인")
	_view.board.choose("A.주인", FIRST)
	_view._confirm._yes.pressed.emit()
	_view.board.choose("A.주인", SECOND)
	for slot: int in [0, 2, 1]:
		if slot != 0:
			_check(_view._restore_slot(slot).is_empty(), "모듈 도중 슬롯 불러오기")
			_check(_view._module_call.scene.progress.turn == 4, "모듈 현재 턴 복원")
			_expect(current, "을", "모듈 현재 편집 복원")
		_view._module_call.scene.finished.emit(Duel.WIN)
		await process_frame
		_check(_view._module_call == null, "모듈 완료")
		_expect(current, "을", "모듈 완료 후 편집 유지")
		_check(_view.rewind() and _view._module_call.scene.progress.turn == 1, "모듈 진입 턴 복원")
		_expect(entry, "갑", "모듈 진입 편집으로 되감기 · 슬롯 " + str(slot))
	var path := _slots.path_join("2.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	data.current.module.erase("entry_board")
	_write(path, JSON.stringify(data))
	_check("모듈 진입" in _view._restore_slot(2), "새 판에서 모듈 진입 편집 누락 거절")
	_expect(entry, "갑", "거절 후 진입 편집 보존")
	data.erase("board_version")
	for point: Dictionary in data.history + [data.current]:
		point.erase("board")
	_write(path, JSON.stringify(data))
	_check(_view._restore_slot(2).is_empty(), "구판 모듈 슬롯 이전")
	_check(
		_view._module_call.entry.board == EMPTY and _view.board.snapshot() == EMPTY, "구판 모듈 편집 초기화"
	)
	_view.free()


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
	var damaged := raw.duplicate(true)
	damaged.current.board["positions"] = {"A": [10, 20], "B": ["x", 30]}
	_write(path, JSON.stringify(damaged))
	_check(_view._restore_slot(1).is_empty(), "손상 위치만 무시")
	_check(_view.board.snapshot().positions == {"A": [10.0, 20.0]}, "정상 위치 보존")
	var unlinked := raw.duplicate(true)
	unlinked.current.board.threads = []
	unlinked.history[1].board.threads = []
	var text_before := JSON.stringify(unlinked)
	_write(path, text_before)
	_check(_view._restore_slot(1).is_empty(), "실 없는 옛 사본 복원")
	var migrated := {"threads": [], "choices": {"A.주인": FIRST}}
	_expect(migrated, null, "실 없는 직접 참조만 해제")
	_check(
		(
			_view._history.current.board == migrated
			and _view._history.previous[1].board == migrated
			and FileAccess.get_file_as_string(path) == text_before
		),
		"현재와 이력의 실 없는 참조를 메모리에서만 이전"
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

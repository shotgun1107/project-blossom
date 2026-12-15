extends SceneTree

const Board = preload("res://scenes/dialogue/modules/deduction/board.gd")
const Duel = preload("res://scenes/dialogue/modules/duel/duel.gd")
const TitleScene = preload("res://scenes/title/title.tscn")
const View = preload("res://scenes/dialogue/view.gd")
const SlotRestore = preload("res://scenes/dialogue/slot_restore.gd")
const CHOICE := "문_엮기"

var _directory: String
var _title: Control
var _view: View
var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(20).timeout.connect(_timeout)
	var args := OS.get_cmdline_user_args()
	var parent := (
		args[0] if not args.is_empty() else ProjectSettings.globalize_path("res://../build/tmp")
	)
	_directory = parent.path_join("deduction-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	_check(DirAccess.make_dir_recursive_absolute(_directory) == OK, "시험 폴더")
	_check_depth()
	_open()
	await _reach_door()
	await _collect()
	_check(not _view._clues.has("시연강호흔적"), "독립 보드에서 발자국을 획득하지 않는다")
	_check_missing_clues()
	_check(_view._write_slot(1) == "", "문 앞 선택을 저장한다")
	await _choose(CHOICE)
	await _fail_and_return()
	await _choose("문_되짚기")
	await _review()
	_title.free()
	_open(0, true)
	await _map_to_showdown()
	_title.free()
	var root_dir := _directory
	for via_duel: bool in [false, true]:
		_directory = root_dir.path_join("legacy-duel" if via_duel else "legacy-board")
		_check(DirAccess.make_dir_recursive_absolute(_directory) == OK, "옛 시연용 시험 폴더")
		await _legacy_footprints(via_duel)
	_directory = root_dir
	_remove(_directory)
	# 시연 음악을 재생하던 오디오 서버가 종료를 처리한 뒤 시험을 끝낸다.
	await create_timer(0.3).timeout
	if not _failed:
		print("시험문 · 옛 발자국 기록 두 경로, 연쇄, 초기화 뒤 슬롯 복원, 봉쇄 → 회귀 → 결전 승리 통과")
	quit(1 if _failed else 0)


# 348c1bb의 전역 단서 파일이다. 강호 사건에서는 발자국의 방향만 알아냈다.
func _legacy_footprints(via_duel: bool) -> void:
	var path := _directory.path_join("clues.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	var old := '{"clues":["시연강호흔적","시연수문방향","시연표식"],"version":1}'
	if file == null or not file.store_string(old):
		_check(false, "이전 시연 단서 파일을 준비한다")
		return
	file.close()
	_open()
	var previous := _view._clues.duplicate()
	_check(previous.size() == 3 and previous.has_all(["시연강호흔적", "시연수문방향", "시연표식"]), "기존 단서를 읽는다")
	if via_duel:
		await _reach_door("강호시연_선택")
		_tap(KEY_ENTER)
		await _line("강호시연_객잔")
		_tap(KEY_ENTER)
		await _line("강호시연_인연")
		_tap(KEY_ENTER)
		await _line("강호시연_비무")
		if _view._module_call.scene.timing_enabled:
			_tap(KEY_T)
		for press in 8:
			_tap(KEY_ENTER)
		await _line("강호시연_패배")
		_tap(KEY_ENTER)
		await _line("강호시연_결전")
		await _choose("강호시연_도전")
	else:
		await _reach_door()
	var route := "4층 도전" if via_duel else "독립 보드"
	if _view._history.current.event.get("글") != "문_안내":
		_check(false, route + "에서 발자국 기억이 두 울림 관찰을 건너뛰었다")
		_title.free()
		return
	await _line("문_안내")
	_check(_view._history.current.state["시험.두울림확인"] == false, route + "에서 관찰 전에는 미확인")
	await _line("문_울림")
	_check(
		(
			_view._history.current.state["시험.두울림확인"] == true
			and FileAccess.get_file_as_string(path) == old
		),
		"두 울림 확인은 기존 전역 단서를 바꾸지 않는다"
	)
	await _inspect_paper()
	await _choose(CHOICE)
	var saved := _view._clue_store.load_clues()
	_check(
		_board().page == 0 and saved.get("clues") == previous.merged({"시험종이": true}),
		route + "에서 초행 보드를 열고 기존 단서와 종이를 보존한다"
	)
	_title.free()


func _check_depth() -> void:
	var parallel := {"AB": Board.TIMING, "AC": {"첫소리": "내딛기", "메아리": "기다림"}}
	var constant := {"AB": Board.TIMING, "BC": {"즉시": "내딛기", "한 박자 뒤": "내딛기"}}
	_check(Board.has_cascade(Board.CHAIN), "AB → BC는 두 단계다")
	_check(not Board.has_cascade(parallel), "A에서 B와 C로 병렬 전파하면 한 단계다")
	_check(not Board.has_cascade(constant), "두 번째 값이 고정되면 한 단계다")


func _open(slot := 0, reset := false) -> void:
	_title = TitleScene.instantiate()
	_title.data_directory = _directory
	root.add_child(_title)
	if reset:
		_title._reset_clues()
	if slot == 0:
		_title.get_node("Menu/Buttons/NewGame").pressed.emit()
	else:
		_title._load_game(slot)
	_view = _title.get_node("DialogueView")
	_view.playback_settings.instant_text = true
	_view.get_node("Dialogue").sync_playback_controls()


func _reach_door(destination := "문_추리선택") -> void:
	await _line("시험_시작")
	await _choose("시연_선택")
	await _line("시연_무대인사")
	await _line("시연_지도열기")
	_tap(KEY_ENTER)
	await _line("시연_지도안내")
	await _ready_for_input()
	_tap(KEY_ENTER)
	await _line("시연_표식획득")
	await _choose("시연_표식선택")
	await _line("시연_표식길도착")
	await _choose(destination)


func _collect() -> void:
	await _line("문_안내")
	await _line("문_울림")
	await _inspect_paper()


func _inspect_paper() -> void:
	await _line("문_조사")
	_tap(KEY_ENTER)
	await _line("문_문고리")
	await _ready_for_input()
	_tap(KEY_RIGHT)
	_tap(KEY_ENTER)
	await _line("문_끼인종이")
	await _options()
	_check(
		_view._history.current.state["시험.두울림확인"] and _view._clues.has("시험종이"), "두 울림과 종이를 모두 확인한다"
	)


func _map_to_showdown() -> void:
	await _reach_door("강호시연_선택")
	_tap(KEY_ENTER)
	await _line("강호시연_객잔")
	_tap(KEY_RIGHT)
	_tap(KEY_ENTER)
	await _line("강호시연_수련")
	_tap(KEY_RIGHT)
	_tap(KEY_ENTER)
	await _line("강호시연_사건")
	_check(_view._clues.has("시연강호흔적"), "3층 사건에서 발자국을 기록한다")
	await _collect()
	await _choose(CHOICE)
	for id: String in ["첫소리", "A", "B", "B", "C", "등록"]:
		_click(id)
	await _challenge(false)
	# 첫 합 뒤 강공이 봉쇄된다. 막힘을 확인해야 반격과 회귀가 이어진다.
	for press in 3:
		_tap(KEY_ENTER)
	await process_frame
	_check(_view._history.current.state["강호.판정"] == "막힘", "오답으로는 강공을 넘을 수 없다")
	await _line("문_밀려나다")
	await _options()
	var state: Dictionary = _view._history.current.state
	_check(
		(
			state["강호.층2"] == "수련"
			and state["강호.층3"] == "사건"
			and state["강호.층4"] == "미선택"
			and state["시험.가설"] == "미등록"
			and state["강호.판정"] == "미결"
			and _view._clues.has("시험반동")
		),
		"반격 뒤 지도와 가설은 3층 복귀점으로 돌아가고 반동 단서는 남는다"
	)
	await _choose("문_되짚기")
	_check(_board().page == 1 and _board().slots()[2] == "내딛기", "지난 오답을 복기한다")
	_click("메아리")
	_check(_view._write_slot(1) == "" and _view._restore_slot(1) == "", "지도에서 연 보드의 편집을 복원한다")
	_check(_board().slots()[2] == "기다림", "복원한 조각이 바꾼 결론")
	_click("등록")
	await _challenge(true)
	var duel := _view._module_call.scene as Duel
	if not duel.timing_enabled:
		_tap(KEY_T)
	# 찌름·집중 뒤 흘림·축기로 쳐내고, 되치기·집중으로 마친다.
	for key in [KEY_ENTER, KEY_ENTER, KEY_DOWN, KEY_RIGHT, KEY_ENTER]:
		_tap(key)
	duel._process(0.45)
	_tap(KEY_ENTER)
	_check(duel.can_save() and duel.snapshot()["기록"][1]["보정"] == 2, "간파 뒤 강공을 실제로 쳐낸다")
	for key in [KEY_ENTER, KEY_DOWN, KEY_RIGHT, KEY_ENTER]:
		_tap(key)
	_tap(KEY_ENTER)
	await _line("시연_비무승리")
	_check(_view.status.text == "엔딩 · 시연비무승리", "실제 결전에서 승리 엔딩까지 간다")


func _challenge(seen: bool) -> void:
	await process_frame
	_check(_view._module_call.scene.snapshot().get("층") == 4, "괴이 사건에서 등록하면 4층 지도로 돌아간다")
	_tap(KEY_ENTER)
	await _line("강호시연_결전")
	await _options()
	_check(_view._history.current.event.options == ["강호시연_마침", "강호시연_도전"], "간파 여부는 직접 고르지 않는다")
	await _choose("강호시연_도전")
	var call := _view._module_call
	_check(
		(
			call.entry.module.id == ("시험결전" if seen else "시험봉쇄")
			and call.scene.snapshot()["인자"]["간파"] == seen
		),
		"보드가 결정한 간파 여부를 비무에 넘긴다"
	)


func _check_missing_clues() -> void:
	for missing in ["시험.두울림확인", "시험종이"]:
		var point := _view._history.current.duplicate(true)
		var partial := _view._clues.duplicate()
		partial["시연강호흔적"] = true
		if missing == "시험.두울림확인":
			point.state[missing] = false
		else:
			partial.erase(missing)
		# 실패 뒤의 옛 편집 슬롯에서 반동만 다시 얻더라도 수집을 건너뛸 수 없다.
		for remember in [false, true]:
			if remember:
				partial["시험반동"] = true
			var error := SlotRestore.refresh_choice(_view._program, point, partial)
			_check(error == "" and point.event.options == ["문_다시조사"], missing + " 누락 시 재조사")


func _fail_and_return() -> void:
	var board := _board()
	_click("E")
	_check(board.focus_id == "A", "미공개 E는 입력을 받지 않는다")
	_tap(KEY_ENTER)
	_check(not board.can_save() and _view._write_slot(2) != "", "첫 점 선택 뒤 저장을 막는다")
	_tap(KEY_ENTER)
	_check(board.pending.is_empty() and board.can_save(), "Enter로 출발점 A를 다시 고르면 취소한다")
	_tap(KEY_RIGHT)
	_tap(KEY_ENTER)
	_check(board.pending == "B" and board.threads.is_empty(), "취소 뒤 B를 새 출발점으로 잡는다")
	_tap(KEY_ENTER)
	_tap(KEY_LEFT)
	_tap(KEY_ENTER)
	_tap(KEY_F5)
	var notice: Label = _view.get_node("SaveMessage")
	_check("저장 가능한 단계" in notice.text, "첫 점 선택 뒤 빠른 저장 거절을 표시한다")
	_check(not notice.get_global_rect().intersects(Board.TARGETS["B"]), "저장 안내가 B 카드를 가리지 않는다")
	_click("C")
	_check(
		board.pending == "A" and board.threads.is_empty() and not board.link_error.is_empty(),
		"연결 불가 안내 뒤에도 출발점 A를 유지한다"
	)
	_tap(KEY_LEFT)
	_tap(KEY_ENTER)
	_check(board.can_save() and notice.text.is_empty(), "B를 연결하면 이전 저장 안내를 지운다")
	_tap(KEY_ENTER)
	_tap(KEY_RIGHT)
	_tap(KEY_ENTER)
	_check(board.threads == ["AB", "BC"], "키보드로 두 실을 묶는다")
	var focus := board.focus_id
	_click("등록")
	_check(not board.can_register() and board.focus_id == focus, "조각이 없으면 등록할 수도 초점을 줄 수도 없다")
	var empty: Dictionary = board.snapshot()
	_click("메아리")
	_check(
		(
			board.restore({"사건": 1, "판": 0}, empty.merged({"focus": "등록"}, true))
			and board.focus_id == "A"
		),
		"예전 슬롯의 비활성 등록 초점을 보정한다"
	)
	_tap(KEY_LEFT)
	_check(board.focus_id == "메아리", "방향키로도 비활성 등록을 건너뛴다")
	_click("첫소리")
	_check(board.slots() == ["첫소리", "즉시", "내딛기"], "오답도 두 단계로 이어진다")
	_click("메아리")
	_check(board.slots() == ["메아리", "한 박자 뒤", "기다림"], "조각 하나로 두 칸이 바뀐다")
	_check(
		board.restore({"사건": 1, "판": 0}, empty) and board.snapshot() == empty,
		"초행에서는 두 실을 묶고도 출발 조각을 비워 둔 사본을 복원한다"
	)
	_tap(KEY_LEFT)
	_tap(KEY_ENTER)
	_check(board.pending == "B", "기존 실을 풀기 위해 B를 잡는다")
	_tap(KEY_ENTER)
	_check(board.pending.is_empty() and board.threads == ["AB", "BC"], "실 풀기를 취소하면 기존 연결을 보존한다")
	_click("메아리")
	_click("A")
	_click("B")
	_check(board.slots() == ["메아리", "", ""] and board.threads == ["BC"], "AB만 풀어도 B·C가 빈다")
	for id: String in ["A", "B", "D", "B", "첫소리"]:
		_click(id)
	_check(board.can_register() and "DB" in board.threads, "모순을 대조한 뒤에도 등록 가능하다")
	var current: Dictionary = board.snapshot()
	for patch in [
		{"threads": ["EC"]}, {"threads": ["AB", "AB"]}, {"focus": "E"}, {"page": 1}, {"piece": "즉시"}
	]:
		var bad := current.merged(patch, true)
		_check(
			not board.restore({"사건": 1, "판": 0}, bad) and board.snapshot() == current,
			"손상된 편집 사본 거절"
		)
	var results := []
	board.finished.connect(func(result: Dictionary) -> void: results.append(result))
	_click("등록")
	_click("등록")
	_check(results == [{"가설": "바로넘기"}], "오답 가설을 한 번만 돌려준다")
	await _line("문_발을딛다")
	await _line("문_밀려나다")
	await _options()
	_check(_view._clues.has("시험반동") and _view._history.current.state["시험.가설"] == "미등록", "반동만 기억한다")


func _review() -> void:
	var board := _board()
	_check(board.page == 1 and board.slots()[2] == "내딛기", "복기하면 지난 연쇄가 보인다")
	var initial: Dictionary = board.snapshot()
	var empty := initial.merged({"piece": ""}, true)
	_check(
		not board.restore({"사건": 1, "판": 1}, empty) and board.snapshot() == initial,
		"복기에서는 출발 조각만 비운 사본을 거절하고 원래 판을 보존한다"
	)
	for id: String in ["E", "C", "메아리"]:
		_click(id)
	var edited: Dictionary = board.snapshot()
	_check(_view._write_slot(2) == "", "복기에서 조각과 대조 실을 저장한다")
	_reject_empty_replay_slot(edited)
	_title.free()
	_open(1)
	_check(_view._history.current.event.options == ["문_되짚기"], "옛 선택도 방금 얻은 반동을 반영한다")
	_title.free()
	_open(2, true)
	_check(_view._clues.is_empty() and _board().snapshot() == edited, "초기화 뒤 편집 슬롯은 당시 판을 유지한다")
	_check(_board().slots()[2] == "기다림" and "EC" in _board().threads, "파생값과 E 대조를 복원한다")
	_tap(KEY_RIGHT)
	_tap(KEY_ENTER)
	await _line("문_발을딛다")
	await _line("문_간파")
	_check(_view.status.text == "엔딩 · 시험문통과", "등록한 수칙으로 통과한다")
	_title.free()
	_open(1)
	_check(_view._clues.is_empty(), "편집 슬롯이 단서를 되살리지 않는다")
	_check(_view._history.current.state["시험.두울림확인"], "단서 초기화 뒤에도 이 슬롯에서 들은 울림은 남는다")
	await _choose("문_다시조사")
	await _inspect_paper()
	await _choose(CHOICE)
	_check(_board().page == 0 and _board().threads.is_empty(), "재수집 뒤 새 판을 연다")

	# 역순으로 연결해 바로 통과할 수도 있고, 반환 직후 되감으면 새 판으로 돌아온다.
	for id: String in ["B", "C", "A", "B", "메아리", "등록"]:
		_click(id)
	while not _view.get_node("Dialogue/Line").visible:
		await process_frame
	_check(_view._history.current.state["시험.가설"] == "기다렸다넘기", "정답 가설 반환")
	_check(_view.rewind() and _board().slots() == ["", "", ""], "되감기는 편집 전 사본을 연다")
	var last := _board()
	var late := []
	last.finished.connect(func(result: Dictionary) -> void: late.append(result))
	_check(_view.rewind(), "편집 중 되감기는 선택으로 돌아간다")
	_check(not last.can_save() and late.is_empty(), "취소한 보드는 저장하거나 반환하지 않는다")


func _reject_empty_replay_slot(edited: Dictionary) -> void:
	var source := _view.slots_path.path_join("2.json")
	var target := _view.slots_path.path_join("3.json")
	var original := FileAccess.get_file_as_bytes(source)
	var saved: Dictionary = JSON.parse_string(original.get_string_from_utf8())
	saved.current.module.current.piece = ""
	var bytes := JSON.stringify(saved).to_utf8_buffer()
	var file := FileAccess.open(target, FileAccess.WRITE)
	if file == null or not file.store_buffer(bytes):
		_check(false, "손상된 복기 슬롯을 준비한다")
		return
	file.close()
	var call := _view._module_call
	var error := _view._restore_slot(3)
	_check(
		(
			"사본을 복원할 수 없습니다" in error
			and _view._module_call == call
			and _board().snapshot() == edited
			and FileAccess.get_file_as_bytes(source) == original
			and FileAccess.get_file_as_bytes(target) == bytes
		),
		"빈 조각을 거절한 뒤에도 편집 중인 호출과 두 슬롯의 바이트를 보존한다"
	)


func _board() -> Board:
	return _view._module_call.scene as Board


func _line(key: String) -> void:
	var body: Label = _view.get_node("Dialogue/Line/Margin/Text/Body")
	await process_frame
	while not body.is_visible_in_tree() or body.text != _view.tr(key):
		await process_frame
	_tap(KEY_ENTER)


func _ready_for_input() -> void:
	while _view._module_call.lines_playing or not _view._module_call.scene.can_save():
		await process_frame


func _options() -> void:
	while not _view.get_node("Dialogue/Options").visible:
		await process_frame


func _choose(key: String) -> void:
	await _options()
	var keys: Array = _view._history.current.event.options
	var index := keys.find(key)
	_check(index >= 0, "선택지 " + key)
	if key in [CHOICE, "문_다시조사", "문_되짚기"]:
		_check(keys == [key], "문 앞에서는 현재 단서에 맞는 선택지만 보인다")
	_view.get_node("Dialogue/Options/Margin").get_child(0).get_child(index).pressed.emit()


func _tap(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		root.push_input(event, true)


func _click(id: String) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = Board.TARGETS[id].get_center()
		event.global_position = event.position
		event.pressed = pressed
		root.push_input(event, true)


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failed = true
		push_error(label)


func _timeout() -> void:
	var cursor: Variant = _view._history.current.get("cursor") if is_instance_valid(_view) else null
	push_error("시험문 진행 시간 초과: %s" % [cursor])
	quit(1)


func _remove(path: String) -> void:
	for sub: String in DirAccess.get_directories_at(path):
		_remove(path.path_join(sub))
	for file: String in DirAccess.get_files_at(path):
		_check(DirAccess.remove_absolute(path.path_join(file)) == OK, file)
	_check(DirAccess.remove_absolute(path) == OK, path)

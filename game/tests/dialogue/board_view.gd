extends SceneTree

const ViewScene = preload("res://scenes/dialogue/view.tscn")
const View = preload("res://scenes/dialogue/view.gd")
const Board = preload("res://dialogue/board.gd")
const BlossomTheme = preload("res://scenes/common/blossom_theme.gd")
const Card = preload("res://scenes/dialogue/board_card.gd")

var _view: View
var _window: Panel
var _keyboard: bool
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(960, 540)
	await process_frame
	for keyboard: bool in [false, true]:
		_keyboard = keyboard
		await _exercise()
		_view.free()
	await _empty_board()
	await _module()
	for touch: bool in [false, true]:
		await _small(touch)
	await _demo()
	await _handwriting()
	await create_timer(0.15).timeout
	if _failures == 0:
		print("추리 보드 마우스·키보드 편집 검사 통과")
	quit(0 if _failures == 0 else 1)


func _card(title: String, text: String, options: Array) -> Dictionary:
	# 그림이 있는 자료만 앞뒤가 있다.
	return {
		"이름": title,
		"관찰": text,
		"그림": "res://tests/dialogue/fixtures/stage_art/neutral.tres",
		"칸": {"색": {"종류": "색", "선지": options}}
	}


func _exercise() -> void:
	_view = ViewScene.instantiate()
	_view.autostart = false
	root.add_child(_view)
	_view.play_file("res://tests/dialogue/fixtures/view/program.json")
	_window = _view.get_node("Board")
	var envelope := _card("봉투", "봉투의 밀랍", [{"고정": "빨강"}, {"고정": "파랑"}, {"참조": "C.색"}])
	envelope["칸"]["추가"] = {"종류": "색", "선지": [{"참조": "B.색"}]}
	var board := (
		Board
		. new(
			{
				"A": envelope,
				"B": _card("소매", "소매에 묻은 자국", [{"참조": "A.색"}, {"참조": "D.색"}]),
				"C": _card("편지", "찢긴 편지의 얼룩", [{"참조": "B.색"}]),
				"D": _card("미획득", "미획득 관찰", [{"고정": "검정"}]),
			}
		)
	)
	_view.board = board
	for id: String in ["A", "B", "C"]:
		board.acquire(id)
	_view._update_history_controls()
	await process_frame
	var body: Label = _view.get_node("Dialogue")._body
	var count := body.visible_characters
	if _keyboard:
		_key(KEY_B)
		_key(KEY_F)
		_check(_window.get_node("Content/Flip").has_focus(), "카드 밖에서 전체 뒤집기")
		_key(KEY_TAB, true)
		_check(_window.get_node("Close").has_focus(), "전체 뒤집기에서 닫기로 이동")
		_key(KEY_TAB, true)
		_check(root.gui_get_focus_owner().text.begins_with("색"), "역순으로 마지막 칸에 도착")
	else:
		_click(_view.get_node("Dialogue/QuickControls/OpenBoard"))
		await process_frame
		_check(not _has("봉투의 밀랍"), "앞면에서는 관찰을 가림")
		_check(_note("A.색", "미선택", ""), "앞면에서도 메모를 보임")
		_click(_window.get_node("Content")._buttons.A.get_child(0))
		_check(_has("봉투의 밀랍") and not _has("소매에 묻은 자국"), "한 장 뒤집기")
		_click(_window.get_node("Content/Flip"))
	await process_frame
	_check(_has("봉투의 밀랍") and not _has("미획득"), "획득한 관찰만 표시")
	await _press("색", false, 1)
	_check(not _has("참조 봉투.색"), "잇기 전에는 획득한 카드도 후보에서 제외")
	await _cancel()
	await _press("···")
	await _press("잇기")
	await _cancel()
	_check(board.snapshot().threads.is_empty(), "상대 선택 취소")
	for pair: Array in [["봉투", "소매"], ["소매", "편지"], ["편지", "봉투"]]:
		await _press("···", false, ["봉투", "소매", "편지"].find(pair[0]))
		await _press("잇기")
		await _press(pair[1], true)
	_check(board.snapshot().threads == [["A", "B"], ["A", "C"], ["B", "C"]], "실 잇기")
	_check(_has("실   봉투 — 소매"), "메모용 실은 방향 없음")
	if _keyboard:
		await _key_move(board)
	else:
		await _move(board)
	await _press("색", false, 1)
	_check(not _has("참조 미획득.색"), "미획득 후보 제외")
	await _cancel()
	_check(board.snapshot().choices.is_empty(), "선지 취소")
	await _keep_current("미선택", 1)
	await _press("색", false, 1)
	await _press("참조 봉투.색", true)
	await _keep_current("참조 봉투.색", 1)
	await _press("색", false, 2)
	await _press("참조 소매.색", true)
	for value: String in ["빨강", "파랑"]:
		await _press("색")
		await _press("고정 " + value, true)
		await _keep_current("고정 " + value, 0)
		_check(_note("B.색", value, "봉투.색 참조", true), "직접 참조 표시값 변경")
		_check(_note("C.색", value, "소매.색 참조", true), "두 참조의 표시값 연쇄 변경")
	await _press("색")
	await _press("참조 편지.색", true)
	_check(_has("순환 참조입니다.") and _has("봉투.색 → 편지.색 → 소매.색 → 봉투.색"), "순환 경로")
	_check(_note("A.색", "파랑", "직접 지정"), "이전 선택 보존")
	await _cancel()
	await _press("색")
	await _press("미선택", true)
	_check(_note("C.색", "미선택", "소매.색 참조"), "미선택 전파")
	_check(_has("실   봉투 → 소매") and _has("실   소매 → 편지"), "미선택 전파 방향")
	await _press("추가")
	await _press("참조 소매.색", true)
	_check(_has("실   봉투 ↔ 소매"), "서로 다른 칸의 양방향 전파")
	await _press("···")
	await _press("끊기")
	_check(_has("소매\n직접 참조 2개가 풀립니다") and not _has("편지\n직접"), "직접 참조 수 예고")
	await _press("소매", true)
	_check(not _has("봉투.색 참조") and not _has("실   봉투 ↔ 소매"), "미선택인 참조와 방향 해제")
	_check(_has("소매.색 참조") and _has("실   소매 → 편지"), "하류의 참조와 방향 유지")
	for pair: Array in [["편지", "소매"], ["봉투", "편지"]]:
		await _press("···", false, ["봉투", "소매", "편지"].find(pair[0]))
		await _press("끊기")
		await _press(pair[1], true)
	_check(board.snapshot().threads.is_empty(), "실 끊기")
	if not _keyboard:
		await _drag_threads(board)
	else:
		await _new_card(board)
	await _press("닫기")
	_check(not _window.visible and body.visible_characters == count, "대사 위치를 보존하고 닫기")


func _keep_current(choice: String, index: int) -> void:
	var before := _view.board.snapshot()
	await _press("색", false, index)
	var focus := root.gui_get_focus_owner() as Button
	_check(focus != null and focus.text.begins_with(choice) and "현재" in focus.text, "현재 선지 초점")
	_key(KEY_ENTER)
	_check(not _has("취소") and _view.board.snapshot() == before, "열고 바로 Enter로 유지 " + choice)


func _new_card(board: Board) -> void:
	var canvas := _window.get_node("Content")
	var before: Dictionary = board.snapshot().positions
	board.acquire("D")
	await process_frame
	await process_frame
	var added: Card = canvas._panels.D
	for id: String in before:
		_check(before[id] == board.snapshot().positions[id], "새 카드가 기존 위치 보존")
		_check(not added.area().intersects(canvas._panels[id].area()), "빈 자리에 새 카드 배치")
	for i in range(16):
		if canvas._buttons.D.has_focus():
			break
		_key(KEY_TAB)
	var plane: Control = canvas.get_node("Plane")
	var title: Button = canvas._buttons.D
	_check(
		title.has_focus() and plane.get_global_rect().encloses(title.get_global_rect()),
		"판 밖 카드로 Tab 이동"
	)


func _key_move(board: Board) -> void:
	await process_frame
	await process_frame
	var canvas := _window.get_node("Content")
	for i in range(12):
		if canvas._buttons.A.has_focus():
			break
		_key(KEY_TAB)
	_check(canvas._buttons.A.has_focus(), "이동할 카드 선택")
	var initial: Vector2 = canvas._panels.A.position
	_key(KEY_F)
	_check(canvas._buttons.A.has_focus() and not _has("봉투의 밀랍"), "F로 앞면에 초점 유지")
	_key(KEY_RIGHT)
	_check(canvas._panels.A.position == initial + Vector2(16, 0), "F 직후 해당 카드 이동")
	_key(KEY_LEFT)
	_key(KEY_F)
	_check(canvas._buttons.A.has_focus() and _has("봉투의 밀랍"), "F로 뒷면에 초점 유지")
	var anchor: Vector2 = canvas._panels.B.position
	var end: Vector2 = canvas._pin("A")
	_key(KEY_DOWN)
	var moved: Vector2 = canvas._panels.A.position
	_check(moved.y > initial.y and canvas._panels.B.position == anchor, "방향키로 한 장만 이동")
	_check(canvas._pin("A") != end, "키보드 이동 후 실 끝점 갱신")
	var saved := board.snapshot()
	_check(saved.positions.A == [moved.x, moved.y], "키보드로 옮긴 위치 저장")
	var origin: Vector2 = canvas._cards.position
	_key(KEY_LEFT, true)
	_check(canvas._cards.position.x < origin.x and board.snapshot() == saved, "키보드 판 이동")
	_key(KEY_RIGHT, true)
	_key(KEY_UP)
	_check(canvas._panels.A.position == initial, "방향키로 제자리")
	_key(KEY_ENTER)
	_check(not _has("봉투의 밀랍"), "Enter로 앞면 보기")
	_key(KEY_ENTER)
	_key(KEY_TAB)
	_key(KEY_ENTER)
	_key(KEY_RIGHT)
	_check(_has("잇기") and canvas._panels.A.position.x > initial.x, "이름으로 선택한 카드 이동")
	_key(KEY_LEFT)
	_key(KEY_ESCAPE)
	_check(canvas._buttons.A.has_focus() and not _has("취소"), "이동 후 편집 취소")


func _drag_threads(board: Board) -> void:
	await process_frame
	await process_frame
	var canvas := _window.get_node("Content")
	var pan := Vector2(20, 28)
	var space := Vector2(300, 180)
	_mouse(space, true)
	_motion(space + pan)
	_mouse(space + pan, false)
	_check(canvas._cards.position == pan, "실 편집 전 판 이동")
	var start: Vector2 = canvas._cards.global_position + canvas._pin("A")
	var target := _middle(canvas._panels.B)
	var blank := Vector2(320, 240)
	var preview: Line2D = canvas.get_node("Plane/Preview")
	for point: Vector2 in [blank, _middle(canvas._buttons.A.get_child(0)), target]:
		_mouse(start, true)
		_motion(blank)
		_check(
			(
				preview.get_point_count() == 2
				and preview.points[0] + preview.global_position == start
				and preview.points[1] + preview.global_position == blank
			),
			"임시 선"
		)
		if point == target:
			_key(KEY_ESCAPE)
		_mouse(point, false)
		_check(board.snapshot().threads.is_empty() and preview.get_point_count() == 0, "잇기 취소")
	_mouse(start, true)
	_motion(target)
	_mouse(target, false)
	_check(board.snapshot().threads == [["A", "B"]], "손잡이에서 끌어 잇기")
	await process_frame
	await process_frame
	var unused: Vector2 = canvas._cards.global_position + (canvas._pin("A") + canvas._pin("B")) / 2
	_mouse(unused, true)
	_mouse(unused, false)
	_check(_has("끊기") and not _has("직접 참조"), "메모용 실은 예고 없이 끊기")
	await _cancel()
	var over := start + start.direction_to(unused) * 40
	_check(canvas._card_at(over) == "A", "자료 위로 지나는 실")
	_mouse(over, true)
	_mouse(over, false)
	_check(_has("끊기") and canvas._backs.has("A"), "자료 위의 실을 눌러도 자료는 뒤집지 않음")
	await _cancel()
	_check(board.snapshot().threads == [["A", "B"]], "선택 취소 후 실 보존")
	await _press("색", false, 1)
	await _press("참조 봉투.색", true)
	await _press("추가")
	await _press("참조 소매.색", true)
	await process_frame
	await process_frame
	var a: Vector2 = canvas._pin("A")
	var b: Vector2 = canvas._pin("B")
	var mid: Vector2 = canvas._cards.global_position + (a + b) / 2
	_mouse(mid, true)
	_mouse(mid, false)
	_check(_has("끊기\n직접 참조 2개가 풀립니다"), "실을 누르면 양방향 직접 참조 수 표시")
	await _press("끊기", true)
	_check(board.snapshot().threads.is_empty(), "선택한 실 끊기")
	_check(not _has("봉투.색 참조") and not _has("소매.색 참조"), "양방향 직접 참조 해제")


func _move(board: Board) -> void:
	await process_frame
	await process_frame
	var canvas := _window.get_node("Content")
	var card: Control = canvas._panels.A
	var other: Control = canvas._panels.B
	_check(_has("봉투의 밀랍"), "옮기기 전 봉투 뒷면")
	var initial := card.position
	var anchor := other.position
	var end: Vector2 = canvas._pin("A")
	var start: Vector2 = _middle(canvas._buttons.A.get_child(0))
	var delta := Vector2(40, 70)
	_mouse(start, true)
	_motion(start + delta)
	_check(card.position == initial + delta and other.position == anchor, "한 장만 끌기")
	_check(canvas._pin("A") != end, "끌고 있는 동안 실 끝점 이동")
	_mouse(start + delta, false)
	_check(
		not _has("취소") and _has("봉투의 밀랍") and canvas._panels.A.position == initial + delta,
		"이름 끌기 후 뒤집지 않고 뒷면과 이동 위치 유지"
	)
	var saved := board.snapshot()
	_check(saved.positions.A == [card.position.x, card.position.y], "놓은 위치 저장")
	# 실은 자료 사이를 곧게 지난다. 실이 없는 벽을 짚는다.
	var blank := Vector2(300, 330)
	_mouse(blank, true)
	_motion(blank + delta)
	_mouse(blank + delta, false)
	_check(canvas._cards.position == delta and board.snapshot() == saved, "판만 이동")
	_mouse(blank + delta, true)
	_motion(blank)
	_mouse(blank, false)
	_check(board.restore(saved).is_empty(), "위치 복원")
	_check(canvas._panels.A.position == initial + delta, "복원한 카드 위치")
	saved.erase("positions")
	_check(board.restore(saved).is_empty(), "위치 없는 이전 사본")
	await process_frame
	await process_frame
	_check(canvas._panels.A.position == initial, "이전 사본은 기본 배치")
	_check(canvas._panels.B.position == anchor, "같은 획득 순서의 배치 유지")
	_follow_pins(canvas)
	_check(board.restore(saved).is_empty(), "끝점 검사 뒤 기본 배치")
	await process_frame
	await process_frame
	_mouse(start, true)
	_motion(Vector2(-900, -900))
	_mouse(Vector2(-900, -900), false)
	var plane: Control = canvas.get_node("Plane")
	var moved: Control = canvas._panels.A
	_check(plane.get_global_rect().intersects(moved.get_global_rect()), "판 안에 카드 일부 유지")
	_check(board.restore(saved).is_empty(), "기본 배치로 복귀")


func _follow_pins(canvas: Node) -> void:
	var a: Card = canvas._panels.A
	var b: Card = canvas._panels.B
	var start := _middle(canvas._buttons.B.get_child(0))
	var beside := a.position + Vector2(a.size.x + 4, 0)
	var target := start + beside - b.position
	for id: String in ["A", "B"]:
		var card: Card = canvas._panels[id]
		_check(is_equal_approx(card.rotation, Card.tilt(id)) and card.rotation != 0, "자료마다 정해진 기울기")
	_mouse(start, true)
	_motion(start + a.position - b.position)
	_check(b.position == a.position, "두 자료를 같은 자리에 겹침")
	_check(canvas._pin("B") == b.get_transform() * b.pin, "겹쳐도 저마다의 핀")
	_motion(target)
	for released: bool in [false, true]:
		if released:
			_mouse(target, false)
		_check(b.position == beside, "두 자료의 가로 간격 4px")
		for card: Card in [a, b]:
			var id: String = canvas._panels.find_key(card)
			var seat := card.get_transform().affine_inverse() * (canvas._pin(id) as Vector2)
			_check(seat.is_equal_approx(card.pin), "기운 종이 위 핀 자리")
			_check(seat.y < 20 and Rect2(Vector2.ZERO, card.size).has_point(seat), "핀은 종이 위쪽")


func _motion(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = point
	event.global_position = point
	root.push_input(event, true)


func _mouse(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.global_position = point
	event.pressed = down
	root.push_input(event, true)


func _cancel() -> void:
	if _keyboard:
		_key(KEY_ESCAPE)
	else:
		await _press("취소")
	_check(not _has("취소"), "중간 선택 해제")


func _note(address: String, value: String, source: String, recent := false) -> bool:
	var button: Button = _window.get_node("Content")._buttons[address]
	var labels := button.find_children("*", "Label", false, false)
	return (
		labels.size() == 2
		and labels[0].text == value
		and labels[1].text == source
		and (not recent or "〈변경됨〉" in button.text)
	)


func _has(fragment: String) -> bool:
	for node: Node in _window.find_children("*", "Control", true, false):
		if (node is Label or node is Button) and fragment in node.text:
			return true
	return false


func _press(prefix: String, editor := false, skip := 0) -> void:
	await process_frame
	await process_frame
	var area := _window.get_node("Content/Editor") if editor else _window
	for button: Button in area.find_children("*", "Button", true, false):
		if not button.text.begins_with(prefix):
			continue
		if skip > 0:
			skip -= 1
			continue
		if not _keyboard:
			_click(button)
			return
		for i in range(24):
			if button.has_focus():
				_key(KEY_ENTER)
				return
			_key(KEY_TAB)
		break
	_check(false, "버튼 도달 실패 " + prefix)


func _key(code: Key, shift := false) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.shift_pressed = shift
		event.pressed = down
		root.push_input(event, true)


# 자료가 기울어 있어 get_global_rect()의 가운데는 실제 가운데와 어긋난다.
func _middle(node: Control) -> Vector2:
	return (node.get_global_transform() * (node.size / 2)).round()


func _click(button: Control) -> void:
	for down: bool in [true, false]:
		_mouse(_middle(button), down)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(("키보드 " if _keyboard else "마우스 ") + message)


func _empty_board() -> void:
	_view = ViewScene.instantiate()
	_view.autostart = false
	root.add_child(_view)
	_view.play_file("res://tests/dialogue/fixtures/view/program.json")
	_window = _view.get_node("Board")
	_view.board = Board.new({"A": _card("봉투", "밀랍", [{"고정": "빨강"}])})
	await process_frame
	_key(KEY_B)
	_check(not _window.visible, "자료를 얻기 전에는 열리지 않음")
	# 게임에서는 잠겨 닿지 않는 빈 화면을 버튼만 켜서 확인한다.
	_view.get_node("Dialogue/QuickControls/OpenBoard").show()
	_key(KEY_B)
	await process_frame
	var content := _window.get_node("Content")
	var empty: Label = content.get_node("Empty")
	_check(empty.is_visible_in_tree() and empty.text == "획득한 카드가 없습니다.", "빈 보드 안내")
	var center := _window.get_global_rect().get_center()
	_check(empty.get_global_rect().get_center() == center, "안내 중앙 배치")
	for control: String in ["Flip", "Find", "Status"]:
		_check(not content.get_node(control).visible, "빈 보드 숨김 " + control)
	_key(KEY_F)
	_click(_window.get_node("Close"))
	_check(not _window.visible, "빈 보드 닫기 버튼")
	_key(KEY_B)
	_check(_window.visible, "빈 보드 다시 열기")
	_key(KEY_B)
	_check(not _window.visible, "빈 보드 B로 닫기")
	for shift: bool in [true, false]:
		_key(KEY_B)
		_key(KEY_TAB, shift)
		_check(_window.get_node("Close").has_focus(), "빈 보드 양방향 Tab은 닫기에 유지")
		_key(KEY_ENTER)
		_check(not _window.visible, "빈 보드 Tab 뒤 Enter로 닫기")
	_key(KEY_B)
	_view.board.acquire("A")
	await process_frame
	_check(not empty.visible, "카드 획득 후 안내 숨김")
	for control: String in ["Flip", "Find", "Status"]:
		_check(content.get_node(control).is_visible_in_tree(), "첫 카드 획득 후 복귀 " + control)
	for control: String in ["Flip", "Find"]:
		_key(KEY_TAB)
		var button: Button = content.get_node(control)
		_check(button.has_focus() and not button.disabled, "첫 카드 획득 후 Tab 복귀 " + control)
	_key(KEY_F)
	_check(_has("밀랍"), "첫 카드 뒤집기")
	_view.free()


func _module() -> void:
	_view = ViewScene.instantiate()
	_view.autostart = false
	root.add_child(_view)
	_view.play_file("res://tests/dialogue/fixtures/investigation/program.json")
	_window = _view.get_node("Board")
	_view.board = Board.new({"A": _card("봉투", "밀랍", [{"고정": "빨강"}])})
	_view.board.acquire("A")
	_view._update_history_controls()
	await process_frame
	var call := _view._module_call
	_key(KEY_B)
	_key(KEY_F)
	await _press("색")
	await _press("고정 빨강", true)
	_key(KEY_B)
	_check(_view.board.snapshot().choices.has("A.색"), "모듈 도중 편집")
	_check(_view._module_call == call and call.can_play() and call.scene.has_focus(), "조사 재개")
	_view.free()


# 관찰은 활자, 해석은 손글씨. 긴 해석과 출처도 메모지 밖으로 나가지 않는다.
func _handwriting() -> void:
	_view = ViewScene.instantiate()
	_view.autostart = false
	root.add_child(_view)
	_view.play_file("res://tests/dialogue/fixtures/view/program.json")
	_window = _view.get_node("Board")
	var long := "가장 긴 시험 해석이 메모지 폭을 한참 넘어가는 경우"
	var first := _card("이름이 긴 시험 자료 하나", "관찰", [{"고정": "짧음"}, {"고정": long}])
	first.erase("그림")
	first["칸"]["아주 긴 시험 칸의 이름"] = first["칸"]["색"]
	first["칸"].erase("색")
	var board := Board.new({"A": first, "B": _card("상대", "관찰", [{"참조": "A.아주 긴 시험 칸의 이름"}])})
	_view.board = board
	for id: String in ["A", "B"]:
		board.acquire(id)
	_view._update_history_controls()
	board.set_thread("A", "B", true)
	board.choose("B.색", {"참조": "A.아주 긴 시험 칸의 이름"})
	_key(KEY_B)
	var kit: BlossomTheme = _window.theme
	var canvas := _window.get_node("Content")
	for value: String in ["짧음", long]:
		board.choose("A.아주 긴 시험 칸의 이름", {"고정": value})
		await process_frame
		for address: String in ["A.아주 긴 시험 칸의 이름", "B.색"]:
			var memo: Button = canvas._buttons[address]
			_check(memo.get_theme_font("font") == kit.hand, "손글씨 칸 이름")
			for line: Label in memo.find_children("*", "Label", false, false):
				_check(line.get_theme_font("font") == kit.hand, "손글씨 해석과 출처")
				_check(line.get_line_count() == line.get_visible_line_count(), "메모 글을 모두 표시")
				var area := Rect2(line.position, line.size)
				var paper := Rect2(Vector2.ZERO, memo.size)
				_check(paper.encloses(area), "메모지 안의 글 %s" % area)
				var width := kit.hand.get_multiline_string_size(
					line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, line.get_theme_font_size("font_size")
				)
				_check(width.x <= line.size.x, "잘리지 않는 폭 " + line.text)
				_check(line.get_theme_font_size("font_size") >= 17, "작은 창에서도 읽을 크기")
			_check(memo.get_theme_font_size("font_size") >= 17, "작은 창에서도 읽을 칸 이름")
			_check(memo.get_minimum_size().y <= memo.size.y, "메모지 안의 칸 이름")
			var shown: Label = memo.get_child(0)
			var source: Label = memo.get_child(1)
			_check(shown.text.replace("\n", " ") == value, "줄을 나눠도 같은 해석")
			_check(_ink(shown).y <= _ink(source).x, "해석과 출처가 겹치지 않음")
			var card: Control = memo.get_parent()
			_check(card.size.y >= memo.position.y + memo.size.y, "자료 안의 메모")
		var from: Label = canvas._buttons["B.색"].get_child(1)
		_check(from.text == "이름이 긴 시험 자료 하나.\n아주 긴 시험 칸의 이름 참조", "긴 출처를 모두 표시")
	var body: Label = canvas._buttons.A.get_child(1)
	_check(body.get_theme_font("font") == kit.voice, "관찰은 활자 유지")
	_view.free()


# 글자가 실제로 놓이는 위아래. 줄 상자의 빈 여백은 뺀다.
func _ink(line: Label) -> Vector2:
	var px := line.get_theme_font_size("font_size")
	var half := ((line.get_line_count() - 1) * (px + 2) + px) / 2.0
	var middle := line.position.y + line.size.y / 2
	return Vector2(middle - half, middle + half)


func _pointer(point: Vector2, state: int, touch: bool) -> void:
	if not touch:
		if state == 0:
			_motion(point)
		else:
			_mouse(point, state == 1)
		return
	var event: InputEvent = (
		InputEventScreenDrag.new() if state == 0 else InputEventScreenTouch.new()
	)
	event.position = point
	event.index = 2
	if state != 0:
		event.pressed = state == 1
	root.push_input(event, true)


func _gesture(a: Vector2, b: Vector2, touch: bool) -> void:
	_pointer(a, 1, touch)
	_pointer(b, 0, touch)
	_pointer(b, -1, touch)


func _small(touch: bool) -> void:
	_keyboard = false
	root.size = Vector2i(640, 360)
	_view = ViewScene.instantiate()
	_view.autostart = false
	root.add_child(_view)
	_view.play_file("res://tests/dialogue/fixtures/view/program.json")
	_window = _view.get_node("Board")
	_view.board = Board.new({"A": _card("봉투", "밀랍", []), "B": _card("편지", "얼룩", [])})
	var board := _view.board
	board.acquire("A")
	board.acquire("B")
	_view._update_history_controls()
	board.place("B", Vector2(600, 60))
	await process_frame
	_key(KEY_B)
	await process_frame
	await process_frame
	var canvas := _window.get_node("Content")
	var scale := root.get_screen_transform().get_scale().x
	var start: Vector2 = _middle(canvas._panels.A)
	start.y += canvas._panels.A.size.y / 2 - 30
	var delta := Vector2(40, 42)
	var before: Vector2 = canvas._panels.A.position
	_gesture(start, start + delta, touch)
	await process_frame
	_check(canvas._panels.A.position == before + delta and not _has("밀랍"), "이름을 끌어 이동")
	var pin: Vector2 = canvas._cards.global_position + canvas._pin("A")
	var radius := 36 if touch else 30
	var inset := 12 if touch else 10
	for d: int in [-inset - 1, -inset + 1, radius - 1, radius + 1]:
		var at := pin + Vector2.UP * d / scale
		_pointer(at, 1, touch)
		_check((canvas._link == "A") == (d >= -inset and d <= radius), "핀 경계 %d" % d)
		_key(KEY_ESCAPE)
		_pointer(at, -1, touch)
	var end: Vector2 = canvas._cards.global_position + canvas._pin("B")
	var drop := end + Vector2(1, 1) * (radius - 1) / scale
	var pos: Dictionary = board.snapshot().positions
	var outside := end + Vector2.RIGHT * (radius + 1) / scale + Vector2.UP * 20
	_gesture(pin, outside, touch)
	_check(board.snapshot().threads.is_empty(), "놓기 폭 바깥은 연결하지 않음")
	_gesture(pin, drop, touch)
	_check(board.snapshot().threads == [["A", "B"]], "핀에서 상대 핀으로 연결")
	_check(board.snapshot().positions == pos and canvas._cards.position == Vector2.ZERO, "판·카드 고정")
	_pointer(start + delta, 1, touch)
	_pointer(start + delta, -1, touch)
	_check(_has("밀랍") and not _has("얼룩"), "이름 눌러 한 장 뒤집기")
	var origin: Vector2 = canvas._cards.global_position
	_check(canvas._pin("A") + origin == pin, "뒤집어도 시작점 유지")
	_check(canvas._pin("B") + origin == end, "뒤집어도 끝점 유지")
	board.set_thread("A", "B", false)
	# 메모를 다른 자료의 핀 가까이 겹친다. 메모를 누르면 메모, 핀 머리를 누르면 핀이다.
	var other: Card = canvas._panels.B
	other.move_to_front()
	var memo: Button = canvas._buttons["B.색"]
	other.position += pin - _middle(memo) + Vector2(18, 0) / scale
	_gesture(_middle(memo), _middle(memo), touch)
	_check(canvas._source == "B.색", "핀과 가까운 메모 탭")
	_key(KEY_ESCAPE)
	_pointer(pin, 1, touch)
	_check(canvas._link == "A", "메모 위로 나온 핀 머리")
	_key(KEY_ESCAPE)
	_pointer(pin, -1, touch)
	other.position = Vector2(500, 4 - other.pin.y)
	var top: Vector2 = origin + canvas._pin("B")
	_pointer(top, 1, touch)
	_pointer(top + Vector2.DOWN * 32, 0, touch)
	_check(canvas._link == "B" and canvas._moving == null, "판 경계에서는 실만 잡음")
	_key(KEY_ESCAPE)
	_pointer(top, -1, touch)
	_view.free()


func _demo() -> void:
	_view = ViewScene.instantiate()
	_view.autostart = false
	root.add_child(_view)
	_view.play_file("res://tests/dialogue/fixtures/view/program.json")
	var kit: Theme = _view.get_node("Board").theme
	_window = _view.get_node("Board")
	var canvas := _view.get_node("Board/Content")
	var cards := {}
	for id: String in canvas.DEMO:
		cards[id] = _card(id.trim_prefix("임시_"), "관찰", [{"고정": "은제식기"}])
		cards[id].erase("그림")
	var board := Board.new(cards)
	_view.board = board
	for id: String in cards:
		board.acquire(id)
	_view._update_history_controls()
	var left := {}
	for right: bool in [false, true]:
		kit.right = right
		root.size = Vector2i(320, 180) if right else Vector2i(960, 540)
		await process_frame
		_key(KEY_B)
		await process_frame
		await process_frame
		var flip: Button = canvas.get_node("Flip")
		_check(_has("관찰") and not flip.visible, "그림 없는 서류는 처음부터 관찰을 보임")
		_key(KEY_F)
		_check(_has("관찰") and canvas._backs.is_empty(), "서류는 뒤집지 않음")
		_view.get_node("Board/Close").grab_focus()
		_key(KEY_TAB)
		_check(canvas.get_node("Find").has_focus(), "닫기에서 숨은 뒤집기를 건너 카드 찾기로")
		_key(KEY_TAB, true)
		_check(_view.get_node("Board/Close").has_focus(), "카드 찾기에서 닫기로 되돌아감")
		var ordered: Array[float] = []
		for id: String in canvas.DEMO:
			var rect: Rect2 = canvas._panels[id].area()
			ordered.append(rect.position.x)
			if right:
				_check(rect.end.x + left[id][0] == canvas.get_node("Plane").size.x, "좌우 반전")
			var title: Label = canvas._buttons[id].get_child(0)
			var name_rect := title.get_global_rect()
			var low := name_rect.get_center()
			low.y = name_rect.end.y - 1
			_pointer(low, 1, true)
			_pointer(low, -1, true)
			_check(canvas._buttons.has(id + ".색"), "이름 띠 아래 터치")
			var note: Rect2 = canvas._buttons[id + ".색"].get_global_rect()
			low.y = note.end.y - 1
			_pointer(low, 1, true)
			_pointer(low, -1, true)
			_check(canvas._source == id + ".색", "해석 칸 아래 터치")
			_key(KEY_ESCAPE)
		_check(
			(
				ordered[0] > ordered[1] and ordered[1] > ordered[2]
				if right
				else ordered[0] < ordered[1] and ordered[1] < ordered[2]
			),
			"시연 카드 순서"
		)
		_key(KEY_F)
		var find: Button = canvas.get_node("Find")
		var close: Button = _view.get_node("Board/Close")
		_check(
			(
				flip.global_position.x < find.global_position.x
				and find.global_position.x < close.global_position.x
			),
			"좌우 배치 모두 뒤집기·찾기·닫기 순서"
		)
		_click(find)
		await process_frame
		await process_frame
		_click(canvas._actions.get_child(1))
		var focus := root.gui_get_focus_owner()
		_check(focus == canvas._buttons[board.acquired()[0]], "카드 찾기로 이름에 초점")
		_check(not canvas._cards.position.is_zero_approx(), "찾은 카드로 시점 이동")
		_click(find)
		await process_frame
		await process_frame
		_click(canvas._actions.get_child(0))
		_check(canvas._cards.position == Vector2.ZERO and find.has_focus(), "시점 복귀")
		if not right:
			left = board.snapshot().positions
		else:
			_check(left == board.snapshot().positions, "배치 변경은 슬롯 좌표 유지")
			var spoon := "임시_숟가락"
			canvas._buttons[spoon].grab_focus()
			_key(KEY_RIGHT)
			_check(board.snapshot().positions[spoon][0] == left[spoon][0] - 16, "오른쪽 배치에서 이동 저장")
			_key(KEY_B)
			_key(KEY_B)
			await process_frame
			_check(canvas._panels[spoon].position.x == ordered[0] + 16, "다시 열어 같은 화면 좌표 복원")
		_key(KEY_B)
	kit.right = false
	_view.free()

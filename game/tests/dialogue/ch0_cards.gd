extends SceneTree


func _initialize() -> void:
	root.add_child.call_deferred(Route.new())


## 〈반복되는 마지막 근무〉를 화면으로 읽으며 보드 해금, 자료 다섯 장, 연쇄 변경을 확인한다.
class Route:
	extends "res://tests/capture/capture.gd"

	const View = preload("res://scenes/dialogue/view.gd")
	const PREFIX := "제0장_마지막근무_"
	const FIRST := "제0장_402_시작_17"
	const OPENER := "Dialogue/QuickControls/OpenBoard"
	const KNOT := "매듭그림.매듭이_증명하는_건_"
	const CHEST := "은행상함.봉인이_지켜_준_건_"
	const PLATE := "은행원판.인수_전_그대로였던_건_"
	const NAIL := "황동꽃못.못이_돌아가는_이유는_"
	const MARK := "못자국.왜_바닥을_고쳤을까_"
	# 이 대사를 넘기면 자료를 얻는다. 원판은 고른 갈래의 한 곳만 지난다.
	const AFTER := {
		"조합위임_127_1": "매듭그림",
		"개봉_141_1": "은행상함",
		"계측_144_6": "은행원판",
		"감정보류_145_1": "은행원판",
		"빈상함_256": "황동꽃못",
		"매듭_284": "못자국",
	}
	const NAMES := {
		"매듭그림": "넬의 매듭 그림",
		"은행상함": "은행 상함",
		"은행원판": "회수한 은행 원판",
		"황동꽃못": "돌아가는 황동 꽃못",
		"못자국": "핀이 짚은 못 자국",
	}
	const FIELDS := {
		KNOT: "매듭이 증명하는 건?",
		CHEST: "봉인이 지켜 준 건?",
		PLATE: "인수 전 그대로였던 건?",
		NAIL: "못이 돌아가는 이유는?",
		MARK: "왜 바닥을 고쳤을까?",
	}
	const OBSERVATIONS := {
		"매듭그림": "넬은 상함을 열기 전에 삼끈이 겹친 방향과 고리가 감긴 횟수, 끈 끝의 길이를 그렸다. 같은 매듭을 그린 종이 한 장을 내게도 건넸다.",
		"은행상함": "은행 문장이 붙은 상함의 납봉을 끊고 뚜껑을 열었다. 검푸른 벨벳 위에 금속 원판 한 장이 놓여 있었다.",
		"은행원판": "은행 상함에서 꺼낸 원판을 은행 회수궤에 옮겼다. 주드와 유산관리인의 이중 봉납을 찍었다.",
		"황동꽃못": "은행 상함의 꽃못 하나는 손끝으로도 돌아갔다. 철도회사 상함의 같은 자리 못은 단단했다. 꽃못을 돌리고 굽을 밀자 바닥 널이 빠졌다.",
		"못자국": "핀은 어제 점심 공장장의 수리를 도왔다고 했다. 상함 안쪽을 보여 주기도 전에 꺾인 못 끝의 위치를 정확히 짚었다.",
	}

	var _expected := []
	var _previous := {}

	func _run() -> void:
		_root.gui_embed_subwindows = true
		# 핀의 누름 범위는 창 배율을 따른다. 헤드리스 기본 창(64×64)에서는 옆 버튼까지 덮는다.
		_root.size = SIZE
		TranslationServer.set_locale("ko")
		for part: Callable in [_retired_record, _unlock, _three, _four, _five, _new_game]:
			var error: String = await part.call()
			if not error.is_empty():
				_fail("보드 해금 · " + error)
				return
		_title.queue_free()
		await get_tree().create_timer(0.15).timeout
		print("보드 해금 · 잠금, 자리별 획득, 연쇄 변경, 대사 복귀, 새 게임 통과")
		get_tree().quit()

	# 대본에서 뺀 402호 카드만 기록에 있으면 막히지도, 보드가 미리 열리지도 않는다.
	func _retired_record() -> String:
		var cards := _open_title("ch0-cards-retired").path_join("cards.json")
		var file := FileAccess.open(cards, FileAccess.WRITE)
		file.store_string('{"version":1,"cards":["감정가표","감정서","숟가락"]}')
		file.close()
		var error := await _start_locked()
		if error.is_empty():
			error = await _read("야경취소_157", "선택_145")
		if not error.is_empty():
			return "이전 카드 기록 · " + error
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(cards))
		if saved.cards != ["매듭그림", "은행상함", "은행원판"]:
			return "이전 카드 기록이 새 자료로 바뀌지 않음 · " + str(saved)
		error = await _direct()
		_title.free()
		return error

	# 원판은 상함을 거치지 않고 매듭 그림을 바로 따라갈 수도 있다.
	func _direct() -> String:
		var error := await _open_board()
		if not error.is_empty():
			return error
		if not await _follow(KNOT, PLATE) or not await _press(KNOT, "고정 뚜껑만"):
			return "원판과 매듭 그림 잇기 실패"
		if not _note(PLATE, "뚜껑만", _address(KNOT) + " 참조", true) or not _note(CHEST, "미선택", ""):
			return "원판이 매듭 그림을 바로 따르지 않음"
		# 두 자료와 모두 이으면 참조 선지도 둘이다.
		if not await _follow(CHEST, PLATE) or not await _press(PLATE, "참조 " + _address(KNOT)):
			return "원판의 참조를 상함과 매듭 그림 사이에서 바꾸지 못함"
		return await _finish("direct", "야경취소_157")

	func _unlock() -> String:
		_open_title("ch0-cards")
		var error := await _start_locked()
		if error.is_empty():
			error = await _read("조합위임_127_1")
		if error.is_empty() and not await _locked("before-unlock"):
			error = "매듭 그림을 얻기 전에 보드가 열림"
		if error.is_empty():
			error = await _read("조합위임_127_2")
		if not error.is_empty():
			return error
		if _view()._board.visible or not _view().get_node(OPENER).is_visible_in_tree():
			return "해금 직후 버튼이 없거나 보드가 저절로 열림"
		error = await _open_board()
		return error if not error.is_empty() else await _close("조합위임_127_2")

	func _three() -> String:
		var error := await _read("야경취소_157")
		if error.is_empty():
			error = await _open_board()
		if not error.is_empty():
			return error
		for address: String in [KNOT, CHEST, PLATE]:
			if not _note(address, "미선택", ""):
				return "처음 해석이 미선택이 아님 · " + address
		if not await _follow(KNOT, CHEST) or not await _follow(CHEST, PLATE):
			return "실 잇기 또는 참조 실패"
		if not await _press(KNOT, "고정 내용물까지") or not _seals("내용물까지"):
			return "세 장이 내용물까지로 이어지지 않음"
		return await _finish("three-cards", "야경취소_157")

	func _four() -> String:
		var error := await _read("빈상함_260_2")
		if error.is_empty():
			error = await _open_board()
		if not error.is_empty():
			return error
		if not _seals("내용물까지"):
			return "앞에서 고른 해석이 남지 않음"
		if not await _press(KNOT, "고정 뚜껑만") or not _seals("뚜껑만"):
			return "세 장이 뚜껑만으로 바뀌지 않음"
		return await _finish("four-cards", "빈상함_260_2")

	func _five() -> String:
		var error := await _read("매듭_286_1")
		if error.is_empty():
			error = await _open_board()
		if not error.is_empty():
			return error
		if not await _press(NAIL, "고정 고장 때문") or not await _follow(NAIL, MARK):
			return "꽃못과 못 자국 잇기 실패"
		var from := "돌아가는 황동 꽃못.못이 돌아가는 이유는? 참조"
		if not _note(MARK, "고장 때문", from, true):
			return "못 자국이 꽃못을 따르지 않음"
		if (
			not await _press(NAIL, "고정 일부러 개조")
			or not _note(NAIL, "일부러 개조", "직접 지정", true)
			or not _note(MARK, "일부러 개조", from, true)
		):
			return "일부러 개조가 못 자국으로 이어지지 않음"
		# 처음 여는 화면에는 위 세 장만 들어온다. 새로 얻은 두 장 쪽으로도 옮겨 찍는다.
		if not await _capture("five-cards-lower", "못자국"):
			return "화면 저장 실패 · five-cards-lower"
		return await _finish("five-cards", "매듭_286_1")

	func _new_game() -> String:
		_title.free()
		_open_title("ch0-cards")
		await get_tree().process_frame
		if not await _step("click", "Menu/Buttons/NewGame") or not await _step("line", FIRST):
			return "두 번째 새 게임 실패"
		return await _open_board()

	func _open_title(folder: String) -> String:
		_expected = []
		_previous = {}
		_title = TITLE.instantiate()
		_title.data_directory = OS.get_cmdline_user_args()[0].path_join(folder)
		DirAccess.make_dir_recursive_absolute(_title.data_directory)
		add_child(_title)
		return _title.data_directory

	# 새 게임 첫 대사를 확인한 뒤, 원본 대본의 〈마지막 근무〉 첫 줄 저장을 불러온다.
	func _start_locked() -> String:
		await get_tree().process_frame
		if not await _step("click", "Menu/Buttons/NewGame") or not await _step("line", FIRST):
			return "새 게임 실패"
		if not await _locked(""):
			return "새 게임 첫 대사에서 보드가 열림"
		var view := _view()
		var data := View.SlotRestore.read_program(view.program_path)
		data.program.entry = PREFIX + "시작"
		var source: View = load("res://scenes/dialogue/view.tscn").instantiate()
		source.autostart = false
		source.slots_path = view.slots_path
		source.clues_path = view.clues_path
		view.add_child(source)
		source.play(data.program, data.hash)
		var error := source._write_slot(View.SlotStore.AUTO)
		source.free()
		return error if not error.is_empty() else view._restore_slot(View.SlotStore.AUTO)

	func _locked(shot: String) -> bool:
		await _key(KEY_B)
		var view := _view()
		var locked: bool = not view._board.visible and not view.get_node(OPENER).visible
		return locked and (shot.is_empty() or await _capture(shot))

	# 지정한 대사를 펼친 채 멈춘다. 대사마다 얻은 자료와 보드 버튼을 대조한다.
	func _read(stop: String, choice := "") -> String:
		while true:
			var error := await _arrive()
			if not error.is_empty():
				return error
			var event: Dictionary = _view()._history.current.event
			if event.op == "선택":
				_previous = _view()._history.current
				var picked := PREFIX + choice
				if not picked in event.options:
					picked = event.options[0]
				if not await _step("choose", picked):
					return "선택 실패 · " + picked
				continue
			if event.op != "대사" or not await _step("line", event["글"]):
				return "대사 표시 실패 · " + str(event)
			var line: String = event["글"].trim_prefix(PREFIX)
			if line == stop:
				break
			_previous = _view()._history.current
			await _click_button(_view().get_node(LINE + "/Advance"))
			if AFTER.has(line):
				_expected.append(AFTER[line])
				_expected.sort()
		return ""

	func _arrive() -> String:
		var moved := func() -> bool:
			var current: Dictionary = _view()._history.current
			return not current.is_empty() and not is_same(current, _previous)
		if not await _wait(moved):
			return "진행 중단 · " + str(_previous.get("cursor"))
		var view := _view()
		var event: Dictionary = view._history.current.event
		if view.board.acquired() != _expected:
			return "획득 불일치 · %s · %s" % [event, view.board.acquired()]
		if view.get_node(OPENER).visible == _expected.is_empty():
			return "보드 버튼 표시 불일치 · " + str(event)
		return ""

	func _open_board() -> String:
		await _key(KEY_B)
		if not await _step("visible", "DialogueView/Board"):
			return "보드 열기 실패"
		await _settle()
		var canvas := _canvas()
		var shown: Array = canvas._panels.keys()
		shown.sort()
		var acquired: Array = NAMES.keys() if _expected.is_empty() else _expected.duplicate()
		acquired.sort()
		if shown != acquired:
			return "보드의 자료 불일치 · " + str(shown)
		for id: String in shown:
			if canvas._names[id] != NAMES[id] or not _observed(canvas._panels[id], id):
				return "이름 또는 관찰문 불일치 · " + id
		return ""

	func _finish(shot: String, line: String) -> String:
		if not await _capture(shot):
			return "화면 저장 실패 · " + shot
		return await _close(line)

	func _close(line: String) -> String:
		await _key(KEY_B)
		if (
			not await _step("hidden", "DialogueView/Board")
			or not await _step("line", PREFIX + line)
		):
			return "읽던 대사로 복귀 실패 · " + line
		return ""

	func _canvas() -> Control:
		return _view().get_node("Board/Content")

	func _settle() -> void:
		for _frame in range(3):
			await get_tree().process_frame

	func _press(address: String, option: String) -> bool:
		# 앞쪽 자료에 가린 메모도 누를 수 있게 카드 찾기로 화면 가운데에 놓는다.
		_canvas()._center(address.get_slice(".", 0))
		await _settle()
		await _click_button(_canvas()._buttons[address])
		return await _pick(option)

	# 실을 잇고 to 칸이 from 칸을 따르게 한다.
	func _follow(from: String, to: String) -> bool:
		var source := from.get_slice(".", 0)
		_canvas()._center(source)
		await _settle()
		for button: Button in _canvas()._panels[source].find_children("*", "Button", true, false):
			if button.text == "···":
				await _click_button(button)
				return (
					await _pick("잇기")
					and await _pick(NAMES[to.get_slice(".", 0)])
					and await _press(to, "참조 " + _address(from))
					and await _reopened(from, to)
				)
		return false

	func _address(address: String) -> String:
		return NAMES[address.get_slice(".", 0)] + "." + FIELDS[address]

	# 고른 뒤 다시 열어도 참조할 칸, 현재 표시, 지금 값이 서로 겹치지 않는다.
	func _reopened(from: String, to: String) -> bool:
		await _click_button(_canvas()._buttons[to])
		await _settle()
		var focus := _root.gui_get_focus_owner() as Button
		var chosen := _line_text(focus) == "참조 " + _address(from) + "     현재"
		var shot := "option-%s-%s" % [from.get_slice(".", 0), to.get_slice(".", 0)]
		if not chosen or not _captions() or not await _capture(shot, "", false):
			return false
		_canvas().cancel()
		await _settle()
		return true

	# 긴 참조 선지는 자료 이름 뒤에서 줄을 나눈다.
	func _line_text(button: Button) -> String:
		return button.text.replace(".\n", ".")

	func _captions() -> bool:
		for button: Button in _canvas()._actions.find_children("*", "Button", true, false):
			for caption: Label in button.find_children("*", "Label", true, false):
				var room := button.get_theme_stylebox("normal").content_margin_bottom
				if (
					caption.position.y < button.size.y - room
					or caption.position.y + caption.size.y > button.size.y
					or caption.get_line_count() != 1
					or button.size.y < button.get_minimum_size().y
				):
					return false
		return true

	func _pick(text: String) -> bool:
		await _settle()
		if not _captions():
			return false
		for button: Button in _canvas()._actions.find_children("*", "Button", true, false):
			if button.is_visible_in_tree() and _line_text(button).get_slice("     ", 0) == text:
				await _click_button(button)
				await _settle()
				return true
		return false

	func _observed(panel: Control, id: String) -> bool:
		for label: Label in panel.find_children("*", "Label", true, false):
			if (
				label.is_visible_in_tree()
				and label.atr(label.text).replace("\n", " ") == OBSERVATIONS[id]
			):
				return label.get_visible_line_count() == label.get_line_count()
		return false

	func _seals(value: String) -> bool:
		return (
			_note(KNOT, value, "직접 지정", true)
			and _note(CHEST, value, _address(KNOT) + " 참조", true)
			and _note(PLATE, value, _address(CHEST) + " 참조", true)
		)

	# 칸 이름, 표시값, 출처가 모두 메모지 안에 온전히 보이는지도 함께 본다.
	func _note(address: String, value: String, source: String, changed := false) -> bool:
		var note: Button = _canvas()._buttons[address]
		var texts := []
		for label: Label in note.find_children("*", "Label", true, false):
			texts.append(_flat(label.text))
			var area := Rect2(label.position, label.size)
			if (
				label.get_visible_line_count() != label.get_line_count()
				or not Rect2(Vector2.ZERO, note.size).encloses(area)
			):
				return false
		return (
			texts == [_flat(value), _flat(source)]
			and _flat(note.text) == _flat(FIELDS[address]) + ("〈변경됨〉" if changed else "")
			and note.get_minimum_size().y <= note.size.y
		)

	# 메모지 폭에 맞춘 줄바꿈과 그 자리의 띄어쓰기는 비교하지 않는다.
	func _flat(text: String) -> String:
		return text.replace("\n", "").replace(" ", "")

	func _capture(name: String, card := "", move := true) -> bool:
		var args := OS.get_cmdline_user_args()
		if args.size() == 1:
			return true
		if move and _view()._board.visible:
			_canvas()._center(card)
		await get_tree().create_timer(0.55).timeout
		await RenderingServer.frame_post_draw
		var image := _root.get_texture().get_image()
		return image.save_png(args[1].path_join(name + ".png")) == OK
